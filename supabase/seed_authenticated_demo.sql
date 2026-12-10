-- Run ONLY after seed.sql and creation of four real demo accounts in Supabase Auth.
-- Replace the four email placeholders. Do NOT paste passwords or invent UUIDs.
-- Resolves actual auth.users.id and fails atomically if any account is missing.
-- Synthetic dates/readings/operations; use only an academic demonstration database.
BEGIN;
DO $demo$
DECLARE
  owner_email text := 'owner@nabta.example';
manager_email text := 'manager@nabta.example';
operator_email text := 'operator@nabta.example';
executor_email text := 'executor@nabta.example';
  owner_user uuid; manager_user uuid; operator_user uuid; executor_user uuid;
  f bigint; initial_scan bigint; followup_scan bigint; plan bigint; job bigint; incident bigint;
  first_item bigint; second_item bigint; nitrogen bigint; drone bigint; robot bigint;
  first_qty numeric; second_qty numeric; t timestamptz := '2026-12-10 06:00:00+02';
  codes text[] := ARRAY['A','B','C','D','E','F'];
  crop_names text[] := ARRAY['Cucumbers','Tomatoes','Potatoes','Grapes','Onions','Peppers'];
  stages text[] := ARRAY['fruiting','flowering','tuber_growth','dormant','bulbing','harvest'];
  ages integer[] := ARRAY[7,7,7,2,10,14];
  n integer; predecessor bigint;
BEGIN
  PERFORM pg_advisory_xact_lock(hashtextextended('nabta-authenticated-demo-seed',0));
  SELECT farm_id INTO STRICT f FROM public.farm WHERE demo_key = 'delta-farm-phase4';
  IF EXISTS (SELECT 1 FROM public.scan WHERE farm_id=f AND request_key='10000000-0000-4000-8000-000000000001') THEN
    RAISE NOTICE 'Authenticated demo already exists. No historical data changed.'; RETURN;
  END IF;
  IF owner_email LIKE 'REPLACE_%' OR manager_email LIKE 'REPLACE_%' OR operator_email LIKE 'REPLACE_%' OR executor_email LIKE 'REPLACE_%' THEN
    RAISE EXCEPTION 'Replace all four email placeholders with accounts you created in Supabase Authentication.';
  END IF;
  SELECT id INTO STRICT owner_user FROM auth.users WHERE lower(email)=lower(owner_email);
  SELECT id INTO STRICT manager_user FROM auth.users WHERE lower(email)=lower(manager_email);
  SELECT id INTO STRICT operator_user FROM auth.users WHERE lower(email)=lower(operator_email);
  SELECT id INTO STRICT executor_user FROM auth.users WHERE lower(email)=lower(executor_email);
  IF cardinality(ARRAY(SELECT DISTINCT x FROM unnest(ARRAY[owner_user,manager_user,operator_user,executor_user]) x)) <> 4 THEN
    RAISE EXCEPTION 'Use four distinct Auth accounts.';
  END IF;
  INSERT INTO public.profiles(user_id,farm_id,full_name,role,training_status) VALUES
    (owner_user,f,'Mahmoud','owner','completed'),(manager_user,f,'Dr. Omar','manager','completed'),
    (operator_user,f,'Mostafa','operator','completed'),(executor_user,f,'Ahmed','executor','completed')
    ON CONFLICT (user_id) DO NOTHING;
  -- Existing profiles are never reassigned/upgraded by a seed.
  PERFORM nabta_private.actor_matches(owner_user,f,'owner');
  PERFORM nabta_private.actor_matches(manager_user,f,'manager');
  PERFORM nabta_private.actor_matches(operator_user,f,'operator');
  PERFORM nabta_private.actor_matches(executor_user,f,'executor');
  FOR n IN 1..6 LOOP
    INSERT INTO public.planting(block_id,farm_id,crop_id,season,planting_date,growth_reference_date,growth_stage,expected_harvest_date)
      SELECT b.block_id,f,c.crop_id,'2026 demo',DATE '2026-12-10'-ages[n]*7,
        DATE '2026-12-10'-ages[n]*7,stages[n],DATE '2027-03-01'
      FROM public.block b CROSS JOIN public.crop c
      WHERE b.farm_id=f AND b.block_code=codes[n] AND c.crop_name=crop_names[n];
  END LOOP;
  SELECT machine_id INTO STRICT drone FROM public.machine WHERE serial_no='DEMO-DRONE-001';
  SELECT machine_id INTO STRICT robot FROM public.machine WHERE serial_no='DEMO-ROBOT-001';
  SELECT product_id INTO STRICT nitrogen FROM public.product WHERE nutrient='N';
  INSERT INTO public.scan(farm_id,drone_id,planned_by,scheduled_at,created_at,request_key)
    VALUES(f,drone,operator_user,t,t-interval '1 day','10000000-0000-4000-8000-000000000001') RETURNING scan_id INTO initial_scan;
  UPDATE public.scan SET approved_by=owner_user,approved_at=t-interval '12 hours',status='scheduled' WHERE scan_id=initial_scan;
  UPDATE public.scan SET status='preparing' WHERE scan_id=initial_scan;
  INSERT INTO public.task_checklist(farm_id,scan_id,assigned_to,task_type,task_description,sequence_no,created_at)
    SELECT f,initial_scan,executor_user,x.task_type,x.label,x.seq,t-interval '1 hour'
    FROM (VALUES ('charge_batteries','Charge drone batteries',1),('inspect_propellers','Inspect propellers',2),('place_drone','Prepare launch position',3)) x(task_type,label,seq);
  UPDATE public.task_checklist SET status='completed',completed_by=executor_user,completed_at=t-interval '10 minutes' WHERE scan_id=initial_scan;
  UPDATE public.scan SET status='ready' WHERE scan_id=initial_scan;
  UPDATE public.scan SET status='in_progress',flown_at=t WHERE scan_id=initial_scan;
  -- Exact LV0 palette from app.js: 98/86/72/58 target percentages (synthetic).
  INSERT INTO public.zone_reading(farm_id,scan_id,zone_id,nitrogen_level,phosphorus_level,potassium_level,recorded_at)
    SELECT f,initial_scan,z.zone_id,
      CASE WHEN z.zone_code IN ('B1','B2') THEN 58 WHEN z.zone_code IN ('B3','C3','F2','F4') THEN 72 WHEN z.zone_code IN ('B4','A2','E1') THEN 86 ELSE 98 END,
      CASE WHEN z.zone_code='D1' THEN 72 WHEN z.zone_code IN ('E4','A4') THEN 86 ELSE 98 END,
      CASE WHEN z.zone_code IN ('C1','C2','E3','D2') THEN 72 WHEN z.zone_code='A3' THEN 86 ELSE 98 END,
      t+interval '20 minutes' FROM public.zone z WHERE z.farm_id=f;
  UPDATE public.scan SET status='completed',completed_at=t+interval '30 minutes' WHERE scan_id=initial_scan;
  INSERT INTO public.application_plan(farm_id,scan_id,created_by,farm_area_snapshot,created_at,request_key)
    VALUES(f,initial_scan,operator_user,1000,t+interval '1 hour','20000000-0000-4000-8000-000000000001') RETURNING plan_id INTO predecessor;
  INSERT INTO public.plan_item(plan_id,farm_id,zone_id,product_id,planting_id,target_id,growth_stage_snapshot,zone_area_snapshot,max_rate_snapshot,target_rate_snapshot,planned_rate_kg_per_feddan,unit_price_snapshot,sequence_no)
    SELECT predecessor,f,z.zone_id,nitrogen,pl.planting_id,nt.target_id,pl.growth_stage,z.area_feddans,60,nt.target_rate_kg_per_feddan,30,22,1
    FROM public.zone z JOIN public.planting pl USING (block_id) JOIN public.crop_nutrient_target nt ON nt.crop_id=pl.crop_id AND nt.product_id=nitrogen AND nt.growth_stage=pl.growth_stage
    WHERE z.farm_id=f AND z.zone_code='B1';
  UPDATE public.application_plan SET status='pending_manager_approval',submitted_at=t+interval '2 hours' WHERE plan_id=predecessor;
  UPDATE public.application_plan SET status='revision_required',rejected_by=manager_user,rejected_at=t+interval '3 hours',rejection_note='Demo revision: add B2 and preserve ordered product application.' WHERE plan_id=predecessor;
  INSERT INTO public.application_plan(farm_id,scan_id,parent_plan_id,revision_no,created_by,farm_area_snapshot,created_at,request_key)
    VALUES(f,initial_scan,predecessor,2,operator_user,1000,t+interval '4 hours','20000000-0000-4000-8000-000000000002') RETURNING plan_id INTO plan;
  INSERT INTO public.plan_item(plan_id,farm_id,zone_id,product_id,planting_id,target_id,growth_stage_snapshot,zone_area_snapshot,max_rate_snapshot,target_rate_snapshot,planned_rate_kg_per_feddan,unit_price_snapshot,sequence_no)
    SELECT plan,f,z.zone_id,nitrogen,pl.planting_id,nt.target_id,pl.growth_stage,z.area_feddans,60,nt.target_rate_kg_per_feddan,30,22,row_number() OVER (ORDER BY z.zone_code)
    FROM public.zone z JOIN public.planting pl USING (block_id) JOIN public.crop_nutrient_target nt ON nt.crop_id=pl.crop_id AND nt.product_id=nitrogen AND nt.growth_stage=pl.growth_stage
    WHERE z.farm_id=f AND z.zone_code IN ('B1','B2');
  UPDATE public.application_plan SET status='pending_manager_approval',submitted_at=t+interval '5 hours' WHERE plan_id=plan;
  UPDATE public.application_plan SET status='pending_owner_approval',signed_off_by=manager_user,signed_off_at=t+interval '6 hours' WHERE plan_id=plan;
  UPDATE public.application_plan SET status='approved',approved_by=owner_user,approved_at=t+interval '7 hours' WHERE plan_id=plan;
  INSERT INTO public.mission(plan_id,farm_id,robot_id,executor_id,created_at,request_key)
    VALUES(plan,f,robot,executor_user,t+interval '8 hours','30000000-0000-4000-8000-000000000001') RETURNING mission_id INTO job;
  UPDATE public.plan_item SET mission_id=job WHERE plan_id=plan;
  SELECT item_id,planned_quantity_kg INTO STRICT first_item,first_qty FROM public.plan_item WHERE plan_id=plan AND sequence_no=1;
  SELECT item_id,planned_quantity_kg INTO STRICT second_item,second_qty FROM public.plan_item WHERE plan_id=plan AND sequence_no=2;
  INSERT INTO public.task_checklist(farm_id,mission_id,assigned_to,task_type,task_description,sequence_no,created_at)
    SELECT f,job,executor_user,x.task_type,x.label,x.seq,t+interval '8 hours'
    FROM (VALUES ('charge_batteries','Charge robot batteries',1),('load_tank','Confirm safe tank loading',2),('position_robot','Move robot to Block B',3)) x(task_type,label,seq);
  UPDATE public.task_checklist SET status='completed',completed_by=executor_user,completed_at=t+interval '8 hours 10 minutes' WHERE mission_id=job;
  INSERT INTO public.tank_load(mission_id,farm_id,product_id,loaded_by,batch_no,quantity_loaded_kg,loaded_at,safety_confirmed)
    VALUES(job,f,nitrogen,executor_user,1,2000,t+interval '8 hours 10 minutes',true);
  UPDATE public.mission SET status='ready',load_confirmed=true,current_tank_kg=2000 WHERE mission_id=job;
  UPDATE public.application_plan SET status='in_progress' WHERE plan_id=plan;
  UPDATE public.mission SET status='in_progress',started_by=operator_user,started_at=t+interval '9 hours' WHERE mission_id=job;
  INSERT INTO public.application_record(mission_id,item_id,farm_id,event_key,applied_rate_kg_per_feddan,applied_quantity_kg,completion_pct,applied_at)
    VALUES(job,first_item,f,'40000000-0000-4000-8000-000000000001',30,first_qty,100,t+interval '9 hours 10 minutes');
  UPDATE public.mission SET status='paused',current_tank_kg=2000-first_qty WHERE mission_id=job;
  INSERT INTO public.alert(mission_id,farm_id,zone_id,alert_type,severity,description,raised_at)
    SELECT job,f,zone_id,'nozzle_blockage','high','Synthetic nozzle blockage; treatment will remain partial.',t+interval '9 hours 11 minutes'
    FROM public.plan_item WHERE item_id=second_item RETURNING alert_id INTO incident;
  INSERT INTO public.tank_load(mission_id,farm_id,product_id,loaded_by,batch_no,quantity_loaded_kg,loaded_at,safety_confirmed)
    VALUES(job,f,nitrogen,executor_user,2,500,t+interval '9 hours 12 minutes',true);
  UPDATE public.alert SET status='resolved',resolved_by=executor_user,resolved_at=t+interval '9 hours 13 minutes',resolution_note='Executor cleaned nozzle and confirmed refill; partial dose retained in history.' WHERE alert_id=incident;
  UPDATE public.mission SET status='in_progress',current_tank_kg=2500-first_qty WHERE mission_id=job;
  INSERT INTO public.application_record(mission_id,item_id,farm_id,event_key,applied_rate_kg_per_feddan,applied_quantity_kg,completion_pct,applied_at)
    VALUES(job,second_item,f,'40000000-0000-4000-8000-000000000002',30,round(second_qty*.9,6),90,t+interval '9 hours 20 minutes');
  UPDATE public.mission SET status='partially_completed',ended_at=t+interval '10 hours',current_tank_kg=2500-first_qty-round(second_qty*.9,6) WHERE mission_id=job;
  UPDATE public.application_plan SET status='partially_completed' WHERE plan_id=plan;
  INSERT INTO public.scan(farm_id,drone_id,planned_by,parent_scan_id,related_mission_id,scan_type,scheduled_at,created_at,request_key)
    VALUES(f,drone,operator_user,initial_scan,job,'follow_up',t+interval '1 day',t+interval '11 hours','10000000-0000-4000-8000-000000000002') RETURNING scan_id INTO followup_scan;
  UPDATE public.scan SET approved_by=owner_user,approved_at=t+interval '12 hours',status='scheduled' WHERE scan_id=followup_scan;
  UPDATE public.scan SET status='preparing' WHERE scan_id=followup_scan;
  INSERT INTO public.task_checklist(farm_id,scan_id,assigned_to,task_type,task_description,sequence_no,created_at)
    VALUES(f,followup_scan,executor_user,'drone_preparation','Confirm follow-up drone battery and propeller preparation',1,t+interval '23 hours');
  UPDATE public.task_checklist SET status='completed',completed_by=executor_user,completed_at=t+interval '23 hours 30 minutes' WHERE scan_id=followup_scan;
  UPDATE public.scan SET status='ready' WHERE scan_id=followup_scan;
  UPDATE public.scan SET status='in_progress',flown_at=t+interval '1 day' WHERE scan_id=followup_scan;
  INSERT INTO public.zone_reading(farm_id,scan_id,zone_id,nitrogen_level,phosphorus_level,potassium_level,recorded_at)
    SELECT f,followup_scan,r.zone_id,CASE z.zone_code WHEN 'B1' THEN 98 WHEN 'B2' THEN 86 ELSE r.nitrogen_level END,
      r.phosphorus_level,r.potassium_level,t+interval '1 day 20 minutes'
    FROM public.zone_reading r JOIN public.zone z USING (zone_id) WHERE r.scan_id=initial_scan;
  UPDATE public.scan SET status='completed',completed_at=t+interval '1 day 30 minutes' WHERE scan_id=followup_scan;
  INSERT INTO public.application_plan(farm_id,scan_id,parent_plan_id,revision_no,created_by,plan_type,farm_area_snapshot,created_at,request_key)
    VALUES(f,followup_scan,plan,3,operator_user,'touch_up',1000,t+interval '1 day 1 hour','20000000-0000-4000-8000-000000000003') RETURNING plan_id INTO predecessor;
  INSERT INTO public.plan_item(plan_id,farm_id,zone_id,product_id,planting_id,target_id,growth_stage_snapshot,zone_area_snapshot,max_rate_snapshot,target_rate_snapshot,planned_rate_kg_per_feddan,unit_price_snapshot,sequence_no)
    SELECT predecessor,f,z.zone_id,nitrogen,pl.planting_id,nt.target_id,pl.growth_stage,z.area_feddans,60,nt.target_rate_kg_per_feddan,15,22,1
    FROM public.zone z JOIN public.planting pl USING (block_id) JOIN public.crop_nutrient_target nt ON nt.crop_id=pl.crop_id AND nt.product_id=nitrogen AND nt.growth_stage=pl.growth_stage
    WHERE z.farm_id=f AND z.zone_code='B2';
  RAISE NOTICE 'Authenticated history inserted: 4 profiles, 6 plantings, 2 scans/48 readings, 3 plans, partial mission, refill, alert and touch-up draft.';
END $demo$;
COMMIT;
