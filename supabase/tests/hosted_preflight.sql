-- READ ONLY. Run as the existing project's SQL Editor postgres BEFORE Phase 6.
-- Does not grant, SET ROLE, create objects, read secrets, or change Auth/accounts.
-- PASS means catalog prerequisites exist, not that hosted execution was tested.
-- Resolve BLOCKED rows; complete MANUAL checks in Dashboard before migrations.
BEGIN TRANSACTION READ ONLY;

WITH expected(name) AS (
 VALUES ('farm'),('profiles'),('block'),('zone'),('crop'),('planting'),('crop_nutrient_target'),
 ('scan'),('zone_reading'),('product'),('application_plan'),('plan_item'),('mission'),
 ('application_record'),('alert'),('machine'),('contract'),('contract_machine'),('payment'),
 ('maintenance'),('task_checklist'),('tank_load')
), app AS (
 SELECT e.name,c.oid,c.relowner,c.relrowsecurity FROM expected e
 LEFT JOIN pg_namespace n ON n.nspname='public'
 LEFT JOIN pg_class c ON c.relnamespace=n.oid AND c.relname=e.name AND c.relkind='r'
), checks(check_name,passed,detail) AS (
 SELECT 'Migration/session identity',current_user='postgres' AND session_user='postgres',
  'Use a postgres administrative session; SET LOCAL ROLE checks use session_user privileges.'
 UNION ALL SELECT 'PostgreSQL version',current_setting('server_version_num')::integer>=150000,
  'Requires PostgreSQL 15 or later; membership SET options are inspected separately on 16+.'
 UNION ALL SELECT 'CREATE ROLE capability',(SELECT rolcreaterole OR rolsuper FROM pg_roles WHERE rolname=current_user),
  'A new nonlogin backend role is created; managed role memberships are unnecessary.'
 UNION ALL SELECT 'Backend role does not already exist',NOT EXISTS(SELECT 1 FROM pg_roles WHERE rolname='nabta_backend'),
  'These corrected migrations are intended once, before any remote Phase 6 execution.'
 UNION ALL SELECT 'Application schemas administrable',
  (SELECT count(*)=2 AND bool_and(pg_has_role(current_user,nspowner,'USAGE')
    AND has_schema_privilege(current_user,oid,'USAGE') AND has_schema_privilege(current_user,oid,'CREATE')) FROM pg_namespace WHERE nspname IN('public','nabta_private')),
  'Schema ownership (including inherited database-owner rights) is required for controlled grants/revokes.'
 UNION ALL SELECT 'All 22 application tables administrable',
  (SELECT count(*)=22 AND bool_and(oid IS NOT NULL AND pg_has_role(current_user,relowner,'USAGE')) FROM app),
  'Table ownership rights are required for ALTER/RLS/policy/column-grant and REFERENCES changes.'
 UNION ALL SELECT 'All 22 application tables have RLS',
  (SELECT count(*)=22 AND bool_and(oid IS NOT NULL AND relrowsecurity) FROM app),
  'Neither migration disables business-table RLS.'
 UNION ALL SELECT 'Private integrity functions administrable',
  EXISTS(SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname='nabta_private')
  AND NOT EXISTS(SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
   WHERE n.nspname='nabta_private' AND NOT pg_has_role(current_user,p.proowner,'USAGE')),
  'postgres must grant backend execution on existing private integrity helpers.'
 UNION ALL SELECT 'Identity sequences administrable',
  NOT EXISTS(SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
   WHERE n.nspname='public' AND c.relkind='S' AND NOT pg_has_role(current_user,c.relowner,'USAGE')),
  'Existing application identity sequences must allow administrative USAGE/SELECT grants.'
 UNION ALL SELECT 'postgres may use Auth schema',coalesce(
  (SELECT has_schema_privilege(current_user,oid,'USAGE') FROM pg_namespace WHERE nspname='auth'),false),
  'USAGE is sufficient for the postgres-owned wrapper; grant option is NOT required.'
 UNION ALL SELECT 'postgres may execute auth.uid()',EXISTS(
  SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
  WHERE n.nspname='auth' AND p.proname='uid' AND p.pronargs=0 AND p.prorettype='uuid'::regtype
   AND has_function_privilege(current_user,p.oid,'EXECUTE')),
  'Only this UUID result is delegated through the private SECURITY DEFINER wrapper.'
 UNION ALL SELECT 'Existing btree_gist extension',EXISTS(SELECT 1 FROM pg_extension WHERE extname='btree_gist'),
  'Initial schema/exclusion constraints already require this installed extension.'
 UNION ALL SELECT 'Expected API roles exist',
  (SELECT count(*)=4 FROM pg_roles WHERE rolname IN('anon','authenticated','service_role','authenticator')),
  'No API role is recreated; authenticator must retain ability to SET ROLE authenticated.'
 UNION ALL SELECT 'Administrative test role switching',
  (SELECT count(*)=3 AND bool_and(CASE WHEN current_setting('server_version_num')::integer>=160000
   THEN pg_has_role(session_user,oid,'SET') ELSE pg_has_role(session_user,oid,'MEMBER') END)
   FROM pg_roles WHERE rolname IN('anon','authenticated','service_role')),
  'Validation scripts SET LOCAL ROLE outside definer functions; do not grant managed roles to nabta_backend.'
 UNION ALL SELECT 'PostgREST authenticated role switching',
  CASE WHEN to_regrole('authenticator') IS NOT NULL AND to_regrole('authenticated') IS NOT NULL THEN
   CASE WHEN current_setting('server_version_num')::integer>=160000
    THEN pg_has_role('authenticator','authenticated','SET') ELSE pg_has_role('authenticator','authenticated','MEMBER') END
   ELSE false END,
  'The existing API authenticator must be able to switch into authenticated.'
 UNION ALL SELECT 'Private schema absent from visible API settings',
  coalesce(current_setting('pgrst.db_schemas',true),'') !~ '(^|[,\s])nabta_private([,\s]|$)'
   AND NOT EXISTS(SELECT 1 FROM pg_db_role_setting s CROSS JOIN LATERAL unnest(s.setconfig) setting
    WHERE setting LIKE 'pgrst.db_schemas=%' AND split_part(setting,'=',2) ~ '(^|[,\s])nabta_private([,\s]|$)'),
  'Visible settings are checked; Dashboard/PostgREST runtime exposure still needs manual confirmation.'
 UNION ALL SELECT 'No Phase 6 object collision',
  NOT EXISTS(SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
   WHERE (n.nspname='public' AND p.proname LIKE 'nabta_%')
    OR (n.nspname='nabta_private' AND p.proname IN('current_user_id','can_maintenance','require_actor')))
  AND to_regclass('nabta_private.rpc_request') IS NULL
  AND NOT EXISTS(SELECT 1 FROM pg_attribute a JOIN pg_class c ON c.oid=a.attrelid JOIN pg_namespace n ON n.oid=c.relnamespace
   WHERE n.nspname='public' AND c.relname='scan' AND a.attname IN('rejected_by','rejected_at','rejection_note') AND NOT a.attisdropped),
  'Unexpected existing objects require review of migration history, never DROP/reset.'
)
SELECT check_name,CASE WHEN passed IS TRUE THEN 'PASS' ELSE 'BLOCKED' END AS result,detail
FROM checks
UNION ALL SELECT 'Hosted configuration and execution','MANUAL',
 'Confirm Data API enabled, public exposed, nabta_private unexposed and automatic unrestricted API grants disabled. Catalog checks cannot prove hosted DDL/runtime success.'
ORDER BY check_name;

-- Read-only membership diagnostics. SET ROLE is deliberately not executed here.
SELECT r.rolname,r.rolsuper,r.rolcreaterole,r.rolinherit,r.rolbypassrls,
 pg_has_role(session_user,r.oid,'MEMBER') AS session_is_member,
 CASE WHEN current_setting('server_version_num')::integer>=160000
  THEN pg_has_role(session_user,r.oid,'SET') ELSE pg_has_role(session_user,r.oid,'MEMBER') END AS session_may_set_role
FROM pg_roles r WHERE r.rolname IN('postgres','anon','authenticated','service_role','supabase_admin','supabase_auth_admin','nabta_backend')
ORDER BY r.rolname;

-- False grant-option values here are normal on hosted Supabase. Do not fix them.
SELECT n.nspname,pg_get_userbyid(n.nspowner) AS owner,
 has_schema_privilege(current_user,n.oid,'USAGE') AS postgres_usage,
 has_schema_privilege(current_user,n.oid,'USAGE WITH GRANT OPTION') AS postgres_may_delegate_usage
FROM pg_namespace n WHERE n.nspname IN('auth','public','nabta_private') ORDER BY n.nspname;

-- Report only schema-exposure settings, never arbitrary configuration/secrets.
SELECT 'current SQL session (may differ from PostgREST)' AS source,
 current_setting('pgrst.db_schemas',true) AS exposed_schema_setting
UNION ALL
SELECT 'stored database='||s.setdatabase||' role='||s.setrole,setting
FROM pg_db_role_setting s CROSS JOIN LATERAL unnest(s.setconfig) setting
WHERE setting LIKE 'pgrst.db_schemas=%';

-- These queries assume the initial schema exists, as checked above. Counts only.
SELECT 'Positive generated item quantities' AS check_name,
 CASE WHEN count(*)=0 THEN 'PASS' ELSE 'BLOCKED' END AS result,count(*) AS invalid_rows
FROM public.plan_item WHERE planned_quantity_kg<=0
UNION ALL
SELECT 'Unique unresolved mission/type/zone alerts',CASE WHEN count(*)=0 THEN 'PASS' ELSE 'BLOCKED' END,count(*)
FROM (SELECT 1 FROM public.alert WHERE status IN('open','acknowledged')
 GROUP BY mission_id,alert_type,coalesce(zone_id,0) HAVING count(*)>1) duplicates;

SELECT role,count(*) AS active_profile_count FROM public.profiles WHERE is_active GROUP BY role ORDER BY role;
ROLLBACK;
