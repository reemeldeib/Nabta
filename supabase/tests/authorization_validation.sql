-- Phase 6 SQL-role/JWT-claim simulation, not a live Supabase Auth/API test.
-- Run as SQL Editor owner AFTER authorization migration and existing demo seeds.
-- Does not create/change Auth accounts. All profile/fixture changes ROLLBACK.
BEGIN;
CREATE TEMP TABLE auth_results(test_name text,result text) ON COMMIT DROP;
CREATE FUNCTION pg_temp.ok(label text,passed boolean) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
 IF passed IS DISTINCT FROM true THEN RAISE EXCEPTION 'FAILED: %',label; END IF;
 INSERT INTO auth_results VALUES(label,'PASS');
END $$;
CREATE FUNCTION pg_temp.denied(label text,statement text,expected text DEFAULT '42501') RETURNS void LANGUAGE plpgsql AS $$
DECLARE actual text;
BEGIN
 BEGIN EXECUTE statement;
 EXCEPTION WHEN OTHERS THEN
  GET STACKED DIAGNOSTICS actual=RETURNED_SQLSTATE;
  IF actual<>expected THEN RAISE EXCEPTION 'FAILED %: expected %, got % (%)',label,expected,actual,SQLERRM; END IF;
  INSERT INTO auth_results VALUES(label,'PASS'); RETURN;
 END;
 RAISE EXCEPTION 'FAILED: % unexpectedly succeeded',label;
END $$;
DO $test$
DECLARE t text; a text; r text; f bigint; other_f bigint; owner_id uuid; manager_id uuid; operator_id uuid; executor_id uuid;
  count_seen bigint; response jsonb; fn record; who uuid; identity_seen uuid;
  shared_machine bigint; own_contract bigint; foreign_contract bigint;
  own_service bigint; foreign_service bigint; unowned_service bigint;
BEGIN
 PERFORM pg_temp.ok('All 22 application tables retain RLS',(SELECT count(*)=22 AND bool_and(relrowsecurity)
  FROM pg_class WHERE relnamespace='public'::regnamespace AND relkind='r'));
 PERFORM pg_temp.ok('Dedicated API role cannot log in or bypass RLS',
  (SELECT NOT rolcanlogin AND NOT rolbypassrls AND NOT rolsuper AND NOT rolinherit FROM pg_roles WHERE rolname='nabta_backend'));
 FOR r IN SELECT rolname FROM pg_roles WHERE rolname IN('authenticated','supabase_admin','supabase_auth_admin') LOOP
  PERFORM pg_temp.ok('Backend has no managed/client role membership: '||r,NOT pg_has_role('nabta_backend',r,'MEMBER'));
 END LOOP;
 PERFORM pg_temp.ok('Identity wrapper is narrow, postgres-owned, stable and pinned',EXISTS(
  SELECT 1 FROM pg_proc p JOIN pg_roles r ON r.oid=p.proowner
  WHERE p.oid='nabta_private.current_user_id()'::regprocedure AND r.rolname='postgres' AND p.prosecdef
   AND p.provolatile='s' AND p.prorettype='uuid'::regtype AND p.pronargs=0
   AND p.proconfig @> ARRAY['search_path=pg_catalog'] AND p.prosrc ~ '^\s*SELECT auth\.uid\(\)\s*$'));
 PERFORM pg_temp.ok('Backend may execute identity wrapper',has_function_privilege('nabta_backend','nabta_private.current_user_id()','EXECUTE'));
 PERFORM pg_temp.ok('Identity wrapper has no PUBLIC EXECUTE',NOT EXISTS(
  SELECT 1 FROM pg_proc p CROSS JOIN LATERAL aclexplode(coalesce(p.proacl,acldefault('f',p.proowner))) a
  WHERE p.oid='nabta_private.current_user_id()'::regprocedure AND a.grantee=0 AND a.privilege_type='EXECUTE'));
 PERFORM pg_temp.ok('Only postgres owner and backend may execute identity wrapper',NOT EXISTS(
  SELECT 1 FROM pg_proc p CROSS JOIN LATERAL aclexplode(coalesce(p.proacl,acldefault('f',p.proowner))) a
  WHERE p.oid='nabta_private.current_user_id()'::regprocedure AND a.privilege_type='EXECUTE'
   AND a.grantee NOT IN(p.proowner,(SELECT oid FROM pg_roles WHERE rolname='nabta_backend'))));
 PERFORM pg_temp.ok('Backend functions do not directly reference managed Auth identity',NOT EXISTS(
  SELECT 1 FROM pg_proc p JOIN pg_roles r ON r.oid=p.proowner
  WHERE r.rolname='nabta_backend' AND position('auth.uid(' IN p.prosrc)>0));
 FOREACH r IN ARRAY ARRAY['anon','authenticated','service_role'] LOOP
  PERFORM pg_temp.ok('Identity wrapper EXECUTE denied to '||r,NOT has_function_privilege(r,'nabta_private.current_user_id()','EXECUTE'));
  PERFORM pg_temp.denied('Direct identity wrapper call denied to '||r,format('SET LOCAL ROLE %I; SELECT nabta_private.current_user_id()',r));
 END LOOP;
 PERFORM pg_temp.ok('Authenticated is not backend role member',NOT pg_has_role('authenticated','nabta_backend','MEMBER'));
 PERFORM pg_temp.ok('Anon is not backend role member',NOT pg_has_role('anon','nabta_backend','MEMBER'));
 PERFORM pg_temp.ok('Authenticated cannot create public objects',NOT has_schema_privilege('authenticated','public','CREATE'));
 PERFORM pg_temp.ok('Anon cannot create public objects',NOT has_schema_privilege('anon','public','CREATE'));
 FOR fn IN SELECT p.oid,p.proname,p.prosecdef,p.proconfig,r.rolname FROM pg_proc p JOIN pg_roles r ON r.oid=p.proowner
   WHERE p.pronamespace='public'::regnamespace AND p.proname LIKE 'nabta_%' LOOP
  PERFORM pg_temp.ok(fn.proname||': restricted definer owner',fn.prosecdef AND fn.rolname='nabta_backend' AND fn.proconfig @> ARRAY['search_path=pg_catalog']);
  PERFORM pg_temp.ok(fn.proname||': authenticated execute',has_function_privilege('authenticated',fn.oid,'EXECUTE'));
  PERFORM pg_temp.ok(fn.proname||': anon denied',NOT has_function_privilege('anon',fn.oid,'EXECUTE'));
  PERFORM pg_temp.ok(fn.proname||': service role denied',NOT has_function_privilege('service_role',fn.oid,'EXECUTE'));
  PERFORM pg_temp.ok(fn.proname||': PUBLIC execute absent',NOT EXISTS(SELECT 1 FROM aclexplode(coalesce((SELECT proacl FROM pg_proc WHERE oid=fn.oid),acldefault('f',(SELECT proowner FROM pg_proc WHERE oid=fn.oid)))) WHERE grantee=0 AND privilege_type='EXECUTE'));
 END LOOP;
 FOR fn IN SELECT oid,proname FROM pg_proc WHERE pronamespace='nabta_private'::regnamespace
   AND proname NOT IN('in_farm','has_profile','can_scan','can_mission','can_plan','can_zone','can_machine','can_maintenance') LOOP
  PERFORM pg_temp.ok(fn.proname||': unsafe private helper denied',NOT has_function_privilege('authenticated',fn.oid,'EXECUTE'));
 END LOOP;
 FOR t IN SELECT relname FROM pg_class WHERE relnamespace='public'::regnamespace AND relkind='r' LOOP
  FOREACH r IN ARRAY ARRAY['anon','authenticated','service_role'] LOOP
   FOREACH a IN ARRAY ARRAY['INSERT','UPDATE','DELETE','TRUNCATE','REFERENCES','TRIGGER'] LOOP
    PERFORM pg_temp.ok(t||': no direct '||r||' '||a,NOT has_table_privilege(r,'public.'||t,a));
   END LOOP;
  END LOOP;
  PERFORM pg_temp.ok(t||': no anonymous read',NOT has_any_column_privilege('anon','public.'||t,'SELECT'));
 END LOOP;
 PERFORM pg_temp.ok('Machine purchase cost never exposed through table grant',NOT has_column_privilege('authenticated','public.machine','purchase_cost','SELECT'));
 PERFORM pg_temp.ok('Plan budgets not exposed through table grant',NOT has_column_privilege('authenticated','public.application_plan','estimated_cost','SELECT'));
 PERFORM pg_temp.ok('Prices not exposed through table grant',NOT has_column_privilege('authenticated','public.product','unit_price','SELECT'));
 PERFORM pg_temp.ok('Original integrity functions remain denied',NOT has_function_privilege('authenticated','nabta_private.actor_matches(uuid,bigint,text)','EXECUTE'));
 PERFORM pg_temp.denied('Anonymous context RPC blocked','SET LOCAL ROLE anon; SELECT public.nabta_context()');
 PERFORM set_config('request.jwt.claim.sub','',true);
 PERFORM set_config('request.jwt.claims','{}',true);
 PERFORM pg_temp.denied('Missing user rejected','SET LOCAL ROLE authenticated; SELECT public.nabta_context()','28000');
 SELECT farm_id INTO STRICT f FROM public.farm WHERE demo_key='delta-farm-phase4';
 SELECT user_id INTO owner_id FROM public.profiles WHERE farm_id=f AND role='owner' LIMIT 1;
 SELECT user_id INTO manager_id FROM public.profiles WHERE farm_id=f AND role='manager' LIMIT 1;
 SELECT user_id INTO operator_id FROM public.profiles WHERE farm_id=f AND role='operator' LIMIT 1;
 SELECT user_id INTO executor_id FROM public.profiles WHERE farm_id=f AND role='executor' LIMIT 1;
 IF num_nonnulls(owner_id,manager_id,operator_id,executor_id)<>4 THEN
  INSERT INTO auth_results VALUES('Role/farm behavior','SKIPPED: authenticated demo profiles required'); RETURN;
 END IF;
 INSERT INTO public.farm(farm_name,location,total_feddans,segment,soil_type,irrigation_method)
  VALUES('__auth_other_farm','synthetic',5,'medium','sandy','drip') RETURNING farm_id INTO other_f;
 INSERT INTO public.block(farm_id,block_code,area_feddans) VALUES(other_f,'OTHER',5);
 INSERT INTO public.contract(farm_id,contract_type,start_date,end_date,term_months,monthly_service_fee,status)
  VALUES(other_f,'support_plan','2026-01-01','2026-12-31',12,10000,'active');
 -- A company-owned machine served this farm, then another farm. A shared machine
 -- lookup must not expose the other contract's maintenance or unowned service.
 INSERT INTO public.machine(machine_type,model,serial_no,purchase_cost,purchase_date,is_demo,status)
  VALUES('drone','Shared historical test','__AUTH_SHARED',1,'2020-01-01',true,'available') RETURNING machine_id INTO shared_machine;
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
 FOREACH who IN ARRAY ARRAY[owner_id,manager_id,operator_id] LOOP
  PERFORM set_config('request.jwt.claim.sub',who::text,true);
  SELECT role INTO r FROM public.profiles WHERE user_id=who;
  SET LOCAL ROLE authenticated;
  SELECT count(*) INTO count_seen FROM public.maintenance WHERE maintenance_id IN(own_service,foreign_service,unowned_service);
  RESET ROLE;
  PERFORM pg_temp.ok(r||': historical machine assignments do not leak maintenance',count_seen=1);
  SET LOCAL ROLE authenticated;
  SELECT count(*) INTO count_seen FROM public.maintenance WHERE maintenance_id=own_service;
  RESET ROLE;
  PERFORM pg_temp.ok(r||': own historical maintenance remains visible',count_seen=1);
 END LOOP;
 PERFORM set_config('request.jwt.claim.sub',owner_id::text,true);
 PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',owner_id,'role','authenticated')::text,true);
 SET LOCAL ROLE nabta_backend;
 SELECT nabta_private.current_user_id() INTO identity_seen;
 RESET ROLE;
 PERFORM pg_temp.ok('Backend identity bridge returns actual request user only',identity_seen=owner_id);
 SET LOCAL ROLE authenticated;
 SELECT count(*) INTO count_seen FROM public.farm WHERE farm_id=other_f;
 RESET ROLE; PERFORM pg_temp.ok('Owner cannot read another farm',count_seen=0);
 SET LOCAL ROLE authenticated;
 SELECT count(*) INTO count_seen FROM public.contract;
 SELECT public.nabta_context() INTO response;
 RESET ROLE;
 PERFORM pg_temp.ok('Owner sees own contracts only',count_seen=(SELECT count(*) FROM public.contract WHERE farm_id=f));
 PERFORM pg_temp.ok('Context binds actual Owner profile',(response->'profile'->>'user_id')::uuid=owner_id AND response->'profile'->>'role'='owner');
 PERFORM pg_temp.denied('Owner cannot directly change profile role','SET LOCAL ROLE authenticated; UPDATE public.profiles SET role=''owner''');
 PERFORM pg_temp.denied('Owner cannot directly change farm membership','SET LOCAL ROLE authenticated; UPDATE public.profiles SET farm_id=NULL');
 PERFORM pg_temp.denied('Owner cannot directly insert farm','SET LOCAL ROLE authenticated; INSERT INTO public.farm(farm_name) VALUES(''bypass'')');
 PERFORM pg_temp.denied('Owner cannot SELECT machine costs','SET LOCAL ROLE authenticated; SELECT purchase_cost FROM public.machine');
 PERFORM set_config('request.jwt.claim.sub',manager_id::text,true);
 PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',manager_id,'role','owner')::text,true);
 SET LOCAL ROLE authenticated;
 SELECT public.nabta_context() INTO response;
 SELECT count(*) INTO count_seen FROM public.contract;
 RESET ROLE;
 PERFORM pg_temp.ok('Forged role claim cannot change trusted Manager role',response->'profile'->>'role'='manager');
 PERFORM pg_temp.ok('Manager cannot read contracts',count_seen=0);
 SET LOCAL ROLE authenticated; SELECT count(*) INTO count_seen FROM public.payment; RESET ROLE;
 PERFORM pg_temp.ok('Manager cannot read payments',count_seen=0);
 PERFORM set_config('request.jwt.claim.sub',operator_id::text,true);
 SET LOCAL ROLE authenticated; SELECT count(*) INTO count_seen FROM public.block WHERE farm_id=other_f; RESET ROLE;
 PERFORM pg_temp.ok('Operator cannot read another farm layout',count_seen=0);
 SET LOCAL ROLE authenticated; SELECT count(*) INTO count_seen FROM public.contract; RESET ROLE;
 PERFORM pg_temp.ok('Operator cannot read contract finance',count_seen=0);
 PERFORM pg_temp.denied('Operator cannot directly approve plan','SET LOCAL ROLE authenticated; UPDATE public.application_plan SET status=''approved''');
 PERFORM pg_temp.denied('Operator cannot directly insert readings','SET LOCAL ROLE authenticated; INSERT INTO public.zone_reading(farm_id) VALUES(1)');
 UPDATE public.profiles SET is_active=false WHERE user_id=operator_id;
 SET LOCAL ROLE authenticated; SELECT count(*) INTO count_seen FROM public.farm; RESET ROLE;
 PERFORM pg_temp.ok('Inactive profile reads no farm',count_seen=0);
 PERFORM pg_temp.denied('Inactive profile cannot call context','SET LOCAL ROLE authenticated; SELECT public.nabta_context()');
 UPDATE public.profiles SET is_active=true WHERE user_id=operator_id;
 PERFORM set_config('request.jwt.claim.sub',executor_id::text,true);
 SET LOCAL ROLE authenticated; SELECT count(*) INTO count_seen FROM public.mission; RESET ROLE;
 PERFORM pg_temp.ok('Executor sees only assigned missions',count_seen=(SELECT count(*) FROM public.mission WHERE farm_id=f AND mission.executor_id=auth.uid()));
 SET LOCAL ROLE authenticated; SELECT count(*) INTO count_seen FROM public.zone_reading; RESET ROLE;
 PERFORM pg_temp.ok('Executor cannot read nutrient map',count_seen=0);
 SET LOCAL ROLE authenticated; SELECT count(*) INTO count_seen FROM public.contract; RESET ROLE;
 PERFORM pg_temp.ok('Executor cannot read finance',count_seen=0);
 SET LOCAL ROLE authenticated; SELECT count(*) INTO count_seen FROM public.maintenance; RESET ROLE;
 PERFORM pg_temp.ok('Executor cannot read maintenance',count_seen=0);
 PERFORM pg_temp.denied('Executor cannot directly create events','SET LOCAL ROLE authenticated; INSERT INTO public.application_record(mission_id) VALUES(1)');
 -- Trusted test fixture role change only; existing Auth user and history remain.
 UPDATE public.profiles SET role='executor' WHERE user_id=manager_id;
 PERFORM set_config('request.jwt.claim.sub',manager_id::text,true);
 SET LOCAL ROLE authenticated; SELECT count(*) INTO count_seen FROM public.mission; RESET ROLE;
 PERFORM pg_temp.ok('Unassigned Executor sees no missions',count_seen=0);
 SET LOCAL ROLE authenticated; SELECT count(*) INTO count_seen FROM public.scan; RESET ROLE;
 PERFORM pg_temp.ok('Unassigned Executor sees no scans',count_seen=0);
 SET LOCAL ROLE authenticated; SELECT count(*) INTO count_seen FROM public.plan_item; RESET ROLE;
 PERFORM pg_temp.ok('Unassigned Executor sees no plan items',count_seen=0);
END $test$;
SELECT test_name,result FROM auth_results ORDER BY test_name;
SELECT result,count(*) AS assertions FROM auth_results GROUP BY result;
ROLLBACK;
