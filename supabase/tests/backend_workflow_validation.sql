-- Phase 6 end-to-end SQL-role/JWT-claim simulation, NOT a live Auth/PostgREST test.
-- Run as SQL Editor owner after both new migrations and the existing seeds.
-- Uses existing profile identities; never creates/recreates Auth accounts/passwords.
-- All operational fixtures, role/deactivation changes and request receipts ROLLBACK.
BEGIN;
CREATE TEMP TABLE workflow_results(test_name text,result text) ON COMMIT DROP;
CREATE FUNCTION pg_temp.check_ok(label text,passed boolean) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
 IF passed IS DISTINCT FROM true THEN RAISE EXCEPTION 'FAILED: %',label; END IF;
 INSERT INTO workflow_results VALUES(label,'PASS');
END $$;
CREATE FUNCTION pg_temp.call_as(who uuid,action_name text,payload jsonb,nonce uuid DEFAULT gen_random_uuid())
RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE response jsonb;
BEGIN
 PERFORM set_config('request.jwt.claim.sub',coalesce(who::text,''),true);
 PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',who,'role','authenticated')::text,true);
 SET LOCAL ROLE authenticated;
 SELECT public.nabta_command(action_name,nonce,payload) INTO response;
 RESET ROLE;
 RETURN response;
END $$;
CREATE FUNCTION pg_temp.read_as(who uuid,resource_name text,id bigint DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql AS $$
DECLARE response jsonb;
BEGIN
 PERFORM set_config('request.jwt.claim.sub',coalesce(who::text,''),true);
 PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',who,'role','authenticated')::text,true);
 SET LOCAL ROLE authenticated;
 SELECT public.nabta_read(resource_name,id) INTO response;
 RESET ROLE;
 RETURN response;
END $$;
CREATE FUNCTION pg_temp.rejected(label text,who uuid,action_name text,payload jsonb,code text,nonce uuid DEFAULT gen_random_uuid())
RETURNS void LANGUAGE plpgsql AS $$
DECLARE actual text;
BEGIN
 BEGIN PERFORM pg_temp.call_as(who,action_name,payload,nonce);
 EXCEPTION WHEN OTHERS THEN
  GET STACKED DIAGNOSTICS actual=RETURNED_SQLSTATE;
  IF actual<>code THEN RAISE EXCEPTION 'FAILED %: expected %, got % (%)',label,code,actual,SQLERRM; END IF;
  INSERT INTO workflow_results VALUES(label,'PASS');RETURN;
 END;
 RAISE EXCEPTION 'FAILED: % unexpectedly succeeded',label;
END $$;
CREATE FUNCTION pg_temp.read_rejected(label text,who uuid,resource_name text,id bigint,code text)
RETURNS void LANGUAGE plpgsql AS $$
DECLARE actual text;
BEGIN
 BEGIN PERFORM pg_temp.read_as(who,resource_name,id);
 EXCEPTION WHEN OTHERS THEN
  GET STACKED DIAGNOSTICS actual=RETURNED_SQLSTATE;
  IF actual<>code THEN RAISE EXCEPTION 'FAILED %: expected %, got % (%)',label,code,actual,SQLERRM; END IF;
  INSERT INTO workflow_results VALUES(label,'PASS');RETURN;
 END;
 RAISE EXCEPTION 'FAILED: % unexpectedly succeeded',label;
END $$;
DO $workflow$
DECLARE f bigint; own uuid; mgr uuid; op uuid; ex uuid; new_owner uuid; key uuid;
 response jsonb; again jsonb; report jsonb; scan_key bigint; followup bigint; plan_key bigint; old_plan bigint; job bigint;
 b bigint; z1 bigint; z2 bigint; crop_key bigint; nitrogen bigint; potassium bigint; drone bigint; robot bigint;
 item1 bigint; item2 bigint; item3 bigint; item_key bigint; qty numeric; alert_key bigint; count_before bigint; n integer;
 current_item public.plan_item; r record; status_value text; old_status text; other_f bigint; other_block bigint;
 shared_machine bigint; own_contract bigint; foreign_contract bigint;
 own_service bigint; foreign_service bigint; unowned_service bigint; who uuid;
BEGIN
 SELECT farm_id INTO STRICT f FROM public.farm WHERE demo_key='delta-farm-phase4';
 SELECT user_id INTO STRICT own FROM public.profiles WHERE farm_id=f AND role='owner' LIMIT 1;
 SELECT user_id INTO STRICT mgr FROM public.profiles WHERE farm_id=f AND role='manager' LIMIT 1;
 SELECT user_id INTO STRICT op FROM public.profiles WHERE farm_id=f AND role='operator' LIMIT 1;
 SELECT user_id INTO STRICT ex FROM public.profiles WHERE farm_id=f AND role='executor' LIMIT 1;
 SELECT machine_id INTO STRICT drone FROM public.machine WHERE serial_no='DEMO-DRONE-001';
 SELECT machine_id INTO STRICT robot FROM public.machine WHERE serial_no='DEMO-ROBOT-002';
 SELECT product_id INTO STRICT nitrogen FROM public.product WHERE nutrient='N';
 SELECT product_id INTO STRICT potassium FROM public.product WHERE nutrient='K';
 SELECT block_id INTO STRICT b FROM public.block WHERE farm_id=f AND block_code='B';
 SELECT zone_id INTO STRICT z1 FROM public.zone WHERE farm_id=f AND zone_code='B1';
 SELECT zone_id INTO STRICT z2 FROM public.zone WHERE farm_id=f AND zone_code='B2';
 SELECT crop_id INTO STRICT crop_key FROM public.crop WHERE crop_name='Tomatoes';
 PERFORM pg_temp.rejected('Anonymous identity cannot command',NULL,'create_block','{"block_code":"NO","area_feddans":1}','28000');
 PERFORM pg_temp.rejected('Unknown command rejected',op,'arbitrary_sql','{}','22023');
 PERFORM pg_temp.rejected('Farm and role injection rejected',op,'schedule_scan',jsonb_build_object('drone_id',drone,'executor_id',ex,'scheduled_at',clock_timestamp()+interval '1 hour','farm_id',f),'22023');
 PERFORM pg_temp.rejected('Owner cannot operate scans',own,'schedule_scan','{}','42501');
 PERFORM pg_temp.rejected('Executor cannot approve budgets',ex,'approve_budget','{"plan_id":1}','42501');
 PERFORM pg_temp.read_rejected('Executor cannot read budget reports',ex,'report',1,'42501');
 PERFORM pg_temp.read_rejected('Manager cannot read commercial contracts',mgr,'contracts',NULL,'42501');
 PERFORM pg_temp.read_rejected('Operator cannot read payments',op,'payments',NULL,'42501');
 PERFORM pg_temp.read_rejected('Unknown read resource rejected',op,'arbitrary_sql',NULL,'22023');
 PERFORM pg_temp.rejected('Wrong machine type rejected',op,'schedule_scan',jsonb_build_object('drone_id',robot,'executor_id',ex,'scheduled_at',clock_timestamp()+interval '1 hour'),'23514');
 UPDATE public.profiles SET is_active=false WHERE user_id=op;
 PERFORM pg_temp.rejected('Inactive profile cannot mutate',op,'schedule_scan','{}','42501');
 UPDATE public.profiles SET is_active=true WHERE user_id=op;
 INSERT INTO public.farm(farm_name,location,total_feddans,segment,soil_type,irrigation_method)
  VALUES('__workflow_other','synthetic',10,'medium','sandy','drip') RETURNING farm_id INTO other_f;
 INSERT INTO public.block(farm_id,block_code,area_feddans) VALUES(other_f,'X',10) RETURNING block_id INTO other_block;
 PERFORM pg_temp.rejected('Cross-farm layout identifier rejected',own,'create_zone',jsonb_build_object('block_id',other_block,'zone_code','X1','area_feddans',1),'P0002');
 INSERT INTO public.machine(owner_farm_id,machine_type,model,serial_no,purchase_cost,purchase_date,is_demo,status)
  VALUES(other_f,'drone','Test isolated drone','__WORKFLOW_OTHER_DRONE',1,CURRENT_DATE,true,'available') RETURNING machine_id INTO item_key;
 PERFORM pg_temp.rejected('Cross-farm machine identifier rejected',op,'schedule_scan',jsonb_build_object('drone_id',item_key,'executor_id',ex,'scheduled_at',clock_timestamp()+interval '1 hour'),'P0002');
 -- Optional onboarding test needs a separately trusted pending Owner profile.
 -- The local harness supplies a test-only Auth stand-in; remote tests never invent one.
 SELECT user_id INTO new_owner FROM public.profiles WHERE role='owner' AND farm_id IS NULL AND is_active LIMIT 1;
 IF new_owner IS NULL THEN INSERT INTO workflow_results VALUES('New Owner onboarding','SKIPPED: no separately provisioned onboarding Owner');
 ELSE
  key:=gen_random_uuid();
  response:=pg_temp.call_as(new_owner,'register_farm','{"farm_name":"__workflow_onboarding","location":"synthetic","total_feddans":40,"segment":"medium","soil_type":"sandy","irrigation_method":"drip"}',key);
  again:=pg_temp.call_as(new_owner,'register_farm','{"farm_name":"__workflow_onboarding","location":"synthetic","total_feddans":40,"segment":"medium","soil_type":"sandy","irrigation_method":"drip"}',key);
  PERFORM pg_temp.check_ok('Onboarding binds actual caller, safely replays',response->>'farm_id'=again->>'farm_id' AND (again->>'replayed')::boolean
    AND (SELECT farm_id=(response->>'farm_id')::bigint FROM public.profiles WHERE user_id=new_owner));
  response:=pg_temp.call_as(new_owner,'create_block','{"block_code":"A","area_feddans":40}');
  PERFORM pg_temp.call_as(new_owner,'create_zone',jsonb_build_object('block_id',(response->>'block_id')::bigint,'zone_code','A1','area_feddans',40));
  PERFORM pg_temp.check_ok('Onboarding layout persists transactionally',(pg_temp.read_as(new_owner,'farm')->'zones'->0->>'area_feddans')::numeric=40);
 END IF;
 SELECT planting_id INTO item_key FROM public.planting WHERE block_id=b AND status='active';
 PERFORM pg_temp.call_as(mgr,'end_planting',jsonb_build_object('planting_id',item_key));
 response:=pg_temp.call_as(mgr,'set_planting',jsonb_build_object('block_id',b,'crop_id',crop_key,'season','workflow fixture',
   'planting_date',(clock_timestamp() AT TIME ZONE 'Africa/Cairo')::date-42,'growth_reference_date',(clock_timestamp() AT TIME ZONE 'Africa/Cairo')::date-42));
 PERFORM pg_temp.check_ok('Work-date stage is derived from crop calendar',response->>'growth_stage'='flowering');
 PERFORM pg_temp.check_ok('Previous planting history retained',(SELECT count(*)>=2 FROM public.planting WHERE block_id=b));
 PERFORM pg_temp.rejected('Cannot overwrite active planting',mgr,'set_planting',jsonb_build_object('block_id',b,'crop_id',crop_key,'season','invalid','planting_date',CURRENT_DATE,'growth_reference_date',CURRENT_DATE),'23514');
 key:=gen_random_uuid();
 response:=pg_temp.call_as(op,'schedule_scan',jsonb_build_object('drone_id',drone,'executor_id',ex,'scheduled_at',clock_timestamp()+interval '1 hour'),key);
 scan_key:=(response->>'scan_id')::bigint;
 -- Same exact payload is read from the private receipt to avoid changing the time field on retry.
 SELECT payload INTO report FROM nabta_private.rpc_request WHERE actor_id=op AND request_key=key;
 again:=pg_temp.call_as(op,'schedule_scan',report,key);
 PERFORM pg_temp.check_ok('Scheduling retry returns original scan',again->>'scan_id'=response->>'scan_id' AND (again->>'replayed')::boolean);
 PERFORM pg_temp.rejected('Nonce reuse with changed payload rejected',op,'schedule_scan',report||'{"scan_type":"routine"}','22023',key);
 PERFORM pg_temp.rejected('Manager cannot approve scan',mgr,'approve_scan',jsonb_build_object('scan_id',scan_key),'42501');
 PERFORM pg_temp.rejected('Cannot launch without approval/preparation',op,'launch_scan',jsonb_build_object('scan_id',scan_key),'23514');
 SELECT task_id INTO item_key FROM public.task_checklist WHERE scan_id=scan_key ORDER BY sequence_no LIMIT 1;
 PERFORM pg_temp.rejected('Preparation cannot bypass Owner approval',ex,'complete_task',jsonb_build_object('task_id',item_key),'23514');
 PERFORM pg_temp.call_as(own,'approve_scan',jsonb_build_object('scan_id',scan_key));
 PERFORM pg_temp.rejected('Cannot skip drone preparation',ex,'ready_scan',jsonb_build_object('scan_id',scan_key),'23514');
 FOR r IN SELECT task_id FROM public.task_checklist WHERE scan_id=scan_key ORDER BY sequence_no LOOP
  PERFORM pg_temp.call_as(ex,'complete_task',jsonb_build_object('task_id',r.task_id));
 END LOOP;
 PERFORM pg_temp.call_as(ex,'ready_scan',jsonb_build_object('scan_id',scan_key));
 PERFORM pg_temp.call_as(op,'launch_scan',jsonb_build_object('scan_id',scan_key));
 key:=gen_random_uuid();response:=pg_temp.call_as(op,'step_scan',jsonb_build_object('scan_id',scan_key),key);
 SELECT count(*) INTO count_before FROM public.zone_reading WHERE scan_id=scan_key;
 again:=pg_temp.call_as(op,'step_scan',jsonb_build_object('scan_id',scan_key),key);
 PERFORM pg_temp.check_ok('Scan step replay creates no extra readings',(SELECT count(*)=count_before FROM public.zone_reading WHERE scan_id=scan_key) AND (again->>'replayed')::boolean);
 FOR n IN 1..20 LOOP
  EXIT WHEN (SELECT status='completed' FROM public.scan WHERE scan_id=scan_key);
  PERFORM pg_temp.call_as(op,'step_scan',jsonb_build_object('scan_id',scan_key));
 END LOOP;
 PERFORM pg_temp.check_ok('Scan completes with one persisted reading per zone',(SELECT status='completed' FROM public.scan WHERE scan_id=scan_key)
   AND (SELECT count(*)=24 FROM public.zone_reading WHERE scan_id=scan_key));
 report:=pg_temp.read_as(op,'map',scan_key);
 PERFORM pg_temp.check_ok('Map is persisted and marked simulated',jsonb_array_length(report->'readings')=24 AND report->>'data_source'='simulated');
 response:=pg_temp.call_as(op,'create_plan',jsonb_build_object('scan_id',scan_key));plan_key:=(response->>'plan_id')::bigint;
 PERFORM pg_temp.rejected('Empty draft cannot be submitted',op,'submit_plan',jsonb_build_object('plan_id',plan_key),'23514');
 response:=pg_temp.call_as(op,'add_plan_item',jsonb_build_object('plan_id',plan_key,'zone_id',z1,'product_id',nitrogen,'rate',10));item1:=(response->>'item_id')::bigint;
 PERFORM pg_temp.call_as(op,'update_plan_item',jsonb_build_object('item_id',item1,'rate',15));
 PERFORM pg_temp.rejected('Configured rate maximum enforced',op,'update_plan_item',jsonb_build_object('item_id',item1,'rate',61),'23514');
 PERFORM pg_temp.call_as(op,'remove_plan_item',jsonb_build_object('item_id',item1));
 response:=pg_temp.call_as(op,'add_plan_item',jsonb_build_object('plan_id',plan_key,'zone_id',z1,'product_id',nitrogen,'rate',10));
 PERFORM pg_temp.call_as(op,'submit_plan',jsonb_build_object('plan_id',plan_key));
 PERFORM pg_temp.rejected('Operator cannot self-approve Manager stage',op,'review_plan',jsonb_build_object('plan_id',plan_key,'approved',true),'42501');
 PERFORM pg_temp.rejected('Owner cannot skip Manager sign-off',own,'approve_budget',jsonb_build_object('plan_id',plan_key),'23514');
 PERFORM pg_temp.rejected('Return requires a recorded reason',mgr,'review_plan',jsonb_build_object('plan_id',plan_key,'approved',false),'22023');
 PERFORM pg_temp.call_as(mgr,'review_plan',jsonb_build_object('plan_id',plan_key,'approved',false,'reason','Refine the product sequence'));
 old_plan:=plan_key;
 response:=pg_temp.call_as(op,'revise_plan',jsonb_build_object('parent_plan_id',old_plan));plan_key:=(response->>'plan_id')::bigint;
 PERFORM pg_temp.check_ok('Rejected revision preserved with reviewer',(SELECT status='revision_required' AND rejected_by=mgr AND rejection_note='Refine the product sequence' FROM public.application_plan WHERE plan_id=old_plan)
   AND (SELECT parent_plan_id=old_plan AND revision_no=2 FROM public.application_plan WHERE plan_id=plan_key));
 -- Mixed sequence N/K/N reproduces the prototype's skipped-product edge case.
 response:=pg_temp.call_as(op,'add_plan_item',jsonb_build_object('plan_id',plan_key,'zone_id',z1,'product_id',nitrogen,'rate',10));item1:=(response->>'item_id')::bigint;
 response:=pg_temp.call_as(op,'add_plan_item',jsonb_build_object('plan_id',plan_key,'zone_id',z1,'product_id',potassium,'rate',10));item2:=(response->>'item_id')::bigint;
 response:=pg_temp.call_as(op,'add_plan_item',jsonb_build_object('plan_id',plan_key,'zone_id',z2,'product_id',nitrogen,'rate',10));item3:=(response->>'item_id')::bigint;
 PERFORM pg_temp.call_as(op,'submit_plan',jsonb_build_object('plan_id',plan_key));
 PERFORM pg_temp.rejected('No mission before Owner approval',op,'create_mission',jsonb_build_object('plan_id',plan_key,'robot_id',robot,'executor_id',ex),'23514');
 PERFORM pg_temp.call_as(mgr,'review_plan',jsonb_build_object('plan_id',plan_key,'approved',true));
 PERFORM pg_temp.call_as(own,'approve_budget',jsonb_build_object('plan_id',plan_key));
 PERFORM pg_temp.rejected('Submitted contents locked',op,'update_plan_item',jsonb_build_object('item_id',item1,'rate',5),'23514');
 PERFORM pg_temp.rejected('Drone cannot execute a robot mission',op,'create_mission',jsonb_build_object('plan_id',plan_key,'robot_id',drone,'executor_id',ex),'23514');
 response:=pg_temp.call_as(op,'create_mission',jsonb_build_object('plan_id',plan_key,'robot_id',robot,'executor_id',ex));job:=(response->>'mission_id')::bigint;
 PERFORM pg_temp.call_as(op,'assign_items',jsonb_build_object('mission_id',job,'item_ids',jsonb_build_array(item1,item2,item3)));
 PERFORM pg_temp.rejected('Invalid or repeated assignment IDs rejected',op,'assign_items',jsonb_build_object('mission_id',job,'item_ids',jsonb_build_array(item1,item1)),'23514');
 PERFORM pg_temp.rejected('No start before readiness',op,'start_mission',jsonb_build_object('mission_id',job),'23514');
 PERFORM pg_temp.rejected('No readiness without checklist and load',ex,'ready_mission',jsonb_build_object('mission_id',job),'23514');
 FOR r IN SELECT task_id FROM public.task_checklist WHERE mission_id=job ORDER BY sequence_no LOOP PERFORM pg_temp.call_as(ex,'complete_task',jsonb_build_object('task_id',r.task_id));END LOOP;
 PERFORM pg_temp.rejected('Negative load rejected',ex,'load_tank',jsonb_build_object('mission_id',job,'product_id',nitrogen,'quantity_kg',-1,'safety_confirmed',true),'23514');
 PERFORM pg_temp.rejected('Cannot preload N across K switch',ex,'load_tank',jsonb_build_object('mission_id',job,'product_id',nitrogen,'quantity_kg',1000,'safety_confirmed',true),'23514');
 SELECT planned_quantity_kg INTO qty FROM public.plan_item WHERE item_id=item1;
 key:=gen_random_uuid();response:=pg_temp.call_as(ex,'load_tank',jsonb_build_object('mission_id',job,'product_id',nitrogen,'quantity_kg',qty,'safety_confirmed',true),key);
 again:=pg_temp.call_as(ex,'load_tank',jsonb_build_object('mission_id',job,'product_id',nitrogen,'quantity_kg',qty,'safety_confirmed',true),key);
 PERFORM pg_temp.check_ok('Load retry records one batch',(SELECT count(*)=1 FROM public.tank_load WHERE mission_id=job) AND (again->>'replayed')::boolean);
 PERFORM pg_temp.call_as(ex,'ready_mission',jsonb_build_object('mission_id',job));
 PERFORM pg_temp.call_as(op,'start_mission',jsonb_build_object('mission_id',job));
 key:=gen_random_uuid();response:=pg_temp.call_as(op,'step_mission',jsonb_build_object('mission_id',job),key);
 SELECT sum(applied_quantity_kg) INTO qty FROM public.application_record WHERE mission_id=job;
 again:=pg_temp.call_as(op,'step_mission',jsonb_build_object('mission_id',job),key);
 PERFORM pg_temp.check_ok('Mission step replay cannot double-count application',(SELECT sum(applied_quantity_kg)=qty FROM public.application_record WHERE mission_id=job) AND (again->>'replayed')::boolean);
 response:=pg_temp.call_as(op,'raise_alert',jsonb_build_object('mission_id',job,'alert_type','nozzle_blockage','zone_id',z1));alert_key:=(response->>'alert_id')::bigint;
 PERFORM pg_temp.rejected('Open alert prevents resumption',op,'resume_mission',jsonb_build_object('mission_id',job),'23514');
 PERFORM pg_temp.rejected('Operator cannot impersonate resolving Executor',op,'resolve_alert',jsonb_build_object('alert_id',alert_key,'reason','fixed','correction_confirmed',true),'42501');
 PERFORM pg_temp.rejected('Resolution requires physical confirmation',ex,'resolve_alert',jsonb_build_object('alert_id',alert_key,'reason','fixed','correction_confirmed',false),'23514');
 PERFORM pg_temp.call_as(ex,'resolve_alert',jsonb_build_object('alert_id',alert_key,'reason','Confirmed nozzle cleaning','correction_confirmed',true));
 PERFORM pg_temp.call_as(op,'resume_mission',jsonb_build_object('mission_id',job));
 FOR n IN 1..60 LOOP
  SELECT status INTO status_value FROM public.mission WHERE mission_id=job;
  EXIT WHEN status_value='completed';
  IF status_value='paused' THEN
   SELECT * INTO current_item FROM public.plan_item i WHERE mission_id=job AND planned_quantity_kg>coalesce((SELECT sum(applied_quantity_kg) FROM public.application_record WHERE item_id=i.item_id),0) ORDER BY sequence_no LIMIT 1;
   SELECT current_item.planned_quantity_kg-coalesce(sum(applied_quantity_kg),0) INTO qty FROM public.application_record WHERE item_id=current_item.item_id;
   PERFORM pg_temp.call_as(ex,'load_tank',jsonb_build_object('mission_id',job,'product_id',current_item.product_id,'quantity_kg',qty,'safety_confirmed',true));
   SELECT alert_id INTO STRICT alert_key FROM public.alert WHERE mission_id=job AND status='open';
   PERFORM pg_temp.call_as(ex,'resolve_alert',jsonb_build_object('alert_id',alert_key,'reason','Matching product loaded','correction_confirmed',true));
   PERFORM pg_temp.call_as(op,'resume_mission',jsonb_build_object('mission_id',job));
  ELSE PERFORM pg_temp.call_as(op,'step_mission',jsonb_build_object('mission_id',job));END IF;
 END LOOP;
 PERFORM pg_temp.check_ok('Mixed N/K/N sequence fully applied without skipped item',(SELECT status='completed' AND progress_pct=100 FROM public.mission WHERE mission_id=job)
  AND NOT EXISTS(SELECT 1 FROM public.plan_item i WHERE mission_id=job AND planned_quantity_kg<>(SELECT sum(applied_quantity_kg) FROM public.application_record WHERE item_id=i.item_id)));
 PERFORM pg_temp.check_ok('Required refills and interruptions persisted',(SELECT count(*)=3 FROM public.tank_load WHERE mission_id=job) AND (SELECT count(*)=3 AND bool_and(status='resolved') FROM public.alert WHERE mission_id=job));
 report:=pg_temp.read_as(own,'report',plan_key);
 PERFORM pg_temp.check_ok('Report uses actuals and distinct zones',(report->>'completion_pct')::numeric=100 AND (report->>'distinct_zone_count')::integer=2 AND jsonb_array_length(report->'items')=3);
 PERFORM pg_temp.check_ok('Plan completion follows all mission actuals',(SELECT status='completed' FROM public.application_plan WHERE plan_id=plan_key));
 report:=pg_temp.read_as(ex,'plan',plan_key);
 PERFORM pg_temp.check_ok('Executor plan read strips financial fields',NOT (report->'plan' ? 'estimated_cost') AND NOT (report->'items'->0 ? 'unit_price_snapshot') AND NOT report ? 'summary');
 -- A second plan intentionally stops early; report must never claim achieved savings.
 response:=pg_temp.call_as(op,'create_plan',jsonb_build_object('scan_id',scan_key));old_plan:=(response->>'plan_id')::bigint;
 response:=pg_temp.call_as(op,'add_plan_item',jsonb_build_object('plan_id',old_plan,'zone_id',z2,'product_id',nitrogen,'rate',10));item_key:=(response->>'item_id')::bigint;
 PERFORM pg_temp.call_as(op,'submit_plan',jsonb_build_object('plan_id',old_plan));
 PERFORM pg_temp.call_as(mgr,'review_plan',jsonb_build_object('plan_id',old_plan,'approved',true));
 PERFORM pg_temp.call_as(own,'approve_budget',jsonb_build_object('plan_id',old_plan));
 response:=pg_temp.call_as(op,'create_mission',jsonb_build_object('plan_id',old_plan,'robot_id',robot,'executor_id',ex));job:=(response->>'mission_id')::bigint;
 PERFORM pg_temp.call_as(op,'assign_items',jsonb_build_object('mission_id',job,'item_ids',jsonb_build_array(item_key)));
 FOR r IN SELECT task_id FROM public.task_checklist WHERE mission_id=job ORDER BY sequence_no LOOP PERFORM pg_temp.call_as(ex,'complete_task',jsonb_build_object('task_id',r.task_id));END LOOP;
 SELECT planned_quantity_kg INTO qty FROM public.plan_item WHERE item_id=item_key;
 PERFORM pg_temp.call_as(ex,'load_tank',jsonb_build_object('mission_id',job,'product_id',nitrogen,'quantity_kg',qty,'safety_confirmed',true));
 PERFORM pg_temp.call_as(ex,'ready_mission',jsonb_build_object('mission_id',job));
 PERFORM pg_temp.call_as(op,'start_mission',jsonb_build_object('mission_id',job));
 PERFORM pg_temp.call_as(op,'step_mission',jsonb_build_object('mission_id',job));
 PERFORM pg_temp.call_as(op,'pause_mission',jsonb_build_object('mission_id',job));
 PERFORM pg_temp.call_as(op,'finish_mission',jsonb_build_object('mission_id',job));
 report:=pg_temp.read_as(own,'report',old_plan);
 PERFORM pg_temp.check_ok('Early finish remains partial and savings unclaimed',(SELECT status='partially_completed' FROM public.mission WHERE mission_id=job)
  AND (report->>'completion_pct')::numeric BETWEEN 0.001 AND 99.999 AND report->'actual_recorded_savings_egp'='null'::jsonb);
 response:=pg_temp.call_as(op,'schedule_scan',jsonb_build_object('drone_id',drone,'executor_id',ex,'scheduled_at',clock_timestamp()+interval '1 hour',
  'scan_type','follow_up','parent_scan_id',scan_key,'related_mission_id',job));followup:=(response->>'scan_id')::bigint;
 PERFORM pg_temp.call_as(own,'approve_scan',jsonb_build_object('scan_id',followup));
 FOR r IN SELECT task_id FROM public.task_checklist WHERE scan_id=followup ORDER BY sequence_no LOOP PERFORM pg_temp.call_as(ex,'complete_task',jsonb_build_object('task_id',r.task_id));END LOOP;
 PERFORM pg_temp.call_as(ex,'ready_scan',jsonb_build_object('scan_id',followup));
 PERFORM pg_temp.call_as(op,'launch_scan',jsonb_build_object('scan_id',followup));
 FOR n IN 1..20 LOOP EXIT WHEN (SELECT status='completed' FROM public.scan WHERE scan_id=followup);PERFORM pg_temp.call_as(op,'step_scan',jsonb_build_object('scan_id',followup));END LOOP;
 report:=pg_temp.read_as(mgr,'comparison',followup);
 PERFORM pg_temp.check_ok('Historical before/after maps share all 24 zones',jsonb_array_length(report->'zones')=24 AND (report->>'parent_scan_id')::bigint=scan_key);
 report:=pg_temp.read_as(op,'touchups',followup);
 PERFORM pg_temp.check_ok('Partial simulated dose creates touch-up recommendation',jsonb_array_length(report->'recommendations')=1 AND (report->'recommendations'->0->>'zone_id')::bigint=z2);
 response:=pg_temp.call_as(op,'create_plan',jsonb_build_object('scan_id',followup,'parent_plan_id',old_plan,'plan_type','touch_up'));
 PERFORM pg_temp.check_ok('Touch-up preserves predecessor',(SELECT parent_plan_id=old_plan AND plan_type='touch_up' FROM public.application_plan WHERE plan_id=(response->>'plan_id')::bigint));
 plan_key:=(response->>'plan_id')::bigint;
 response:=pg_temp.call_as(op,'add_plan_item',jsonb_build_object('plan_id',plan_key,'zone_id',z2,'product_id',nitrogen,'rate',10));
 PERFORM pg_temp.call_as(op,'submit_plan',jsonb_build_object('plan_id',plan_key));
 PERFORM pg_temp.call_as(mgr,'review_plan',jsonb_build_object('plan_id',plan_key,'approved',true));
 PERFORM pg_temp.call_as(own,'reject_budget',jsonb_build_object('plan_id',plan_key,'reason','Reduce this budget'));
 PERFORM pg_temp.check_ok('Owner budget rejection is recorded',(SELECT status='revision_required' AND rejected_by=own AND rejection_note='Reduce this budget' FROM public.application_plan WHERE plan_id=plan_key));
 response:=pg_temp.call_as(op,'revise_plan',jsonb_build_object('parent_plan_id',plan_key));plan_key:=(response->>'plan_id')::bigint;
 PERFORM pg_temp.check_ok('Revision retains touch-up type',(SELECT plan_type='touch_up' FROM public.application_plan WHERE plan_id=plan_key));
 response:=pg_temp.call_as(op,'add_plan_item',jsonb_build_object('plan_id',plan_key,'zone_id',z2,'product_id',nitrogen,'rate',10));item1:=(response->>'item_id')::bigint;
 response:=pg_temp.call_as(op,'add_plan_item',jsonb_build_object('plan_id',plan_key,'zone_id',z1,'product_id',potassium,'rate',10));item2:=(response->>'item_id')::bigint;
 PERFORM pg_temp.call_as(op,'submit_plan',jsonb_build_object('plan_id',plan_key));
 PERFORM pg_temp.call_as(mgr,'review_plan',jsonb_build_object('plan_id',plan_key,'approved',true));
 PERFORM pg_temp.call_as(own,'approve_budget',jsonb_build_object('plan_id',plan_key));
 response:=pg_temp.call_as(op,'create_mission',jsonb_build_object('plan_id',plan_key,'robot_id',robot,'executor_id',ex));job:=(response->>'mission_id')::bigint;
 PERFORM pg_temp.call_as(op,'cancel_mission',jsonb_build_object('mission_id',job));
 PERFORM pg_temp.check_ok('Unstarted cancelled mission retained without application',(SELECT status='cancelled' AND started_at IS NULL FROM public.mission WHERE mission_id=job));
 response:=pg_temp.call_as(op,'create_mission',jsonb_build_object('plan_id',plan_key,'robot_id',robot,'executor_id',ex));job:=(response->>'mission_id')::bigint;
 PERFORM pg_temp.call_as(op,'assign_items',jsonb_build_object('mission_id',job,'item_ids',jsonb_build_array(item1)));
 FOR r IN SELECT task_id FROM public.task_checklist WHERE mission_id=job ORDER BY sequence_no LOOP PERFORM pg_temp.call_as(ex,'complete_task',jsonb_build_object('task_id',r.task_id));END LOOP;
 SELECT planned_quantity_kg INTO qty FROM public.plan_item WHERE item_id=item1;
 PERFORM pg_temp.call_as(ex,'load_tank',jsonb_build_object('mission_id',job,'product_id',nitrogen,'quantity_kg',qty,'safety_confirmed',true));
 PERFORM pg_temp.call_as(ex,'ready_mission',jsonb_build_object('mission_id',job));
 PERFORM pg_temp.call_as(op,'start_mission',jsonb_build_object('mission_id',job));
 PERFORM pg_temp.rejected('Browser cannot supply application progress',op,'step_mission',jsonb_build_object('mission_id',job,'progress_pct',100),'22023');
 PERFORM pg_temp.call_as(op,'step_mission',jsonb_build_object('mission_id',job));
 response:=pg_temp.call_as(op,'raise_alert',jsonb_build_object('mission_id',job,'alert_type','low_battery'));alert_key:=(response->>'alert_id')::bigint;
 PERFORM pg_temp.call_as(ex,'resolve_alert',jsonb_build_object('alert_id',alert_key,'reason','Replacement battery confirmed','correction_confirmed',true));
 PERFORM pg_temp.check_ok('Battery correction is persisted',(SELECT battery_level_pct=100 FROM public.mission WHERE mission_id=job));
 PERFORM pg_temp.call_as(op,'resume_mission',jsonb_build_object('mission_id',job));
 PERFORM pg_temp.call_as(op,'finish_mission',jsonb_build_object('mission_id',job));
 PERFORM pg_temp.check_ok('Unassigned work does not silently close plan',(SELECT status='in_progress' FROM public.application_plan WHERE plan_id=plan_key));
 PERFORM pg_temp.call_as(op,'finish_plan',jsonb_build_object('plan_id',plan_key));
 PERFORM pg_temp.check_ok('Explicit closure preserves unassigned work as partial',(SELECT status='partially_completed' FROM public.application_plan WHERE plan_id=plan_key) AND (SELECT mission_id IS NULL FROM public.plan_item WHERE item_id=item2));
 PERFORM pg_temp.check_ok('Original seeded history retained',EXISTS(SELECT 1 FROM public.scan WHERE request_key='10000000-0000-4000-8000-000000000001')
  AND EXISTS(SELECT 1 FROM public.application_record WHERE event_key='40000000-0000-4000-8000-000000000001'));
 PERFORM pg_temp.check_ok('Private receipts retained for replay',(SELECT count(*)>30 FROM nabta_private.rpc_request));
 -- A separate pending scan can be rejected with a traceable Owner reason.
 response:=pg_temp.call_as(op,'schedule_scan',jsonb_build_object('drone_id',drone,'executor_id',ex,'scheduled_at',clock_timestamp()+interval '1 hour'));
 item_key:=(response->>'scan_id')::bigint;
 PERFORM pg_temp.call_as(own,'reject_scan',jsonb_build_object('scan_id',item_key,'reason','Weather unsuitable'));
 PERFORM pg_temp.check_ok('Owner scan rejection retains identity and reason',(SELECT status='cancelled' AND rejected_by=own AND rejection_note='Weather unsuitable' FROM public.scan WHERE scan_id=item_key));
 PERFORM pg_temp.check_ok('Shared catalogue returns defined crop stages',jsonb_array_length(pg_temp.read_as(mgr,'catalog')->'targets')=99);
 PERFORM pg_temp.check_ok('Team lookup supports verified assignments without phone exposure',jsonb_array_length(pg_temp.read_as(op,'team'))=4
  AND NOT (pg_temp.read_as(op,'team')->0 ? 'phone') AND jsonb_array_length(pg_temp.read_as(ex,'team'))=1);
 PERFORM pg_temp.check_ok('Owner commercial reads are scoped',jsonb_array_length(pg_temp.read_as(own,'contracts'))=4 AND jsonb_array_length(pg_temp.read_as(own,'payments'))=4);
 -- The same machine served two farms in different years. RPC and direct RLS must
 -- use service-record ownership, not broad historical machine visibility.
 INSERT INTO public.machine(machine_type,model,serial_no,purchase_cost,purchase_date,is_demo,status)
  VALUES('drone','Shared historical workflow test','__WORKFLOW_SHARED',1,'2020-01-01',true,'available') RETURNING machine_id INTO shared_machine;
 INSERT INTO public.contract(farm_id,contract_type,start_date,end_date,term_months,status)
  VALUES(f,'operating_lease','2020-01-01','2020-12-31',12,'completed') RETURNING contract_id INTO own_contract;
 INSERT INTO public.contract(farm_id,contract_type,start_date,end_date,term_months,status)
  VALUES(other_f,'operating_lease','2021-01-01','2021-12-31',12,'completed') RETURNING contract_id INTO foreign_contract;
 INSERT INTO public.contract_machine(contract_id,machine_id,monthly_rate,start_date,end_date,assignment_status)
  VALUES(own_contract,shared_machine,1,'2020-01-01','2020-12-31','completed'),
        (foreign_contract,shared_machine,1,'2021-01-01','2021-12-31','completed');
 INSERT INTO public.maintenance(machine_id,contract_id,service_date,issue,cost,status)
  VALUES(shared_machine,own_contract,'2020-06-01','Own historical service',1,'completed') RETURNING maintenance_id INTO own_service;
 INSERT INTO public.maintenance(machine_id,contract_id,service_date,issue,cost,status)
  VALUES(shared_machine,foreign_contract,'2021-06-01','Other farm historical service',1,'completed') RETURNING maintenance_id INTO foreign_service;
 INSERT INTO public.maintenance(machine_id,service_date,issue,cost,status)
  VALUES(shared_machine,'2022-06-01','Unowned company service',1,'completed') RETURNING maintenance_id INTO unowned_service;
 FOREACH who IN ARRAY ARRAY[own,mgr,op] LOOP
  report:=pg_temp.read_as(who,'maintenance');
  SELECT role INTO status_value FROM public.profiles WHERE user_id=who;
  PERFORM pg_temp.check_ok(status_value||': maintenance RPC hides other farms on historical shared equipment',
   EXISTS(SELECT 1 FROM jsonb_array_elements(report) x WHERE (x->>'maintenance_id')::bigint=own_service)
   AND NOT EXISTS(SELECT 1 FROM jsonb_array_elements(report) x WHERE (x->>'maintenance_id')::bigint IN(foreign_service,unowned_service)));
 END LOOP;
 PERFORM pg_temp.read_rejected('Executor maintenance RPC denied',ex,'maintenance',NULL,'42501');
 PERFORM pg_temp.check_ok('Fleet getter excludes purchase costs',NOT (pg_temp.read_as(op,'fleet')->0 ? 'purchase_cost'));
 PERFORM pg_temp.check_ok('Maintenance getter strips costs for Operator',NOT (pg_temp.read_as(op,'maintenance')->0 ? 'cost'));
 PERFORM pg_temp.check_ok('Mission/history getters are farm scoped',jsonb_array_length(pg_temp.read_as(op,'missions'))>=3 AND jsonb_array_length(pg_temp.read_as(op,'plans'))>=3 AND jsonb_array_length(pg_temp.read_as(op,'scans'))>=3);
 report:=pg_temp.read_as(ex,'mission',job);
 PERFORM pg_temp.check_ok('Assigned mission detail includes persisted events',jsonb_array_length(report->'applications')=1 AND jsonb_array_length(report->'loads')=1);
 UPDATE public.profiles SET role='executor' WHERE user_id=mgr;
 PERFORM pg_temp.rejected('Unassigned Executor cannot operate another mission',mgr,'ready_mission',jsonb_build_object('mission_id',job),'P0002');
 PERFORM pg_temp.rejected('Unassigned Executor cannot resolve another alert',mgr,'resolve_alert',jsonb_build_object('alert_id',alert_key,'reason','not mine','correction_confirmed',true),'P0002');
 UPDATE public.profiles SET role='manager' WHERE user_id=mgr;
 PERFORM set_config('request.jwt.claim.sub',own::text,true);
 SET LOCAL ROLE authenticated;SELECT public.nabta_payback() INTO report;RESET ROLE;
 PERFORM pg_temp.check_ok('Payback uses actual assigned fleet and labeled assumptions',(report->>'drones')::integer=1 AND (report->>'robots')::integer=3 AND (report->>'monthly_fee_estimate_egp')::numeric=132000 AND (report->>'is_demo_assumption')::boolean);
 BEGIN
  PERFORM set_config('request.jwt.claim.sub',mgr::text,true);
  SET LOCAL ROLE authenticated;PERFORM public.nabta_payback();RESET ROLE;
  RAISE EXCEPTION 'Payback Manager access unexpectedly succeeded';
 EXCEPTION WHEN insufficient_privilege THEN INSERT INTO workflow_results VALUES('Manager payback denied','PASS');END;
END $workflow$;
SELECT test_name,result FROM workflow_results ORDER BY test_name;
SELECT result,count(*) AS assertions FROM workflow_results GROUP BY result;
ROLLBACK;
