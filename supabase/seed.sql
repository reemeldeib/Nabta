-- Synthetic assumptions from frontend/app.js and docs/Nabta.pdf pp.20-25.
-- Independent of Auth: no users, profiles, scans or missions are inserted here.
-- SQL Editor owner only. A repeated complete seed is a no-op, not a data reset.
BEGIN;
DO $seed$
DECLARE f bigint; b bigint; c bigint; p bigint; equipment bigint; lease bigint;
  old_lease bigint; pilot bigint; support bigint; n integer; z integer; units bigint;
BEGIN
  PERFORM pg_advisory_xact_lock(hashtextextended('nabta-independent-demo-seed',0));
  IF EXISTS (SELECT 1 FROM public.farm WHERE demo_key = 'delta-farm-phase4') THEN
    RAISE NOTICE 'Delta demo already exists. Seed skipped; existing data was not overwritten.';
    RETURN;
  END IF;
  INSERT INTO public.farm(farm_name,location,total_feddans,segment,soil_type,irrigation_method,joined_date,demo_key,is_demo)
    VALUES ('Delta Farm','Beheira',1000,'medium','sandy','drip','2026-12-01','delta-farm-phase4',true) RETURNING farm_id INTO f;
  -- Allocate integer ten-thousandths, so block and zone sums equal 1000 exactly.
  FOR n IN 1..6 LOOP
    units := floor(n::numeric * 10000000/6) - floor((n-1)::numeric * 10000000/6);
    INSERT INTO public.block(farm_id,block_code,area_feddans)
      VALUES (f,chr(64+n),units::numeric/10000) RETURNING block_id INTO b;
    FOR z IN 1..4 LOOP
      INSERT INTO public.zone(block_id,farm_id,zone_code,area_feddans)
        VALUES (b,f,chr(64+n)||z::text,(floor(z::numeric*units/4)-floor((z-1)::numeric*units/4))/10000);
    END LOOP;
  END LOOP;
  -- Approval flags are FALSE: no regulatory or agronomic claim is verified.
  INSERT INTO public.product(product_name,nutrient,max_rate_kg_per_feddan,unit_price,ministry_approved,is_demo_assumption)
    VALUES ('Urea 46%','N',60,22,false,true),('Potassium Sulfate','K',50,38,false,true),('MAP 12-61-0','P',40,48,false,true)
    ON CONFLICT (product_name) DO NOTHING;
  INSERT INTO public.crop(crop_name,crop_type) VALUES ('Tomatoes','vegetable') ON CONFLICT (crop_name) DO NOTHING;
  SELECT crop_id INTO c FROM public.crop WHERE crop_name='Tomatoes';
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'seedling',0,3,23,true,true FROM public.product WHERE nutrient='N' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'seedling',0,3,30,true,true FROM public.product WHERE nutrient='P' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'seedling',0,3,18,true,true FROM public.product WHERE nutrient='K' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'vegetative',3,6,45,true,true FROM public.product WHERE nutrient='N' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'vegetative',3,6,18,true,true FROM public.product WHERE nutrient='P' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'vegetative',3,6,27,true,true FROM public.product WHERE nutrient='K' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'flowering',6,9,27,true,true FROM public.product WHERE nutrient='N' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'flowering',6,9,24,true,true FROM public.product WHERE nutrient='P' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'flowering',6,9,41,true,true FROM public.product WHERE nutrient='K' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'fruiting',9,14,23,true,true FROM public.product WHERE nutrient='N' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'fruiting',9,14,15,true,true FROM public.product WHERE nutrient='P' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'fruiting',9,14,45,true,true FROM public.product WHERE nutrient='K' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'harvest',14,NULL,0,false,true FROM public.product WHERE nutrient='N' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'harvest',14,NULL,0,false,true FROM public.product WHERE nutrient='P' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'harvest',14,NULL,0,false,true FROM public.product WHERE nutrient='K' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop(crop_name,crop_type) VALUES ('Cucumbers','vegetable') ON CONFLICT (crop_name) DO NOTHING;
  SELECT crop_id INTO c FROM public.crop WHERE crop_name='Cucumbers';
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'seedling',0,2,20,true,true FROM public.product WHERE nutrient='N' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'seedling',0,2,25,true,true FROM public.product WHERE nutrient='P' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'seedling',0,2,16,true,true FROM public.product WHERE nutrient='K' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'vegetative',2,4,40,true,true FROM public.product WHERE nutrient='N' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'vegetative',2,4,15,true,true FROM public.product WHERE nutrient='P' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'vegetative',2,4,24,true,true FROM public.product WHERE nutrient='K' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'flowering',4,6,24,true,true FROM public.product WHERE nutrient='N' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'flowering',4,6,20,true,true FROM public.product WHERE nutrient='P' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'flowering',4,6,36,true,true FROM public.product WHERE nutrient='K' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'fruiting',6,11,20,true,true FROM public.product WHERE nutrient='N' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'fruiting',6,11,13,true,true FROM public.product WHERE nutrient='P' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'fruiting',6,11,40,true,true FROM public.product WHERE nutrient='K' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'harvest',11,NULL,0,false,true FROM public.product WHERE nutrient='N' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'harvest',11,NULL,0,false,true FROM public.product WHERE nutrient='P' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'harvest',11,NULL,0,false,true FROM public.product WHERE nutrient='K' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop(crop_name,crop_type) VALUES ('Potatoes','vegetable') ON CONFLICT (crop_name) DO NOTHING;
  SELECT crop_id INTO c FROM public.crop WHERE crop_name='Potatoes';
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'sprouting',0,3,20,true,true FROM public.product WHERE nutrient='N' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'sprouting',0,3,30,true,true FROM public.product WHERE nutrient='P' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'sprouting',0,3,18,true,true FROM public.product WHERE nutrient='K' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'vegetative',3,6,40,true,true FROM public.product WHERE nutrient='N' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'vegetative',3,6,18,true,true FROM public.product WHERE nutrient='P' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'vegetative',3,6,27,true,true FROM public.product WHERE nutrient='K' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'tuber_growth',6,12,20,true,true FROM public.product WHERE nutrient='N' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'tuber_growth',6,12,15,true,true FROM public.product WHERE nutrient='P' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'tuber_growth',6,12,45,true,true FROM public.product WHERE nutrient='K' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'harvest',12,NULL,0,false,true FROM public.product WHERE nutrient='N' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'harvest',12,NULL,0,false,true FROM public.product WHERE nutrient='P' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'harvest',12,NULL,0,false,true FROM public.product WHERE nutrient='K' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop(crop_name,crop_type) VALUES ('Onions','vegetable') ON CONFLICT (crop_name) DO NOTHING;
  SELECT crop_id INTO c FROM public.crop WHERE crop_name='Onions';
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'seedling',0,4,18,true,true FROM public.product WHERE nutrient='N' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'seedling',0,4,20,true,true FROM public.product WHERE nutrient='P' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'seedling',0,4,14,true,true FROM public.product WHERE nutrient='K' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'vegetative',4,9,35,true,true FROM public.product WHERE nutrient='N' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'vegetative',4,9,12,true,true FROM public.product WHERE nutrient='P' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'vegetative',4,9,21,true,true FROM public.product WHERE nutrient='K' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'bulbing',9,16,18,true,true FROM public.product WHERE nutrient='N' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'bulbing',9,16,10,true,true FROM public.product WHERE nutrient='P' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'bulbing',9,16,35,true,true FROM public.product WHERE nutrient='K' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'harvest',16,NULL,0,false,true FROM public.product WHERE nutrient='N' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'harvest',16,NULL,0,false,true FROM public.product WHERE nutrient='P' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'harvest',16,NULL,0,false,true FROM public.product WHERE nutrient='K' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop(crop_name,crop_type) VALUES ('Peppers','vegetable') ON CONFLICT (crop_name) DO NOTHING;
  SELECT crop_id INTO c FROM public.crop WHERE crop_name='Peppers';
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'seedling',0,3,20,true,true FROM public.product WHERE nutrient='N' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'seedling',0,3,25,true,true FROM public.product WHERE nutrient='P' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'seedling',0,3,16,true,true FROM public.product WHERE nutrient='K' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'vegetative',3,7,40,true,true FROM public.product WHERE nutrient='N' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'vegetative',3,7,15,true,true FROM public.product WHERE nutrient='P' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'vegetative',3,7,24,true,true FROM public.product WHERE nutrient='K' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'flowering',7,10,24,true,true FROM public.product WHERE nutrient='N' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'flowering',7,10,20,true,true FROM public.product WHERE nutrient='P' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'flowering',7,10,36,true,true FROM public.product WHERE nutrient='K' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'fruiting',10,14,20,true,true FROM public.product WHERE nutrient='N' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'fruiting',10,14,13,true,true FROM public.product WHERE nutrient='P' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'fruiting',10,14,40,true,true FROM public.product WHERE nutrient='K' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'harvest',14,NULL,0,false,true FROM public.product WHERE nutrient='N' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'harvest',14,NULL,0,false,true FROM public.product WHERE nutrient='P' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'harvest',14,NULL,0,false,true FROM public.product WHERE nutrient='K' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop(crop_name,crop_type) VALUES ('Grapes','fruit') ON CONFLICT (crop_name) DO NOTHING;
  SELECT crop_id INTO c FROM public.crop WHERE crop_name='Grapes';
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'dormant',0,6,0,false,true FROM public.product WHERE nutrient='N' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'dormant',0,6,0,false,true FROM public.product WHERE nutrient='P' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'dormant',0,6,0,false,true FROM public.product WHERE nutrient='K' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'bud_break',6,10,30,true,true FROM public.product WHERE nutrient='N' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'bud_break',6,10,12,true,true FROM public.product WHERE nutrient='P' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'bud_break',6,10,24,true,true FROM public.product WHERE nutrient='K' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'flowering',10,13,18,true,true FROM public.product WHERE nutrient='N' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'flowering',10,13,16,true,true FROM public.product WHERE nutrient='P' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'flowering',10,13,36,true,true FROM public.product WHERE nutrient='K' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'fruit_set',13,22,15,true,true FROM public.product WHERE nutrient='N' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'fruit_set',13,22,10,true,true FROM public.product WHERE nutrient='P' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'fruit_set',13,22,40,true,true FROM public.product WHERE nutrient='K' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'harvest',22,NULL,0,false,true FROM public.product WHERE nutrient='N' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'harvest',22,NULL,0,false,true FROM public.product WHERE nutrient='P' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'harvest',22,NULL,0,false,true FROM public.product WHERE nutrient='K' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop(crop_name,crop_type) VALUES ('Strawberries','fruit') ON CONFLICT (crop_name) DO NOTHING;
  SELECT crop_id INTO c FROM public.crop WHERE crop_name='Strawberries';
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'establishing',0,4,18,true,true FROM public.product WHERE nutrient='N' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'establishing',0,4,25,true,true FROM public.product WHERE nutrient='P' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'establishing',0,4,16,true,true FROM public.product WHERE nutrient='K' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'vegetative',4,8,35,true,true FROM public.product WHERE nutrient='N' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'vegetative',4,8,15,true,true FROM public.product WHERE nutrient='P' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'vegetative',4,8,24,true,true FROM public.product WHERE nutrient='K' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'flowering',8,11,21,true,true FROM public.product WHERE nutrient='N' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'flowering',8,11,20,true,true FROM public.product WHERE nutrient='P' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'flowering',8,11,36,true,true FROM public.product WHERE nutrient='K' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'fruiting',11,20,18,true,true FROM public.product WHERE nutrient='N' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'fruiting',11,20,13,true,true FROM public.product WHERE nutrient='P' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'fruiting',11,20,40,true,true FROM public.product WHERE nutrient='K' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'harvest',20,NULL,0,false,true FROM public.product WHERE nutrient='N' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'harvest',20,NULL,0,false,true FROM public.product WHERE nutrient='P' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;
  INSERT INTO public.crop_nutrient_target(crop_id,product_id,growth_stage,stage_start_week,stage_end_week,target_rate_kg_per_feddan,application_allowed,is_demo_assumption)
    SELECT c,product_id,'harvest',20,NULL,0,false,true FROM public.product WHERE nutrient='K' ON CONFLICT (crop_id,product_id,growth_stage) DO NOTHING;

  -- Fixed demonstration anchor; these are historical records, not live equipment.
  INSERT INTO public.machine(machine_type,model,serial_no,purchase_cost,purchase_date,tank_capacity_kg,is_demo,status)
    VALUES ('drone','Nabta Mapping Demo','DEMO-DRONE-001',320000,'2023-08-01',NULL,true,'assigned');
  FOR n IN 1..3 LOOP
    INSERT INTO public.machine(machine_type,model,serial_no,purchase_cost,purchase_date,tank_capacity_kg,is_demo,status)
      VALUES ('robot','Nabta Fertilizer Demo','DEMO-ROBOT-00'||n,450000,'2023-08-01',2000,true,'assigned');
  END LOOP;
  INSERT INTO public.contract(farm_id,contract_type,start_date,end_date,term_months,one_time_fee,status)
    VALUES(f,'pilot','2023-09-01','2023-11-30',3,50000,'completed') RETURNING contract_id INTO pilot;
  INSERT INTO public.contract(farm_id,contract_type,start_date,end_date,term_months,buyout_price,status)
    VALUES(f,'operating_lease','2023-12-01','2026-11-30',36,501000,'completed') RETURNING contract_id INTO old_lease;
  INSERT INTO public.contract(farm_id,contract_type,start_date,end_date,term_months,status)
    VALUES(f,'lease_to_own','2026-12-01','2029-11-30',36,'active') RETURNING contract_id INTO lease;
  INSERT INTO public.contract(farm_id,contract_type,start_date,end_date,term_months,monthly_service_fee,status)
    VALUES(f,'support_plan','2029-12-01','2030-11-30',12,10000,'pending') RETURNING contract_id INTO support;
  FOR equipment IN SELECT machine_id FROM public.machine WHERE serial_no LIKE 'DEMO-%' LOOP
    INSERT INTO public.contract_machine(contract_id,machine_id,monthly_rate,start_date,end_date,assignment_status)
      SELECT old_lease,machine_id,CASE machine_type WHEN 'drone' THEN 20000 ELSE 30000 END,'2023-12-01','2026-11-30','completed'
      FROM public.machine WHERE machine_id=equipment;
    INSERT INTO public.contract_machine(contract_id,machine_id,monthly_rate,start_date,end_date,assignment_status)
      SELECT lease,machine_id,CASE machine_type WHEN 'drone' THEN 24000 ELSE 36000 END,'2026-12-01','2029-11-30','active'
      FROM public.machine WHERE machine_id=equipment;
  END LOOP;
  INSERT INTO public.contract_machine(contract_id,machine_id,monthly_rate,start_date,end_date,assignment_status)
    SELECT pilot,machine_id,0,'2023-09-01','2023-11-30','completed' FROM public.machine
    WHERE serial_no IN ('DEMO-DRONE-001','DEMO-ROBOT-001');
  INSERT INTO public.payment(contract_id,due_date,paid_date,amount,status) VALUES
    (pilot,'2023-09-01','2023-09-01',50000,'paid'),
    (old_lease,'2026-11-01','2026-11-01',110000,'paid'),
    (lease,'2026-12-01','2026-12-01',132000,'paid'),
    (lease,'2027-01-01',NULL,132000,'pending');
  INSERT INTO public.maintenance(machine_id,contract_id,service_date,issue,cost,covered_by_contract,status)
    SELECT machine_id,old_lease,'2026-11-15','Demo nozzle service',4500,true,'completed'
    FROM public.machine WHERE serial_no='DEMO-ROBOT-001';
  RAISE NOTICE 'Independent demo inserted: 1 farm, 6 blocks, 24 zones, 7 crops, 99 targets, 3 products, 4 machines, 4 contracts.';
END $seed$;
COMMIT;
