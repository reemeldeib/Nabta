-- Phase 6, additive. Run AFTER the existing initial schema; never rerun/reset it.
BEGIN;
SET LOCAL lock_timeout = '10s';
-- No login, bypass-RLS, superuser or application-role membership for the API owner.
CREATE ROLE nabta_backend NOLOGIN NOINHERIT NOBYPASSRLS;
GRANT nabta_backend TO postgres;
REVOKE CREATE ON SCHEMA public FROM PUBLIC,anon,authenticated,service_role;
GRANT USAGE ON SCHEMA public TO authenticated;
GRANT USAGE ON SCHEMA public, nabta_private TO nabta_backend;
GRANT CREATE ON SCHEMA public, nabta_private TO nabta_backend;
GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA nabta_private TO nabta_backend;
-- Hosted postgres can use auth.uid(), but cannot grant managed Auth-schema access.
-- Keep this one-value bridge postgres-owned; never expose nabta_private via Data API.
CREATE FUNCTION nabta_private.current_user_id()
RETURNS uuid LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog AS $fn$
  SELECT auth.uid()
$fn$;
ALTER FUNCTION nabta_private.current_user_id() OWNER TO postgres;
REVOKE ALL ON FUNCTION nabta_private.current_user_id() FROM PUBLIC,anon,authenticated,service_role;
GRANT EXECUTE ON FUNCTION nabta_private.current_user_id() TO nabta_backend;
DO $access$
DECLARE t text; s text;
BEGIN
  FOREACH t IN ARRAY ARRAY['farm','profiles','block','zone','crop','planting','crop_nutrient_target','scan','zone_reading','product','application_plan','plan_item','mission','application_record','alert','machine','contract','contract_machine','payment','maintenance','task_checklist','tank_load'] LOOP
    EXECUTE format('ALTER TABLE public.%I ENABLE ROW LEVEL SECURITY',t);
    EXECUTE format('GRANT SELECT, INSERT, UPDATE, DELETE ON public.%I TO nabta_backend',t);
    EXECUTE format('CREATE POLICY backend_internal ON public.%I TO nabta_backend USING (true) WITH CHECK (true)',t);
    EXECUTE format('REVOKE ALL ON public.%I FROM PUBLIC, anon, authenticated, service_role',t);
  END LOOP;
  FOR s IN SELECT pg_get_serial_sequence('public.'||c.relname,a.attname)
    FROM pg_class c JOIN pg_attribute a ON a.attrelid=c.oid
    WHERE c.relnamespace='public'::regnamespace AND a.attidentity='a' LOOP
    EXECUTE 'GRANT USAGE, SELECT ON SEQUENCE '||s||' TO nabta_backend';
  END LOOP;
END $access$;
-- These defaults affect ONLY the new dedicated role, not Supabase managed roles.
ALTER DEFAULT PRIVILEGES FOR ROLE nabta_backend REVOKE EXECUTE ON FUNCTIONS FROM PUBLIC;
SET LOCAL ROLE nabta_backend;

CREATE FUNCTION nabta_private.require_actor()
RETURNS public.profiles LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog AS $fn$
DECLARE p public.profiles;
BEGIN
  IF nabta_private.current_user_id() IS NULL THEN RAISE EXCEPTION 'Sign in first' USING ERRCODE='28000'; END IF;
  SELECT * INTO p FROM public.profiles WHERE user_id=nabta_private.current_user_id() AND is_active;
  IF NOT FOUND THEN RAISE EXCEPTION 'An active, trusted Nabta profile is required' USING ERRCODE='42501'; END IF;
  RETURN p;
END $fn$;
CREATE FUNCTION nabta_private.in_farm(f bigint, roles text[] DEFAULT ARRAY['owner','manager','operator','executor'])
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog AS $fn$
  SELECT EXISTS(SELECT 1 FROM public.profiles p WHERE p.user_id=nabta_private.current_user_id() AND p.is_active AND p.farm_id=f AND p.role=ANY(roles))
$fn$;
CREATE FUNCTION nabta_private.has_profile()
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog AS $fn$
  SELECT EXISTS(SELECT 1 FROM public.profiles p WHERE p.user_id=nabta_private.current_user_id() AND p.is_active AND p.farm_id IS NOT NULL)
$fn$;
CREATE FUNCTION nabta_private.can_scan(id bigint)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog AS $fn$
  SELECT EXISTS(SELECT 1 FROM public.scan s JOIN public.profiles p ON p.farm_id=s.farm_id
    WHERE s.scan_id=id AND p.user_id=nabta_private.current_user_id() AND p.is_active AND (p.role IN('owner','manager','operator')
    OR (p.role='executor' AND EXISTS(SELECT 1 FROM public.task_checklist t WHERE t.scan_id=s.scan_id AND t.assigned_to=p.user_id))))
$fn$;
CREATE FUNCTION nabta_private.can_mission(id bigint)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog AS $fn$
  SELECT EXISTS(SELECT 1 FROM public.mission m JOIN public.profiles p ON p.farm_id=m.farm_id
    WHERE m.mission_id=id AND p.user_id=nabta_private.current_user_id() AND p.is_active AND
      (p.role IN('owner','manager','operator') OR (p.role='executor' AND m.executor_id=p.user_id)))
$fn$;
CREATE FUNCTION nabta_private.can_plan(id bigint)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog AS $fn$
  SELECT EXISTS(SELECT 1 FROM public.application_plan a JOIN public.profiles p ON p.farm_id=a.farm_id
    WHERE a.plan_id=id AND p.user_id=nabta_private.current_user_id() AND p.is_active AND (p.role IN('owner','manager','operator')
      OR (p.role='executor' AND EXISTS(SELECT 1 FROM public.mission m WHERE m.plan_id=id AND m.executor_id=p.user_id))))
$fn$;
CREATE FUNCTION nabta_private.can_zone(id bigint)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog AS $fn$
  SELECT EXISTS(SELECT 1 FROM public.zone z JOIN public.profiles p ON p.farm_id=z.farm_id
    WHERE z.zone_id=id AND p.user_id=nabta_private.current_user_id() AND p.is_active AND (p.role IN('owner','manager','operator') OR
      (p.role='executor' AND (EXISTS(SELECT 1 FROM public.plan_item i JOIN public.mission m USING(mission_id)
        WHERE i.zone_id=id AND m.executor_id=p.user_id)
      OR EXISTS(SELECT 1 FROM public.task_checklist t JOIN public.scan s USING(scan_id)
        WHERE s.farm_id=z.farm_id AND t.assigned_to=p.user_id AND
          (s.status IN('pending_approval','scheduled','preparing','ready','in_progress')
           OR EXISTS(SELECT 1 FROM public.zone_reading r WHERE r.scan_id=s.scan_id AND r.zone_id=z.zone_id)))))))
$fn$;
CREATE FUNCTION nabta_private.can_machine(id bigint)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog AS $fn$
  SELECT EXISTS(SELECT 1 FROM public.profiles p WHERE p.user_id=nabta_private.current_user_id() AND p.is_active AND p.farm_id IS NOT NULL AND
    ((p.role IN('owner','manager','operator') AND
      (EXISTS(SELECT 1 FROM public.machine m WHERE m.machine_id=id AND m.owner_farm_id=p.farm_id)
       OR EXISTS(SELECT 1 FROM public.contract_machine cm JOIN public.contract c USING(contract_id)
          WHERE cm.machine_id=id AND c.farm_id=p.farm_id)))
     OR (p.role='executor' AND (EXISTS(SELECT 1 FROM public.mission m WHERE m.robot_id=id AND m.farm_id=p.farm_id AND m.executor_id=p.user_id)
       OR EXISTS(SELECT 1 FROM public.scan s JOIN public.task_checklist t USING(scan_id)
         WHERE s.drone_id=id AND s.farm_id=p.farm_id AND t.assigned_to=p.user_id)))))
$fn$;

-- Record-specific scope from the first migration: a past machine assignment alone
-- never grants access to another farm's contract service history.
CREATE FUNCTION nabta_private.can_maintenance(id bigint)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog AS $fn$
 SELECT EXISTS(SELECT 1 FROM public.maintenance mt JOIN public.profiles p ON p.user_id=nabta_private.current_user_id() AND p.is_active AND p.role IN('owner','manager','operator')
  WHERE mt.maintenance_id=id AND (EXISTS(SELECT 1 FROM public.contract c WHERE c.contract_id=mt.contract_id AND c.farm_id=p.farm_id)
   OR (mt.contract_id IS NULL AND EXISTS(SELECT 1 FROM public.machine eq WHERE eq.machine_id=mt.machine_id AND eq.owner_farm_id=p.farm_id))))
$fn$;

CREATE FUNCTION public.nabta_context()
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog AS $fn$
DECLARE p public.profiles;
BEGIN
  p:=nabta_private.require_actor();
  RETURN jsonb_build_object('profile',to_jsonb(p),'permissions',jsonb_build_object(
    'register_farm',p.role='owner' AND p.farm_id IS NULL,'manage_crops',p.role='manager',
    'schedule_and_operate',p.role='operator','approve_scan_and_budget',p.role='owner',
    'review_plans',p.role='manager','prepare_and_resolve',p.role='executor','view_financials',p.role='owner'),
    'assigned_mission_ids',coalesce((SELECT jsonb_agg(mission_id ORDER BY mission_id) FROM public.mission
      WHERE farm_id=p.farm_id AND executor_id=p.user_id),'[]'::jsonb),
    'assigned_tasks',coalesce((SELECT jsonb_agg(to_jsonb(t) ORDER BY task_id) FROM public.task_checklist t
      WHERE farm_id=p.farm_id AND assigned_to=p.user_id AND status='pending' AND
       ((t.scan_id IS NOT NULL AND EXISTS(SELECT 1 FROM public.scan s WHERE s.scan_id=t.scan_id AND s.status NOT IN('completed','cancelled')))
        OR (t.mission_id IS NOT NULL AND (t.task_phase='post_operation' OR EXISTS(SELECT 1 FROM public.mission m WHERE m.mission_id=t.mission_id AND m.status NOT IN('completed','partially_completed','cancelled')))))),'[]'::jsonb));
END $fn$;
RESET ROLE;

-- SELECT only. No authenticated INSERT/UPDATE/DELETE or sequence privileges.
GRANT SELECT ON public.farm,public.block,public.zone,public.crop,public.planting,public.crop_nutrient_target,
  public.scan,public.zone_reading,public.mission,public.application_record,public.alert,
  public.contract,public.contract_machine,public.payment,public.task_checklist,public.tank_load TO authenticated;
GRANT SELECT(user_id,farm_id,full_name,role,training_status,preferred_language,is_active,created_at) ON public.profiles TO authenticated;
GRANT SELECT(product_id,product_name,nutrient,max_rate_kg_per_feddan,ministry_approved,is_demo_assumption,is_active) ON public.product TO authenticated;
GRANT SELECT(plan_id,farm_id,scan_id,parent_plan_id,created_by,signed_off_by,approved_by,rejected_by,plan_type,revision_no,
  rejection_note,submitted_at,signed_off_at,approved_at,rejected_at,status,created_at,request_key) ON public.application_plan TO authenticated;
GRANT SELECT(item_id,plan_id,farm_id,zone_id,product_id,mission_id,planting_id,target_id,growth_stage_snapshot,
  zone_area_snapshot,max_rate_snapshot,target_rate_snapshot,planned_rate_kg_per_feddan,planned_quantity_kg,tank_no,sequence_no) ON public.plan_item TO authenticated;
GRANT SELECT(machine_id,owner_farm_id,machine_type,model,serial_no,tank_capacity_kg,tank_count,is_demo,status) ON public.machine TO authenticated;
GRANT SELECT(maintenance_id,machine_id,contract_id,service_date,issue,covered_by_contract,status) ON public.maintenance TO authenticated;

CREATE POLICY read_farm ON public.farm FOR SELECT TO authenticated USING(nabta_private.in_farm(farm_id));
CREATE POLICY read_profiles ON public.profiles FOR SELECT TO authenticated USING(
  (user_id=auth.uid() AND is_active) OR nabta_private.in_farm(farm_id,ARRAY['owner']));
CREATE POLICY read_blocks ON public.block FOR SELECT TO authenticated USING(
  nabta_private.in_farm(farm_id,ARRAY['owner','manager','operator']) OR EXISTS(SELECT 1 FROM public.zone z WHERE z.block_id=block.block_id AND nabta_private.can_zone(z.zone_id)));
CREATE POLICY read_zones ON public.zone FOR SELECT TO authenticated USING(nabta_private.can_zone(zone_id));
CREATE POLICY read_crop ON public.crop FOR SELECT TO authenticated USING(nabta_private.has_profile());
CREATE POLICY read_targets ON public.crop_nutrient_target FOR SELECT TO authenticated USING(nabta_private.has_profile());
CREATE POLICY read_planting ON public.planting FOR SELECT TO authenticated USING(nabta_private.in_farm(farm_id,ARRAY['owner','manager','operator']));
CREATE POLICY read_product ON public.product FOR SELECT TO authenticated USING(nabta_private.has_profile());
CREATE POLICY read_scan ON public.scan FOR SELECT TO authenticated USING(nabta_private.can_scan(scan_id));
CREATE POLICY read_readings ON public.zone_reading FOR SELECT TO authenticated USING(nabta_private.in_farm(farm_id,ARRAY['owner','manager','operator']));
CREATE POLICY read_plan ON public.application_plan FOR SELECT TO authenticated USING(nabta_private.can_plan(plan_id));
CREATE POLICY read_items ON public.plan_item FOR SELECT TO authenticated USING(
  nabta_private.in_farm(farm_id,ARRAY['owner','manager','operator']) OR (mission_id IS NOT NULL AND nabta_private.can_mission(mission_id)));
CREATE POLICY read_mission ON public.mission FOR SELECT TO authenticated USING(nabta_private.can_mission(mission_id));
CREATE POLICY read_records ON public.application_record FOR SELECT TO authenticated USING(nabta_private.can_mission(mission_id));
CREATE POLICY read_alert ON public.alert FOR SELECT TO authenticated USING(nabta_private.can_mission(mission_id));
CREATE POLICY read_checklist ON public.task_checklist FOR SELECT TO authenticated USING(
  nabta_private.in_farm(farm_id,ARRAY['owner','manager','operator']) OR (assigned_to=auth.uid() AND nabta_private.in_farm(farm_id)));
CREATE POLICY read_load ON public.tank_load FOR SELECT TO authenticated USING(nabta_private.can_mission(mission_id));
CREATE POLICY read_machine ON public.machine FOR SELECT TO authenticated USING(nabta_private.can_machine(machine_id));
CREATE POLICY read_contract ON public.contract FOR SELECT TO authenticated USING(nabta_private.in_farm(farm_id,ARRAY['owner']));
CREATE POLICY read_assignments ON public.contract_machine FOR SELECT TO authenticated USING(
  EXISTS(SELECT 1 FROM public.contract c WHERE c.contract_id=contract_machine.contract_id AND nabta_private.in_farm(c.farm_id,ARRAY['owner'])));
CREATE POLICY read_payment ON public.payment FOR SELECT TO authenticated USING(
  EXISTS(SELECT 1 FROM public.contract c WHERE c.contract_id=payment.contract_id AND nabta_private.in_farm(c.farm_id,ARRAY['owner'])));
CREATE POLICY read_maintenance ON public.maintenance FOR SELECT TO authenticated USING(
  nabta_private.can_maintenance(maintenance_id));

GRANT USAGE ON SCHEMA nabta_private TO authenticated;
REVOKE ALL ON FUNCTION public.nabta_context() FROM PUBLIC,anon,service_role;
GRANT EXECUTE ON FUNCTION public.nabta_context() TO authenticated;
GRANT EXECUTE ON FUNCTION nabta_private.in_farm(bigint,text[]),nabta_private.has_profile(),
  nabta_private.can_scan(bigint),nabta_private.can_mission(bigint),nabta_private.can_plan(bigint),
  nabta_private.can_zone(bigint),nabta_private.can_machine(bigint),nabta_private.can_maintenance(bigint) TO authenticated;
REVOKE CREATE ON SCHEMA public,nabta_private FROM nabta_backend;
NOTIFY pgrst,'reload schema';
COMMIT;
