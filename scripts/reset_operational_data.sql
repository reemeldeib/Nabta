-- ONE-TIME ADMINISTRATIVE DEMONSTRATION MAINTENANCE; NOT A MIGRATION OR RPC.
-- Read docs/Operational-reset-guide.md first. No automatic remote execution.
-- Never run via the application, a publishable key, or a service-role API key.
-- DESTRUCTIVE: edit ONLY the three acknowledgement values below, from a verified backup.
-- Safe defaults intentionally abort. Execute the COMPLETE file; stop on the first error.
BEGIN ISOLATION LEVEL READ COMMITTED;
SET LOCAL lock_timeout='10s';
SET LOCAL statement_timeout='120s';
SET LOCAL idle_in_transaction_session_timeout='120s';
SET LOCAL row_security=off;
SET LOCAL search_path=pg_catalog,public;
SET LOCAL timezone='UTC';
SET LOCAL datestyle='ISO, YMD';
SET LOCAL nabta.reset.expected_farm_id='0';
SET LOCAL nabta.reset.expected_snapshot_sha256='REPLACE_FROM_VERIFIED_BACKUP';
SET LOCAL nabta.reset.backup_confirmed='NO';
DO $identity$
DECLARE f public.farm%ROWTYPE;
BEGIN
  IF current_user<>'postgres' OR session_user<>'postgres' OR NOT EXISTS(
    SELECT 1 FROM pg_roles WHERE rolname=current_user AND (rolsuper OR rolbypassrls)) THEN
    RAISE EXCEPTION 'Use the postgres administrative SQL connection with RLS bypass; never an application/service-role request.';
  END IF;
  IF nullif(current_setting('request.jwt.claim.sub',true),'') IS NOT NULL THEN
    RAISE EXCEPTION 'Clear any simulated/application JWT claim before administrative maintenance.';
  END IF;
  SELECT * INTO STRICT f FROM public.farm WHERE demo_key='delta-farm-phase4';
  IF f.farm_name<>'Delta Farm' OR f.location<>'Beheira' OR NOT f.is_demo THEN
    RAISE EXCEPTION 'Delta demonstration farm identity is not the expected seeded identity. Aborting.';
  END IF;
  IF EXISTS(SELECT 1 FROM nabta_private.rpc_request WHERE farm_id=f.farm_id AND action<>ALL(ARRAY['schedule_scan','approve_scan','reject_scan','complete_task','ready_scan','launch_scan','step_scan','create_plan','revise_plan','add_plan_item','update_plan_item','remove_plan_item','submit_plan','review_plan','approve_budget','reject_budget','create_mission','assign_items','load_tank','ready_mission','start_mission','step_mission','pause_mission','resume_mission','raise_alert','resolve_alert','finish_mission','cancel_mission','finish_plan','register_farm','create_block','create_zone','set_planting','end_planting']::text[])) THEN
    RAISE EXCEPTION 'An unclassified request receipt exists for Delta Farm. Review its action before resetting.';
  END IF;
  IF EXISTS(SELECT 1 FROM public.scan WHERE farm_id=f.farm_id AND data_source<>'simulated') OR
     EXISTS(SELECT 1 FROM public.mission WHERE farm_id=f.farm_id AND data_source<>'simulated') THEN
    RAISE EXCEPTION 'Non-simulated operations found. This script is for demonstration operations only.';
  END IF;
END $identity$;
DO $acknowledge$
DECLARE f bigint;
BEGIN
  SELECT farm_id INTO STRICT f FROM public.farm WHERE demo_key='delta-farm-phase4';
  IF f<>current_setting('nabta.reset.expected_farm_id')::bigint OR
     current_setting('nabta.reset.expected_snapshot_sha256') !~ '^[0-9a-f]{64}$' OR
     current_setting('nabta.reset.backup_confirmed')<>'YES_LOCAL_BACKUP_VERIFIED' THEN
    RAISE EXCEPTION 'Expected farm ID, reviewed snapshot SHA256 and verified local backup acknowledgement are required.';
  END IF;
  -- Same advisory lock as nabta_command, acquired BEFORE table locks.
  PERFORM pg_advisory_xact_lock(hashtextextended('nabta-workflow:'||f::text,0));
  PERFORM pg_advisory_xact_lock(hashtextextended('nabta-independent-demo-seed',0));
  PERFORM pg_advisory_xact_lock(hashtextextended('nabta-authenticated-demo-seed',0));
END $acknowledge$;
-- ALTER TRIGGER needs ACCESS EXCLUSIVE. These locks also prevent concurrent writes/DDL.
-- Other farms' writes can wait briefly on shared tables; their records are not modified.
LOCK TABLE public.scan, public.zone_reading, public.application_plan, public.plan_item, public.mission, public.application_record, public.alert, public.task_checklist, public.tank_load, nabta_private.rpc_request IN ACCESS EXCLUSIVE MODE;
LOCK TABLE public.profiles, public.farm, public.block, public.zone, public.crop, public.crop_nutrient_target, public.planting, public.product, public.machine, public.contract, public.contract_machine, public.payment, public.maintenance IN SHARE MODE;
LOCK TABLE auth.users IN ACCESS SHARE MODE;
-- Recheck identity after acquiring locks, then bind deletion to the exported snapshot.
DO $identity$
DECLARE f public.farm%ROWTYPE;
BEGIN
  IF current_user<>'postgres' OR session_user<>'postgres' OR NOT EXISTS(
    SELECT 1 FROM pg_roles WHERE rolname=current_user AND (rolsuper OR rolbypassrls)) THEN
    RAISE EXCEPTION 'Use the postgres administrative SQL connection with RLS bypass; never an application/service-role request.';
  END IF;
  IF nullif(current_setting('request.jwt.claim.sub',true),'') IS NOT NULL THEN
    RAISE EXCEPTION 'Clear any simulated/application JWT claim before administrative maintenance.';
  END IF;
  SELECT * INTO STRICT f FROM public.farm WHERE demo_key='delta-farm-phase4';
  IF f.farm_name<>'Delta Farm' OR f.location<>'Beheira' OR NOT f.is_demo THEN
    RAISE EXCEPTION 'Delta demonstration farm identity is not the expected seeded identity. Aborting.';
  END IF;
  IF EXISTS(SELECT 1 FROM nabta_private.rpc_request WHERE farm_id=f.farm_id AND action<>ALL(ARRAY['schedule_scan','approve_scan','reject_scan','complete_task','ready_scan','launch_scan','step_scan','create_plan','revise_plan','add_plan_item','update_plan_item','remove_plan_item','submit_plan','review_plan','approve_budget','reject_budget','create_mission','assign_items','load_tank','ready_mission','start_mission','step_mission','pause_mission','resume_mission','raise_alert','resolve_alert','finish_mission','cancel_mission','finish_plan','register_farm','create_block','create_zone','set_planting','end_planting']::text[])) THEN
    RAISE EXCEPTION 'An unclassified request receipt exists for Delta Farm. Review its action before resetting.';
  END IF;
  IF EXISTS(SELECT 1 FROM public.scan WHERE farm_id=f.farm_id AND data_source<>'simulated') OR
     EXISTS(SELECT 1 FROM public.mission WHERE farm_id=f.farm_id AND data_source<>'simulated') THEN
    RAISE EXCEPTION 'Non-simulated operations found. This script is for demonstration operations only.';
  END IF;
END $identity$;
CREATE TEMP VIEW reset_current_snapshot AS WITH
target AS (SELECT * FROM public.farm WHERE demo_key='delta-farm-phase4'),
delete_rows AS (
  SELECT 'public.scan'::text AS table_name,to_jsonb(t) AS row_data FROM public.scan t WHERE farm_id=(SELECT farm_id FROM target)
  UNION ALL
  SELECT 'public.zone_reading'::text AS table_name,to_jsonb(t) AS row_data FROM public.zone_reading t WHERE farm_id=(SELECT farm_id FROM target)
  UNION ALL
  SELECT 'public.application_plan'::text AS table_name,to_jsonb(t) AS row_data FROM public.application_plan t WHERE farm_id=(SELECT farm_id FROM target)
  UNION ALL
  SELECT 'public.plan_item'::text AS table_name,to_jsonb(t) AS row_data FROM public.plan_item t WHERE farm_id=(SELECT farm_id FROM target)
  UNION ALL
  SELECT 'public.mission'::text AS table_name,to_jsonb(t) AS row_data FROM public.mission t WHERE farm_id=(SELECT farm_id FROM target)
  UNION ALL
  SELECT 'public.application_record'::text AS table_name,to_jsonb(t) AS row_data FROM public.application_record t WHERE farm_id=(SELECT farm_id FROM target)
  UNION ALL
  SELECT 'public.alert'::text AS table_name,to_jsonb(t) AS row_data FROM public.alert t WHERE farm_id=(SELECT farm_id FROM target)
  UNION ALL
  SELECT 'public.task_checklist'::text AS table_name,to_jsonb(t) AS row_data FROM public.task_checklist t WHERE farm_id=(SELECT farm_id FROM target)
  UNION ALL
  SELECT 'public.tank_load'::text AS table_name,to_jsonb(t) AS row_data FROM public.tank_load t WHERE farm_id=(SELECT farm_id FROM target)
  UNION ALL
  SELECT 'nabta_private.rpc_request',to_jsonb(t) FROM nabta_private.rpc_request t WHERE farm_id=(SELECT farm_id FROM target) AND action=ANY(ARRAY['schedule_scan','approve_scan','reject_scan','complete_task','ready_scan','launch_scan','step_scan','create_plan','revise_plan','add_plan_item','update_plan_item','remove_plan_item','submit_plan','review_plan','approve_budget','reject_budget','create_mission','assign_items','load_tank','ready_mission','start_mission','step_mission','pause_mission','resume_mission','raise_alert','resolve_alert','finish_mission','cancel_mission','finish_plan']::text[])
), delete_tables(table_name) AS (VALUES ('public.scan'),('public.zone_reading'),('public.application_plan'),('public.plan_item'),('public.mission'),('public.application_record'),('public.alert'),('public.task_checklist'),('public.tank_load'),('nabta_private.rpc_request')),
delete_counts AS (SELECT t.table_name,count(d.row_data) AS rows FROM delete_tables t LEFT JOIN delete_rows d USING(table_name) GROUP BY t.table_name),
retained_rows AS (
  SELECT 'public.profiles'::text AS table_name,to_jsonb(t) AS row_data FROM public.profiles t
  UNION ALL
  SELECT 'public.farm'::text AS table_name,to_jsonb(t) AS row_data FROM public.farm t
  UNION ALL
  SELECT 'public.block'::text AS table_name,to_jsonb(t) AS row_data FROM public.block t
  UNION ALL
  SELECT 'public.zone'::text AS table_name,to_jsonb(t) AS row_data FROM public.zone t
  UNION ALL
  SELECT 'public.crop'::text AS table_name,to_jsonb(t) AS row_data FROM public.crop t
  UNION ALL
  SELECT 'public.crop_nutrient_target'::text AS table_name,to_jsonb(t) AS row_data FROM public.crop_nutrient_target t
  UNION ALL
  SELECT 'public.planting'::text AS table_name,to_jsonb(t) AS row_data FROM public.planting t
  UNION ALL
  SELECT 'public.product'::text AS table_name,to_jsonb(t) AS row_data FROM public.product t
  UNION ALL
  SELECT 'public.machine'::text AS table_name,to_jsonb(t) AS row_data FROM public.machine t
  UNION ALL
  SELECT 'public.contract'::text AS table_name,to_jsonb(t) AS row_data FROM public.contract t
  UNION ALL
  SELECT 'public.contract_machine'::text AS table_name,to_jsonb(t) AS row_data FROM public.contract_machine t
  UNION ALL
  SELECT 'public.payment'::text AS table_name,to_jsonb(t) AS row_data FROM public.payment t
  UNION ALL
  SELECT 'public.maintenance'::text AS table_name,to_jsonb(t) AS row_data FROM public.maintenance t
  UNION ALL
  SELECT 'public.scan',to_jsonb(t) FROM public.scan t WHERE farm_id<>(SELECT farm_id FROM target)
  UNION ALL
  SELECT 'public.zone_reading',to_jsonb(t) FROM public.zone_reading t WHERE farm_id<>(SELECT farm_id FROM target)
  UNION ALL
  SELECT 'public.application_plan',to_jsonb(t) FROM public.application_plan t WHERE farm_id<>(SELECT farm_id FROM target)
  UNION ALL
  SELECT 'public.plan_item',to_jsonb(t) FROM public.plan_item t WHERE farm_id<>(SELECT farm_id FROM target)
  UNION ALL
  SELECT 'public.mission',to_jsonb(t) FROM public.mission t WHERE farm_id<>(SELECT farm_id FROM target)
  UNION ALL
  SELECT 'public.application_record',to_jsonb(t) FROM public.application_record t WHERE farm_id<>(SELECT farm_id FROM target)
  UNION ALL
  SELECT 'public.alert',to_jsonb(t) FROM public.alert t WHERE farm_id<>(SELECT farm_id FROM target)
  UNION ALL
  SELECT 'public.task_checklist',to_jsonb(t) FROM public.task_checklist t WHERE farm_id<>(SELECT farm_id FROM target)
  UNION ALL
  SELECT 'public.tank_load',to_jsonb(t) FROM public.tank_load t WHERE farm_id<>(SELECT farm_id FROM target)
  UNION ALL
  SELECT 'nabta_private.rpc_request',to_jsonb(t) FROM nabta_private.rpc_request t WHERE farm_id<>(SELECT farm_id FROM target) OR action=ANY(ARRAY['register_farm','create_block','create_zone','set_planting','end_planting']::text[])
  UNION ALL
  SELECT 'auth.users',to_jsonb(t) FROM auth.users t
), retained_tables(table_name) AS (VALUES ('public.profiles'),('public.farm'),('public.block'),('public.zone'),('public.crop'),('public.crop_nutrient_target'),('public.planting'),('public.product'),('public.machine'),('public.contract'),('public.contract_machine'),('public.payment'),('public.maintenance'),('public.scan'),('public.zone_reading'),('public.application_plan'),('public.plan_item'),('public.mission'),('public.application_record'),('public.alert'),('public.task_checklist'),('public.tank_load'),('nabta_private.rpc_request'),('auth.users')),
preserved AS (
  SELECT t.table_name,count(r.row_data) AS rows,
    encode(sha256(convert_to((coalesce(jsonb_agg(r.row_data ORDER BY r.row_data::text COLLATE "C") FILTER(WHERE r.row_data IS NOT NULL),'[]'::jsonb))::text,'UTF8')),'hex') AS sha256
  FROM retained_tables t LEFT JOIN retained_rows r USING(table_name) GROUP BY t.table_name
), catalog AS (
  SELECT 'relation' AS kind, n.nspname||'.'||c.relname AS name,
    jsonb_build_object('owner',c.relowner,'acl',c.relacl,'rls',c.relrowsecurity,'force_rls',c.relforcerowsecurity,
      'kind',c.relkind,'options',c.reloptions,'persistence',c.relpersistence) AS definition
  FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname IN ('public','nabta_private')
  UNION ALL SELECT 'column',n.nspname||'.'||c.relname||'.'||a.attnum,to_jsonb(a)||jsonb_build_object('default',pg_get_expr(d.adbin,d.adrelid))
  FROM pg_attribute a JOIN pg_class c ON c.oid=a.attrelid JOIN pg_namespace n ON n.oid=c.relnamespace
  LEFT JOIN pg_attrdef d ON d.adrelid=a.attrelid AND d.adnum=a.attnum
  WHERE n.nspname IN ('public','nabta_private') AND a.attnum>0
  UNION ALL SELECT 'constraint',n.nspname||'.'||c.relname||'.'||k.conname,
    to_jsonb(k)||jsonb_build_object('sql',pg_get_constraintdef(k.oid))
  FROM pg_constraint k JOIN pg_class c ON c.oid=k.conrelid JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname IN ('public','nabta_private')
  UNION ALL SELECT 'trigger',n.nspname||'.'||c.relname||'.'||t.tgname,
    to_jsonb(t)||jsonb_build_object('sql',pg_get_triggerdef(t.oid))
  FROM pg_trigger t JOIN pg_class c ON c.oid=t.tgrelid JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname IN ('public','nabta_private')
  UNION ALL SELECT 'index',n.nspname||'.'||c.relname,to_jsonb(i)||jsonb_build_object('sql',pg_get_indexdef(i.indexrelid))
  FROM pg_index i JOIN pg_class c ON c.oid=i.indexrelid JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname IN ('public','nabta_private')
  UNION ALL SELECT 'policy',n.nspname||'.'||c.relname||'.'||p.polname,to_jsonb(p)
  FROM pg_policy p JOIN pg_class c ON c.oid=p.polrelid JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname IN ('public','nabta_private')
  UNION ALL SELECT 'function',n.nspname||'.'||p.oid::regprocedure::text,
    jsonb_build_object('sql',pg_get_functiondef(p.oid),'owner',p.proowner,'acl',p.proacl)
  FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname IN ('public','nabta_private') AND p.prokind='f'
  UNION ALL SELECT 'namespace',nspname,to_jsonb(n) FROM pg_namespace n WHERE nspname IN ('public','nabta_private')
  UNION ALL SELECT 'default_acl',oid::text,to_jsonb(d) FROM pg_default_acl d
  UNION ALL SELECT 'role_membership',roleid::text||':'||member::text||':'||grantor::text,to_jsonb(m) FROM pg_auth_members m
  UNION ALL SELECT 'role',rolname,to_jsonb(r) FROM pg_roles r WHERE rolname IN ('postgres','nabta_backend','anon','authenticated','service_role')
  UNION ALL SELECT 'sequence_definition',seqrelid::regclass::text,to_jsonb(s) FROM pg_sequence s JOIN pg_class c ON c.oid=s.seqrelid WHERE c.relnamespace='public'::regnamespace
  UNION ALL SELECT 'comment',d.classoid::text||':'||d.objoid::text||':'||d.objsubid::text,to_jsonb(d) FROM pg_description d
  WHERE (d.classoid='pg_class'::regclass AND d.objoid IN (SELECT oid FROM pg_class WHERE relnamespace IN ('public'::regnamespace,'nabta_private'::regnamespace)))
     OR (d.classoid='pg_proc'::regclass AND d.objoid IN (SELECT oid FROM pg_proc WHERE pronamespace IN ('public'::regnamespace,'nabta_private'::regnamespace)))
     OR (d.classoid='pg_namespace'::regclass AND d.objoid IN ('public'::regnamespace,'nabta_private'::regnamespace))
), sequence_values AS (
  SELECT 'public.farm_farm_id_seq'::text AS name,jsonb_build_object('last_value',last_value,'is_called',is_called) AS state FROM public.farm_farm_id_seq
  UNION ALL
  SELECT 'public.block_block_id_seq'::text AS name,jsonb_build_object('last_value',last_value,'is_called',is_called) AS state FROM public.block_block_id_seq
  UNION ALL
  SELECT 'public.zone_zone_id_seq'::text AS name,jsonb_build_object('last_value',last_value,'is_called',is_called) AS state FROM public.zone_zone_id_seq
  UNION ALL
  SELECT 'public.crop_crop_id_seq'::text AS name,jsonb_build_object('last_value',last_value,'is_called',is_called) AS state FROM public.crop_crop_id_seq
  UNION ALL
  SELECT 'public.crop_nutrient_target_target_id_seq'::text AS name,jsonb_build_object('last_value',last_value,'is_called',is_called) AS state FROM public.crop_nutrient_target_target_id_seq
  UNION ALL
  SELECT 'public.planting_planting_id_seq'::text AS name,jsonb_build_object('last_value',last_value,'is_called',is_called) AS state FROM public.planting_planting_id_seq
  UNION ALL
  SELECT 'public.product_product_id_seq'::text AS name,jsonb_build_object('last_value',last_value,'is_called',is_called) AS state FROM public.product_product_id_seq
  UNION ALL
  SELECT 'public.machine_machine_id_seq'::text AS name,jsonb_build_object('last_value',last_value,'is_called',is_called) AS state FROM public.machine_machine_id_seq
  UNION ALL
  SELECT 'public.contract_contract_id_seq'::text AS name,jsonb_build_object('last_value',last_value,'is_called',is_called) AS state FROM public.contract_contract_id_seq
  UNION ALL
  SELECT 'public.payment_payment_id_seq'::text AS name,jsonb_build_object('last_value',last_value,'is_called',is_called) AS state FROM public.payment_payment_id_seq
  UNION ALL
  SELECT 'public.maintenance_maintenance_id_seq'::text AS name,jsonb_build_object('last_value',last_value,'is_called',is_called) AS state FROM public.maintenance_maintenance_id_seq
  UNION ALL
  SELECT 'public.scan_scan_id_seq'::text AS name,jsonb_build_object('last_value',last_value,'is_called',is_called) AS state FROM public.scan_scan_id_seq
  UNION ALL
  SELECT 'public.zone_reading_reading_id_seq'::text AS name,jsonb_build_object('last_value',last_value,'is_called',is_called) AS state FROM public.zone_reading_reading_id_seq
  UNION ALL
  SELECT 'public.application_plan_plan_id_seq'::text AS name,jsonb_build_object('last_value',last_value,'is_called',is_called) AS state FROM public.application_plan_plan_id_seq
  UNION ALL
  SELECT 'public.plan_item_item_id_seq'::text AS name,jsonb_build_object('last_value',last_value,'is_called',is_called) AS state FROM public.plan_item_item_id_seq
  UNION ALL
  SELECT 'public.mission_mission_id_seq'::text AS name,jsonb_build_object('last_value',last_value,'is_called',is_called) AS state FROM public.mission_mission_id_seq
  UNION ALL
  SELECT 'public.application_record_record_id_seq'::text AS name,jsonb_build_object('last_value',last_value,'is_called',is_called) AS state FROM public.application_record_record_id_seq
  UNION ALL
  SELECT 'public.alert_alert_id_seq'::text AS name,jsonb_build_object('last_value',last_value,'is_called',is_called) AS state FROM public.alert_alert_id_seq
  UNION ALL
  SELECT 'public.task_checklist_task_id_seq'::text AS name,jsonb_build_object('last_value',last_value,'is_called',is_called) AS state FROM public.task_checklist_task_id_seq
  UNION ALL
  SELECT 'public.tank_load_load_id_seq'::text AS name,jsonb_build_object('last_value',last_value,'is_called',is_called) AS state FROM public.tank_load_load_id_seq
), document AS (
  SELECT jsonb_build_object(
    'format','nabta-operational-reset-v1',
    'farm',(SELECT to_jsonb(t) FROM target t),
    'delete_counts',(SELECT jsonb_object_agg(table_name,rows ORDER BY table_name) FROM delete_counts),
    'delete_rows',(SELECT coalesce(jsonb_agg(jsonb_build_object('table',table_name,'row',row_data) ORDER BY table_name,row_data::text COLLATE "C"),'[]'::jsonb) FROM delete_rows),
    'preserved',(SELECT jsonb_object_agg(table_name,jsonb_build_object('rows',rows,'sha256',sha256) ORDER BY table_name) FROM preserved),
    'preserved_sha256',encode(sha256(convert_to(((SELECT jsonb_agg(to_jsonb(p) ORDER BY table_name) FROM preserved p))::text,'UTF8')),'hex'),
    'schema_sha256',encode(sha256(convert_to(((SELECT jsonb_agg(to_jsonb(c) ORDER BY kind,name,definition::text COLLATE "C") FROM catalog c))::text,'UTF8')),'hex'),
    'sequences_sha256',encode(sha256(convert_to(((SELECT jsonb_agg(to_jsonb(s) ORDER BY name) FROM sequence_values s))::text,'UTF8')),'hex'),
    'foreign_keys',(SELECT jsonb_agg(jsonb_build_object('table',conrelid::regclass::text,'references',confrelid::regclass::text,'sql',pg_get_constraintdef(oid),'validated',convalidated) ORDER BY conrelid::regclass::text,conname) FROM pg_constraint WHERE contype='f' AND (conrelid=ANY(ARRAY['public.scan'::regclass,'public.zone_reading'::regclass,'public.application_plan'::regclass,'public.plan_item'::regclass,'public.mission'::regclass,'public.application_record'::regclass,'public.alert'::regclass,'public.task_checklist'::regclass,'public.tank_load'::regclass,'nabta_private.rpc_request'::regclass]) OR confrelid=ANY(ARRAY['public.scan'::regclass,'public.zone_reading'::regclass,'public.application_plan'::regclass,'public.plan_item'::regclass,'public.mission'::regclass,'public.application_record'::regclass,'public.alert'::regclass,'public.task_checklist'::regclass,'public.tank_load'::regclass,'nabta_private.rpc_request'::regclass]))),
    'history_guards',(SELECT jsonb_agg(jsonb_build_object('table',tgrelid::regclass::text,'name',tgname,'enabled',tgenabled,'sql',pg_get_triggerdef(oid)) ORDER BY tgrelid::regclass::text,tgname) FROM pg_trigger WHERE NOT tgisinternal AND tgrelid=ANY(ARRAY['public.scan'::regclass,'public.zone_reading'::regclass,'public.application_plan'::regclass,'public.plan_item'::regclass,'public.mission'::regclass,'public.application_record'::regclass,'public.alert'::regclass,'public.task_checklist'::regclass,'public.tank_load'::regclass,'nabta_private.rpc_request'::regclass]))
  ) AS value
)
SELECT value||jsonb_build_object('snapshot_sha256',encode(sha256(convert_to((value)::text,'UTF8')),'hex')) AS manifest FROM document;
CREATE TEMP TABLE reset_snapshot_before ON COMMIT DROP AS SELECT manifest FROM reset_current_snapshot;
DO $review$
DECLARE m jsonb;
BEGIN
  SELECT manifest INTO STRICT m FROM reset_snapshot_before;
  IF m->>'snapshot_sha256'<>current_setting('nabta.reset.expected_snapshot_sha256') THEN
    RAISE EXCEPTION 'Database differs from the reviewed backup. ROLLBACK, preview and export again.';
  END IF;
  IF jsonb_array_length(m->'delete_rows')=0 THEN RAISE EXCEPTION 'No operational rows or receipts to reset; refusing an unnecessary repeated reset.'; END IF;
END $review$;
CREATE TEMP TABLE reset_expected_triggers(rel oid,name text,fn oid,kind smallint) ON COMMIT DROP;
INSERT INTO reset_expected_triggers VALUES
  ('public.scan'::regclass,'preserve_history','nabta_private.reject_history_change()'::regprocedure,11),
  ('public.scan'::regclass,'prevent_truncate','nabta_private.reject_history_change()'::regprocedure,34),
  ('public.zone_reading'::regclass,'preserve_history','nabta_private.reject_history_change()'::regprocedure,11),
  ('public.zone_reading'::regclass,'prevent_truncate','nabta_private.reject_history_change()'::regprocedure,34),
  ('public.application_plan'::regclass,'preserve_history','nabta_private.reject_history_change()'::regprocedure,11),
  ('public.application_plan'::regclass,'prevent_truncate','nabta_private.reject_history_change()'::regprocedure,34),
  ('public.plan_item'::regclass,'prevent_truncate','nabta_private.reject_history_change()'::regprocedure,34),
  ('public.mission'::regclass,'preserve_history','nabta_private.reject_history_change()'::regprocedure,11),
  ('public.mission'::regclass,'prevent_truncate','nabta_private.reject_history_change()'::regprocedure,34),
  ('public.application_record'::regclass,'preserve_history','nabta_private.reject_history_change()'::regprocedure,11),
  ('public.application_record'::regclass,'prevent_truncate','nabta_private.reject_history_change()'::regprocedure,34),
  ('public.alert'::regclass,'preserve_history','nabta_private.reject_history_change()'::regprocedure,11),
  ('public.alert'::regclass,'prevent_truncate','nabta_private.reject_history_change()'::regprocedure,34),
  ('public.task_checklist'::regclass,'preserve_history','nabta_private.reject_history_change()'::regprocedure,11),
  ('public.task_checklist'::regclass,'prevent_truncate','nabta_private.reject_history_change()'::regprocedure,34),
  ('public.tank_load'::regclass,'preserve_history','nabta_private.reject_history_change()'::regprocedure,11),
  ('public.tank_load'::regclass,'prevent_truncate','nabta_private.reject_history_change()'::regprocedure,34),
  ('public.scan'::regclass,'scan_validation','nabta_private.scan_guard()'::regprocedure,23),
  ('public.scan'::regclass,'keep_scan_keys','nabta_private.keep_keys()'::regprocedure,19),
  ('public.zone_reading'::regclass,'reading_validation','nabta_private.reading_guard()'::regprocedure,7),
  ('public.zone_reading'::regclass,'append_only','nabta_private.reject_history_change()'::regprocedure,19),
  ('public.application_plan'::regclass,'plan_validation','nabta_private.plan_guard()'::regprocedure,23),
  ('public.application_plan'::regclass,'keep_plan_keys','nabta_private.keep_keys()'::regprocedure,19),
  ('public.plan_item'::regclass,'item_validation','nabta_private.item_guard()'::regprocedure,31),
  ('public.plan_item'::regclass,'keep_item_keys','nabta_private.keep_keys()'::regprocedure,19),
  ('public.mission'::regclass,'mission_validation','nabta_private.mission_guard()'::regprocedure,23),
  ('public.mission'::regclass,'keep_mission_keys','nabta_private.keep_keys()'::regprocedure,19),
  ('public.application_record'::regclass,'application_validation','nabta_private.application_guard()'::regprocedure,7),
  ('public.application_record'::regclass,'append_only','nabta_private.reject_history_change()'::regprocedure,19),
  ('public.alert'::regclass,'alert_validation','nabta_private.alert_guard()'::regprocedure,23),
  ('public.alert'::regclass,'keep_alert_keys','nabta_private.keep_keys()'::regprocedure,19),
  ('public.task_checklist'::regclass,'checklist_validation','nabta_private.task_guard()'::regprocedure,23),
  ('public.task_checklist'::regclass,'keep_task_keys','nabta_private.keep_keys()'::regprocedure,19),
  ('public.tank_load'::regclass,'load_validation','nabta_private.load_guard()'::regprocedure,7),
  ('public.tank_load'::regclass,'append_only','nabta_private.reject_history_change()'::regprocedure,19),
  ('nabta_private.rpc_request'::regclass,'immutable_request','nabta_private.reject_history_change()'::regprocedure,27),
  ('nabta_private.rpc_request'::regclass,'immutable_request_truncate','nabta_private.reject_history_change()'::regprocedure,34);
DO $guards$
BEGIN
  IF EXISTS(SELECT 1 FROM pg_class WHERE oid IN (
      'public.farm'::regclass,'public.profiles'::regclass,'public.block'::regclass,'public.zone'::regclass,
      'public.crop'::regclass,'public.crop_nutrient_target'::regclass,'public.planting'::regclass,
      'public.product'::regclass,'public.machine'::regclass,'public.contract'::regclass,
      'public.contract_machine'::regclass,'public.payment'::regclass,'public.maintenance'::regclass,
      'public.scan'::regclass,'public.zone_reading'::regclass,'public.application_plan'::regclass,
      'public.plan_item'::regclass,'public.mission'::regclass,'public.application_record'::regclass,
      'public.alert'::regclass,'public.task_checklist'::regclass,'public.tank_load'::regclass,
      'nabta_private.rpc_request'::regclass) AND NOT relrowsecurity) OR
     NOT (SELECT relforcerowsecurity FROM pg_class WHERE oid='nabta_private.rpc_request'::regclass) THEN
    RAISE EXCEPTION 'Required RLS safeguards are not enabled. Aborting.';
  END IF;
  IF EXISTS (
    SELECT 1 FROM reset_expected_triggers e FULL JOIN
      (SELECT * FROM pg_trigger WHERE NOT tgisinternal AND tgrelid=ANY(ARRAY['public.scan'::regclass,'public.zone_reading'::regclass,'public.application_plan'::regclass,'public.plan_item'::regclass,'public.mission'::regclass,'public.application_record'::regclass,'public.alert'::regclass,'public.task_checklist'::regclass,'public.tank_load'::regclass,'nabta_private.rpc_request'::regclass])) t
      ON t.tgrelid=e.rel AND t.tgname=e.name
    WHERE e.rel IS NULL OR t.oid IS NULL OR t.tgfoid<>e.fn OR t.tgtype<>e.kind OR t.tgenabled<>'O'
      OR t.tgqual IS NOT NULL OR t.tgconstraint<>0
  ) THEN RAISE EXCEPTION 'Unexpected, missing, modified or disabled operational trigger; review schema before reset.'; END IF;
  IF EXISTS(SELECT 1 FROM pg_trigger WHERE tgisinternal AND tgrelid=ANY(ARRAY['public.scan'::regclass,'public.zone_reading'::regclass,'public.application_plan'::regclass,'public.plan_item'::regclass,'public.mission'::regclass,'public.application_record'::regclass,'public.alert'::regclass,'public.task_checklist'::regclass,'public.tank_load'::regclass,'nabta_private.rpc_request'::regclass]) AND tgenabled<>'O') THEN
    RAISE EXCEPTION 'An integrity-constraint trigger is disabled. Aborting.';
  END IF;
  IF EXISTS(SELECT 1 FROM pg_constraint WHERE (conrelid=ANY(ARRAY['public.scan'::regclass,'public.zone_reading'::regclass,'public.application_plan'::regclass,'public.plan_item'::regclass,'public.mission'::regclass,'public.application_record'::regclass,'public.alert'::regclass,'public.task_checklist'::regclass,'public.tank_load'::regclass,'nabta_private.rpc_request'::regclass]) OR confrelid=ANY(ARRAY['public.scan'::regclass,'public.zone_reading'::regclass,'public.application_plan'::regclass,'public.plan_item'::regclass,'public.mission'::regclass,'public.application_record'::regclass,'public.alert'::regclass,'public.task_checklist'::regclass,'public.tank_load'::regclass,'nabta_private.rpc_request'::regclass])) AND NOT convalidated) THEN
    RAISE EXCEPTION 'Unvalidated constraint found. Aborting.';
  END IF;
  -- Refuse unknown incoming references, even if their tables are presently empty.
  IF EXISTS(SELECT 1 FROM pg_constraint WHERE contype='f' AND confrelid=ANY(ARRAY['public.scan'::regclass,'public.zone_reading'::regclass,'public.application_plan'::regclass,'public.plan_item'::regclass,'public.mission'::regclass,'public.application_record'::regclass,'public.alert'::regclass,'public.task_checklist'::regclass,'public.tank_load'::regclass,'nabta_private.rpc_request'::regclass]) AND NOT conrelid=ANY(ARRAY['public.scan'::regclass,'public.zone_reading'::regclass,'public.application_plan'::regclass,'public.plan_item'::regclass,'public.mission'::regclass,'public.application_record'::regclass,'public.alert'::regclass,'public.task_checklist'::regclass,'public.tank_load'::regclass,'nabta_private.rpc_request'::regclass])) THEN
    RAISE EXCEPTION 'A table outside the deletion set references operational history. Review the foreign-key inventory.';
  END IF;
  -- Every operational-to-operational FK must enforce the SAME farm_id on both sides.
  IF EXISTS (
    SELECT 1 FROM pg_constraint k
    LEFT JOIN pg_attribute src ON src.attrelid=k.conrelid AND src.attname='farm_id' AND NOT src.attisdropped
    LEFT JOIN pg_attribute dst ON dst.attrelid=k.confrelid AND dst.attname='farm_id' AND NOT dst.attisdropped
    WHERE k.contype='f' AND k.confrelid=ANY(ARRAY['public.scan'::regclass,'public.zone_reading'::regclass,'public.application_plan'::regclass,'public.plan_item'::regclass,'public.mission'::regclass,'public.application_record'::regclass,'public.alert'::regclass,'public.task_checklist'::regclass,'public.tank_load'::regclass,'nabta_private.rpc_request'::regclass]) AND
      (k.confdeltype<>'r' OR k.condeferrable OR
       array_position(k.conkey,src.attnum) IS NULL OR array_position(k.confkey,dst.attnum) IS NULL OR
       array_position(k.conkey,src.attnum) IS DISTINCT FROM array_position(k.confkey,dst.attnum))
  ) THEN RAISE EXCEPTION 'Operational foreign keys no longer guarantee farm-scoped RESTRICT dependencies.'; END IF;
END $guards$;
-- Break scan -> mission -> plan -> scan cycles. No FK or CHECK is disabled.
-- scan_validation protects completed history; keep_scan_keys protects related_mission_id.
ALTER TABLE public.scan DISABLE TRIGGER scan_validation;
ALTER TABLE public.scan DISABLE TRIGGER keep_scan_keys;
UPDATE public.scan SET related_mission_id=NULL
 WHERE farm_id=current_setting('nabta.reset.expected_farm_id')::bigint AND related_mission_id IS NOT NULL;
ALTER TABLE public.scan ENABLE TRIGGER keep_scan_keys;
ALTER TABLE public.scan ENABLE TRIGGER scan_validation;
-- Suspend ONLY delete-history guards and the submitted-item delete guard.
-- Anti-TRUNCATE, append-only UPDATE guards, RLS and FK triggers stay enabled.
ALTER TABLE public.scan DISABLE TRIGGER preserve_history;
ALTER TABLE public.zone_reading DISABLE TRIGGER preserve_history;
ALTER TABLE public.application_plan DISABLE TRIGGER preserve_history;
ALTER TABLE public.mission DISABLE TRIGGER preserve_history;
ALTER TABLE public.application_record DISABLE TRIGGER preserve_history;
ALTER TABLE public.alert DISABLE TRIGGER preserve_history;
ALTER TABLE public.task_checklist DISABLE TRIGGER preserve_history;
ALTER TABLE public.tank_load DISABLE TRIGGER preserve_history;
ALTER TABLE public.plan_item DISABLE TRIGGER item_validation;
ALTER TABLE nabta_private.rpc_request DISABLE TRIGGER immutable_request;
DELETE FROM public.application_record WHERE farm_id=current_setting('nabta.reset.expected_farm_id')::bigint;
DELETE FROM public.alert WHERE farm_id=current_setting('nabta.reset.expected_farm_id')::bigint;
DELETE FROM public.task_checklist WHERE farm_id=current_setting('nabta.reset.expected_farm_id')::bigint;
DELETE FROM public.tank_load WHERE farm_id=current_setting('nabta.reset.expected_farm_id')::bigint;
DELETE FROM public.zone_reading WHERE farm_id=current_setting('nabta.reset.expected_farm_id')::bigint;
DELETE FROM public.plan_item WHERE farm_id=current_setting('nabta.reset.expected_farm_id')::bigint;
DELETE FROM public.mission WHERE farm_id=current_setting('nabta.reset.expected_farm_id')::bigint;
-- Self-referencing plan/scan parents are deleted in one statement per table.
DELETE FROM public.application_plan WHERE farm_id=current_setting('nabta.reset.expected_farm_id')::bigint;
DELETE FROM public.scan WHERE farm_id=current_setting('nabta.reset.expected_farm_id')::bigint;
DELETE FROM nabta_private.rpc_request
 WHERE farm_id=current_setting('nabta.reset.expected_farm_id')::bigint AND action=ANY(ARRAY['schedule_scan','approve_scan','reject_scan','complete_task','ready_scan','launch_scan','step_scan','create_plan','revise_plan','add_plan_item','update_plan_item','remove_plan_item','submit_plan','review_plan','approve_budget','reject_budget','create_mission','assign_items','load_tank','ready_mission','start_mission','step_mission','pause_mission','resume_mission','raise_alert','resolve_alert','finish_mission','cancel_mission','finish_plan']::text[]);
-- Restore safeguards BEFORE validation and COMMIT. PostgreSQL rolls DDL back on failure.
ALTER TABLE public.scan ENABLE TRIGGER preserve_history;
ALTER TABLE public.zone_reading ENABLE TRIGGER preserve_history;
ALTER TABLE public.application_plan ENABLE TRIGGER preserve_history;
ALTER TABLE public.mission ENABLE TRIGGER preserve_history;
ALTER TABLE public.application_record ENABLE TRIGGER preserve_history;
ALTER TABLE public.alert ENABLE TRIGGER preserve_history;
ALTER TABLE public.task_checklist ENABLE TRIGGER preserve_history;
ALTER TABLE public.tank_load ENABLE TRIGGER preserve_history;
ALTER TABLE public.plan_item ENABLE TRIGGER item_validation;
ALTER TABLE nabta_private.rpc_request ENABLE TRIGGER immutable_request;
DO $validate$
DECLARE before_state jsonb; after_state jsonb;
BEGIN
  SELECT manifest INTO STRICT before_state FROM reset_snapshot_before;
  SELECT manifest INTO STRICT after_state FROM reset_current_snapshot;
  IF jsonb_array_length(after_state->'delete_rows')<>0 THEN RAISE EXCEPTION 'Target operational rows or receipts remain. Aborting.'; END IF;
  IF before_state->'preserved' IS DISTINCT FROM after_state->'preserved' THEN
    RAISE EXCEPTION 'Preserved data, other farms, non-operational receipts or Auth accounts changed. Aborting.';
  END IF;
  IF before_state->>'schema_sha256' IS DISTINCT FROM after_state->>'schema_sha256' THEN
    RAISE EXCEPTION 'Schema, triggers, constraints, functions, RLS, policies or grants changed. Aborting.';
  END IF;
  IF before_state->>'sequences_sha256' IS DISTINCT FROM after_state->>'sequences_sha256' THEN
    RAISE EXCEPTION 'An identity sequence changed. Aborting.';
  END IF;
END $validate$;
SELECT 'VALIDATED: Delta Farm operations cleared; preserved data and safeguards unchanged' AS result,
       manifest->'farm' AS farm,manifest->'delete_counts' AS deleted_counts FROM reset_snapshot_before;
-- TEMP VIEW does not support ON COMMIT DROP; remove it explicitly.
DROP VIEW reset_current_snapshot;
COMMIT;
