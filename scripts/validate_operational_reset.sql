-- ONE-TIME ADMINISTRATIVE DEMONSTRATION MAINTENANCE; NOT A MIGRATION OR RPC.
-- Read docs/Operational-reset-guide.md first. No automatic remote execution.
-- Never run via the application, a publishable key, or a service-role API key.
-- READ ONLY. Run immediately after reset, BEFORE signing in or creating new test data.
-- Copy these FOUR values from the pre-reset JSON backup (NOT from a new preview).
BEGIN TRANSACTION ISOLATION LEVEL REPEATABLE READ READ ONLY;
SET LOCAL row_security=off;
SET LOCAL search_path=pg_catalog,public;
SET LOCAL timezone='UTC';
SET LOCAL datestyle='ISO, YMD';
SET LOCAL statement_timeout='120s';
SET LOCAL nabta.reset.expected_farm_id='0';
SET LOCAL nabta.reset.expected_preserved_sha256='REPLACE_FROM_VERIFIED_BACKUP';
SET LOCAL nabta.reset.expected_schema_sha256='REPLACE_FROM_VERIFIED_BACKUP';
SET LOCAL nabta.reset.expected_sequences_sha256='REPLACE_FROM_VERIFIED_BACKUP';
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
-- Use a read-only cursor so DO can validate the same SELECT without creating objects.
DECLARE reset_validation NO SCROLL CURSOR FOR WITH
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
DO $validate$
DECLARE m jsonb; validation_cursor refcursor:='reset_validation';
BEGIN
  FETCH validation_cursor INTO m;
  IF (m->'farm'->>'farm_id')::bigint<>current_setting('nabta.reset.expected_farm_id')::bigint OR
     jsonb_array_length(m->'delete_rows')<>0 THEN RAISE EXCEPTION 'Wrong farm or operational records remain.'; END IF;
  IF m->>'preserved_sha256' IS DISTINCT FROM current_setting('nabta.reset.expected_preserved_sha256') OR
     m->>'schema_sha256' IS DISTINCT FROM current_setting('nabta.reset.expected_schema_sha256') OR
     m->>'sequences_sha256' IS DISTINCT FROM current_setting('nabta.reset.expected_sequences_sha256') THEN
    RAISE EXCEPTION 'Preserved data, safeguards or sequences differ from the pre-reset backup.';
  END IF;
END $validate$;
CLOSE reset_validation;
SELECT 'PASS: zero Delta operational rows/receipts; preserved rows, Auth accounts, schema and sequences match backup' AS result;
ROLLBACK;
