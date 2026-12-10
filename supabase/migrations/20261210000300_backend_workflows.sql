-- Phase 6 additive workflow API. Existing tables, seeds and original migration preserved.
BEGIN;
SET LOCAL lock_timeout='10s';
ALTER TABLE public.scan ADD COLUMN rejected_by uuid,
 ADD COLUMN rejected_at timestamptz, ADD COLUMN rejection_note text,
 ADD CONSTRAINT scan_reviewer_farm_fk FOREIGN KEY(rejected_by,farm_id) REFERENCES public.profiles(user_id,farm_id) ON DELETE RESTRICT,
 ADD CONSTRAINT scan_rejection_complete CHECK (
   (rejected_by IS NULL AND rejected_at IS NULL AND rejection_note IS NULL) OR
   (rejected_by IS NOT NULL AND rejected_at IS NOT NULL AND rejection_note IS NOT NULL AND btrim(rejection_note)<>'' AND status='cancelled'));
CREATE UNIQUE INDEX alert_one_open_type_zone ON public.alert(mission_id,alert_type,coalesce(zone_id,0)) WHERE status IN('open','acknowledged');
ALTER TABLE public.plan_item ADD CONSTRAINT plan_item_positive_generated_quantity CHECK(planned_quantity_kg>0);
GRANT CREATE ON SCHEMA public,nabta_private TO nabta_backend;
GRANT REFERENCES(user_id,farm_id) ON public.profiles TO nabta_backend;
GRANT REFERENCES(farm_id) ON public.farm TO nabta_backend;
SET LOCAL ROLE nabta_backend;
CREATE TABLE nabta_private.rpc_request (
 actor_id uuid NOT NULL,
 request_key uuid NOT NULL, farm_id bigint NOT NULL REFERENCES public.farm(farm_id) ON DELETE RESTRICT,
 action text NOT NULL, payload jsonb NOT NULL, response jsonb NOT NULL,
 created_at timestamptz NOT NULL DEFAULT clock_timestamp(), PRIMARY KEY(actor_id,request_key),
 FOREIGN KEY(actor_id,farm_id) REFERENCES public.profiles(user_id,farm_id) ON DELETE RESTRICT
);
ALTER TABLE nabta_private.rpc_request ENABLE ROW LEVEL SECURITY;
ALTER TABLE nabta_private.rpc_request FORCE ROW LEVEL SECURITY;
CREATE POLICY internal_request ON nabta_private.rpc_request TO nabta_backend USING(true) WITH CHECK(true);
REVOKE ALL ON nabta_private.rpc_request FROM PUBLIC,anon,authenticated,service_role;
CREATE TRIGGER immutable_request BEFORE UPDATE OR DELETE ON nabta_private.rpc_request FOR EACH ROW EXECUTE FUNCTION nabta_private.reject_history_change();
CREATE TRIGGER immutable_request_truncate BEFORE TRUNCATE ON nabta_private.rpc_request FOR EACH STATEMENT EXECUTE FUNCTION nabta_private.reject_history_change();

CREATE FUNCTION nabta_private.stage_at(planting_key bigint,work_day date)
RETURNS text LANGUAGE plpgsql SECURITY INVOKER SET search_path=pg_catalog AS $fn$
DECLARE pl public.planting; stage text; matches integer; week integer;
BEGIN
 SELECT * INTO STRICT pl FROM public.planting WHERE planting_id=planting_key FOR UPDATE;
 IF pl.status<>'active' OR work_day<pl.planting_date OR work_day<pl.growth_reference_date THEN
  RAISE EXCEPTION 'Planting is not active on the work date' USING ERRCODE='23514'; END IF;
 week:=floor((work_day-pl.growth_reference_date)::numeric/7)::integer;
 SELECT min(growth_stage),count(DISTINCT growth_stage) INTO stage,matches FROM public.crop_nutrient_target
  WHERE crop_id=pl.crop_id AND stage_start_week<=week AND (stage_end_week IS NULL OR week<stage_end_week);
 IF matches<>1 THEN RAISE EXCEPTION 'Crop stage configuration is missing or inconsistent' USING ERRCODE='23514'; END IF;
 IF pl.growth_stage<>stage THEN UPDATE public.planting SET growth_stage=stage WHERE planting_id=planting_key; END IF;
 RETURN stage;
END $fn$;
CREATE FUNCTION nabta_private.validate_plan(plan_key bigint)
RETURNS void LANGUAGE plpgsql SECURITY INVOKER SET search_path=pg_catalog AS $fn$
DECLARE i record; stage text;
BEGIN
 FOR i IN SELECT pi.*,p.max_rate_kg_per_feddan,p.is_active,t.application_allowed,t.growth_stage AS configured_stage,
   t.crop_id AS target_crop,pl.crop_id AS planted_crop
  FROM public.plan_item pi JOIN public.product p USING(product_id)
  JOIN public.crop_nutrient_target t USING(target_id) JOIN public.planting pl USING(planting_id)
  WHERE pi.plan_id=plan_key ORDER BY pi.sequence_no FOR SHARE OF p,t LOOP
  stage:=nabta_private.stage_at(i.planting_id,(clock_timestamp() AT TIME ZONE 'Africa/Cairo')::date);
  IF NOT i.is_active OR NOT i.application_allowed OR i.target_crop<>i.planted_crop OR stage<>i.growth_stage_snapshot
    OR stage<>i.configured_stage OR i.planned_rate_kg_per_feddan>i.max_rate_kg_per_feddan THEN
   RAISE EXCEPTION 'Plan no longer fits product limits or current crop stage; close/revise and obtain approval again' USING ERRCODE='23514'; END IF;
 END LOOP;
END $fn$;
CREATE FUNCTION nabta_private.tank_balance(job bigint,tank smallint,product_key bigint DEFAULT NULL)
RETURNS numeric LANGUAGE sql STABLE SECURITY INVOKER SET search_path=pg_catalog AS $fn$
 SELECT coalesce((SELECT sum(quantity_loaded_kg) FROM public.tank_load WHERE mission_id=job AND tank_no=tank AND (product_key IS NULL OR product_id=product_key)),0)
 - coalesce((SELECT sum(r.applied_quantity_kg) FROM public.application_record r JOIN public.plan_item i USING(item_id)
   WHERE r.mission_id=job AND i.tank_no=tank AND (product_key IS NULL OR i.product_id=product_key)),0)
$fn$;
CREATE FUNCTION nabta_private.open_alert(job bigint,kind text,zone_key bigint,message text,severity_value text DEFAULT 'high')
RETURNS bigint LANGUAGE plpgsql SECURITY INVOKER SET search_path=pg_catalog AS $fn$
DECLARE id bigint; f bigint;
BEGIN
 SELECT farm_id INTO STRICT f FROM public.mission WHERE mission_id=job FOR UPDATE;
 SELECT alert_id INTO id FROM public.alert WHERE mission_id=job AND alert_type=kind
  AND zone_id IS NOT DISTINCT FROM zone_key AND status IN('open','acknowledged');
 IF id IS NULL THEN INSERT INTO public.alert(mission_id,farm_id,zone_id,alert_type,severity,description,raised_at)
  VALUES(job,f,zone_key,kind,severity_value,message,clock_timestamp()) RETURNING alert_id INTO id; END IF;
 RETURN id;
END $fn$;
CREATE FUNCTION nabta_private.close_plan_if_done(plan_key bigint,force_partial boolean DEFAULT false)
RETURNS void LANGUAGE plpgsql SECURITY INVOKER SET search_path=pg_catalog AS $fn$
DECLARE p public.application_plan; incomplete boolean;
BEGIN
 SELECT * INTO STRICT p FROM public.application_plan WHERE plan_id=plan_key FOR UPDATE;
 IF p.status NOT IN('approved','in_progress') OR NOT EXISTS(SELECT 1 FROM public.mission WHERE plan_id=plan_key)
  OR EXISTS(SELECT 1 FROM public.mission WHERE plan_id=plan_key AND status NOT IN('completed','partially_completed','cancelled')) THEN RETURN; END IF;
 IF NOT force_partial AND EXISTS(SELECT 1 FROM public.plan_item WHERE plan_id=plan_key AND mission_id IS NULL) THEN RETURN; END IF;
 IF p.status='approved' THEN
  UPDATE public.application_plan SET status='cancelled' WHERE plan_id=plan_key; RETURN;
 END IF;
 SELECT EXISTS(SELECT 1 FROM public.plan_item i WHERE plan_id=plan_key AND
  coalesce((SELECT sum(applied_quantity_kg) FROM public.application_record WHERE item_id=i.item_id),0)<i.planned_quantity_kg) INTO incomplete;
 UPDATE public.application_plan SET status=CASE WHEN incomplete THEN 'partially_completed' ELSE 'completed' END WHERE plan_id=plan_key;
END $fn$;

CREATE FUNCTION nabta_private.action_spec(action_name text)
RETURNS jsonb LANGUAGE sql IMMUTABLE SECURITY INVOKER SET search_path=pg_catalog AS $fn$
 SELECT ('{
 "register_farm":{"roles":["owner"],"required":["farm_name","location","total_feddans","segment","soil_type","irrigation_method"],"optional":[]},
 "create_block":{"roles":["owner"],"required":["block_code","area_feddans"],"optional":[]},
 "create_zone":{"roles":["owner"],"required":["block_id","zone_code","area_feddans"],"optional":["gps_boundary"]},
 "set_planting":{"roles":["manager"],"required":["block_id","crop_id","season","planting_date","growth_reference_date"],"optional":["expected_harvest_date"]},
 "end_planting":{"roles":["manager"],"required":["planting_id"],"optional":["status"]},
 "schedule_scan":{"roles":["operator"],"required":["drone_id","executor_id","scheduled_at"],"optional":["scan_type","parent_scan_id","related_mission_id"]},
 "approve_scan":{"roles":["owner"],"required":["scan_id"],"optional":[]},
 "reject_scan":{"roles":["owner"],"required":["scan_id","reason"],"optional":[]},
 "complete_task":{"roles":["executor"],"required":["task_id"],"optional":[]},
 "ready_scan":{"roles":["executor"],"required":["scan_id"],"optional":[]},
 "launch_scan":{"roles":["operator"],"required":["scan_id"],"optional":[]},
 "step_scan":{"roles":["operator"],"required":["scan_id"],"optional":[]},
 "create_plan":{"roles":["operator"],"required":["scan_id"],"optional":["parent_plan_id","plan_type"]},
 "revise_plan":{"roles":["operator"],"required":["parent_plan_id"],"optional":["scan_id","plan_type"]},
 "add_plan_item":{"roles":["operator"],"required":["plan_id","zone_id","product_id","rate"],"optional":["sequence_no","tank_no"]},
 "update_plan_item":{"roles":["operator"],"required":["item_id","rate"],"optional":["sequence_no","tank_no"]},
 "remove_plan_item":{"roles":["operator"],"required":["item_id"],"optional":[]},
 "submit_plan":{"roles":["operator"],"required":["plan_id"],"optional":[]},
 "review_plan":{"roles":["manager"],"required":["plan_id","approved"],"optional":["reason"]},
 "approve_budget":{"roles":["owner"],"required":["plan_id"],"optional":[]},
 "reject_budget":{"roles":["owner"],"required":["plan_id","reason"],"optional":[]},
 "create_mission":{"roles":["operator"],"required":["plan_id","robot_id","executor_id"],"optional":[]},
 "assign_items":{"roles":["operator"],"required":["mission_id","item_ids"],"optional":[]},
 "load_tank":{"roles":["executor"],"required":["mission_id","product_id","quantity_kg","safety_confirmed"],"optional":["tank_no"]},
 "ready_mission":{"roles":["executor"],"required":["mission_id"],"optional":[]},
 "start_mission":{"roles":["operator"],"required":["mission_id"],"optional":[]},
 "step_mission":{"roles":["operator"],"required":["mission_id"],"optional":[]},
 "pause_mission":{"roles":["operator"],"required":["mission_id"],"optional":[]},
 "resume_mission":{"roles":["operator"],"required":["mission_id"],"optional":[]},
 "raise_alert":{"roles":["operator"],"required":["mission_id","alert_type"],"optional":["zone_id","description","severity"]},
 "resolve_alert":{"roles":["executor"],"required":["alert_id","reason","correction_confirmed"],"optional":[]},
 "finish_mission":{"roles":["operator"],"required":["mission_id"],"optional":[]},
 "cancel_mission":{"roles":["operator"],"required":["mission_id"],"optional":[]},
 "finish_plan":{"roles":["operator"],"required":["plan_id"],"optional":[]}
 }'::jsonb)->action_name
$fn$;

CREATE FUNCTION public.nabta_command(p_action text,p_request_key uuid,p_payload jsonb DEFAULT '{}'::jsonb)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $fn$
DECLARE actor public.profiles; refreshed public.profiles; spec jsonb; key text; cached nabta_private.rpc_request;
 result jsonb; id bigint; f bigint; parent_id bigint; planting_key bigint; target_key bigint; stage text;
 s public.scan; plan public.application_plan; item public.plan_item; job public.mission; equipment public.machine;
 task public.task_checklist; incident public.alert; zone_row public.zone; parent public.application_plan;
 work_day date:=(clock_timestamp() AT TIME ZONE 'Africa/Cairo')::date; stamp timestamptz;
 rate_value numeric; qty numeric; balance numeric; remaining numeric; total numeric; actual numeric; step_qty numeric;
 next_sequence integer; boundary_sequence integer; tank smallint; item_ids bigint[]; n integer; r record;
 n_level numeric; p_level numeric; k_level numeric; ratio numeric; new_status text; product_key bigint;
BEGIN
 IF p_request_key IS NULL THEN RAISE EXCEPTION 'A request UUID is required' USING ERRCODE='22023'; END IF;
 IF jsonb_typeof(p_payload) IS DISTINCT FROM 'object' THEN RAISE EXCEPTION 'payload must be a JSON object' USING ERRCODE='22023'; END IF;
 IF octet_length(p_payload::text)>65536 THEN RAISE EXCEPTION 'Payload exceeds 64 KiB' USING ERRCODE='22023'; END IF;
 spec:=nabta_private.action_spec(p_action);
 IF spec IS NULL THEN RAISE EXCEPTION 'Unknown action' USING ERRCODE='22023'; END IF;
 actor:=nabta_private.require_actor();
 IF NOT (spec->'roles' ? actor.role) THEN RAISE EXCEPTION 'Your role cannot perform this action' USING ERRCODE='42501'; END IF;
 FOR key IN SELECT jsonb_object_keys(p_payload) LOOP
  IF NOT (spec->'required' ? key OR spec->'optional' ? key) THEN RAISE EXCEPTION 'Unexpected payload field: %',key USING ERRCODE='22023'; END IF;
 END LOOP;
 FOR key IN SELECT jsonb_array_elements_text(spec->'required') LOOP
  IF NOT p_payload ? key OR p_payload->key='null'::jsonb THEN RAISE EXCEPTION 'Missing field: %',key USING ERRCODE='22023'; END IF;
 END LOOP;
 FOREACH key IN ARRAY ARRAY['approved','safety_confirmed','correction_confirmed'] LOOP
  IF p_payload ? key AND jsonb_typeof(p_payload->key)<>'boolean' THEN RAISE EXCEPTION '% must be a boolean',key USING ERRCODE='22023'; END IF;
 END LOOP;
 -- Actor lock protects onboarding and request replay; farm lock serializes farm mutations.
 PERFORM pg_advisory_xact_lock(hashtextextended('nabta-actor:'||actor.user_id::text,0));
 IF actor.farm_id IS NOT NULL THEN PERFORM pg_advisory_xact_lock(hashtextextended('nabta-workflow:'||actor.farm_id::text,0)); END IF;
 SELECT * INTO STRICT refreshed FROM public.profiles WHERE user_id=actor.user_id FOR SHARE;
 IF NOT refreshed.is_active OR ROW(refreshed.role,refreshed.farm_id) IS DISTINCT FROM ROW(actor.role,actor.farm_id) THEN
  RAISE EXCEPTION 'Profile changed; retry after refreshing your session' USING ERRCODE='40001'; END IF;
 SELECT * INTO cached FROM nabta_private.rpc_request WHERE actor_id=actor.user_id AND request_key=p_request_key;
 IF FOUND THEN
  IF cached.action<>p_action OR cached.payload<>p_payload OR cached.farm_id IS DISTINCT FROM actor.farm_id THEN
   RAISE EXCEPTION 'Request UUID already used with a different action, payload or farm' USING ERRCODE='22023'; END IF;
  RETURN cached.response||jsonb_build_object('replayed',true);
 END IF;
 f:=actor.farm_id;
 IF f IS NULL AND p_action<>'register_farm' THEN RAISE EXCEPTION 'Complete trusted Owner onboarding first' USING ERRCODE='42501'; END IF;
 -- Resolve every supplied operational identifier against the caller farm BEFORE mutation.
 IF p_payload ? 'scan_id' THEN
  SELECT * INTO s FROM public.scan WHERE scan_id=(p_payload->>'scan_id')::bigint AND farm_id=f FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Scan not found' USING ERRCODE='P0002'; END IF;
 END IF;
 IF p_payload ? 'plan_id' THEN
  SELECT * INTO plan FROM public.application_plan WHERE plan_id=(p_payload->>'plan_id')::bigint AND farm_id=f FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Plan not found' USING ERRCODE='P0002'; END IF;
 END IF;
 IF p_payload ? 'item_id' THEN
  SELECT * INTO item FROM public.plan_item WHERE item_id=(p_payload->>'item_id')::bigint AND farm_id=f FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Plan item not found' USING ERRCODE='P0002'; END IF;
  SELECT * INTO STRICT plan FROM public.application_plan WHERE plan_id=item.plan_id FOR UPDATE;
 END IF;
 IF p_payload ? 'mission_id' THEN
  SELECT * INTO job FROM public.mission WHERE mission_id=(p_payload->>'mission_id')::bigint AND farm_id=f FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Mission not found' USING ERRCODE='P0002'; END IF;
 END IF;
 IF p_payload ? 'block_id' AND NOT EXISTS(SELECT 1 FROM public.block WHERE block_id=(p_payload->>'block_id')::bigint AND farm_id=f) THEN
  RAISE EXCEPTION 'Block not found' USING ERRCODE='P0002'; END IF;
 IF p_payload ? 'zone_id' THEN
  SELECT * INTO zone_row FROM public.zone WHERE zone_id=(p_payload->>'zone_id')::bigint AND farm_id=f;
  IF NOT FOUND THEN RAISE EXCEPTION 'Zone not found' USING ERRCODE='P0002'; END IF;
 END IF;
 IF p_payload ? 'drone_id' AND NOT nabta_private.can_machine((p_payload->>'drone_id')::bigint) THEN
  RAISE EXCEPTION 'Drone not found' USING ERRCODE='P0002'; END IF;
 IF p_payload ? 'robot_id' AND NOT nabta_private.can_machine((p_payload->>'robot_id')::bigint) THEN
  RAISE EXCEPTION 'Robot not found' USING ERRCODE='P0002'; END IF;
 IF actor.role='executor' AND s.scan_id IS NOT NULL AND NOT EXISTS(SELECT 1 FROM public.task_checklist WHERE scan_id=s.scan_id AND assigned_to=actor.user_id) THEN
  RAISE EXCEPTION 'Assigned scan not found' USING ERRCODE='P0002'; END IF;
 IF actor.role='executor' AND job.mission_id IS NOT NULL AND job.executor_id<>actor.user_id THEN
  RAISE EXCEPTION 'Assigned mission not found' USING ERRCODE='P0002'; END IF;
 IF p_action IN('add_plan_item','update_plan_item','remove_plan_item','submit_plan') AND plan.created_by<>actor.user_id THEN
  RAISE EXCEPTION 'Only the draft creator may edit or submit it' USING ERRCODE='42501'; END IF;
 stamp:=clock_timestamp();

 CASE p_action
 WHEN 'register_farm' THEN
  IF f IS NOT NULL THEN RAISE EXCEPTION 'This Owner already belongs to a farm' USING ERRCODE='23514'; END IF;
  INSERT INTO public.farm(farm_name,location,total_feddans,segment,soil_type,irrigation_method)
   VALUES(p_payload->>'farm_name',p_payload->>'location',(p_payload->>'total_feddans')::numeric,
     p_payload->>'segment',p_payload->>'soil_type',p_payload->>'irrigation_method') RETURNING farm_id INTO f;
  UPDATE public.profiles SET farm_id=f WHERE user_id=actor.user_id;
  result:=jsonb_build_object('farm_id',f);
 WHEN 'create_block' THEN
  INSERT INTO public.block(farm_id,block_code,area_feddans) VALUES(f,p_payload->>'block_code',(p_payload->>'area_feddans')::numeric) RETURNING block_id INTO id;
  result:=jsonb_build_object('block_id',id);
 WHEN 'create_zone' THEN
  INSERT INTO public.zone(farm_id,block_id,zone_code,area_feddans,gps_boundary)
    VALUES(f,(p_payload->>'block_id')::bigint,p_payload->>'zone_code',(p_payload->>'area_feddans')::numeric,nullif(p_payload->'gps_boundary','null'::jsonb)) RETURNING zone_id INTO id;
  result:=jsonb_build_object('zone_id',id);
 WHEN 'set_planting' THEN
  IF EXISTS(SELECT 1 FROM public.planting WHERE block_id=(p_payload->>'block_id')::bigint AND status='active') THEN
   RAISE EXCEPTION 'End the active planting first; planting history cannot be overwritten' USING ERRCODE='23514'; END IF;
  SELECT min(growth_stage) INTO stage FROM public.crop_nutrient_target WHERE crop_id=(p_payload->>'crop_id')::bigint AND stage_start_week=0;
  IF stage IS NULL THEN RAISE EXCEPTION 'Crop has no configured stages' USING ERRCODE='23514'; END IF;
  INSERT INTO public.planting(farm_id,block_id,crop_id,season,planting_date,growth_reference_date,growth_stage,expected_harvest_date)
   VALUES(f,(p_payload->>'block_id')::bigint,(p_payload->>'crop_id')::bigint,p_payload->>'season',
    (p_payload->>'planting_date')::date,(p_payload->>'growth_reference_date')::date,stage,(p_payload->>'expected_harvest_date')::date) RETURNING planting_id INTO id;
  stage:=nabta_private.stage_at(id,greatest(work_day,(p_payload->>'planting_date')::date,(p_payload->>'growth_reference_date')::date));
  result:=jsonb_build_object('planting_id',id,'growth_stage',stage);
 WHEN 'end_planting' THEN
  UPDATE public.planting SET status=coalesce(p_payload->>'status','harvested'),ended_date=work_day
   WHERE planting_id=(p_payload->>'planting_id')::bigint AND farm_id=f AND status='active' RETURNING planting_id INTO id;
  IF id IS NULL OR coalesce(p_payload->>'status','harvested') NOT IN('harvested','cancelled') THEN RAISE EXCEPTION 'An active planting and terminal status are required' USING ERRCODE='23514'; END IF;
  result:=jsonb_build_object('planting_id',id);
 WHEN 'schedule_scan' THEN
  IF (p_payload->>'scheduled_at') !~ '(Z|[+-][0-9]{2}:[0-9]{2})$' OR (p_payload->>'scheduled_at')::timestamptz<stamp THEN
   RAISE EXCEPTION 'Use a future ISO-8601 scheduled time with timezone offset' USING ERRCODE='22023'; END IF;
  PERFORM nabta_private.actor_matches((p_payload->>'executor_id')::uuid,f,'executor');
  IF coalesce(p_payload->>'scan_type','initial')='follow_up' AND num_nonnulls(p_payload->>'parent_scan_id',p_payload->>'related_mission_id')<>2 THEN
   RAISE EXCEPTION 'Follow-up needs its parent scan and finished mission' USING ERRCODE='22023'; END IF;
  IF p_payload ? 'parent_scan_id' AND NOT EXISTS(SELECT 1 FROM public.scan WHERE scan_id=(p_payload->>'parent_scan_id')::bigint AND farm_id=f) THEN RAISE EXCEPTION 'Parent scan not found' USING ERRCODE='P0002'; END IF;
  IF p_payload ? 'related_mission_id' AND NOT EXISTS(SELECT 1 FROM public.mission WHERE mission_id=(p_payload->>'related_mission_id')::bigint AND farm_id=f) THEN RAISE EXCEPTION 'Related mission not found' USING ERRCODE='P0002'; END IF;
  IF NOT EXISTS(SELECT 1 FROM public.zone WHERE farm_id=f) THEN RAISE EXCEPTION 'Configure zones before scanning' USING ERRCODE='23514'; END IF;
  INSERT INTO public.scan(farm_id,drone_id,planned_by,scan_type,scheduled_at,parent_scan_id,related_mission_id,request_key,created_at)
   VALUES(f,(p_payload->>'drone_id')::bigint,actor.user_id,coalesce(p_payload->>'scan_type','initial'),(p_payload->>'scheduled_at')::timestamptz,
     (p_payload->>'parent_scan_id')::bigint,(p_payload->>'related_mission_id')::bigint,p_request_key,stamp) RETURNING scan_id INTO id;
  INSERT INTO public.task_checklist(farm_id,scan_id,assigned_to,task_type,task_description,sequence_no,created_at)
   SELECT f,id,(p_payload->>'executor_id')::uuid,x.kind,x.label,x.seq,stamp FROM
    (VALUES('charge_drone','Charge drone batteries',1),('inspect_propellers','Inspect propellers',2),('position_drone','Prepare launch position',3)) x(kind,label,seq);
  result:=jsonb_build_object('scan_id',id,'status','pending_approval');
 WHEN 'approve_scan' THEN
  IF s.status<>'pending_approval' THEN RAISE EXCEPTION 'Scan is not awaiting approval' USING ERRCODE='23514'; END IF;
  UPDATE public.scan SET status='scheduled',approved_by=actor.user_id,approved_at=stamp WHERE scan_id=s.scan_id;
  UPDATE public.scan SET status='preparing' WHERE scan_id=s.scan_id;
  result:=jsonb_build_object('scan_id',s.scan_id,'status','preparing');
 WHEN 'reject_scan' THEN
  IF s.status<>'pending_approval' OR nullif(btrim(p_payload->>'reason'),'') IS NULL THEN RAISE EXCEPTION 'Pending approval and a rejection reason are required' USING ERRCODE='23514'; END IF;
  UPDATE public.scan SET status='cancelled',rejected_by=actor.user_id,rejected_at=stamp,rejection_note=p_payload->>'reason' WHERE scan_id=s.scan_id;
  result:=jsonb_build_object('scan_id',s.scan_id,'status','cancelled');
 WHEN 'complete_task' THEN
  SELECT * INTO task FROM public.task_checklist WHERE task_id=(p_payload->>'task_id')::bigint AND farm_id=f AND assigned_to=actor.user_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Assigned task not found' USING ERRCODE='P0002'; END IF;
  IF task.status='pending' THEN
   IF task.scan_id IS NOT NULL AND NOT EXISTS(SELECT 1 FROM public.scan WHERE scan_id=task.scan_id AND status='preparing') THEN RAISE EXCEPTION 'Scan must be approved before preparation' USING ERRCODE='23514'; END IF;
   UPDATE public.task_checklist SET status='completed',completed_by=actor.user_id,completed_at=stamp WHERE task_id=task.task_id;
  ELSIF task.status<>'completed' THEN RAISE EXCEPTION 'Task cannot be completed from its current state' USING ERRCODE='23514'; END IF;
  result:=jsonb_build_object('task_id',task.task_id,'status','completed');
 WHEN 'ready_scan' THEN
  IF s.status<>'preparing' OR NOT EXISTS(SELECT 1 FROM public.task_checklist WHERE scan_id=s.scan_id AND assigned_to=actor.user_id) THEN RAISE EXCEPTION 'Assigned preparing scan required' USING ERRCODE='42501'; END IF;
  UPDATE public.scan SET status='ready' WHERE scan_id=s.scan_id;
  result:=jsonb_build_object('scan_id',s.scan_id,'status','ready');
 WHEN 'launch_scan' THEN
  IF s.status<>'ready' OR s.data_source<>'simulated' THEN RAISE EXCEPTION 'A ready simulated scan is required' USING ERRCODE='23514'; END IF;
  PERFORM nabta_private.machine_matches(s.drone_id,f,'drone',work_day);
  UPDATE public.scan SET status='in_progress',flown_at=stamp WHERE scan_id=s.scan_id;
  result:=jsonb_build_object('scan_id',s.scan_id,'status','in_progress');
 WHEN 'step_scan' THEN
  IF s.status<>'in_progress' OR s.data_source<>'simulated' THEN RAISE EXCEPTION 'A running simulated scan is required' USING ERRCODE='23514'; END IF;
  FOR r IN SELECT z.* FROM public.zone z WHERE z.farm_id=f AND NOT EXISTS(SELECT 1 FROM public.zone_reading WHERE scan_id=s.scan_id AND zone_id=z.zone_id) ORDER BY z.zone_id LIMIT 4 LOOP
   n_level:=(ARRAY[98,86,72,58])[1+get_byte(decode(md5(s.request_key::text||r.zone_code||'N'),'hex'),0)%4];
   p_level:=(ARRAY[98,86,72,58])[1+get_byte(decode(md5(s.request_key::text||r.zone_code||'P'),'hex'),0)%4];
   k_level:=(ARRAY[98,86,72,58])[1+get_byte(decode(md5(s.request_key::text||r.zone_code||'K'),'hex'),0)%4];
   IF s.parent_scan_id IS NOT NULL THEN
    SELECT nitrogen_level,phosphorus_level,potassium_level INTO n_level,p_level,k_level FROM public.zone_reading WHERE scan_id=s.parent_scan_id AND zone_id=r.zone_id;
    IF NOT FOUND THEN RAISE EXCEPTION 'Parent scan lacks a zone; explicit matching coverage is required' USING ERRCODE='23514'; END IF;
    FOR item IN SELECT * FROM public.plan_item WHERE mission_id=s.related_mission_id AND zone_id=r.zone_id LOOP
     SELECT coalesce(sum(applied_quantity_kg),0)/item.planned_quantity_kg INTO ratio FROM public.application_record WHERE item_id=item.item_id;
     SELECT nutrient INTO key FROM public.product WHERE product_id=item.product_id;
     IF key='N' THEN n_level:=CASE WHEN ratio>=.99 THEN 98 WHEN ratio>0 THEN 86 ELSE n_level END;
     ELSIF key='P' THEN p_level:=CASE WHEN ratio>=.99 THEN 98 WHEN ratio>0 THEN 86 ELSE p_level END;
     ELSE k_level:=CASE WHEN ratio>=.99 THEN 98 WHEN ratio>0 THEN 86 ELSE k_level END; END IF;
    END LOOP;
   END IF;
   INSERT INTO public.zone_reading(farm_id,scan_id,zone_id,nitrogen_level,phosphorus_level,potassium_level,recorded_at)
    VALUES(f,s.scan_id,r.zone_id,n_level,p_level,k_level,clock_timestamp());
  END LOOP;
  SELECT count(*) INTO n FROM public.zone_reading WHERE scan_id=s.scan_id;
  SELECT count(*) INTO total FROM public.zone WHERE farm_id=f;
  IF n=total THEN UPDATE public.scan SET status='completed',completed_at=clock_timestamp() WHERE scan_id=s.scan_id; END IF;
  result:=jsonb_build_object('scan_id',s.scan_id,'recorded_zones',n,'total_zones',total,'progress_pct',round(n/total*100,3),'status',CASE WHEN n=total THEN 'completed' ELSE 'in_progress' END,'data_source','simulated');
 WHEN 'create_plan','revise_plan' THEN
  parent_id:=(p_payload->>'parent_plan_id')::bigint;
  IF parent_id IS NOT NULL THEN
   SELECT * INTO parent FROM public.application_plan WHERE plan_id=parent_id AND farm_id=f FOR UPDATE;
   IF NOT FOUND THEN RAISE EXCEPTION 'Predecessor plan not found' USING ERRCODE='P0002'; END IF;
  END IF;
  IF s.scan_id IS NULL THEN SELECT * INTO s FROM public.scan WHERE scan_id=parent.scan_id AND farm_id=f; END IF;
  IF s.scan_id IS NULL THEN RAISE EXCEPTION 'A source scan is required' USING ERRCODE='22023'; END IF;
  INSERT INTO public.application_plan(farm_id,scan_id,parent_plan_id,revision_no,created_by,plan_type,farm_area_snapshot,request_key,created_at)
   VALUES(f,s.scan_id,parent_id,coalesce(parent.revision_no+1,1),actor.user_id,coalesce(p_payload->>'plan_type',parent.plan_type,'initial'),1,p_request_key,stamp) RETURNING plan_id INTO id;
  result:=jsonb_build_object('plan_id',id,'status','draft','revision_no',coalesce(parent.revision_no+1,1));
 WHEN 'add_plan_item' THEN
  SELECT planting_id INTO planting_key FROM public.planting WHERE block_id=zone_row.block_id AND farm_id=f AND status='active';
  IF planting_key IS NULL THEN RAISE EXCEPTION 'Zone needs an active planting' USING ERRCODE='23514'; END IF;
  stage:=nabta_private.stage_at(planting_key,work_day);
  SELECT t.target_id INTO target_key FROM public.crop_nutrient_target t JOIN public.planting pl USING(crop_id)
   WHERE pl.planting_id=planting_key AND t.product_id=(p_payload->>'product_id')::bigint AND t.growth_stage=stage;
  IF target_key IS NULL THEN RAISE EXCEPTION 'No target for crop, product and work-date stage' USING ERRCODE='23514'; END IF;
  SELECT coalesce(max(sequence_no),0)+1 INTO next_sequence FROM public.plan_item WHERE plan_id=plan.plan_id;
  INSERT INTO public.plan_item(plan_id,farm_id,zone_id,product_id,planting_id,target_id,planned_rate_kg_per_feddan,tank_no,sequence_no)
   VALUES(plan.plan_id,f,zone_row.zone_id,(p_payload->>'product_id')::bigint,planting_key,target_key,(p_payload->>'rate')::numeric,
    coalesce((p_payload->>'tank_no')::smallint,1),coalesce((p_payload->>'sequence_no')::integer,next_sequence)) RETURNING item_id INTO id;
  result:=jsonb_build_object('item_id',id);
 WHEN 'update_plan_item' THEN
  UPDATE public.plan_item SET planned_rate_kg_per_feddan=(p_payload->>'rate')::numeric,
   sequence_no=coalesce((p_payload->>'sequence_no')::integer,item.sequence_no),tank_no=coalesce((p_payload->>'tank_no')::smallint,item.tank_no) WHERE item_id=item.item_id;
  result:=jsonb_build_object('item_id',item.item_id);
 WHEN 'remove_plan_item' THEN
  DELETE FROM public.plan_item WHERE item_id=item.item_id;
  result:=jsonb_build_object('item_id',item.item_id,'removed',true);
 WHEN 'submit_plan' THEN
  IF plan.status<>'draft' THEN RAISE EXCEPTION 'Only drafts can be submitted' USING ERRCODE='23514'; END IF;
  PERFORM nabta_private.validate_plan(plan.plan_id);
  UPDATE public.application_plan SET status='pending_manager_approval',submitted_at=stamp WHERE plan_id=plan.plan_id;
  result:=jsonb_build_object('plan_id',plan.plan_id,'status','pending_manager_approval');
 WHEN 'review_plan' THEN
  IF plan.status<>'pending_manager_approval' THEN RAISE EXCEPTION 'Plan is not waiting for Manager review' USING ERRCODE='23514'; END IF;
  IF (p_payload->>'approved')::boolean THEN
   PERFORM nabta_private.validate_plan(plan.plan_id);
   UPDATE public.application_plan SET status='pending_owner_approval',signed_off_by=actor.user_id,signed_off_at=stamp WHERE plan_id=plan.plan_id;
  ELSE
   IF nullif(btrim(p_payload->>'reason'),'') IS NULL THEN RAISE EXCEPTION 'Record a return reason' USING ERRCODE='22023'; END IF;
   UPDATE public.application_plan SET status='revision_required',rejected_by=actor.user_id,rejected_at=stamp,rejection_note=p_payload->>'reason' WHERE plan_id=plan.plan_id;
  END IF;
  result:=jsonb_build_object('plan_id',plan.plan_id,'status',CASE WHEN (p_payload->>'approved')::boolean THEN 'pending_owner_approval' ELSE 'revision_required' END);
 WHEN 'approve_budget','reject_budget' THEN
  IF plan.status<>'pending_owner_approval' THEN RAISE EXCEPTION 'Manager sign-off is required first' USING ERRCODE='23514'; END IF;
  IF p_action='approve_budget' THEN
   PERFORM nabta_private.validate_plan(plan.plan_id);
   UPDATE public.application_plan SET status='approved',approved_by=actor.user_id,approved_at=stamp WHERE plan_id=plan.plan_id;
  ELSE
   IF nullif(btrim(p_payload->>'reason'),'') IS NULL THEN RAISE EXCEPTION 'Record a rejection reason' USING ERRCODE='22023'; END IF;
   UPDATE public.application_plan SET status='revision_required',rejected_by=actor.user_id,rejected_at=stamp,rejection_note=p_payload->>'reason' WHERE plan_id=plan.plan_id;
  END IF;
  result:=jsonb_build_object('plan_id',plan.plan_id,'status',CASE WHEN p_action='approve_budget' THEN 'approved' ELSE 'revision_required' END);
 WHEN 'create_mission' THEN
  PERFORM nabta_private.validate_plan(plan.plan_id);
  PERFORM nabta_private.actor_matches((p_payload->>'executor_id')::uuid,f,'executor');
  INSERT INTO public.mission(plan_id,farm_id,robot_id,executor_id,request_key,created_at)
   VALUES(plan.plan_id,f,(p_payload->>'robot_id')::bigint,(p_payload->>'executor_id')::uuid,p_request_key,stamp) RETURNING mission_id INTO id;
  INSERT INTO public.task_checklist(farm_id,mission_id,assigned_to,task_type,task_description,sequence_no,created_at)
   SELECT f,id,(p_payload->>'executor_id')::uuid,x.kind,x.label,x.seq,stamp FROM
    (VALUES('charge_robot','Charge robot batteries',1),('inspect_robot','Inspect nozzles and safe handling equipment',2),('position_robot','Move robot to assigned block',3)) x(kind,label,seq);
  result:=jsonb_build_object('mission_id',id,'status','pending_preparation');
 WHEN 'assign_items' THEN
  IF job.status<>'pending_preparation' OR jsonb_typeof(p_payload->'item_ids')<>'array' THEN RAISE EXCEPTION 'An unprepared mission and item ID array are required' USING ERRCODE='23514'; END IF;
  SELECT array_agg(value::bigint) INTO item_ids FROM jsonb_array_elements_text(p_payload->'item_ids');
  IF coalesce(cardinality(item_ids),0)=0 OR cardinality(item_ids)>1000 OR cardinality(item_ids)<>(SELECT count(DISTINCT x) FROM unnest(item_ids) x)
   OR EXISTS(SELECT 1 FROM unnest(item_ids) x WHERE x IS NULL OR NOT EXISTS(SELECT 1 FROM public.plan_item WHERE item_id=x AND farm_id=f AND plan_id=job.plan_id)) THEN
   RAISE EXCEPTION 'Use distinct item IDs from this mission plan' USING ERRCODE='23514'; END IF;
  UPDATE public.plan_item SET mission_id=job.mission_id WHERE item_id=ANY(item_ids);
  result:=jsonb_build_object('mission_id',job.mission_id,'assigned_items',cardinality(item_ids));
 WHEN 'load_tank' THEN
  IF job.status NOT IN('pending_preparation','paused') OR NOT (p_payload->>'safety_confirmed')::boolean THEN RAISE EXCEPTION 'Pause/prepare and confirm safe loading first' USING ERRCODE='23514'; END IF;
  tank:=coalesce((p_payload->>'tank_no')::smallint,1);product_key:=(p_payload->>'product_id')::bigint;qty:=(p_payload->>'quantity_kg')::numeric;
  SELECT * INTO item FROM public.plan_item i WHERE mission_id=job.mission_id AND i.planned_quantity_kg>
   coalesce((SELECT sum(applied_quantity_kg) FROM public.application_record WHERE item_id=i.item_id),0) ORDER BY sequence_no LIMIT 1;
  IF item.item_id IS NULL OR item.product_id<>product_key OR item.tank_no<>tank THEN RAISE EXCEPTION 'Load the next ordered product into its assigned tank' USING ERRCODE='23514'; END IF;
  SELECT min(sequence_no) INTO boundary_sequence FROM public.plan_item WHERE mission_id=job.mission_id AND sequence_no>item.sequence_no AND (product_id<>product_key OR tank_no<>tank);
  SELECT sum(i.planned_quantity_kg-coalesce((SELECT sum(applied_quantity_kg) FROM public.application_record WHERE item_id=i.item_id),0)) INTO remaining
   FROM public.plan_item i WHERE mission_id=job.mission_id AND sequence_no>=item.sequence_no AND (boundary_sequence IS NULL OR sequence_no<boundary_sequence);
  balance:=nabta_private.tank_balance(job.mission_id,tank);
  IF qty<=0 OR qty='NaN'::numeric OR qty>remaining-balance THEN RAISE EXCEPTION 'Load quantity must fit the next contiguous product run; do not preload across a product switch' USING ERRCODE='23514'; END IF;
  SELECT coalesce(max(batch_no),0)+1 INTO next_sequence FROM public.tank_load WHERE mission_id=job.mission_id;
  INSERT INTO public.tank_load(mission_id,farm_id,product_id,loaded_by,batch_no,tank_no,quantity_loaded_kg,loaded_at,safety_confirmed)
   VALUES(job.mission_id,f,product_key,actor.user_id,next_sequence,tank,qty,stamp,true) RETURNING load_id INTO id;
  UPDATE public.mission SET load_confirmed=true,current_tank_kg=(SELECT coalesce(sum(quantity_loaded_kg),0) FROM public.tank_load WHERE mission_id=job.mission_id)
   -(SELECT coalesce(sum(applied_quantity_kg),0) FROM public.application_record WHERE mission_id=job.mission_id) WHERE mission_id=job.mission_id;
  result:=jsonb_build_object('load_id',id,'batch_no',next_sequence,'quantity_kg',qty);
 WHEN 'ready_mission' THEN
  IF job.status<>'pending_preparation' THEN RAISE EXCEPTION 'Mission is not awaiting preparation' USING ERRCODE='23514'; END IF;
  UPDATE public.mission SET status='ready' WHERE mission_id=job.mission_id;
  result:=jsonb_build_object('mission_id',job.mission_id,'status','ready');
 WHEN 'start_mission' THEN
  IF job.status<>'ready' OR job.data_source<>'simulated' THEN RAISE EXCEPTION 'A ready simulated mission is required' USING ERRCODE='23514'; END IF;
  PERFORM nabta_private.validate_plan(job.plan_id);
  PERFORM nabta_private.machine_matches(job.robot_id,f,'robot',work_day);
  UPDATE public.application_plan SET status='in_progress' WHERE plan_id=job.plan_id AND status='approved';
  UPDATE public.mission SET status='in_progress',started_by=actor.user_id,started_at=stamp WHERE mission_id=job.mission_id;
  result:=jsonb_build_object('mission_id',job.mission_id,'status','in_progress');
 WHEN 'step_mission' THEN
  IF job.status<>'in_progress' OR job.data_source<>'simulated' THEN RAISE EXCEPTION 'A running simulated mission is required' USING ERRCODE='23514'; END IF;
  PERFORM nabta_private.validate_plan(job.plan_id);
  SELECT * INTO item FROM public.plan_item i WHERE mission_id=job.mission_id AND i.planned_quantity_kg>
   coalesce((SELECT sum(applied_quantity_kg) FROM public.application_record WHERE item_id=i.item_id),0) ORDER BY sequence_no LIMIT 1;
  IF item.item_id IS NULL THEN RAISE EXCEPTION 'Mission has no remaining assigned work' USING ERRCODE='23514'; END IF;
  balance:=nabta_private.tank_balance(job.mission_id,item.tank_no,item.product_id);
  IF balance<=0 OR job.battery_level_pct<=20 THEN
   id:=nabta_private.open_alert(job.mission_id,CASE WHEN balance<=0 THEN 'low_tank' ELSE 'low_battery' END,item.zone_id,
    CASE WHEN balance<=0 THEN 'Simulated pause: load the next ordered product' ELSE 'Simulated pause: replace/charge battery' END);
   UPDATE public.mission SET status='paused' WHERE mission_id=job.mission_id;
   result:=jsonb_build_object('mission_id',job.mission_id,'status','paused','alert_id',id,'applied_quantity_kg',0);
  ELSE
   SELECT sum(planned_quantity_kg) INTO total FROM public.plan_item WHERE mission_id=job.mission_id;
   SELECT coalesce(sum(applied_quantity_kg),0) INTO actual FROM public.application_record WHERE item_id=item.item_id;
   step_qty:=least(item.planned_quantity_kg-actual,balance,greatest(.000001,round(total/8,6)));
   INSERT INTO public.application_record(mission_id,item_id,farm_id,event_key,applied_rate_kg_per_feddan,applied_quantity_kg,completion_pct,applied_at)
    VALUES(job.mission_id,item.item_id,f,p_request_key,item.planned_rate_kg_per_feddan,step_qty,0,stamp);
   SELECT coalesce(sum(applied_quantity_kg),0) INTO actual FROM public.application_record WHERE mission_id=job.mission_id;
   new_status:=CASE WHEN actual=total THEN 'completed' ELSE 'in_progress' END;
   UPDATE public.mission SET status=new_status,progress_pct=CASE WHEN actual=total THEN 100 ELSE least(99.999,round(actual/total*100,3)) END,
    battery_level_pct=greatest(0,battery_level_pct-5),current_tank_kg=(SELECT coalesce(sum(quantity_loaded_kg),0) FROM public.tank_load WHERE mission_id=job.mission_id)-actual,
    ended_at=CASE WHEN new_status='completed' THEN clock_timestamp() ELSE NULL END WHERE mission_id=job.mission_id;
   IF new_status='completed' THEN PERFORM nabta_private.close_plan_if_done(job.plan_id); END IF;
   result:=jsonb_build_object('mission_id',job.mission_id,'status',new_status,'item_id',item.item_id,'applied_quantity_kg',step_qty,'total_applied_kg',actual,'progress_pct',CASE WHEN actual=total THEN 100 ELSE least(99.999,round(actual/total*100,3)) END);
  END IF;
 WHEN 'pause_mission' THEN
  IF job.status<>'in_progress' THEN RAISE EXCEPTION 'Only running missions can pause' USING ERRCODE='23514'; END IF;
  UPDATE public.mission SET status='paused' WHERE mission_id=job.mission_id;
  result:=jsonb_build_object('mission_id',job.mission_id,'status','paused');
 WHEN 'resume_mission' THEN
  IF job.status<>'paused' THEN RAISE EXCEPTION 'Only paused missions can resume' USING ERRCODE='23514'; END IF;
  PERFORM nabta_private.validate_plan(job.plan_id);
  UPDATE public.mission SET status='in_progress' WHERE mission_id=job.mission_id;
  result:=jsonb_build_object('mission_id',job.mission_id,'status','in_progress');
 WHEN 'raise_alert' THEN
  IF job.status<>'in_progress' OR job.data_source<>'simulated' THEN RAISE EXCEPTION 'A running simulated mission is required' USING ERRCODE='23514'; END IF;
  id:=nabta_private.open_alert(job.mission_id,p_payload->>'alert_type',zone_row.zone_id,
   coalesce(nullif(btrim(p_payload->>'description'),''),'Operator-triggered simulated equipment interruption'),coalesce(p_payload->>'severity','high'));
  UPDATE public.mission SET status='paused' WHERE mission_id=job.mission_id;
  result:=jsonb_build_object('alert_id',id,'mission_id',job.mission_id,'status','paused');
 WHEN 'resolve_alert' THEN
  SELECT * INTO incident FROM public.alert WHERE alert_id=(p_payload->>'alert_id')::bigint AND farm_id=f FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Alert not found' USING ERRCODE='P0002'; END IF;
  SELECT * INTO STRICT job FROM public.mission WHERE mission_id=incident.mission_id FOR UPDATE;
  IF job.executor_id<>actor.user_id THEN RAISE EXCEPTION 'Assigned alert not found' USING ERRCODE='P0002'; END IF;
  IF incident.status='resolved' OR NOT (p_payload->>'correction_confirmed')::boolean OR nullif(btrim(p_payload->>'reason'),'') IS NULL THEN RAISE EXCEPTION 'Open alert and confirmed corrective action/reason are required' USING ERRCODE='23514'; END IF;
  IF incident.alert_type='low_tank' THEN
   SELECT * INTO item FROM public.plan_item i WHERE mission_id=job.mission_id AND i.planned_quantity_kg>coalesce((SELECT sum(applied_quantity_kg) FROM public.application_record WHERE item_id=i.item_id),0) ORDER BY sequence_no LIMIT 1;
   IF item.item_id IS NOT NULL AND nabta_private.tank_balance(job.mission_id,item.tank_no,item.product_id)<=0 THEN RAISE EXCEPTION 'Confirm a matching refill before resolving low tank' USING ERRCODE='23514'; END IF;
  END IF;
  UPDATE public.alert SET status='resolved',resolved_by=actor.user_id,resolved_at=stamp,resolution_note=p_payload->>'reason' WHERE alert_id=incident.alert_id;
  IF incident.alert_type='low_battery' AND job.status='paused' THEN UPDATE public.mission SET battery_level_pct=100 WHERE mission_id=job.mission_id; END IF;
  result:=jsonb_build_object('alert_id',incident.alert_id,'status','resolved','resume_required',job.status='paused');
 WHEN 'finish_mission','cancel_mission' THEN
  IF job.status IN('completed','partially_completed','cancelled') THEN RAISE EXCEPTION 'Mission already ended' USING ERRCODE='23514'; END IF;
  SELECT coalesce(sum(applied_quantity_kg),0) INTO actual FROM public.application_record WHERE mission_id=job.mission_id;
  SELECT sum(planned_quantity_kg) INTO total FROM public.plan_item WHERE mission_id=job.mission_id;
  IF p_action='cancel_mission' AND actual=0 THEN new_status:='cancelled';
  ELSIF job.status NOT IN('in_progress','paused') THEN RAISE EXCEPTION 'Start the mission before finishing application' USING ERRCODE='23514';
  ELSE new_status:=CASE WHEN actual=total THEN 'completed' ELSE 'partially_completed' END; END IF;
  IF new_status='completed' AND job.status='paused' THEN UPDATE public.mission SET status='in_progress' WHERE mission_id=job.mission_id; END IF;
  UPDATE public.mission SET status=new_status,ended_at=CASE WHEN started_at IS NULL THEN NULL ELSE stamp END WHERE mission_id=job.mission_id;
  PERFORM nabta_private.close_plan_if_done(job.plan_id);
  result:=jsonb_build_object('mission_id',job.mission_id,'status',new_status,'actual_quantity_kg',actual);
 WHEN 'finish_plan' THEN
  IF plan.status<>'in_progress' OR EXISTS(SELECT 1 FROM public.mission WHERE plan_id=plan.plan_id AND status NOT IN('completed','partially_completed','cancelled')) THEN RAISE EXCEPTION 'Finish all missions before closing plan' USING ERRCODE='23514'; END IF;
  PERFORM nabta_private.close_plan_if_done(plan.plan_id,true);
  SELECT status INTO new_status FROM public.application_plan WHERE plan_id=plan.plan_id;
  result:=jsonb_build_object('plan_id',plan.plan_id,'status',new_status);
 END CASE;
 result:=result||jsonb_build_object('action',p_action,'request_key',p_request_key,'replayed',false);
 INSERT INTO nabta_private.rpc_request(actor_id,request_key,farm_id,action,payload,response) VALUES(actor.user_id,p_request_key,f,p_action,p_payload,result);
 RETURN result;
END $fn$;

CREATE FUNCTION nabta_private.plan_report(plan_key bigint)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY INVOKER SET search_path=pg_catalog AS $fn$
DECLARE p public.application_plan; rows jsonb; planned numeric; applied numeric; planned_cost numeric; actual_cost numeric; blanket numeric;
BEGIN
 SELECT * INTO STRICT p FROM public.application_plan WHERE plan_id=plan_key;
 SELECT coalesce(jsonb_agg(jsonb_build_object('item_id',i.item_id,'zone_id',i.zone_id,'product_id',i.product_id,
  'sequence_no',i.sequence_no,'mission_id',i.mission_id,'planned_rate_kg_per_feddan',i.planned_rate_kg_per_feddan,
  'planned_quantity_kg',i.planned_quantity_kg,'applied_quantity_kg',a.qty,
  'completion_pct',CASE WHEN a.qty=i.planned_quantity_kg THEN 100 ELSE least(99.999,round(a.qty/i.planned_quantity_kg*100,3)) END,'unit_price_snapshot',i.unit_price_snapshot,
  'planned_cost_egp',round(i.planned_quantity_kg*i.unit_price_snapshot,2),'actual_cost_egp',round(a.qty*i.unit_price_snapshot,2)) ORDER BY i.sequence_no),'[]'::jsonb),
  coalesce(sum(i.planned_quantity_kg),0),coalesce(sum(a.qty),0),coalesce(sum(i.planned_quantity_kg*i.unit_price_snapshot),0),coalesce(sum(a.qty*i.unit_price_snapshot),0)
 INTO rows,planned,applied,planned_cost,actual_cost
 FROM public.plan_item i CROSS JOIN LATERAL(SELECT coalesce(sum(applied_quantity_kg),0) qty FROM public.application_record WHERE item_id=i.item_id) a WHERE i.plan_id=plan_key;
 SELECT coalesce(sum(x.rate*x.price*p.farm_area_snapshot),0) INTO blanket FROM
  (SELECT product_id,max(planned_rate_kg_per_feddan) rate,max(unit_price_snapshot) price FROM public.plan_item WHERE plan_id=plan_key GROUP BY product_id) x;
 RETURN jsonb_build_object('plan_id',plan_key,'status',p.status,'items',rows,
  'planned_quantity_kg',planned,'actual_quantity_kg',applied,'unapplied_quantity_kg',planned-applied,
  'completion_pct',CASE WHEN planned=0 THEN 0 WHEN applied=planned THEN 100 ELSE least(99.999,round(applied/planned*100,3)) END,
  'distinct_zone_count',(SELECT count(DISTINCT zone_id) FROM public.plan_item WHERE plan_id=plan_key),
  'planned_cost_egp',round(planned_cost,2),'actual_product_cost_egp',round(actual_cost,2),
  'blanket_cost_estimate_egp',round(blanket,2),'estimated_avoided_blanket_cost_egp',round(blanket-planned_cost,2),
  'actual_recorded_savings_egp',NULL,'savings_basis','Demonstration blanket counterfactual minus planned cost; incomplete/unapplied work is not achieved savings',
  'data_sources',coalesce((SELECT jsonb_agg(DISTINCT data_source) FROM public.mission WHERE plan_id=plan_key),'[]'::jsonb),'is_demo_assumption',true);
END $fn$;

CREATE FUNCTION public.nabta_read(p_resource text,p_id bigint DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog AS $fn$
DECLARE actor public.profiles; f bigint; result jsonb; p public.application_plan; s public.scan;
BEGIN
 actor:=nabta_private.require_actor();f:=actor.farm_id;
 IF f IS NULL THEN RAISE EXCEPTION 'Farm onboarding is required' USING ERRCODE='42501'; END IF;
 CASE p_resource
 WHEN 'farm' THEN
  SELECT jsonb_build_object('farm',to_jsonb(ff),'blocks',coalesce((SELECT jsonb_agg(to_jsonb(b) ORDER BY block_id) FROM public.block b
    WHERE b.farm_id=f AND (actor.role<>'executor' OR EXISTS(SELECT 1 FROM public.zone z WHERE z.block_id=b.block_id AND nabta_private.can_zone(z.zone_id)))),'[]'::jsonb),
   'zones',coalesce((SELECT jsonb_agg(to_jsonb(z) ORDER BY zone_id) FROM public.zone z WHERE z.farm_id=f AND nabta_private.can_zone(z.zone_id)),'[]'::jsonb),
   'plantings',CASE WHEN actor.role='executor' THEN '[]'::jsonb ELSE coalesce((SELECT jsonb_agg(to_jsonb(pl) ORDER BY planting_id) FROM public.planting pl WHERE pl.farm_id=f),'[]'::jsonb) END)
   INTO result FROM public.farm ff WHERE ff.farm_id=f;
 WHEN 'team' THEN
  SELECT coalesce(jsonb_agg(jsonb_build_object('user_id',user_id,'full_name',full_name,'role',role,'is_active',is_active,'training_status',training_status) ORDER BY full_name),'[]'::jsonb)
   INTO result FROM public.profiles WHERE farm_id=f AND (actor.role<>'executor' OR user_id=actor.user_id);
 WHEN 'catalog' THEN
  RETURN jsonb_build_object('crops',(SELECT coalesce(jsonb_agg(to_jsonb(c) ORDER BY crop_id),'[]'::jsonb) FROM public.crop c),
   'targets',(SELECT coalesce(jsonb_agg(to_jsonb(t) ORDER BY target_id),'[]'::jsonb) FROM public.crop_nutrient_target t),
   'products',(SELECT coalesce(jsonb_agg(CASE WHEN actor.role='executor' THEN to_jsonb(pr)-'unit_price' ELSE to_jsonb(pr) END ORDER BY product_id),'[]'::jsonb) FROM public.product pr),
   'units',jsonb_build_object('area','feddan','rates','kg product/feddan','quantities','kg product','money','EGP','readings','simulated normalized target percent'));
 WHEN 'scans' THEN
  SELECT coalesce(jsonb_agg(to_jsonb(x) ORDER BY x.scan_id DESC),'[]'::jsonb) INTO result
   FROM(SELECT sc.*,(SELECT count(*) FROM public.zone_reading WHERE scan_id=sc.scan_id) AS recorded_zones,
    CASE WHEN sc.status='completed' THEN 100 ELSE coalesce(round((SELECT count(*) FROM public.zone_reading WHERE scan_id=sc.scan_id)::numeric/nullif((SELECT count(*) FROM public.zone WHERE farm_id=f),0)*100,3),0) END AS progress_pct
    FROM public.scan sc WHERE sc.farm_id=f AND nabta_private.can_scan(sc.scan_id) ORDER BY sc.scan_id DESC LIMIT 100) x;
 WHEN 'map' THEN
  IF actor.role='executor' THEN RAISE EXCEPTION 'Nutrient maps are not an Executor responsibility' USING ERRCODE='42501'; END IF;
  SELECT * INTO s FROM public.scan WHERE scan_id=p_id AND farm_id=f;
  IF NOT FOUND THEN RAISE EXCEPTION 'Scan not found' USING ERRCODE='P0002'; END IF;
  SELECT jsonb_build_object('scan',to_jsonb(s),'readings',coalesce(jsonb_agg(to_jsonb(r) ORDER BY r.zone_id) FILTER(WHERE r.reading_id IS NOT NULL),'[]'::jsonb),'measurement_unit','demonstration normalized target percent','data_source',s.data_source)
   INTO result FROM public.zone_reading r WHERE r.scan_id=p_id;
 WHEN 'plans' THEN
  SELECT coalesce(jsonb_agg(CASE WHEN actor.role='executor' THEN to_jsonb(x)-'estimated_cost'-'blanket_cost_estimate'-'farm_area_snapshot' ELSE to_jsonb(x) END ORDER BY plan_id DESC),'[]'::jsonb)
   INTO result FROM(SELECT * FROM public.application_plan WHERE farm_id=f AND nabta_private.can_plan(plan_id) ORDER BY plan_id DESC LIMIT 100) x;
 WHEN 'plan' THEN
  IF NOT nabta_private.can_plan(p_id) THEN RAISE EXCEPTION 'Plan not found' USING ERRCODE='P0002'; END IF;
  SELECT * INTO STRICT p FROM public.application_plan WHERE plan_id=p_id AND farm_id=f;
  result:=jsonb_build_object('plan',CASE WHEN actor.role='executor' THEN to_jsonb(p)-'estimated_cost'-'blanket_cost_estimate'-'farm_area_snapshot' ELSE to_jsonb(p) END,
   'items',(SELECT coalesce(jsonb_agg(CASE WHEN actor.role='executor' THEN to_jsonb(i)-'unit_price_snapshot' ELSE to_jsonb(i) END ORDER BY sequence_no),'[]'::jsonb)
    FROM public.plan_item i WHERE plan_id=p_id AND (actor.role<>'executor' OR nabta_private.can_mission(i.mission_id))));
  IF actor.role<>'executor' THEN result:=result||jsonb_build_object('summary',nabta_private.plan_report(p_id)); END IF;
 WHEN 'missions' THEN
  SELECT coalesce(jsonb_agg(to_jsonb(x) ORDER BY mission_id DESC),'[]'::jsonb) INTO result
   FROM(SELECT * FROM public.mission WHERE farm_id=f AND nabta_private.can_mission(mission_id) ORDER BY mission_id DESC LIMIT 100) x;
 WHEN 'mission' THEN
  IF NOT nabta_private.can_mission(p_id) THEN RAISE EXCEPTION 'Mission not found' USING ERRCODE='P0002'; END IF;
  SELECT jsonb_build_object('mission',to_jsonb(m),
   'items',(SELECT coalesce(jsonb_agg(to_jsonb(i)-'unit_price_snapshot' ORDER BY sequence_no),'[]'::jsonb) FROM public.plan_item i WHERE mission_id=p_id),
   'tasks',(SELECT coalesce(jsonb_agg(to_jsonb(t) ORDER BY sequence_no),'[]'::jsonb) FROM public.task_checklist t WHERE mission_id=p_id),
   'loads',(SELECT coalesce(jsonb_agg(to_jsonb(l) ORDER BY batch_no),'[]'::jsonb) FROM public.tank_load l WHERE mission_id=p_id),
   'alerts',(SELECT coalesce(jsonb_agg(to_jsonb(a) ORDER BY raised_at),'[]'::jsonb) FROM public.alert a WHERE mission_id=p_id),
   'applications',(SELECT coalesce(jsonb_agg(to_jsonb(r) ORDER BY applied_at,record_id),'[]'::jsonb) FROM public.application_record r WHERE mission_id=p_id))
   INTO result FROM public.mission m WHERE m.mission_id=p_id AND m.farm_id=f;
 WHEN 'report' THEN
  IF actor.role='executor' THEN RAISE EXCEPTION 'Use assigned mission results, not budget reports' USING ERRCODE='42501'; END IF;
  IF NOT EXISTS(SELECT 1 FROM public.application_plan WHERE plan_id=p_id AND farm_id=f) THEN RAISE EXCEPTION 'Plan not found' USING ERRCODE='P0002'; END IF;
  result:=nabta_private.plan_report(p_id);
 WHEN 'comparison','touchups' THEN
  IF actor.role='executor' THEN RAISE EXCEPTION 'Maps and touch-up planning require a planning role' USING ERRCODE='42501'; END IF;
  SELECT * INTO s FROM public.scan WHERE scan_id=p_id AND farm_id=f AND parent_scan_id IS NOT NULL AND status='completed';
  IF NOT FOUND THEN RAISE EXCEPTION 'Completed follow-up scan not found' USING ERRCODE='P0002'; END IF;
  IF p_resource='comparison' THEN
   SELECT jsonb_build_object('scan_id',p_id,'parent_scan_id',s.parent_scan_id,'related_mission_id',s.related_mission_id,'data_source',s.data_source,
    'zones',coalesce(jsonb_agg(jsonb_build_object('zone_id',a.zone_id,'before',jsonb_build_object('N',b.nitrogen_level,'P',b.phosphorus_level,'K',b.potassium_level),
     'after',jsonb_build_object('N',a.nitrogen_level,'P',a.phosphorus_level,'K',a.potassium_level)) ORDER BY a.zone_id),'[]'::jsonb)) INTO result
    FROM public.zone_reading a JOIN public.zone_reading b ON b.zone_id=a.zone_id AND b.scan_id=s.parent_scan_id WHERE a.scan_id=p_id;
  ELSE
   SELECT jsonb_build_object('scan_id',p_id,'related_mission_id',s.related_mission_id,'is_demo_assumption',true,
    'recommendations',coalesce(jsonb_agg(jsonb_build_object('zone_id',i.zone_id,'product_id',i.product_id,'measured_target_pct',v.level,
     'application_allowed',coalesce(t.application_allowed,false),'growth_stage',t.growth_stage,
     'suggested_rate',CASE WHEN t.application_allowed AND t.target_rate_kg_per_feddan>0 THEN least(pr.max_rate_kg_per_feddan,
      greatest(5,floor(t.target_rate_kg_per_feddan*CASE WHEN v.level>=80 THEN .5 WHEN v.level>=65 THEN .75 ELSE 1 END/5+.5)*5)) ELSE NULL END)
     ORDER BY i.zone_id,i.product_id),'[]'::jsonb)) INTO result
    FROM public.plan_item i JOIN public.product pr USING(product_id) JOIN public.zone_reading r ON r.zone_id=i.zone_id AND r.scan_id=p_id
    JOIN public.zone z ON z.zone_id=i.zone_id
    LEFT JOIN public.planting pl ON pl.block_id=z.block_id AND pl.status='active'
    LEFT JOIN public.crop_nutrient_target t ON t.crop_id=pl.crop_id AND t.product_id=i.product_id
      AND t.stage_start_week<=floor(((clock_timestamp() AT TIME ZONE 'Africa/Cairo')::date-pl.growth_reference_date)::numeric/7)
      AND (t.stage_end_week IS NULL OR floor(((clock_timestamp() AT TIME ZONE 'Africa/Cairo')::date-pl.growth_reference_date)::numeric/7)<t.stage_end_week)
    CROSS JOIN LATERAL(SELECT CASE pr.nutrient WHEN 'N' THEN r.nitrogen_level WHEN 'P' THEN r.phosphorus_level ELSE r.potassium_level END level) v
    WHERE i.mission_id=s.related_mission_id AND v.level<95;
  END IF;
 WHEN 'fleet' THEN
  SELECT coalesce(jsonb_agg((to_jsonb(m)-'purchase_cost'-'purchase_date'-'owner_farm_id')||jsonb_build_object('owned_by_this_farm',m.owner_farm_id=f,
   'available_now',m.status NOT IN('retired','under_maintenance') AND
    (m.owner_farm_id=f OR EXISTS(SELECT 1 FROM public.contract_machine cm JOIN public.contract c USING(contract_id) WHERE cm.machine_id=m.machine_id AND c.farm_id=f
      AND c.status='active' AND cm.assignment_status='active' AND (clock_timestamp() AT TIME ZONE 'Africa/Cairo')::date BETWEEN cm.start_date AND cm.end_date))
    AND NOT EXISTS(SELECT 1 FROM public.scan WHERE drone_id=m.machine_id AND status IN('preparing','ready','in_progress'))
    AND NOT EXISTS(SELECT 1 FROM public.mission WHERE robot_id=m.machine_id AND status IN('ready','in_progress','paused'))) ORDER BY m.machine_id),'[]'::jsonb)
   INTO result FROM public.machine m WHERE nabta_private.can_machine(m.machine_id);
 WHEN 'contracts','payments' THEN
  IF actor.role<>'owner' THEN RAISE EXCEPTION 'Commercial records are Owner-only' USING ERRCODE='42501'; END IF;
  IF p_resource='contracts' THEN SELECT coalesce(jsonb_agg(to_jsonb(c)||jsonb_build_object('machines',
    (SELECT coalesce(jsonb_agg(to_jsonb(cm) ORDER BY machine_id),'[]'::jsonb) FROM public.contract_machine cm WHERE cm.contract_id=c.contract_id)) ORDER BY c.start_date),'[]'::jsonb)
    INTO result FROM public.contract c WHERE c.farm_id=f;
  ELSE SELECT coalesce(jsonb_agg(to_jsonb(payrow) ORDER BY payrow.due_date),'[]'::jsonb) INTO result FROM public.payment payrow JOIN public.contract c USING(contract_id) WHERE c.farm_id=f; END IF;
 WHEN 'maintenance' THEN
  IF actor.role='executor' THEN RAISE EXCEPTION 'Maintenance history requires a planning role' USING ERRCODE='42501'; END IF;
  SELECT coalesce(jsonb_agg(CASE WHEN actor.role='owner' THEN to_jsonb(m) ELSE to_jsonb(m)-'cost' END ORDER BY service_date DESC),'[]'::jsonb)
   INTO result FROM public.maintenance m WHERE nabta_private.can_maintenance(m.maintenance_id);
 ELSE RAISE EXCEPTION 'Unknown read resource' USING ERRCODE='22023';
 END CASE;
 RETURN coalesce(result,'null'::jsonb);
END $fn$;

CREATE FUNCTION public.nabta_payback(p_spend_per_feddan numeric DEFAULT 25000,p_saving_pct numeric DEFAULT 20,p_workers integer DEFAULT 6,p_model text DEFAULT 'lease_to_own')
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog AS $fn$
DECLARE actor public.profiles; area numeric; drones integer; robots integer; annual numeric; fee numeric;
BEGIN
 actor:=nabta_private.require_actor();
 IF actor.role<>'owner' OR actor.farm_id IS NULL THEN RAISE EXCEPTION 'Financial projections are Owner-only' USING ERRCODE='42501'; END IF;
 IF p_spend_per_feddan IS NULL OR p_spend_per_feddan NOT BETWEEN 0 AND 1000000 OR p_saving_pct IS NULL OR p_saving_pct NOT BETWEEN 0 AND 100
  OR p_workers IS NULL OR p_workers NOT BETWEEN 0 AND 1000 OR p_model IS NULL OR p_model NOT IN('lease_to_own','operating_lease') THEN RAISE EXCEPTION 'Invalid financial assumptions' USING ERRCODE='22023'; END IF;
 SELECT total_feddans INTO STRICT area FROM public.farm WHERE farm_id=actor.farm_id;
 SELECT count(*) FILTER(WHERE m.machine_type='drone'),count(*) FILTER(WHERE m.machine_type='robot') INTO drones,robots FROM public.machine m
  WHERE m.owner_farm_id=actor.farm_id OR EXISTS(SELECT 1 FROM public.contract_machine cm JOIN public.contract c USING(contract_id)
   WHERE cm.machine_id=m.machine_id AND c.farm_id=actor.farm_id AND c.status='active' AND cm.assignment_status='active'
    AND (clock_timestamp() AT TIME ZONE 'Africa/Cairo')::date BETWEEN cm.start_date AND cm.end_date);
 annual:=area*p_spend_per_feddan*p_saving_pct/100+p_workers*7000*12;
 fee:=CASE WHEN p_model='lease_to_own' THEN drones*24000+robots*36000 ELSE drones*20000+robots*30000 END;
 RETURN jsonb_build_object('is_projection',true,'is_demo_assumption',true,'fleet_basis','actual farm-owned or currently assigned equipment, not an unverified sizing heuristic',
  'drones',drones,'robots',robots,'annual_fertilizer_saving_estimate_egp',round(area*p_spend_per_feddan*p_saving_pct/100,2),
  'annual_labor_saving_estimate_egp',p_workers*84000,'monthly_fee_estimate_egp',fee,
  'annual_net_estimate_egp',CASE WHEN drones+robots=0 THEN NULL ELSE round(annual-fee*12,2) END,
  'post_ownership_annual_net_estimate_egp',round(annual-120000,2),'operating_lease_buyout_estimate_egp',drones*96000+robots*135000,
  'pilot_fee_assumption_egp',50000,'pilot_credit_is_not_automatically_booked',true,
  'warning',CASE WHEN drones+robots=0 THEN 'No assigned fleet: arrange a real contract before interpreting payback' ELSE 'Assumed prices/savings; not realized operational savings or payment processing' END);
END $fn$;
RESET ROLE;

-- Maintenance RLS/helper is already narrow in the authorization migration.
REVOKE SELECT(owner_farm_id) ON public.machine FROM authenticated;
REVOKE ALL ON FUNCTION public.nabta_command(text,uuid,jsonb),public.nabta_read(text,bigint),public.nabta_payback(numeric,numeric,integer,text) FROM PUBLIC,anon,service_role;
GRANT EXECUTE ON FUNCTION public.nabta_command(text,uuid,jsonb),public.nabta_read(text,bigint),public.nabta_payback(numeric,numeric,integer,text) TO authenticated;
REVOKE ALL ON FUNCTION nabta_private.stage_at(bigint,date),nabta_private.validate_plan(bigint),nabta_private.tank_balance(bigint,smallint,bigint),
 nabta_private.open_alert(bigint,text,bigint,text,text),nabta_private.close_plan_if_done(bigint,boolean),nabta_private.action_spec(text),nabta_private.plan_report(bigint) FROM PUBLIC,anon,authenticated,service_role;
REVOKE CREATE ON SCHEMA public,nabta_private FROM nabta_backend;
REVOKE REFERENCES(user_id,farm_id) ON public.profiles FROM nabta_backend;
REVOKE REFERENCES(farm_id) ON public.farm FROM nabta_backend;
COMMENT ON FUNCTION public.nabta_command(text,uuid,jsonb) IS 'Authenticated, role/farm-scoped action dispatcher. New UUID per logical mutation; reuse identical action/payload on retry. Simulation quantities are computed on the server.';
COMMENT ON TABLE nabta_private.rpc_request IS 'Private immutable per-actor request replay ledger; not an additional public business entity. No client grants or public RPC exposes it.';
NOTIFY pgrst,'reload schema';
COMMIT;
