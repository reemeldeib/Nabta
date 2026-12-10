-- Run as SQL Editor owner AFTER migration and seed.sql. No remote execution by agent.
-- Auth-dependent tests run only after seed_authenticated_demo.sql; their absence is
-- explicitly reported as SKIPPED, never PASS. All fixture changes roll back.
-- Identity sequences may advance despite rollback; gaps are normal PostgreSQL behavior.
BEGIN;
SET LOCAL lock_timeout = '5s';
CREATE TEMP TABLE validation_results(test_name text, result text) ON COMMIT DROP;
CREATE FUNCTION pg_temp.assert_true(label text, passed boolean) RETURNS void
LANGUAGE plpgsql AS $test$
BEGIN
  IF passed IS DISTINCT FROM true THEN RAISE EXCEPTION 'FAILED: %',label; END IF;
  INSERT INTO validation_results VALUES(label,'PASS');
END $test$;
CREATE FUNCTION pg_temp.expect_error(label text, statement text, expected_state text) RETURNS void
LANGUAGE plpgsql AS $test$
DECLARE actual_state text;
BEGIN
  BEGIN
    EXECUTE statement;
  EXCEPTION WHEN OTHERS THEN
    GET STACKED DIAGNOSTICS actual_state = RETURNED_SQLSTATE;
    IF actual_state <> expected_state THEN RAISE EXCEPTION 'FAILED %: expected %, got % (%)',label,expected_state,actual_state,SQLERRM; END IF;
    INSERT INTO validation_results VALUES(label,'PASS'); RETURN;
  END;
  RAISE EXCEPTION 'FAILED %: invalid operation unexpectedly succeeded',label;
END $test$;

DO $catalog$
DECLARE names text[] := ARRAY['farm','profiles','block','zone','crop','planting','crop_nutrient_target','scan','zone_reading','product','application_plan','plan_item','mission','application_record','alert','machine','contract','contract_machine','payment','maintenance','task_checklist','tank_load'];
  t text; r text; privilege text; f bigint; other_f bigint; b bigint; z bigint; equipment bigint;
  c bigint; p bigint; targets integer;
BEGIN
  PERFORM pg_temp.assert_true('Exactly 22 expected application tables',
    (SELECT count(*)=22 FROM pg_class cl JOIN pg_namespace n ON n.oid=cl.relnamespace WHERE n.nspname='public' AND cl.relkind='r' AND cl.relname=ANY(names)));
  PERFORM pg_temp.assert_true('No unexpected public application tables in clean schema',
    NOT EXISTS(SELECT 1 FROM pg_class cl JOIN pg_namespace n ON n.oid=cl.relnamespace WHERE n.nspname='public' AND cl.relkind='r' AND NOT cl.relname=ANY(names)));
  FOREACH t IN ARRAY names LOOP
    PERFORM pg_temp.assert_true(t || ': primary key exists', EXISTS(SELECT 1 FROM pg_constraint WHERE conrelid=format('public.%I',t)::regclass AND contype='p'));
    PERFORM pg_temp.assert_true(t || ': RLS enabled', (SELECT relrowsecurity FROM pg_class WHERE oid=format('public.%I',t)::regclass));
    FOREACH r IN ARRAY ARRAY['anon','authenticated','service_role'] LOOP
      FOREACH privilege IN ARRAY ARRAY['SELECT','INSERT','UPDATE','DELETE','TRUNCATE','REFERENCES','TRIGGER'] LOOP
        PERFORM pg_temp.assert_true(t || ': no ' || r || ' ' || privilege,
          NOT has_table_privilege(r,format('public.%I',t),privilege));
      END LOOP;
    END LOOP;
  END LOOP;
  PERFORM pg_temp.assert_true('No application RLS policies opened in Phase 4',
    NOT EXISTS(SELECT 1 FROM pg_policies WHERE schemaname='public' AND tablename=ANY(names)));
  PERFORM pg_temp.assert_true('All application FKs preserve parent history',
    NOT EXISTS(SELECT 1 FROM pg_constraint co JOIN pg_class cl ON cl.oid=co.conrelid
      WHERE cl.relnamespace='public'::regnamespace AND cl.relname=ANY(names) AND co.contype='f' AND co.confdeltype<>'r'));
  PERFORM pg_temp.assert_true('Composite contract-machine primary key',
    (SELECT array_length(conkey,1)=2 FROM pg_constraint WHERE conrelid='public.contract_machine'::regclass AND contype='p'));
  PERFORM pg_temp.assert_true('Expected 51 foreign-key constraints',
    (SELECT count(*)=51 FROM pg_constraint co JOIN pg_class cl ON cl.oid=co.conrelid
      WHERE cl.relnamespace='public'::regnamespace AND cl.relname=ANY(names) AND co.contype='f'));
  PERFORM pg_temp.assert_true('Private functions use invoker security and pinned path',
    NOT EXISTS(SELECT 1 FROM pg_proc WHERE pronamespace='nabta_private'::regnamespace AND (prosecdef OR NOT coalesce(proconfig @> ARRAY['search_path=pg_catalog'],false))));
  FOREACH r IN ARRAY ARRAY['anon','authenticated','service_role'] LOOP
    PERFORM pg_temp.assert_true('Private schema denied to '||r,NOT has_schema_privilege(r,'nabta_private','USAGE'));
    PERFORM pg_temp.assert_true('Private functions denied to '||r,
      NOT EXISTS(SELECT 1 FROM pg_proc WHERE pronamespace='nabta_private'::regnamespace AND has_function_privilege(r,oid,'EXECUTE')));
    PERFORM pg_temp.assert_true('Identity sequence access denied to '||r,
      NOT EXISTS(SELECT 1 FROM pg_class seq JOIN pg_namespace n ON n.oid=seq.relnamespace
        WHERE n.nspname='public' AND seq.relkind='S' AND
        (has_sequence_privilege(r,seq.oid,'USAGE') OR has_sequence_privilege(r,seq.oid,'SELECT') OR has_sequence_privilege(r,seq.oid,'UPDATE'))));
    PERFORM pg_temp.expect_error('Direct farm SELECT denied to '||r,
      format('SET LOCAL ROLE %I; SELECT * FROM public.farm',r),'42501');
    PERFORM pg_temp.expect_error('Direct profile privilege escalation denied to '||r,
      format('SET LOCAL ROLE %I; UPDATE public.profiles SET role=''owner''',r),'42501');
  END LOOP;
  SELECT farm_id INTO STRICT f FROM public.farm WHERE demo_key='delta-farm-phase4';
  PERFORM pg_temp.assert_true('Demo layout 6 blocks / 24 zones / exact 1000 feddans',
    (SELECT count(*)=6 AND sum(area_feddans)=1000 FROM public.block WHERE farm_id=f)
    AND (SELECT count(*)=24 AND sum(area_feddans)=1000 FROM public.zone WHERE farm_id=f));
  PERFORM pg_temp.assert_true('Every demo block equals its zone area',NOT EXISTS(
    SELECT 1 FROM public.block bl WHERE bl.farm_id=f AND bl.area_feddans<>(SELECT sum(zn.area_feddans) FROM public.zone zn WHERE zn.block_id=bl.block_id)));
  PERFORM pg_temp.assert_true('Demo crop targets exactly 99', (SELECT count(*)=99 FROM public.crop_nutrient_target));
  PERFORM pg_temp.assert_true('All demo product regulatory flags remain unverified',NOT EXISTS(SELECT 1 FROM public.product WHERE ministry_approved));
  SELECT block_id INTO b FROM public.block WHERE farm_id=f AND block_code='A';
  SELECT zone_id INTO z FROM public.zone WHERE block_id=b ORDER BY zone_code LIMIT 1;
  PERFORM pg_temp.expect_error('Negative farm area', $$INSERT INTO public.farm(farm_name,location,total_feddans,segment,soil_type,irrigation_method) VALUES ('invalid','demo',-1,'medium','sandy','drip')$$,'23514');
  PERFORM pg_temp.expect_error('Unknown status/segment', $$INSERT INTO public.farm(farm_name,location,total_feddans,segment,soil_type,irrigation_method) VALUES ('invalid','demo',1,'invalid','sandy','drip')$$,'23514');
  PERFORM pg_temp.expect_error('Negative product price', $$INSERT INTO public.product(product_name,nutrient,max_rate_kg_per_feddan,unit_price) VALUES ('invalid','N',60,-1)$$,'23514');
  PERFORM pg_temp.expect_error('NaN product price', $$INSERT INTO public.product(product_name,nutrient,max_rate_kg_per_feddan,unit_price) VALUES ('invalid','N',60,'NaN')$$,'23514');
  -- A separate partly configured layout permits uniqueness tests without area conflicts.
  INSERT INTO public.farm(farm_name,location,total_feddans,segment,soil_type,irrigation_method)
    VALUES('__validation_farm','synthetic',10,'large','sandy','drip') RETURNING farm_id INTO other_f;
  INSERT INTO public.block(farm_id,block_code,area_feddans) VALUES(other_f,'X',5) RETURNING block_id INTO b;
  INSERT INTO public.zone(block_id,farm_id,zone_code,area_feddans) VALUES(b,other_f,'X1',1) RETURNING zone_id INTO z;
  PERFORM pg_temp.expect_error('Duplicate block code within farm',format('INSERT INTO public.block(farm_id,block_code,area_feddans) VALUES (%s,''X'',1)',other_f),'23505');
  PERFORM pg_temp.expect_error('Duplicate zone code within block',format('INSERT INTO public.zone(block_id,farm_id,zone_code,area_feddans) VALUES (%s,%s,''X1'',1)',b,other_f),'23505');
  PERFORM pg_temp.expect_error('Zone areas cannot exceed block',format('INSERT INTO public.zone(block_id,farm_id,zone_code,area_feddans) VALUES (%s,%s,''X2'',5)',b,other_f),'23514');
  PERFORM pg_temp.expect_error('Block areas cannot exceed farm',format('INSERT INTO public.block(farm_id,block_code,area_feddans) VALUES (%s,''Y'',6)',other_f),'23514');
  PERFORM pg_temp.expect_error('Cannot shrink farm below children',format('UPDATE public.farm SET total_feddans=1 WHERE farm_id=%s',other_f),'23514');
  PERFORM pg_temp.expect_error('Invalid foreign key', $$INSERT INTO public.block(farm_id,block_code,area_feddans) VALUES(-987654321,'invalid',1)$$,'23503');
  PERFORM pg_temp.expect_error('Cross-farm block/zone reference',format('INSERT INTO public.zone(block_id,farm_id,zone_code,area_feddans) VALUES (%s,%s,''wrongfarm'',1)',b,f),'23503');
  SELECT machine_id INTO equipment FROM public.machine WHERE serial_no='DEMO-ROBOT-001';
  INSERT INTO public.contract(farm_id,contract_type,start_date,end_date,term_months,status)
    VALUES(other_f,'operating_lease','2026-12-01','2029-11-30',36,'active') RETURNING contract_id INTO c;
  PERFORM pg_temp.expect_error('Overlapping equipment assignments',format('INSERT INTO public.contract_machine(contract_id,machine_id,monthly_rate,start_date,end_date,assignment_status) VALUES (%s,%s,30000,''2027-01-01'',''2027-12-31'',''active'')',c,equipment),'23P01');
  PERFORM pg_temp.expect_error('Support contract cannot allocate equipment',format('INSERT INTO public.contract_machine(contract_id,machine_id,monthly_rate,start_date,end_date) SELECT contract_id,%s,0,start_date,end_date FROM public.contract WHERE farm_id=%s AND contract_type=''support_plan''',equipment,f),'23514');
  PERFORM pg_temp.expect_error('History delete blocked',format('DELETE FROM public.zone WHERE zone_id=%s',z),'23514');
  PERFORM pg_temp.expect_error('History truncate blocked','TRUNCATE public.application_record','23514');
END $catalog$;

DO $operations$
DECLARE f bigint; owner_user uuid; manager_user uuid; operator_user uuid; executor_user uuid;
  source_scan bigint; pending_scan bigint; draft bigint; approved_plan bigint; item bigint; item2 bigint;
  job bigint; z bigint; z2 bigint; cross_zone bigint; incident bigint;
  nitrogen bigint; target bigint; planting bigint; drone bigint; robot bigint; actual numeric;
BEGIN
  SELECT farm_id INTO STRICT f FROM public.farm WHERE demo_key='delta-farm-phase4';
  SELECT user_id INTO owner_user FROM public.profiles WHERE farm_id=f AND role='owner' LIMIT 1;
  SELECT user_id INTO manager_user FROM public.profiles WHERE farm_id=f AND role='manager' LIMIT 1;
  SELECT user_id INTO operator_user FROM public.profiles WHERE farm_id=f AND role='operator' LIMIT 1;
  SELECT user_id INTO executor_user FROM public.profiles WHERE farm_id=f AND role='executor' LIMIT 1;
  SELECT scan_id INTO source_scan FROM public.scan WHERE farm_id=f AND status='completed' AND scan_type='initial' LIMIT 1;
  IF num_nonnulls(owner_user,manager_user,operator_user,executor_user,source_scan) <> 5 THEN
    INSERT INTO validation_results VALUES('Authenticated workflow and integrity cases','SKIPPED: create real Auth accounts and run authenticated seed first'); RETURN;
  END IF;
  SELECT machine_id INTO drone FROM public.machine WHERE serial_no='DEMO-DRONE-001';
  SELECT machine_id INTO robot FROM public.machine WHERE serial_no='DEMO-ROBOT-002';
  SELECT product_id INTO nitrogen FROM public.product WHERE nutrient='N';
  SELECT zn.zone_id,pl.planting_id,nt.target_id INTO z,planting,target
    FROM public.zone zn JOIN public.planting pl USING(block_id) JOIN public.crop_nutrient_target nt
      ON nt.crop_id=pl.crop_id AND nt.product_id=nitrogen AND nt.growth_stage=pl.growth_stage
    WHERE zn.farm_id=f AND zn.zone_code='B1';
  SELECT zone_id INTO z2 FROM public.zone WHERE farm_id=f AND zone_code='B2';
  PERFORM pg_temp.expect_error('Scan cannot use robot',format('INSERT INTO public.scan(farm_id,drone_id,planned_by,scheduled_at) VALUES (%s,%s,%L,''2026-12-10 06:00+02'')',f,robot,operator_user),'23514');
  INSERT INTO public.scan(farm_id,drone_id,planned_by,scheduled_at)
    VALUES(f,drone,operator_user,'2026-12-10 06:00+02') RETURNING scan_id INTO pending_scan;
  PERFORM pg_temp.expect_error('Cannot launch unapproved scan',format('UPDATE public.scan SET status=''in_progress'',flown_at=''2026-12-10 06:00+02'' WHERE scan_id=%s',pending_scan),'23514');
  PERFORM pg_temp.expect_error('Operator cannot be recorded as approving Owner',format('UPDATE public.scan SET status=''scheduled'',approved_by=%L,approved_at=''2026-12-09 18:00+02'' WHERE scan_id=%s',operator_user,pending_scan),'23514');
  UPDATE public.scan SET status='scheduled',approved_by=owner_user,approved_at='2026-12-09 18:00+02' WHERE scan_id=pending_scan;
  UPDATE public.scan SET status='preparing' WHERE scan_id=pending_scan;
  PERFORM pg_temp.expect_error('No vacuous checklist readiness',format('UPDATE public.scan SET status=''ready'' WHERE scan_id=%s',pending_scan),'23514');
  INSERT INTO public.task_checklist(farm_id,scan_id,assigned_to,task_type,task_description,sequence_no,status,completed_by,created_at,completed_at)
    VALUES(f,pending_scan,executor_user,'preparation','Synthetic preparation',1,'completed',executor_user,'2026-12-10 05:00+02','2026-12-10 05:30+02');
  UPDATE public.scan SET status='ready' WHERE scan_id=pending_scan;
  UPDATE public.scan SET status='in_progress',flown_at='2026-12-10 06:00+02' WHERE scan_id=pending_scan;
  INSERT INTO public.zone_reading(farm_id,scan_id,zone_id,nitrogen_level,phosphorus_level,potassium_level,recorded_at)
    VALUES(f,pending_scan,z,58,98,98,'2026-12-10 06:10+02');
  SELECT zn.zone_id INTO STRICT cross_zone FROM public.zone zn JOIN public.farm ff USING(farm_id)
    WHERE ff.farm_name='__validation_farm' AND zn.zone_code='X1';
  PERFORM pg_temp.expect_error('Cross-farm scan-zone reading',format('INSERT INTO public.zone_reading(farm_id,scan_id,zone_id,nitrogen_level,phosphorus_level,potassium_level,recorded_at) VALUES (%s,%s,%s,58,98,98,''2026-12-10 06:11+02'')',f,pending_scan,cross_zone),'23503');
  PERFORM pg_temp.expect_error('Duplicate scan-zone reading',format('INSERT INTO public.zone_reading(farm_id,scan_id,zone_id,nitrogen_level,phosphorus_level,potassium_level,recorded_at) VALUES (%s,%s,%s,58,98,98,''2026-12-10 06:11+02'')',f,pending_scan,z),'23505');
  PERFORM pg_temp.expect_error('Invalid nutrient percentage',format('INSERT INTO public.zone_reading(farm_id,scan_id,zone_id,nitrogen_level,phosphorus_level,potassium_level,recorded_at) VALUES (%s,%s,%s,101,98,98,''2026-12-10 06:11+02'')',f,pending_scan,z2),'23514');
  PERFORM pg_temp.expect_error('Readings are append-only',format('UPDATE public.zone_reading SET nitrogen_level=100 WHERE scan_id=%s',pending_scan),'23514');
  UPDATE public.scan SET status='completed',completed_at='2026-12-10 06:30+02' WHERE scan_id=pending_scan;
  INSERT INTO public.application_plan(farm_id,scan_id,created_by,farm_area_snapshot)
    VALUES(f,source_scan,operator_user,1000) RETURNING plan_id INTO draft;
  PERFORM pg_temp.expect_error('Cannot submit empty draft',format('UPDATE public.application_plan SET status=''pending_manager_approval'',submitted_at=''2026-12-10 08:00+02'' WHERE plan_id=%s',draft),'23514');
  INSERT INTO public.plan_item(plan_id,farm_id,zone_id,product_id,planting_id,target_id,growth_stage_snapshot,zone_area_snapshot,max_rate_snapshot,target_rate_snapshot,planned_rate_kg_per_feddan,unit_price_snapshot,sequence_no)
    VALUES(draft,f,z,nitrogen,planting,target,'flowering',1,60,27,30,1,1) RETURNING item_id INTO item;
  PERFORM pg_temp.assert_true('Snapshots copied from authoritative rows, quantity generated',
    (SELECT unit_price_snapshot=22 AND zone_area_snapshot=(SELECT area_feddans FROM public.zone WHERE zone_id=z)
      AND planned_quantity_kg=planned_rate_kg_per_feddan*zone_area_snapshot FROM public.plan_item WHERE item_id=item));
  PERFORM pg_temp.expect_error('Duplicate plan-zone-product',format('INSERT INTO public.plan_item(plan_id,farm_id,zone_id,product_id,planting_id,target_id,growth_stage_snapshot,zone_area_snapshot,max_rate_snapshot,target_rate_snapshot,planned_rate_kg_per_feddan,unit_price_snapshot,sequence_no) SELECT plan_id,farm_id,zone_id,product_id,planting_id,target_id,growth_stage_snapshot,zone_area_snapshot,max_rate_snapshot,target_rate_snapshot,planned_rate_kg_per_feddan,unit_price_snapshot,2 FROM public.plan_item WHERE item_id=%s',item),'23505');
  PERFORM pg_temp.expect_error('Duplicate plan sequence',format('INSERT INTO public.plan_item(plan_id,farm_id,zone_id,product_id,planting_id,target_id,growth_stage_snapshot,zone_area_snapshot,max_rate_snapshot,target_rate_snapshot,planned_rate_kg_per_feddan,unit_price_snapshot,sequence_no) SELECT plan_id,farm_id,%s,product_id,planting_id,target_id,growth_stage_snapshot,zone_area_snapshot,max_rate_snapshot,target_rate_snapshot,planned_rate_kg_per_feddan,unit_price_snapshot,1 FROM public.plan_item WHERE item_id=%s',z2,item),'23505');
  PERFORM pg_temp.expect_error('Rate limit enforced',format('UPDATE public.plan_item SET planned_rate_kg_per_feddan=61 WHERE item_id=%s',item),'23514');
  PERFORM pg_temp.expect_error('Held crop stage cannot receive fertilizer',format('INSERT INTO public.plan_item(plan_id,farm_id,zone_id,product_id,planting_id,target_id,growth_stage_snapshot,zone_area_snapshot,max_rate_snapshot,target_rate_snapshot,planned_rate_kg_per_feddan,unit_price_snapshot,sequence_no) SELECT %s,%s,zn.zone_id,%s,pl.planting_id,nt.target_id,pl.growth_stage,zn.area_feddans,60,0,5,22,2 FROM public.zone zn JOIN public.planting pl USING(block_id) JOIN public.crop_nutrient_target nt ON nt.crop_id=pl.crop_id AND nt.product_id=%s AND nt.growth_stage=pl.growth_stage WHERE zn.farm_id=%s AND zn.zone_code=''D1''',draft,f,nitrogen,nitrogen,f),'23514');
  PERFORM pg_temp.expect_error('Owner cannot skip manager approval',format('UPDATE public.application_plan SET status=''approved'',approved_by=%L,approved_at=''2026-12-10 10:00+02'' WHERE plan_id=%s',owner_user,draft),'23514');
  PERFORM pg_temp.expect_error('No mission before approval',format('INSERT INTO public.mission(plan_id,farm_id,robot_id,executor_id,created_at) VALUES(%s,%s,%s,%L,''2026-12-10 11:00+02'')',draft,f,robot,executor_user),'23514');
  PERFORM pg_temp.expect_error('Frozen farm area baseline',format('UPDATE public.application_plan SET farm_area_snapshot=9999 WHERE plan_id=%s',draft),'23514');
  UPDATE public.application_plan SET status='pending_manager_approval',submitted_at='2026-12-10 08:00+02' WHERE plan_id=draft;
  UPDATE public.application_plan SET status='pending_owner_approval',signed_off_by=manager_user,signed_off_at='2026-12-10 09:00+02' WHERE plan_id=draft;
  UPDATE public.application_plan SET status='approved',approved_by=owner_user,approved_at='2026-12-10 10:00+02' WHERE plan_id=draft;
  UPDATE public.product SET unit_price=99 WHERE product_id=nitrogen;
  UPDATE public.zone SET area_feddans=area_feddans-0.0001 WHERE zone_id=z;
  PERFORM pg_temp.assert_true('Historical price and area snapshots survive master changes',
    (SELECT unit_price_snapshot=22 AND zone_area_snapshot>(SELECT area_feddans FROM public.zone WHERE zone_id=z)
      AND planned_quantity_kg=planned_rate_kg_per_feddan*zone_area_snapshot FROM public.plan_item WHERE item_id=item));
  PERFORM pg_temp.expect_error('Submitted item immutable',format('UPDATE public.plan_item SET planned_rate_kg_per_feddan=25 WHERE item_id=%s',item),'23514');
  PERFORM pg_temp.expect_error('Mission cannot use drone',format('INSERT INTO public.mission(plan_id,farm_id,robot_id,executor_id,created_at) VALUES(%s,%s,%s,%L,''2026-12-10 11:00+02'')',draft,f,drone,executor_user),'23514');
  PERFORM pg_temp.expect_error('Mission percentage upper bound',format('INSERT INTO public.mission(plan_id,farm_id,robot_id,executor_id,created_at,progress_pct) VALUES(%s,%s,%s,%L,''2026-12-10 11:00+02'',101)',draft,f,robot,executor_user),'23514');
  PERFORM pg_temp.expect_error('Mission battery lower bound',format('INSERT INTO public.mission(plan_id,farm_id,robot_id,executor_id,created_at,battery_level_pct) VALUES(%s,%s,%s,%L,''2026-12-10 11:00+02'',-1)',draft,f,robot,executor_user),'23514');
  INSERT INTO public.mission(plan_id,farm_id,robot_id,executor_id,created_at) VALUES(draft,f,robot,executor_user,'2026-12-10 11:00+02') RETURNING mission_id INTO job;
  PERFORM pg_temp.expect_error('Cannot cancel parent while mission is active',format('UPDATE public.application_plan SET status=''cancelled'' WHERE plan_id=%s',draft),'23514');
  PERFORM pg_temp.expect_error('Item cannot reference mission in another plan',format('UPDATE public.plan_item SET mission_id=(SELECT mission_id FROM public.mission WHERE plan_id<>%s LIMIT 1) WHERE item_id=%s',draft,item),'23514');
  UPDATE public.plan_item SET mission_id=job WHERE item_id=item;
  PERFORM pg_temp.expect_error('Checklist cannot link scan AND mission',format('INSERT INTO public.task_checklist(farm_id,scan_id,mission_id,assigned_to,task_type,task_description,sequence_no,task_phase) VALUES(%s,%s,%s,%L,''invalid'',''invalid'',99,''post_operation'')',f,pending_scan,job,executor_user),'23514');
  PERFORM pg_temp.expect_error('Checklist must have a parent',format('INSERT INTO public.task_checklist(farm_id,assigned_to,task_type,task_description,sequence_no,task_phase) VALUES(%s,%L,''invalid'',''invalid'',99,''post_operation'')',f,executor_user),'23514');
  PERFORM pg_temp.expect_error('Required preparation cannot be skipped',format('INSERT INTO public.task_checklist(farm_id,mission_id,assigned_to,task_type,task_description,sequence_no,status) VALUES(%s,%s,%L,''invalid'',''invalid'',99,''skipped'')',f,job,executor_user),'23514');
  PERFORM pg_temp.expect_error('Mission readiness needs real preparation/loading',format('UPDATE public.mission SET status=''ready'',load_confirmed=true WHERE mission_id=%s',job),'23514');
  INSERT INTO public.task_checklist(farm_id,mission_id,assigned_to,task_type,task_description,sequence_no,status,completed_by,created_at,completed_at)
    VALUES(f,job,executor_user,'preparation','Synthetic preparation',1,'completed',executor_user,'2026-12-10 11:00+02','2026-12-10 11:30+02');
  INSERT INTO public.tank_load(mission_id,farm_id,product_id,loaded_by,batch_no,quantity_loaded_kg,loaded_at,safety_confirmed)
    VALUES(job,f,nitrogen,executor_user,1,2000,'2026-12-10 11:30+02',true);
  PERFORM pg_temp.expect_error('Refill cannot exceed remaining capacity',format('INSERT INTO public.tank_load(mission_id,farm_id,product_id,loaded_by,batch_no,quantity_loaded_kg,loaded_at,safety_confirmed) VALUES(%s,%s,%s,%L,2,1,''2026-12-10 11:31+02'',true)',job,f,nitrogen,executor_user),'23514');
  PERFORM pg_temp.expect_error('Loads are append-only',format('UPDATE public.tank_load SET quantity_loaded_kg=1000 WHERE mission_id=%s',job),'23514');
  UPDATE public.mission SET status='ready',load_confirmed=true,current_tank_kg=2000 WHERE mission_id=job;
  UPDATE public.application_plan SET status='in_progress' WHERE plan_id=draft;
  UPDATE public.mission SET status='in_progress',started_by=operator_user,started_at='2026-12-10 12:00+02' WHERE mission_id=job;
  INSERT INTO public.application_record(mission_id,item_id,farm_id,event_key,applied_rate_kg_per_feddan,applied_quantity_kg,completion_pct,applied_at)
    VALUES(job,item,f,'50000000-0000-4000-8000-000000000001',30,100,0,'2026-12-10 12:10+02');
  PERFORM pg_temp.expect_error('Duplicate event key',format('INSERT INTO public.application_record(mission_id,item_id,farm_id,event_key,applied_rate_kg_per_feddan,applied_quantity_kg,completion_pct,applied_at) VALUES(%s,%s,%s,''50000000-0000-4000-8000-000000000001'',30,100,0,''2026-12-10 12:11+02'')',job,item,f),'23505');
  PERFORM pg_temp.expect_error('Negative application quantity',format('INSERT INTO public.application_record(mission_id,item_id,farm_id,event_key,applied_rate_kg_per_feddan,applied_quantity_kg,completion_pct,applied_at) VALUES(%s,%s,%s,gen_random_uuid(),30,-1,0,''2026-12-10 12:11+02'')',job,item,f),'23514');
  PERFORM pg_temp.expect_error('Overapplication blocked',format('INSERT INTO public.application_record(mission_id,item_id,farm_id,event_key,applied_rate_kg_per_feddan,applied_quantity_kg,completion_pct,applied_at) VALUES(%s,%s,%s,gen_random_uuid(),30,2000,0,''2026-12-10 12:11+02'')',job,item,f),'23514');
  PERFORM pg_temp.expect_error('Actual records immutable',format('UPDATE public.application_record SET applied_quantity_kg=200 WHERE mission_id=%s',job),'23514');
  PERFORM pg_temp.expect_error('Application timestamps cannot go backwards',format('INSERT INTO public.application_record(mission_id,item_id,farm_id,event_key,applied_rate_kg_per_feddan,applied_quantity_kg,completion_pct,applied_at) VALUES(%s,%s,%s,gen_random_uuid(),30,1,0,''2026-12-10 12:01+02'')',job,item,f),'23514');
  PERFORM pg_temp.expect_error('Cannot backdate refill before creation',format('INSERT INTO public.tank_load(mission_id,farm_id,product_id,loaded_by,batch_no,quantity_loaded_kg,loaded_at,safety_confirmed) VALUES(%s,%s,%s,%L,2,1,''2026-12-09 11:31+02'',true)',job,f,nitrogen,executor_user),'23514');
  INSERT INTO public.alert(mission_id,farm_id,zone_id,alert_type,severity,description,raised_at)
    VALUES(job,f,z,'nozzle_blockage','high','Synthetic test interruption','2026-12-10 12:12+02') RETURNING alert_id INTO incident;
  PERFORM pg_temp.expect_error('Open alert blocks application events',format('INSERT INTO public.application_record(mission_id,item_id,farm_id,event_key,applied_rate_kg_per_feddan,applied_quantity_kg,completion_pct,applied_at) VALUES(%s,%s,%s,gen_random_uuid(),30,1,0,''2026-12-10 12:13+02'')',job,item,f),'23514');
  UPDATE public.mission SET status='paused' WHERE mission_id=job;
  PERFORM pg_temp.expect_error('Open alert blocks resumption',format('UPDATE public.mission SET status=''in_progress'' WHERE mission_id=%s',job),'23514');
  PERFORM pg_temp.expect_error('Manager cannot be recorded as resolving Executor',format('UPDATE public.alert SET status=''resolved'',resolved_by=%L,resolved_at=''2026-12-10 12:14+02'',resolution_note=''fixed'' WHERE alert_id=%s',manager_user,incident),'23514');
  PERFORM pg_temp.expect_error('Alert resolution requires a note',format('UPDATE public.alert SET status=''resolved'',resolved_by=%L,resolved_at=''2026-12-10 12:14+02'' WHERE alert_id=%s',executor_user,incident),'23514');
  UPDATE public.alert SET status='resolved',resolved_by=executor_user,resolved_at='2026-12-10 12:14+02',resolution_note='Synthetic executor confirmation' WHERE alert_id=incident;
  UPDATE public.mission SET status='in_progress' WHERE mission_id=job;
  PERFORM pg_temp.expect_error('Partial mission cannot claim full completion',format('UPDATE public.mission SET status=''completed'',ended_at=''2026-12-10 13:00+02'' WHERE mission_id=%s',job),'23514');
  UPDATE public.mission SET status='partially_completed',ended_at='2026-12-10 13:00+02' WHERE mission_id=job;
  UPDATE public.application_plan SET status='partially_completed' WHERE plan_id=draft;
  PERFORM pg_temp.assert_true('Partial status retained and actual mass not inflated',
    (SELECT status='partially_completed' AND progress_pct<100 FROM public.mission WHERE mission_id=job)
    AND (SELECT sum(applied_quantity_kg)=100 FROM public.application_record WHERE mission_id=job));
  -- Positive counterpart: two incremental events fully complete one item/mission/plan.
  INSERT INTO public.application_plan(farm_id,scan_id,created_by,farm_area_snapshot)
    VALUES(f,source_scan,operator_user,1000) RETURNING plan_id INTO approved_plan;
  INSERT INTO public.plan_item(plan_id,farm_id,zone_id,product_id,planting_id,target_id,growth_stage_snapshot,zone_area_snapshot,max_rate_snapshot,target_rate_snapshot,planned_rate_kg_per_feddan,unit_price_snapshot,sequence_no)
    VALUES(approved_plan,f,z,nitrogen,planting,target,'flowering',1,60,27,30,22,1) RETURNING item_id,planned_quantity_kg INTO item2,actual;
  UPDATE public.application_plan SET status='pending_manager_approval',submitted_at='2026-12-10 14:00+02' WHERE plan_id=approved_plan;
  UPDATE public.application_plan SET status='pending_owner_approval',signed_off_by=manager_user,signed_off_at='2026-12-10 14:10+02' WHERE plan_id=approved_plan;
  UPDATE public.application_plan SET status='approved',approved_by=owner_user,approved_at='2026-12-10 14:20+02' WHERE plan_id=approved_plan;
  INSERT INTO public.mission(plan_id,farm_id,robot_id,executor_id,created_at)
    VALUES(approved_plan,f,robot,executor_user,'2026-12-10 14:30+02') RETURNING mission_id INTO job;
  UPDATE public.plan_item SET mission_id=job WHERE item_id=item2;
  INSERT INTO public.task_checklist(farm_id,mission_id,assigned_to,task_type,task_description,sequence_no,status,completed_by,created_at,completed_at)
    VALUES(f,job,executor_user,'preparation','Synthetic preparation',1,'completed',executor_user,'2026-12-10 14:30+02','2026-12-10 14:40+02');
  INSERT INTO public.tank_load(mission_id,farm_id,product_id,loaded_by,batch_no,quantity_loaded_kg,loaded_at,safety_confirmed)
    VALUES(job,f,nitrogen,executor_user,1,actual,'2026-12-10 14:40+02',true);
  UPDATE public.mission SET status='ready',load_confirmed=true,current_tank_kg=actual WHERE mission_id=job;
  UPDATE public.application_plan SET status='in_progress' WHERE plan_id=approved_plan;
  UPDATE public.mission SET status='in_progress',started_by=operator_user,started_at='2026-12-10 15:00+02' WHERE mission_id=job;
  INSERT INTO public.application_record(mission_id,item_id,farm_id,event_key,applied_rate_kg_per_feddan,applied_quantity_kg,completion_pct,applied_at)
    VALUES(job,item2,f,gen_random_uuid(),30,100,0,'2026-12-10 15:10+02'),
      (job,item2,f,gen_random_uuid(),30,actual-100,0,'2026-12-10 15:20+02');
  UPDATE public.mission SET status='completed',ended_at='2026-12-10 16:00+02',current_tank_kg=0 WHERE mission_id=job;
  UPDATE public.application_plan SET status='completed' WHERE plan_id=approved_plan;
  PERFORM pg_temp.assert_true('Full completion succeeds from incremental actuals',
    (SELECT status='completed' AND progress_pct=100 FROM public.mission WHERE mission_id=job)
    AND (SELECT status='completed' FROM public.application_plan WHERE plan_id=approved_plan)
    AND (SELECT sum(applied_quantity_kg)=actual FROM public.application_record WHERE mission_id=job));
END $operations$;

SELECT test_name,result FROM validation_results ORDER BY result,test_name;
SELECT result,count(*) AS checks FROM validation_results GROUP BY result ORDER BY result;
SELECT cl.relname AS table_name,co.conname,pg_get_constraintdef(co.oid) AS definition
  FROM pg_constraint co JOIN pg_class cl ON cl.oid=co.conrelid
  WHERE cl.relnamespace='public'::regnamespace AND co.contype IN ('p','f','u','x') ORDER BY cl.relname,co.contype,co.conname;
SELECT tablename,indexname,indexdef FROM pg_indexes WHERE schemaname='public' ORDER BY tablename,indexname;
ROLLBACK;
