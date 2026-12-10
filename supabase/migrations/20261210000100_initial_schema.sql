-- Nabta Phase 4. Review before running ONCE in a clean Supabase application schema.
-- No auth.users creation, public RPC, client grants, RLS policies or remote execution.
BEGIN;
SET LOCAL lock_timeout = '10s';
CREATE SCHEMA IF NOT EXISTS extensions;
CREATE EXTENSION IF NOT EXISTS btree_gist WITH SCHEMA extensions;
CREATE SCHEMA nabta_private;
REVOKE ALL ON SCHEMA nabta_private FROM PUBLIC, anon, authenticated, service_role;
-- Include the extension's ACTUAL namespace, including if it was already installed.
DO $setup$
DECLARE extension_schema text;
BEGIN
  SELECT n.nspname INTO extension_schema FROM pg_extension e
  JOIN pg_namespace n ON n.oid = e.extnamespace WHERE e.extname = 'btree_gist';
  PERFORM set_config('search_path', 'pg_catalog, public, ' || quote_ident(extension_schema), true);
END $setup$;

CREATE TABLE public.farm (
  farm_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  farm_name varchar(120) NOT NULL CHECK (btrim(farm_name) <> ''),
  location varchar(160) NOT NULL CHECK (btrim(location) <> ''),
  total_feddans numeric(14,4) NOT NULL CHECK (total_feddans > 0 AND total_feddans <> 'NaN'::numeric),
  segment text NOT NULL CHECK (segment IN ('medium','large')),
  soil_type text NOT NULL CHECK (soil_type IN ('sandy','clay','loam')),
  irrigation_method text NOT NULL CHECK (irrigation_method IN ('drip','pivot','flood')),
  joined_date date NOT NULL DEFAULT CURRENT_DATE,
  demo_key text UNIQUE,
  is_demo boolean NOT NULL DEFAULT false,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE public.profiles (
  user_id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE RESTRICT,
  farm_id bigint REFERENCES public.farm(farm_id) ON DELETE RESTRICT,
  full_name varchar(160) NOT NULL CHECK (btrim(full_name) <> ''),
  phone varchar(30),
  role text NOT NULL CHECK (role IN ('owner','manager','operator','executor')),
  training_status text NOT NULL DEFAULT 'not_started' CHECK (training_status IN ('not_started','in_progress','completed')),
  preferred_language text NOT NULL DEFAULT 'en' CHECK (preferred_language IN ('en','ar')),
  is_active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (user_id, farm_id),
  CHECK (farm_id IS NOT NULL OR role = 'owner')
);
CREATE TABLE public.block (
  block_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  farm_id bigint NOT NULL REFERENCES public.farm(farm_id) ON DELETE RESTRICT,
  block_code varchar(20) NOT NULL CHECK (btrim(block_code) <> ''),
  area_feddans numeric(14,4) NOT NULL CHECK (area_feddans > 0 AND area_feddans <> 'NaN'::numeric),
  UNIQUE (farm_id, block_code), UNIQUE (block_id, farm_id)
);
CREATE TABLE public.zone (
  zone_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  block_id bigint NOT NULL,
  farm_id bigint NOT NULL,
  zone_code varchar(20) NOT NULL CHECK (btrim(zone_code) <> ''),
  area_feddans numeric(14,4) NOT NULL CHECK (area_feddans > 0 AND area_feddans <> 'NaN'::numeric),
  gps_boundary jsonb CHECK (gps_boundary IS NULL OR jsonb_typeof(gps_boundary) = 'object'),
  FOREIGN KEY (block_id, farm_id) REFERENCES public.block(block_id, farm_id) ON DELETE RESTRICT,
  UNIQUE (block_id, zone_code), UNIQUE (zone_id, farm_id)
);
CREATE TABLE public.crop (
  crop_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  crop_name varchar(100) NOT NULL UNIQUE CHECK (btrim(crop_name) <> ''),
  crop_type text NOT NULL CHECK (crop_type IN ('vegetable','fruit'))
);
CREATE TABLE public.product (
  product_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  product_name varchar(120) NOT NULL UNIQUE CHECK (btrim(product_name) <> ''),
  nutrient text NOT NULL CHECK (nutrient IN ('N','P','K')),
  max_rate_kg_per_feddan numeric(12,4) NOT NULL CHECK (max_rate_kg_per_feddan > 0 AND max_rate_kg_per_feddan <> 'NaN'::numeric),
  unit_price numeric(14,4) NOT NULL CHECK (unit_price >= 0 AND unit_price <> 'NaN'::numeric),
  ministry_approved boolean NOT NULL DEFAULT false,
  is_demo_assumption boolean NOT NULL DEFAULT true,
  is_active boolean NOT NULL DEFAULT true
);
CREATE TABLE public.crop_nutrient_target (
  target_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  crop_id bigint NOT NULL REFERENCES public.crop(crop_id) ON DELETE RESTRICT,
  product_id bigint NOT NULL REFERENCES public.product(product_id) ON DELETE RESTRICT,
  growth_stage varchar(60) NOT NULL CHECK (btrim(growth_stage) <> ''),
  stage_start_week integer NOT NULL CHECK (stage_start_week >= 0),
  stage_end_week integer CHECK (stage_end_week > stage_start_week),
  target_rate_kg_per_feddan numeric(12,4) NOT NULL CHECK (target_rate_kg_per_feddan >= 0 AND target_rate_kg_per_feddan <> 'NaN'::numeric),
  application_allowed boolean NOT NULL,
  is_demo_assumption boolean NOT NULL DEFAULT true,
  UNIQUE (crop_id, product_id, growth_stage), UNIQUE (target_id, product_id),
  CHECK (application_allowed OR target_rate_kg_per_feddan = 0),
  EXCLUDE USING gist (crop_id WITH =, product_id WITH =,
    int4range(stage_start_week, stage_end_week, '[)') WITH &&)
);
CREATE TABLE public.planting (
  planting_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  block_id bigint NOT NULL,
  farm_id bigint NOT NULL,
  crop_id bigint NOT NULL REFERENCES public.crop(crop_id) ON DELETE RESTRICT,
  season varchar(80) NOT NULL CHECK (btrim(season) <> ''),
  planting_date date NOT NULL,
  growth_reference_date date NOT NULL,
  growth_stage varchar(60) NOT NULL,
  expected_harvest_date date CHECK (expected_harvest_date >= planting_date),
  ended_date date CHECK (ended_date >= planting_date),
  status text NOT NULL DEFAULT 'active' CHECK (status IN ('active','harvested','cancelled')),
  FOREIGN KEY (block_id, farm_id) REFERENCES public.block(block_id, farm_id) ON DELETE RESTRICT,
  UNIQUE (planting_id, farm_id),
  CHECK (status = 'active' OR ended_date IS NOT NULL)
);
CREATE UNIQUE INDEX planting_one_active_per_block ON public.planting(block_id) WHERE status = 'active';
CREATE TABLE public.machine (
  machine_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  owner_farm_id bigint REFERENCES public.farm(farm_id) ON DELETE RESTRICT,
  machine_type text NOT NULL CHECK (machine_type IN ('drone','robot')),
  model varchar(120) NOT NULL CHECK (btrim(model) <> ''),
  serial_no varchar(100) NOT NULL UNIQUE CHECK (btrim(serial_no) <> ''),
  purchase_cost numeric(16,2) NOT NULL CHECK (purchase_cost >= 0 AND purchase_cost <> 'NaN'::numeric),
  purchase_date date NOT NULL,
  tank_capacity_kg numeric(14,4),
  tank_count smallint NOT NULL DEFAULT 1 CHECK (tank_count > 0),
  is_demo boolean NOT NULL DEFAULT false,
  status text NOT NULL DEFAULT 'available' CHECK (status IN ('available','assigned','in_use','under_maintenance','retired')),
  CHECK ((machine_type = 'robot' AND tank_capacity_kg IS NOT NULL AND tank_capacity_kg > 0 AND tank_capacity_kg <> 'NaN'::numeric)
    OR (machine_type = 'drone' AND tank_capacity_kg IS NULL))
);
CREATE TABLE public.contract (
  contract_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  farm_id bigint NOT NULL REFERENCES public.farm(farm_id) ON DELETE RESTRICT,
  contract_type text NOT NULL CHECK (contract_type IN ('operating_lease','lease_to_own','pilot','support_plan')),
  start_date date NOT NULL,
  end_date date NOT NULL CHECK (end_date >= start_date),
  term_months integer NOT NULL CHECK (term_months > 0),
  buyout_price numeric(16,2) CHECK (buyout_price >= 0 AND buyout_price <> 'NaN'::numeric),
  monthly_service_fee numeric(16,2) NOT NULL DEFAULT 0 CHECK (monthly_service_fee >= 0 AND monthly_service_fee <> 'NaN'::numeric),
  one_time_fee numeric(16,2) NOT NULL DEFAULT 0 CHECK (one_time_fee >= 0 AND one_time_fee <> 'NaN'::numeric),
  is_demo_assumption boolean NOT NULL DEFAULT true,
  status text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending','active','completed','expired','cancelled')),
  UNIQUE (contract_id, farm_id)
);
CREATE TABLE public.contract_machine (
  contract_id bigint NOT NULL REFERENCES public.contract(contract_id) ON DELETE RESTRICT,
  machine_id bigint NOT NULL REFERENCES public.machine(machine_id) ON DELETE RESTRICT,
  monthly_rate numeric(16,2) NOT NULL CHECK (monthly_rate >= 0 AND monthly_rate <> 'NaN'::numeric),
  start_date date NOT NULL,
  end_date date NOT NULL CHECK (end_date >= start_date),
  assignment_status text NOT NULL DEFAULT 'reserved' CHECK (assignment_status IN ('reserved','active','completed','cancelled')),
  PRIMARY KEY (contract_id, machine_id),
  EXCLUDE USING gist (machine_id WITH =, daterange(start_date, end_date, '[]') WITH &&)
    WHERE (assignment_status <> 'cancelled')
);
CREATE TABLE public.payment (
  payment_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  contract_id bigint NOT NULL REFERENCES public.contract(contract_id) ON DELETE RESTRICT,
  due_date date NOT NULL,
  paid_date date,
  amount numeric(16,2) NOT NULL CHECK (amount >= 0 AND amount <> 'NaN'::numeric),
  status text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending','paid','overdue')),
  UNIQUE (contract_id, due_date),
  CHECK ((status = 'paid') = (paid_date IS NOT NULL))
);
CREATE TABLE public.maintenance (
  maintenance_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  machine_id bigint NOT NULL REFERENCES public.machine(machine_id) ON DELETE RESTRICT,
  contract_id bigint REFERENCES public.contract(contract_id) ON DELETE RESTRICT,
  service_date date NOT NULL,
  issue text NOT NULL CHECK (btrim(issue) <> ''),
  cost numeric(16,2) NOT NULL CHECK (cost >= 0 AND cost <> 'NaN'::numeric),
  covered_by_contract boolean NOT NULL DEFAULT false,
  status text NOT NULL DEFAULT 'scheduled' CHECK (status IN ('scheduled','in_progress','completed','cancelled')),
  UNIQUE (machine_id, service_date, issue),
  CHECK (NOT covered_by_contract OR contract_id IS NOT NULL)
);
CREATE TABLE public.scan (
  scan_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  farm_id bigint NOT NULL REFERENCES public.farm(farm_id) ON DELETE RESTRICT,
  drone_id bigint NOT NULL REFERENCES public.machine(machine_id) ON DELETE RESTRICT,
  planned_by uuid NOT NULL,
  approved_by uuid,
  parent_scan_id bigint,
  related_mission_id bigint,
  scan_type text NOT NULL DEFAULT 'initial' CHECK (scan_type IN ('initial','follow_up','routine')),
  data_source text NOT NULL DEFAULT 'simulated' CHECK (data_source IN ('simulated','real_hardware')),
  scheduled_at timestamptz NOT NULL,
  approved_at timestamptz,
  flown_at timestamptz,
  completed_at timestamptz,
  status text NOT NULL DEFAULT 'pending_approval' CHECK (status IN ('pending_approval','scheduled','preparing','ready','in_progress','completed','cancelled')),
  created_at timestamptz NOT NULL DEFAULT now(),
  FOREIGN KEY (planned_by, farm_id) REFERENCES public.profiles(user_id, farm_id) ON DELETE RESTRICT,
  FOREIGN KEY (approved_by, farm_id) REFERENCES public.profiles(user_id, farm_id) ON DELETE RESTRICT,
  FOREIGN KEY (parent_scan_id, farm_id) REFERENCES public.scan(scan_id, farm_id) ON DELETE RESTRICT,
  UNIQUE (scan_id, farm_id),
  CHECK (parent_scan_id IS NULL OR parent_scan_id <> scan_id),
  CHECK ((approved_by IS NULL) = (approved_at IS NULL)),
  CHECK (status IN ('pending_approval','cancelled') OR approved_at IS NOT NULL),
  CHECK (status NOT IN ('in_progress','completed') OR flown_at IS NOT NULL),
  CHECK (status <> 'completed' OR completed_at IS NOT NULL),
  CHECK (completed_at IS NULL OR (flown_at IS NOT NULL AND completed_at >= flown_at)),
  CHECK (flown_at IS NULL OR (approved_at IS NOT NULL AND flown_at >= approved_at)),
  CHECK (scan_type <> 'follow_up' OR parent_scan_id IS NOT NULL)
);
CREATE TABLE public.zone_reading (
  reading_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  farm_id bigint NOT NULL,
  scan_id bigint NOT NULL,
  zone_id bigint NOT NULL,
  nitrogen_level numeric(7,3) NOT NULL CHECK (nitrogen_level BETWEEN 0 AND 100),
  phosphorus_level numeric(7,3) NOT NULL CHECK (phosphorus_level BETWEEN 0 AND 100),
  potassium_level numeric(7,3) NOT NULL CHECK (potassium_level BETWEEN 0 AND 100),
  nitrogen_rank text GENERATED ALWAYS AS (CASE WHEN nitrogen_level >= 95 THEN 'on_target' WHEN nitrogen_level >= 80 THEN 'slightly_low' WHEN nitrogen_level >= 65 THEN 'low' ELSE 'very_low' END) STORED,
  phosphorus_rank text GENERATED ALWAYS AS (CASE WHEN phosphorus_level >= 95 THEN 'on_target' WHEN phosphorus_level >= 80 THEN 'slightly_low' WHEN phosphorus_level >= 65 THEN 'low' ELSE 'very_low' END) STORED,
  potassium_rank text GENERATED ALWAYS AS (CASE WHEN potassium_level >= 95 THEN 'on_target' WHEN potassium_level >= 80 THEN 'slightly_low' WHEN potassium_level >= 65 THEN 'low' ELSE 'very_low' END) STORED,
  need_rank text GENERATED ALWAYS AS (CASE WHEN least(nitrogen_level,phosphorus_level,potassium_level) >= 95 THEN 'on_target' WHEN least(nitrogen_level,phosphorus_level,potassium_level) >= 80 THEN 'slightly_low' WHEN least(nitrogen_level,phosphorus_level,potassium_level) >= 65 THEN 'low' ELSE 'very_low' END) STORED,
  recorded_at timestamptz NOT NULL DEFAULT now(),
  FOREIGN KEY (scan_id, farm_id) REFERENCES public.scan(scan_id, farm_id) ON DELETE RESTRICT,
  FOREIGN KEY (zone_id, farm_id) REFERENCES public.zone(zone_id, farm_id) ON DELETE RESTRICT,
  UNIQUE (scan_id, zone_id)
);
CREATE TABLE public.application_plan (
  plan_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  farm_id bigint NOT NULL,
  scan_id bigint NOT NULL,
  parent_plan_id bigint,
  created_by uuid NOT NULL,
  signed_off_by uuid,
  approved_by uuid,
  rejected_by uuid,
  plan_type text NOT NULL DEFAULT 'initial' CHECK (plan_type IN ('initial','touch_up','routine')),
  revision_no integer NOT NULL DEFAULT 1 CHECK (revision_no > 0),
  farm_area_snapshot numeric(14,4) NOT NULL CHECK (farm_area_snapshot > 0 AND farm_area_snapshot <> 'NaN'::numeric),
  estimated_cost numeric(18,2) NOT NULL DEFAULT 0 CHECK (estimated_cost >= 0 AND estimated_cost <> 'NaN'::numeric),
  blanket_cost_estimate numeric(18,2) NOT NULL DEFAULT 0 CHECK (blanket_cost_estimate >= 0 AND blanket_cost_estimate <> 'NaN'::numeric),
  rejection_note text,
  submitted_at timestamptz,
  signed_off_at timestamptz,
  approved_at timestamptz,
  rejected_at timestamptz,
  status text NOT NULL DEFAULT 'draft' CHECK (status IN ('draft','pending_manager_approval','revision_required','pending_owner_approval','approved','in_progress','completed','partially_completed','cancelled')),
  created_at timestamptz NOT NULL DEFAULT now(),
  FOREIGN KEY (scan_id, farm_id) REFERENCES public.scan(scan_id, farm_id) ON DELETE RESTRICT,
  FOREIGN KEY (parent_plan_id, farm_id) REFERENCES public.application_plan(plan_id, farm_id) ON DELETE RESTRICT,
  FOREIGN KEY (created_by, farm_id) REFERENCES public.profiles(user_id, farm_id) ON DELETE RESTRICT,
  FOREIGN KEY (signed_off_by, farm_id) REFERENCES public.profiles(user_id, farm_id) ON DELETE RESTRICT,
  FOREIGN KEY (approved_by, farm_id) REFERENCES public.profiles(user_id, farm_id) ON DELETE RESTRICT,
  FOREIGN KEY (rejected_by, farm_id) REFERENCES public.profiles(user_id, farm_id) ON DELETE RESTRICT,
  UNIQUE (plan_id, farm_id), UNIQUE (parent_plan_id, revision_no),
  CHECK (parent_plan_id IS NULL OR parent_plan_id <> plan_id),
  CHECK ((signed_off_by IS NULL) = (signed_off_at IS NULL)),
  CHECK ((approved_by IS NULL) = (approved_at IS NULL)),
  CHECK ((rejected_by IS NULL) = (rejected_at IS NULL)),
  CHECK (status IN ('draft','cancelled') OR submitted_at IS NOT NULL),
  CHECK (status NOT IN ('pending_owner_approval','approved','in_progress','completed','partially_completed') OR signed_off_at IS NOT NULL),
  CHECK (status NOT IN ('approved','in_progress','completed','partially_completed') OR approved_at IS NOT NULL),
  CHECK (approved_at IS NULL OR (signed_off_at IS NOT NULL AND approved_at >= signed_off_at)),
  CHECK (signed_off_at IS NULL OR (submitted_at IS NOT NULL AND signed_off_at >= submitted_at)),
  CHECK (status <> 'revision_required' OR (rejected_at IS NOT NULL AND rejection_note IS NOT NULL AND btrim(rejection_note) <> '')),
  CHECK (plan_type <> 'touch_up' OR parent_plan_id IS NOT NULL)
);
CREATE TABLE public.mission (
  mission_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  plan_id bigint NOT NULL,
  farm_id bigint NOT NULL,
  robot_id bigint NOT NULL REFERENCES public.machine(machine_id) ON DELETE RESTRICT,
  executor_id uuid NOT NULL,
  started_by uuid,
  started_at timestamptz,
  ended_at timestamptz,
  load_confirmed boolean NOT NULL DEFAULT false,
  progress_pct numeric(7,3) NOT NULL DEFAULT 0 CHECK (progress_pct BETWEEN 0 AND 100),
  battery_level_pct numeric(7,3) NOT NULL DEFAULT 100 CHECK (battery_level_pct BETWEEN 0 AND 100),
  current_tank_kg numeric(14,4) NOT NULL DEFAULT 0 CHECK (current_tank_kg >= 0 AND current_tank_kg <> 'NaN'::numeric),
  data_source text NOT NULL DEFAULT 'simulated' CHECK (data_source IN ('simulated','real_hardware')),
  status text NOT NULL DEFAULT 'pending_preparation' CHECK (status IN ('pending_preparation','ready','in_progress','paused','completed','partially_completed','cancelled')),
  created_at timestamptz NOT NULL DEFAULT now(),
  FOREIGN KEY (plan_id, farm_id) REFERENCES public.application_plan(plan_id, farm_id) ON DELETE RESTRICT,
  FOREIGN KEY (executor_id, farm_id) REFERENCES public.profiles(user_id, farm_id) ON DELETE RESTRICT,
  FOREIGN KEY (started_by, farm_id) REFERENCES public.profiles(user_id, farm_id) ON DELETE RESTRICT,
  UNIQUE (mission_id, farm_id), UNIQUE (mission_id, plan_id, farm_id),
  CHECK ((started_by IS NULL) = (started_at IS NULL)),
  CHECK (status NOT IN ('in_progress','paused','completed','partially_completed') OR started_at IS NOT NULL),
  CHECK (status NOT IN ('completed','partially_completed') OR ended_at IS NOT NULL),
  CHECK (ended_at IS NULL OR (started_at IS NOT NULL AND ended_at >= started_at)),
  CHECK (status <> 'completed' OR progress_pct = 100),
  CHECK (status <> 'partially_completed' OR progress_pct < 100)
);
ALTER TABLE public.scan ADD CONSTRAINT scan_related_mission_fk
  FOREIGN KEY (related_mission_id, farm_id) REFERENCES public.mission(mission_id, farm_id) ON DELETE RESTRICT;
CREATE TABLE public.plan_item (
  item_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  plan_id bigint NOT NULL,
  farm_id bigint NOT NULL,
  zone_id bigint NOT NULL,
  product_id bigint NOT NULL REFERENCES public.product(product_id) ON DELETE RESTRICT,
  mission_id bigint,
  planting_id bigint NOT NULL,
  target_id bigint NOT NULL,
  growth_stage_snapshot varchar(60) NOT NULL,
  zone_area_snapshot numeric(14,4) NOT NULL CHECK (zone_area_snapshot > 0 AND zone_area_snapshot <> 'NaN'::numeric),
  max_rate_snapshot numeric(12,4) NOT NULL CHECK (max_rate_snapshot > 0 AND max_rate_snapshot <> 'NaN'::numeric),
  target_rate_snapshot numeric(12,4) NOT NULL CHECK (target_rate_snapshot >= 0 AND target_rate_snapshot <> 'NaN'::numeric),
  planned_rate_kg_per_feddan numeric(12,4) NOT NULL CHECK (planned_rate_kg_per_feddan > 0 AND planned_rate_kg_per_feddan <> 'NaN'::numeric),
  planned_quantity_kg numeric(18,6) GENERATED ALWAYS AS (round(planned_rate_kg_per_feddan * zone_area_snapshot, 6)) STORED,
  unit_price_snapshot numeric(14,4) NOT NULL CHECK (unit_price_snapshot >= 0 AND unit_price_snapshot <> 'NaN'::numeric),
  tank_no smallint NOT NULL DEFAULT 1 CHECK (tank_no > 0),
  sequence_no integer NOT NULL CHECK (sequence_no > 0),
  FOREIGN KEY (plan_id, farm_id) REFERENCES public.application_plan(plan_id, farm_id) ON DELETE RESTRICT,
  FOREIGN KEY (zone_id, farm_id) REFERENCES public.zone(zone_id, farm_id) ON DELETE RESTRICT,
  FOREIGN KEY (planting_id, farm_id) REFERENCES public.planting(planting_id, farm_id) ON DELETE RESTRICT,
  FOREIGN KEY (target_id, product_id) REFERENCES public.crop_nutrient_target(target_id, product_id) ON DELETE RESTRICT,
  FOREIGN KEY (mission_id, plan_id, farm_id) REFERENCES public.mission(mission_id, plan_id, farm_id) ON DELETE RESTRICT,
  UNIQUE (plan_id, zone_id, product_id), UNIQUE (plan_id, sequence_no),
  UNIQUE (item_id, mission_id, farm_id),
  CHECK (planned_rate_kg_per_feddan <= max_rate_snapshot)
);
CREATE TABLE public.application_record (
  record_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  mission_id bigint NOT NULL,
  item_id bigint NOT NULL,
  farm_id bigint NOT NULL,
  event_key uuid NOT NULL,
  applied_rate_kg_per_feddan numeric(12,4) NOT NULL CHECK (applied_rate_kg_per_feddan >= 0 AND applied_rate_kg_per_feddan <> 'NaN'::numeric),
  applied_quantity_kg numeric(18,6) NOT NULL CHECK (applied_quantity_kg > 0 AND applied_quantity_kg <> 'NaN'::numeric),
  completion_pct numeric(7,3) NOT NULL CHECK (completion_pct BETWEEN 0 AND 100),
  applied_at timestamptz NOT NULL DEFAULT now(),
  FOREIGN KEY (mission_id, farm_id) REFERENCES public.mission(mission_id, farm_id) ON DELETE RESTRICT,
  FOREIGN KEY (item_id, mission_id, farm_id) REFERENCES public.plan_item(item_id, mission_id, farm_id) ON DELETE RESTRICT,
  UNIQUE (mission_id, event_key)
);
CREATE TABLE public.alert (
  alert_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  mission_id bigint NOT NULL,
  farm_id bigint NOT NULL,
  zone_id bigint,
  resolved_by uuid,
  alert_type text NOT NULL CHECK (alert_type IN ('low_tank','low_battery','off_route','nozzle_blockage','equipment_failure')),
  severity text NOT NULL CHECK (severity IN ('low','medium','high','critical')),
  description text NOT NULL CHECK (btrim(description) <> ''),
  raised_at timestamptz NOT NULL DEFAULT now(),
  resolved_at timestamptz,
  resolution_note text,
  status text NOT NULL DEFAULT 'open' CHECK (status IN ('open','acknowledged','resolved')),
  FOREIGN KEY (mission_id, farm_id) REFERENCES public.mission(mission_id, farm_id) ON DELETE RESTRICT,
  FOREIGN KEY (zone_id, farm_id) REFERENCES public.zone(zone_id, farm_id) ON DELETE RESTRICT,
  FOREIGN KEY (resolved_by, farm_id) REFERENCES public.profiles(user_id, farm_id) ON DELETE RESTRICT,
  CHECK ((status = 'resolved') = (resolved_by IS NOT NULL AND resolved_at IS NOT NULL)),
  CHECK (status = 'resolved' OR (resolved_by IS NULL AND resolved_at IS NULL)),
  CHECK (resolved_at IS NULL OR (resolved_at >= raised_at AND resolution_note IS NOT NULL AND btrim(resolution_note) <> ''))
);
CREATE TABLE public.task_checklist (
  task_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  farm_id bigint NOT NULL,
  scan_id bigint,
  mission_id bigint,
  assigned_to uuid NOT NULL,
  completed_by uuid,
  task_type varchar(60) NOT NULL CHECK (btrim(task_type) <> ''),
  task_description text NOT NULL CHECK (btrim(task_description) <> ''),
  task_phase text NOT NULL DEFAULT 'preparation' CHECK (task_phase IN ('preparation','post_operation')),
  sequence_no integer NOT NULL CHECK (sequence_no > 0),
  is_required boolean NOT NULL DEFAULT true,
  status text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending','completed','skipped')),
  created_at timestamptz NOT NULL DEFAULT now(),
  completed_at timestamptz,
  FOREIGN KEY (scan_id, farm_id) REFERENCES public.scan(scan_id, farm_id) ON DELETE RESTRICT,
  FOREIGN KEY (mission_id, farm_id) REFERENCES public.mission(mission_id, farm_id) ON DELETE RESTRICT,
  FOREIGN KEY (assigned_to, farm_id) REFERENCES public.profiles(user_id, farm_id) ON DELETE RESTRICT,
  FOREIGN KEY (completed_by, farm_id) REFERENCES public.profiles(user_id, farm_id) ON DELETE RESTRICT,
  UNIQUE (scan_id, sequence_no), UNIQUE (mission_id, sequence_no),
  CHECK (num_nonnulls(scan_id, mission_id) = 1),
  CHECK (NOT (is_required AND status = 'skipped')),
  CHECK ((status = 'completed') = (completed_by IS NOT NULL AND completed_at IS NOT NULL)),
  CHECK (status = 'completed' OR (completed_by IS NULL AND completed_at IS NULL)),
  CHECK (completed_at IS NULL OR completed_at >= created_at)
);
CREATE TABLE public.tank_load (
  load_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  mission_id bigint NOT NULL,
  farm_id bigint NOT NULL,
  product_id bigint NOT NULL REFERENCES public.product(product_id) ON DELETE RESTRICT,
  loaded_by uuid NOT NULL,
  batch_no integer NOT NULL CHECK (batch_no > 0),
  tank_no smallint NOT NULL DEFAULT 1 CHECK (tank_no > 0),
  quantity_loaded_kg numeric(18,6) NOT NULL CHECK (quantity_loaded_kg > 0 AND quantity_loaded_kg <> 'NaN'::numeric),
  loaded_at timestamptz NOT NULL DEFAULT now(),
  safety_confirmed boolean NOT NULL DEFAULT false,
  FOREIGN KEY (mission_id, farm_id) REFERENCES public.mission(mission_id, farm_id) ON DELETE RESTRICT,
  FOREIGN KEY (loaded_by, farm_id) REFERENCES public.profiles(user_id, farm_id) ON DELETE RESTRICT,
  UNIQUE (mission_id, batch_no)
);

-- Supporting indexes: unique/exclusion constraints already create their own indexes.
CREATE INDEX profiles_farm_role_idx ON public.profiles(farm_id, role);
CREATE INDEX zone_farm_idx ON public.zone(farm_id);
CREATE INDEX planting_crop_idx ON public.planting(crop_id);
CREATE INDEX target_product_idx ON public.crop_nutrient_target(product_id);
CREATE INDEX machine_owner_idx ON public.machine(owner_farm_id);
CREATE INDEX contract_machine_machine_idx ON public.contract_machine(machine_id);
CREATE INDEX maintenance_contract_idx ON public.maintenance(contract_id);
CREATE INDEX scan_farm_schedule_idx ON public.scan(farm_id, scheduled_at DESC);
CREATE INDEX scan_drone_idx ON public.scan(drone_id);
CREATE INDEX scan_parent_idx ON public.scan(parent_scan_id);
CREATE INDEX scan_related_mission_idx ON public.scan(related_mission_id);
CREATE INDEX reading_zone_idx ON public.zone_reading(zone_id, recorded_at DESC);
CREATE INDEX plan_scan_idx ON public.application_plan(scan_id);
CREATE INDEX plan_farm_status_idx ON public.application_plan(farm_id, status);
CREATE INDEX mission_plan_idx ON public.mission(plan_id);
CREATE INDEX mission_robot_idx ON public.mission(robot_id, status);
CREATE INDEX plan_item_mission_idx ON public.plan_item(mission_id);
CREATE INDEX plan_item_zone_idx ON public.plan_item(zone_id);
CREATE INDEX plan_item_product_idx ON public.plan_item(product_id);
CREATE INDEX plan_item_planting_idx ON public.plan_item(planting_id);
CREATE INDEX plan_item_target_idx ON public.plan_item(target_id);
CREATE INDEX application_record_item_idx ON public.application_record(item_id, applied_at);
CREATE INDEX alert_farm_status_idx ON public.alert(farm_id, status, raised_at DESC);
CREATE INDEX alert_mission_idx ON public.alert(mission_id);
CREATE INDEX alert_zone_idx ON public.alert(zone_id);
CREATE INDEX checklist_assigned_idx ON public.task_checklist(assigned_to, status);
CREATE INDEX tank_load_product_idx ON public.tank_load(product_id);

-- Stable caller-supplied request keys will support retried future authenticated RPCs.
ALTER TABLE public.scan ADD COLUMN request_key uuid NOT NULL DEFAULT gen_random_uuid(),
  ADD UNIQUE (farm_id, request_key);
ALTER TABLE public.application_plan ADD COLUMN request_key uuid NOT NULL DEFAULT gen_random_uuid(),
  ADD UNIQUE (farm_id, request_key);
ALTER TABLE public.mission ADD COLUMN request_key uuid NOT NULL DEFAULT gen_random_uuid(),
  ADD UNIQUE (farm_id, request_key);
CREATE UNIQUE INDEX scan_one_busy_drone ON public.scan(drone_id)
  WHERE status IN ('preparing','ready','in_progress');
CREATE UNIQUE INDEX mission_one_busy_robot ON public.mission(robot_id)
  WHERE status IN ('ready','in_progress','paused');

CREATE FUNCTION nabta_private.actor_matches(actor uuid, actor_farm bigint, required_role text)
RETURNS void LANGUAGE plpgsql SECURITY INVOKER SET search_path = pg_catalog AS $fn$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.profiles p WHERE p.user_id = actor
    AND p.farm_id = actor_farm AND p.role = required_role AND p.is_active) THEN
    RAISE EXCEPTION 'Expected active % in the same farm', required_role USING ERRCODE = '23514';
  END IF;
END $fn$;

CREATE FUNCTION nabta_private.machine_matches(equipment bigint, operational_farm bigint, kind text, work_day date)
RETURNS void LANGUAGE plpgsql SECURITY INVOKER SET search_path = pg_catalog AS $fn$
DECLARE m public.machine%ROWTYPE;
BEGIN
  SELECT * INTO STRICT m FROM public.machine WHERE machine_id = equipment FOR UPDATE;
  IF m.machine_type <> kind OR m.status IN ('retired','under_maintenance')
    OR (m.owner_farm_id IS NOT NULL AND m.owner_farm_id <> operational_farm) THEN
    RAISE EXCEPTION 'Wrong machine type, ownership or availability' USING ERRCODE = '23514';
  END IF;
  IF m.owner_farm_id IS DISTINCT FROM operational_farm AND NOT EXISTS (
    SELECT 1 FROM public.contract_machine cm JOIN public.contract c USING (contract_id)
    WHERE cm.machine_id = equipment AND c.farm_id = operational_farm
      AND c.status = 'active' AND cm.assignment_status = 'active'
      AND work_day BETWEEN cm.start_date AND cm.end_date
  ) THEN
    RAISE EXCEPTION 'Machine has no active farm assignment on work day' USING ERRCODE = '23514';
  END IF;
END $fn$;

CREATE FUNCTION nabta_private.reject_history_change()
RETURNS trigger LANGUAGE plpgsql SECURITY INVOKER SET search_path = pg_catalog AS $fn$
BEGIN
  RAISE EXCEPTION '% history cannot be %', TG_TABLE_NAME, TG_OP USING ERRCODE = '23514';
END $fn$;

CREATE FUNCTION nabta_private.keep_keys()
RETURNS trigger LANGUAGE plpgsql SECURITY INVOKER SET search_path = pg_catalog AS $fn$
DECLARE k text;
BEGIN
  FOREACH k IN ARRAY TG_ARGV LOOP
    IF to_jsonb(NEW)->k IS DISTINCT FROM to_jsonb(OLD)->k THEN
      RAISE EXCEPTION '% identity/reference % is immutable', TG_TABLE_NAME, k USING ERRCODE = '23514';
    END IF;
  END LOOP;
  RETURN NEW;
END $fn$;

CREATE FUNCTION nabta_private.layout_guard()
RETURNS trigger LANGUAGE plpgsql SECURITY INVOKER SET search_path = pg_catalog AS $fn$
DECLARE f bigint; parent_area numeric; used_area numeric;
BEGIN
  f := NEW.farm_id;
  -- One layout mutation per farm at a time. RPCs must retain this lock discipline.
  PERFORM pg_advisory_xact_lock(hashtextextended('nabta-layout:' || f::text, 0));
  IF TG_TABLE_NAME = 'farm' THEN
    SELECT coalesce(sum(area_feddans),0) INTO used_area FROM public.block WHERE farm_id = f;
    IF used_area > NEW.total_feddans THEN RAISE EXCEPTION 'Farm area smaller than its blocks' USING ERRCODE = '23514'; END IF;
  ELSIF TG_TABLE_NAME = 'block' THEN
    SELECT total_feddans INTO parent_area FROM public.farm WHERE farm_id = f FOR UPDATE;
    SELECT coalesce(sum(area_feddans),0) INTO used_area FROM public.block WHERE farm_id = f AND block_id <> NEW.block_id;
    IF used_area + NEW.area_feddans > parent_area THEN RAISE EXCEPTION 'Blocks exceed farm area' USING ERRCODE = '23514'; END IF;
    SELECT coalesce(sum(area_feddans),0) INTO used_area FROM public.zone WHERE block_id = NEW.block_id;
    IF used_area > NEW.area_feddans THEN RAISE EXCEPTION 'Block area smaller than its zones' USING ERRCODE = '23514'; END IF;
  ELSE
    SELECT area_feddans INTO parent_area FROM public.block WHERE block_id = NEW.block_id FOR UPDATE;
    SELECT coalesce(sum(area_feddans),0) INTO used_area FROM public.zone WHERE block_id = NEW.block_id AND zone_id <> NEW.zone_id;
    IF used_area + NEW.area_feddans > parent_area THEN RAISE EXCEPTION 'Zones exceed block area' USING ERRCODE = '23514'; END IF;
  END IF;
  RETURN NEW;
END $fn$;
CREATE TRIGGER farm_layout BEFORE UPDATE ON public.farm FOR EACH ROW EXECUTE FUNCTION nabta_private.layout_guard();
CREATE TRIGGER block_layout BEFORE INSERT OR UPDATE ON public.block FOR EACH ROW EXECUTE FUNCTION nabta_private.layout_guard();
CREATE TRIGGER zone_layout BEFORE INSERT OR UPDATE ON public.zone FOR EACH ROW EXECUTE FUNCTION nabta_private.layout_guard();

CREATE FUNCTION nabta_private.profile_guard()
RETURNS trigger LANGUAGE plpgsql SECURITY INVOKER SET search_path = pg_catalog AS $fn$
BEGIN
  IF current_user IN ('anon','authenticated') THEN
    RAISE EXCEPTION 'Profile provisioning requires a trusted backend operation' USING ERRCODE = '42501';
  END IF;
  IF TG_OP = 'UPDATE' AND OLD.farm_id IS NOT NULL AND NEW.farm_id IS DISTINCT FROM OLD.farm_id THEN
    RAISE EXCEPTION 'Farm transfers are outside this version' USING ERRCODE = '23514';
  END IF;
  RETURN NEW;
END $fn$;
CREATE TRIGGER profile_provisioning BEFORE INSERT OR UPDATE ON public.profiles FOR EACH ROW EXECUTE FUNCTION nabta_private.profile_guard();

CREATE FUNCTION nabta_private.planting_guard()
RETURNS trigger LANGUAGE plpgsql SECURITY INVOKER SET search_path = pg_catalog AS $fn$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.crop_nutrient_target t WHERE t.crop_id = NEW.crop_id AND t.growth_stage = NEW.growth_stage) THEN
    RAISE EXCEPTION 'Growth stage is not configured for this crop' USING ERRCODE = '23514';
  END IF;
  IF TG_OP = 'UPDATE' AND OLD.status <> 'active' AND NEW IS DISTINCT FROM OLD THEN
    RAISE EXCEPTION 'Finished plantings are historical' USING ERRCODE = '23514';
  END IF;
  RETURN NEW;
END $fn$;
CREATE TRIGGER planting_validation BEFORE INSERT OR UPDATE ON public.planting FOR EACH ROW EXECUTE FUNCTION nabta_private.planting_guard();

CREATE FUNCTION nabta_private.assignment_guard()
RETURNS trigger LANGUAGE plpgsql SECURITY INVOKER SET search_path = pg_catalog AS $fn$
DECLARE c public.contract%ROWTYPE;
BEGIN
  SELECT * INTO STRICT c FROM public.contract WHERE contract_id = NEW.contract_id FOR UPDATE;
  IF c.contract_type = 'support_plan' OR NEW.start_date < c.start_date OR NEW.end_date > c.end_date THEN
    RAISE EXCEPTION 'Equipment assignment must fit an equipment contract' USING ERRCODE = '23514';
  END IF;
  IF NEW.assignment_status = 'active' AND c.status <> 'active' THEN
    RAISE EXCEPTION 'An active assignment needs an active contract' USING ERRCODE = '23514';
  END IF;
  IF EXISTS (SELECT 1 FROM public.machine m WHERE m.machine_id = NEW.machine_id
    AND m.owner_farm_id IS NOT NULL AND m.owner_farm_id <> c.farm_id) THEN
    RAISE EXCEPTION 'A farm-owned machine cannot be leased to a different farm' USING ERRCODE = '23514';
  END IF;
  RETURN NEW;
END $fn$;
CREATE TRIGGER contract_machine_validation BEFORE INSERT OR UPDATE ON public.contract_machine FOR EACH ROW EXECUTE FUNCTION nabta_private.assignment_guard();
CREATE FUNCTION nabta_private.contract_guard()
RETURNS trigger LANGUAGE plpgsql SECURITY INVOKER SET search_path = pg_catalog AS $fn$
BEGIN
  IF EXISTS (SELECT 1 FROM public.contract_machine cm WHERE cm.contract_id = OLD.contract_id
    AND (cm.start_date < NEW.start_date OR cm.end_date > NEW.end_date
      OR NEW.contract_type = 'support_plan'
      OR (cm.assignment_status = 'active' AND NEW.status <> 'active'))) THEN
    RAISE EXCEPTION 'Update equipment assignments before changing their contract' USING ERRCODE = '23514';
  END IF;
  RETURN NEW;
END $fn$;
CREATE TRIGGER contract_validation BEFORE UPDATE ON public.contract FOR EACH ROW EXECUTE FUNCTION nabta_private.contract_guard();
CREATE FUNCTION nabta_private.maintenance_guard()
RETURNS trigger LANGUAGE plpgsql SECURITY INVOKER SET search_path = pg_catalog AS $fn$
BEGIN
  IF NEW.contract_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM public.contract_machine cm
    WHERE cm.contract_id = NEW.contract_id AND cm.machine_id = NEW.machine_id
      AND NEW.service_date BETWEEN cm.start_date AND cm.end_date) THEN
    RAISE EXCEPTION 'Maintenance contract must cover the machine and service date' USING ERRCODE = '23514';
  END IF;
  RETURN NEW;
END $fn$;
CREATE TRIGGER maintenance_validation BEFORE INSERT OR UPDATE ON public.maintenance FOR EACH ROW EXECUTE FUNCTION nabta_private.maintenance_guard();

CREATE FUNCTION nabta_private.preparation_complete(kind text, operational_id bigint)
RETURNS boolean LANGUAGE sql SECURITY INVOKER SET search_path = pg_catalog AS $fn$
  SELECT EXISTS (SELECT 1 FROM public.task_checklist t WHERE t.is_required AND t.task_phase = 'preparation'
    AND ((kind = 'scan' AND t.scan_id = operational_id) OR (kind = 'mission' AND t.mission_id = operational_id)))
  AND NOT EXISTS (SELECT 1 FROM public.task_checklist t WHERE t.is_required AND t.task_phase = 'preparation'
    AND t.status <> 'completed'
    AND ((kind = 'scan' AND t.scan_id = operational_id) OR (kind = 'mission' AND t.mission_id = operational_id)))
$fn$;

CREATE FUNCTION nabta_private.scan_guard()
RETURNS trigger LANGUAGE plpgsql SECURITY INVOKER SET search_path = pg_catalog AS $fn$
BEGIN
  IF TG_OP = 'INSERT' THEN
    IF NEW.status <> 'pending_approval' OR NEW.approved_by IS NOT NULL OR NEW.flown_at IS NOT NULL OR NEW.completed_at IS NOT NULL THEN
      RAISE EXCEPTION 'New scans must request approval' USING ERRCODE = '23514';
    END IF;
    PERFORM nabta_private.actor_matches(NEW.planned_by, NEW.farm_id, 'operator');
    PERFORM nabta_private.machine_matches(NEW.drone_id, NEW.farm_id, 'drone', (NEW.scheduled_at AT TIME ZONE 'Africa/Cairo')::date);
    IF NEW.parent_scan_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM public.scan s WHERE s.scan_id = NEW.parent_scan_id AND s.status = 'completed') THEN
      RAISE EXCEPTION 'Parent scan must be completed' USING ERRCODE = '23514';
    END IF;
    IF NEW.related_mission_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM public.mission m
      JOIN public.application_plan p USING (plan_id) WHERE m.mission_id = NEW.related_mission_id
      AND m.status IN ('completed','partially_completed') AND p.scan_id = NEW.parent_scan_id) THEN
      RAISE EXCEPTION 'Follow-up must evaluate a finished mission based on its parent scan' USING ERRCODE = '23514';
    END IF;
  ELSE
    IF OLD.status IN ('completed','cancelled') AND NEW IS DISTINCT FROM OLD THEN
      RAISE EXCEPTION 'Finished scans are immutable' USING ERRCODE = '23514';
    END IF;
    IF NEW.status IS DISTINCT FROM OLD.status AND NOT (
      (OLD.status = 'pending_approval' AND NEW.status IN ('scheduled','cancelled')) OR
      (OLD.status = 'scheduled' AND NEW.status IN ('preparing','cancelled')) OR
      (OLD.status = 'preparing' AND NEW.status IN ('ready','cancelled')) OR
      (OLD.status = 'ready' AND NEW.status IN ('in_progress','cancelled')) OR
      (OLD.status = 'in_progress' AND NEW.status IN ('completed','cancelled'))) THEN
      RAISE EXCEPTION 'Invalid scan transition' USING ERRCODE = '23514';
    END IF;
    IF NEW.approved_by IS DISTINCT FROM OLD.approved_by OR NEW.approved_at IS DISTINCT FROM OLD.approved_at THEN
      IF OLD.status <> 'pending_approval' OR NEW.status <> 'scheduled' THEN
        RAISE EXCEPTION 'Approval only occurs while scheduling' USING ERRCODE = '23514';
      END IF;
      PERFORM nabta_private.actor_matches(NEW.approved_by, NEW.farm_id, 'owner');
    END IF;
    IF NEW.status IN ('ready','in_progress') AND NOT nabta_private.preparation_complete('scan', NEW.scan_id) THEN
      RAISE EXCEPTION 'Drone preparation is incomplete' USING ERRCODE = '23514';
    END IF;
    IF NEW.status = 'completed' AND NOT EXISTS (SELECT 1 FROM public.zone_reading r WHERE r.scan_id = NEW.scan_id) THEN
      RAISE EXCEPTION 'Completed scans need readings (partial coverage is allowed)' USING ERRCODE = '23514';
    END IF;
  END IF;
  RETURN NEW;
END $fn$;
CREATE TRIGGER scan_validation BEFORE INSERT OR UPDATE ON public.scan FOR EACH ROW EXECUTE FUNCTION nabta_private.scan_guard();

CREATE FUNCTION nabta_private.reading_guard()
RETURNS trigger LANGUAGE plpgsql SECURITY INVOKER SET search_path = pg_catalog AS $fn$
DECLARE s public.scan%ROWTYPE;
BEGIN
  SELECT * INTO STRICT s FROM public.scan WHERE scan_id = NEW.scan_id FOR UPDATE;
  IF s.status <> 'in_progress' OR NEW.recorded_at < s.flown_at THEN
    RAISE EXCEPTION 'Readings require an active scan and valid timestamp' USING ERRCODE = '23514';
  END IF;
  RETURN NEW;
END $fn$;
CREATE TRIGGER reading_validation BEFORE INSERT ON public.zone_reading FOR EACH ROW EXECUTE FUNCTION nabta_private.reading_guard();

CREATE FUNCTION nabta_private.plan_guard()
RETURNS trigger LANGUAGE plpgsql SECURITY INVOKER SET search_path = pg_catalog AS $fn$
DECLARE parent public.application_plan%ROWTYPE; total numeric; baseline numeric;
BEGIN
  IF TG_OP = 'INSERT' THEN
    IF NEW.status <> 'draft' OR num_nonnulls(NEW.signed_off_by,NEW.approved_by,NEW.rejected_by,NEW.submitted_at) <> 0 THEN
      RAISE EXCEPTION 'New plans begin as unapproved drafts' USING ERRCODE = '23514';
    END IF;
    PERFORM nabta_private.actor_matches(NEW.created_by, NEW.farm_id, 'operator');
    IF NOT EXISTS (SELECT 1 FROM public.scan s WHERE s.scan_id = NEW.scan_id AND s.status = 'completed') THEN
      RAISE EXCEPTION 'Plans require a completed scan' USING ERRCODE = '23514';
    END IF;
    SELECT total_feddans INTO NEW.farm_area_snapshot FROM public.farm WHERE farm_id = NEW.farm_id;
    IF NEW.parent_plan_id IS NOT NULL THEN
      SELECT * INTO STRICT parent FROM public.application_plan WHERE plan_id = NEW.parent_plan_id FOR UPDATE;
      IF NEW.revision_no <> parent.revision_no + 1 OR parent.status NOT IN ('revision_required','completed','partially_completed','cancelled') THEN
        RAISE EXCEPTION 'Revision/touch-up must follow a closed predecessor with the next revision number' USING ERRCODE = '23514';
      END IF;
    ELSIF NEW.revision_no <> 1 THEN
      RAISE EXCEPTION 'Root plans start at revision one' USING ERRCODE = '23514';
    END IF;
  ELSE
    IF OLD.status IN ('revision_required','completed','partially_completed','cancelled') AND NEW IS DISTINCT FROM OLD THEN
      RAISE EXCEPTION 'Closed plans are historical; create a successor' USING ERRCODE = '23514';
    END IF;
    IF NEW.status IS DISTINCT FROM OLD.status AND NOT (
      (OLD.status = 'draft' AND NEW.status IN ('pending_manager_approval','cancelled')) OR
      (OLD.status = 'pending_manager_approval' AND NEW.status IN ('pending_owner_approval','revision_required','cancelled')) OR
      (OLD.status = 'pending_owner_approval' AND NEW.status IN ('approved','revision_required','cancelled')) OR
      (OLD.status = 'approved' AND NEW.status IN ('in_progress','cancelled')) OR
      (OLD.status = 'in_progress' AND NEW.status IN ('completed','partially_completed','cancelled'))) THEN
      RAISE EXCEPTION 'Invalid plan transition' USING ERRCODE = '23514';
    END IF;
    IF OLD.status <> 'draft' AND ROW(NEW.estimated_cost,NEW.blanket_cost_estimate,NEW.farm_area_snapshot,NEW.submitted_at)
      IS DISTINCT FROM ROW(OLD.estimated_cost,OLD.blanket_cost_estimate,OLD.farm_area_snapshot,OLD.submitted_at) THEN
      RAISE EXCEPTION 'Submitted budget snapshots are immutable' USING ERRCODE = '23514';
    END IF;
    IF NEW.farm_area_snapshot IS DISTINCT FROM OLD.farm_area_snapshot THEN
      RAISE EXCEPTION 'Farm area snapshot is immutable' USING ERRCODE = '23514'; END IF;
    IF OLD.signed_off_by IS NOT NULL AND ROW(NEW.signed_off_by,NEW.signed_off_at) IS DISTINCT FROM ROW(OLD.signed_off_by,OLD.signed_off_at) THEN
      RAISE EXCEPTION 'Sign-off is immutable' USING ERRCODE = '23514';
    END IF;
    IF OLD.approved_by IS NOT NULL AND ROW(NEW.approved_by,NEW.approved_at) IS DISTINCT FROM ROW(OLD.approved_by,OLD.approved_at) THEN
      RAISE EXCEPTION 'Approval is immutable' USING ERRCODE = '23514';
    END IF;
    IF NEW.status = 'pending_manager_approval' AND OLD.status = 'draft' THEN
      SELECT sum(planned_quantity_kg * unit_price_snapshot) INTO total FROM public.plan_item WHERE plan_id = NEW.plan_id;
      IF total IS NULL THEN RAISE EXCEPTION 'Submitted plans need items' USING ERRCODE = '23514'; END IF;
      IF EXISTS (SELECT 1 FROM public.plan_item i JOIN public.product p USING (product_id)
        JOIN public.planting pl USING (planting_id) JOIN public.crop_nutrient_target t USING (target_id)
        WHERE i.plan_id = NEW.plan_id AND (NOT p.is_active OR i.planned_rate_kg_per_feddan > p.max_rate_kg_per_feddan
          OR NOT t.application_allowed OR pl.status <> 'active' OR pl.growth_stage <> i.growth_stage_snapshot)) THEN
        RAISE EXCEPTION 'Rates, product or crop stage require revision' USING ERRCODE = '23514';
      END IF;
      SELECT sum(x.rate * x.price * NEW.farm_area_snapshot) INTO baseline FROM
        (SELECT product_id, max(planned_rate_kg_per_feddan) rate, max(unit_price_snapshot) price
         FROM public.plan_item WHERE plan_id = NEW.plan_id GROUP BY product_id) x;
      NEW.estimated_cost := round(total,2); NEW.blanket_cost_estimate := round(baseline,2);
    END IF;
    IF NEW.signed_off_by IS DISTINCT FROM OLD.signed_off_by THEN
      IF OLD.status <> 'pending_manager_approval' OR NEW.status <> 'pending_owner_approval' THEN
        RAISE EXCEPTION 'Manager sign-off is out of sequence' USING ERRCODE = '23514'; END IF;
      PERFORM nabta_private.actor_matches(NEW.signed_off_by, NEW.farm_id, 'manager');
    END IF;
    IF NEW.approved_by IS DISTINCT FROM OLD.approved_by THEN
      IF OLD.status <> 'pending_owner_approval' OR NEW.status <> 'approved' OR OLD.signed_off_by IS NULL THEN
        RAISE EXCEPTION 'Owner approval requires prior manager sign-off' USING ERRCODE = '23514'; END IF;
      PERFORM nabta_private.actor_matches(NEW.approved_by, NEW.farm_id, 'owner');
    END IF;
    IF NEW.rejected_by IS DISTINCT FROM OLD.rejected_by THEN
      IF NEW.status <> 'revision_required' THEN RAISE EXCEPTION 'Rejection needs revision_required' USING ERRCODE = '23514'; END IF;
      PERFORM nabta_private.actor_matches(NEW.rejected_by, NEW.farm_id,
        CASE WHEN OLD.status = 'pending_manager_approval' THEN 'manager' ELSE 'owner' END);
    END IF;
    IF NEW.status = 'cancelled' AND OLD.status <> 'cancelled' AND EXISTS (
      SELECT 1 FROM public.mission m WHERE m.plan_id = NEW.plan_id
      AND m.status NOT IN ('completed','partially_completed','cancelled')) THEN
      RAISE EXCEPTION 'Close/cancel child missions before cancelling a plan' USING ERRCODE = '23514'; END IF;
    IF NEW.status IN ('completed','partially_completed') AND OLD.status = 'in_progress' THEN
      IF NOT EXISTS (SELECT 1 FROM public.mission m WHERE m.plan_id = NEW.plan_id)
        OR EXISTS (SELECT 1 FROM public.mission m WHERE m.plan_id = NEW.plan_id AND m.status NOT IN ('completed','partially_completed','cancelled')) THEN
        RAISE EXCEPTION 'Finish missions before closing a plan' USING ERRCODE = '23514'; END IF;
      IF NEW.status = 'completed' AND EXISTS (SELECT 1 FROM public.plan_item i WHERE i.plan_id = NEW.plan_id
        AND coalesce((SELECT sum(r.applied_quantity_kg) FROM public.application_record r WHERE r.item_id = i.item_id),0) <> i.planned_quantity_kg) THEN
        RAISE EXCEPTION 'Full plan completion requires every planned quantity' USING ERRCODE = '23514'; END IF;
      IF NEW.status = 'partially_completed' AND NOT EXISTS (SELECT 1 FROM public.plan_item i WHERE i.plan_id = NEW.plan_id
        AND coalesce((SELECT sum(r.applied_quantity_kg) FROM public.application_record r WHERE r.item_id = i.item_id),0) < i.planned_quantity_kg) THEN
        RAISE EXCEPTION 'Partial plan must have incomplete work' USING ERRCODE = '23514'; END IF;
    END IF;
  END IF;
  RETURN NEW;
END $fn$;
CREATE TRIGGER plan_validation BEFORE INSERT OR UPDATE ON public.application_plan FOR EACH ROW EXECUTE FUNCTION nabta_private.plan_guard();

CREATE FUNCTION nabta_private.item_guard()
RETURNS trigger LANGUAGE plpgsql SECURITY INVOKER SET search_path = pg_catalog AS $fn$
DECLARE p public.application_plan%ROWTYPE; z public.zone%ROWTYPE; pl public.planting%ROWTYPE;
  t public.crop_nutrient_target%ROWTYPE; pr public.product%ROWTYPE; mission_status text;
BEGIN
  IF TG_OP = 'DELETE' THEN
    SELECT * INTO STRICT p FROM public.application_plan WHERE plan_id = OLD.plan_id FOR UPDATE;
    IF p.status <> 'draft' THEN RAISE EXCEPTION 'Submitted items cannot be deleted' USING ERRCODE = '23514'; END IF;
    RETURN OLD;
  END IF;
  SELECT * INTO STRICT p FROM public.application_plan WHERE plan_id = NEW.plan_id FOR UPDATE;
  IF TG_OP = 'UPDATE' AND p.status <> 'draft' THEN
    IF (to_jsonb(NEW) - 'mission_id' - 'planned_quantity_kg') IS DISTINCT FROM (to_jsonb(OLD) - 'mission_id' - 'planned_quantity_kg') THEN
      RAISE EXCEPTION 'Submitted item contents are immutable' USING ERRCODE = '23514'; END IF;
    IF p.status NOT IN ('approved','in_progress') THEN
      RAISE EXCEPTION 'Mission assignment requires approval' USING ERRCODE = '23514'; END IF;
    IF OLD.mission_id IS NOT NULL THEN
      SELECT status INTO mission_status FROM public.mission WHERE mission_id = OLD.mission_id FOR UPDATE;
      IF mission_status <> 'pending_preparation' THEN RAISE EXCEPTION 'Prepared mission assignments are locked' USING ERRCODE = '23514'; END IF;
    END IF;
  ELSE
    IF p.status <> 'draft' OR NEW.mission_id IS NOT NULL THEN
      RAISE EXCEPTION 'Create/edit draft items before assigning missions' USING ERRCODE = '23514'; END IF;
    SELECT * INTO STRICT z FROM public.zone WHERE zone_id = NEW.zone_id;
    SELECT * INTO STRICT pl FROM public.planting WHERE planting_id = NEW.planting_id;
    SELECT * INTO STRICT t FROM public.crop_nutrient_target WHERE target_id = NEW.target_id;
    SELECT * INTO STRICT pr FROM public.product WHERE product_id = NEW.product_id;
    IF pl.block_id <> z.block_id OR pl.status <> 'active' OR t.crop_id <> pl.crop_id
      OR t.product_id <> pr.product_id OR t.growth_stage <> pl.growth_stage OR NOT t.application_allowed OR NOT pr.is_active THEN
      RAISE EXCEPTION 'Item crop, stage, zone or product is incompatible' USING ERRCODE = '23514'; END IF;
    IF NOT EXISTS (SELECT 1 FROM public.zone_reading r WHERE r.scan_id = p.scan_id AND r.zone_id = NEW.zone_id) THEN
      RAISE EXCEPTION 'Plan zone must have a reading in the source scan' USING ERRCODE = '23514'; END IF;
    NEW.zone_area_snapshot := z.area_feddans; NEW.growth_stage_snapshot := pl.growth_stage;
    NEW.max_rate_snapshot := pr.max_rate_kg_per_feddan; NEW.target_rate_snapshot := t.target_rate_kg_per_feddan;
    NEW.unit_price_snapshot := pr.unit_price;
  END IF;
  IF NEW.mission_id IS NOT NULL THEN
    SELECT m.status INTO mission_status FROM public.mission m JOIN public.machine r ON r.machine_id = m.robot_id
      WHERE m.mission_id = NEW.mission_id AND m.plan_id = NEW.plan_id AND m.farm_id = NEW.farm_id AND NEW.tank_no <= r.tank_count FOR UPDATE OF m;
    IF mission_status IS DISTINCT FROM 'pending_preparation' THEN
      RAISE EXCEPTION 'Assign only to a compatible unprepared mission' USING ERRCODE = '23514'; END IF;
  END IF;
  RETURN NEW;
END $fn$;
CREATE TRIGGER item_validation BEFORE INSERT OR UPDATE OR DELETE ON public.plan_item FOR EACH ROW EXECUTE FUNCTION nabta_private.item_guard();

CREATE FUNCTION nabta_private.mission_guard()
RETURNS trigger LANGUAGE plpgsql SECURITY INVOKER SET search_path = pg_catalog AS $fn$
DECLARE p public.application_plan%ROWTYPE; capacity numeric; planned numeric; actual numeric; first_product bigint;
BEGIN
  SELECT * INTO STRICT p FROM public.application_plan WHERE plan_id = NEW.plan_id FOR UPDATE;
  IF TG_OP = 'INSERT' THEN
    IF p.status NOT IN ('approved','in_progress') OR NEW.status <> 'pending_preparation'
      OR NEW.started_by IS NOT NULL OR NEW.ended_at IS NOT NULL THEN
      RAISE EXCEPTION 'New missions need an approved plan and preparation' USING ERRCODE = '23514'; END IF;
    PERFORM nabta_private.actor_matches(NEW.executor_id, NEW.farm_id, 'executor');
    PERFORM nabta_private.machine_matches(NEW.robot_id, NEW.farm_id, 'robot', (NEW.created_at AT TIME ZONE 'Africa/Cairo')::date);
  ELSE
    IF OLD.status IN ('completed','partially_completed','cancelled') AND NEW IS DISTINCT FROM OLD THEN
      RAISE EXCEPTION 'Finished missions are historical' USING ERRCODE = '23514'; END IF;
    IF NEW.status IS DISTINCT FROM OLD.status AND NOT (
      (OLD.status = 'pending_preparation' AND NEW.status IN ('ready','cancelled')) OR
      (OLD.status = 'ready' AND NEW.status IN ('in_progress','cancelled')) OR
      (OLD.status = 'in_progress' AND NEW.status IN ('paused','completed','partially_completed','cancelled')) OR
      (OLD.status = 'paused' AND NEW.status IN ('in_progress','partially_completed','cancelled'))) THEN
      RAISE EXCEPTION 'Invalid mission transition' USING ERRCODE = '23514'; END IF;
    IF OLD.started_by IS NOT NULL AND ROW(NEW.started_by,NEW.started_at) IS DISTINCT FROM ROW(OLD.started_by,OLD.started_at) THEN
      RAISE EXCEPTION 'Mission start identity/time is immutable' USING ERRCODE = '23514'; END IF;
    IF NEW.status IN ('ready','in_progress') THEN
      IF p.status NOT IN ('approved','in_progress') OR p.approved_by IS NULL
        OR NOT nabta_private.preparation_complete('mission', NEW.mission_id) OR NOT NEW.load_confirmed THEN
        RAISE EXCEPTION 'Approval, preparation and loading are required' USING ERRCODE = '23514'; END IF;
      SELECT product_id INTO first_product FROM public.plan_item WHERE mission_id = NEW.mission_id ORDER BY sequence_no LIMIT 1;
      IF first_product IS NULL OR NOT EXISTS (SELECT 1 FROM public.tank_load l
        WHERE l.mission_id = NEW.mission_id AND l.product_id = first_product AND l.safety_confirmed) THEN
        RAISE EXCEPTION 'First ordered product must be loaded safely' USING ERRCODE = '23514'; END IF;
      IF NEW.status = 'in_progress' THEN
        PERFORM nabta_private.actor_matches(NEW.started_by, NEW.farm_id, 'operator');
        IF EXISTS (SELECT 1 FROM public.alert a WHERE a.mission_id = NEW.mission_id AND a.status <> 'resolved') THEN
          RAISE EXCEPTION 'Resolve mission alerts before starting/resuming' USING ERRCODE = '23514'; END IF;
      END IF;
    END IF;
    IF NEW.status IN ('completed','partially_completed') AND NEW.status IS DISTINCT FROM OLD.status THEN
      SELECT sum(planned_quantity_kg) INTO planned FROM public.plan_item WHERE mission_id = NEW.mission_id;
      SELECT coalesce(sum(applied_quantity_kg),0) INTO actual FROM public.application_record WHERE mission_id = NEW.mission_id;
      IF planned IS NULL THEN RAISE EXCEPTION 'Mission has no assigned items' USING ERRCODE = '23514'; END IF;
      NEW.progress_pct := CASE WHEN actual = planned THEN 100 ELSE least(99.999,round(actual / planned * 100,3)) END;
      IF NEW.status = 'completed' AND actual <> planned THEN
        RAISE EXCEPTION 'Incomplete application cannot be marked completed' USING ERRCODE = '23514'; END IF;
      IF NEW.status = 'partially_completed' AND actual >= planned THEN
        RAISE EXCEPTION 'Full application cannot be marked partial' USING ERRCODE = '23514'; END IF;
    END IF;
  END IF;
  SELECT tank_capacity_kg * tank_count INTO capacity FROM public.machine WHERE machine_id = NEW.robot_id;
  IF NEW.current_tank_kg > capacity THEN RAISE EXCEPTION 'Tank telemetry exceeds robot capacity' USING ERRCODE = '23514'; END IF;
  RETURN NEW;
END $fn$;
CREATE TRIGGER mission_validation BEFORE INSERT OR UPDATE ON public.mission FOR EACH ROW EXECUTE FUNCTION nabta_private.mission_guard();

CREATE FUNCTION nabta_private.task_guard()
RETURNS trigger LANGUAGE plpgsql SECURITY INVOKER SET search_path = pg_catalog AS $fn$
DECLARE parent_status text; expected_executor uuid;
BEGIN
  PERFORM nabta_private.actor_matches(NEW.assigned_to, NEW.farm_id, 'executor');
  IF NEW.scan_id IS NOT NULL THEN
    SELECT status INTO parent_status FROM public.scan WHERE scan_id = NEW.scan_id FOR UPDATE;
  ELSE
    SELECT status,executor_id INTO parent_status,expected_executor FROM public.mission WHERE mission_id = NEW.mission_id FOR UPDATE;
    IF NEW.assigned_to IS DISTINCT FROM expected_executor THEN RAISE EXCEPTION 'Task executor must match mission' USING ERRCODE = '23514'; END IF;
  END IF;
  IF NEW.task_phase = 'preparation' AND parent_status NOT IN ('pending_approval','scheduled','preparing','pending_preparation') THEN
    RAISE EXCEPTION 'Preparation is frozen once equipment is ready' USING ERRCODE = '23514'; END IF;
  IF TG_OP = 'UPDATE' AND OLD.status = 'completed' AND NEW IS DISTINCT FROM OLD THEN
    RAISE EXCEPTION 'Completed tasks are immutable' USING ERRCODE = '23514'; END IF;
  IF NEW.completed_by IS NOT NULL THEN
    PERFORM nabta_private.actor_matches(NEW.completed_by, NEW.farm_id, 'executor');
    IF NEW.completed_by <> NEW.assigned_to THEN RAISE EXCEPTION 'Assigned executor must confirm task' USING ERRCODE = '23514'; END IF;
  END IF;
  RETURN NEW;
END $fn$;
CREATE TRIGGER checklist_validation BEFORE INSERT OR UPDATE ON public.task_checklist FOR EACH ROW EXECUTE FUNCTION nabta_private.task_guard();

CREATE FUNCTION nabta_private.load_guard()
RETURNS trigger LANGUAGE plpgsql SECURITY INVOKER SET search_path = pg_catalog AS $fn$
DECLARE m public.mission%ROWTYPE; equipment public.machine%ROWTYPE; remaining numeric;
BEGIN
  SELECT * INTO STRICT m FROM public.mission WHERE mission_id = NEW.mission_id FOR UPDATE;
  PERFORM nabta_private.actor_matches(NEW.loaded_by, NEW.farm_id, 'executor');
  SELECT * INTO STRICT equipment FROM public.machine WHERE machine_id = m.robot_id;
  IF NEW.loaded_by <> m.executor_id OR m.status NOT IN ('pending_preparation','paused')
    OR NEW.tank_no > equipment.tank_count OR NOT NEW.safety_confirmed OR NEW.loaded_at < m.created_at THEN
    RAISE EXCEPTION 'Loading requires assigned executor, preparation/pause and safety confirmation' USING ERRCODE = '23514'; END IF;
  IF NEW.loaded_at < greatest(
      coalesce((SELECT max(loaded_at) FROM public.tank_load WHERE mission_id=m.mission_id),m.created_at),
      coalesce((SELECT max(applied_at) FROM public.application_record WHERE mission_id=m.mission_id),m.created_at)) THEN
    RAISE EXCEPTION 'Load events must be chronological' USING ERRCODE = '23514'; END IF;
  IF NOT EXISTS (SELECT 1 FROM public.plan_item i WHERE i.mission_id = m.mission_id AND i.product_id = NEW.product_id AND i.tank_no = NEW.tank_no) THEN
    RAISE EXCEPTION 'Loaded product/tank must match mission items' USING ERRCODE = '23514'; END IF;
  SELECT coalesce(sum(l.quantity_loaded_kg),0) - coalesce((SELECT sum(r.applied_quantity_kg)
    FROM public.application_record r JOIN public.plan_item i USING (item_id)
    WHERE r.mission_id = m.mission_id AND i.tank_no = NEW.tank_no),0)
    INTO remaining FROM public.tank_load l WHERE l.mission_id = m.mission_id AND l.tank_no = NEW.tank_no;
  IF remaining + NEW.quantity_loaded_kg > equipment.tank_capacity_kg THEN
    RAISE EXCEPTION 'Refill exceeds remaining tank capacity' USING ERRCODE = '23514'; END IF;
  IF remaining > 0 AND NEW.product_id IS DISTINCT FROM
    (SELECT product_id FROM public.tank_load WHERE mission_id = m.mission_id AND tank_no = NEW.tank_no ORDER BY batch_no DESC LIMIT 1) THEN
    RAISE EXCEPTION 'Empty tank before changing products' USING ERRCODE = '23514'; END IF;
  RETURN NEW;
END $fn$;
CREATE TRIGGER load_validation BEFORE INSERT ON public.tank_load FOR EACH ROW EXECUTE FUNCTION nabta_private.load_guard();

CREATE FUNCTION nabta_private.application_guard()
RETURNS trigger LANGUAGE plpgsql SECURITY INVOKER SET search_path = pg_catalog AS $fn$
DECLARE m public.mission%ROWTYPE; i public.plan_item%ROWTYPE; previous numeric; loaded numeric; consumed numeric;
BEGIN
  SELECT * INTO STRICT m FROM public.mission WHERE mission_id = NEW.mission_id FOR UPDATE;
  SELECT * INTO STRICT i FROM public.plan_item WHERE item_id = NEW.item_id;
  IF m.status <> 'in_progress' OR i.mission_id IS DISTINCT FROM NEW.mission_id OR i.farm_id <> NEW.farm_id
    OR NEW.applied_at < m.started_at THEN
    RAISE EXCEPTION 'Application event needs its running assigned mission and valid timestamp' USING ERRCODE = '23514'; END IF;
  IF EXISTS (SELECT 1 FROM public.alert a WHERE a.mission_id=m.mission_id AND a.status<>'resolved') THEN
    RAISE EXCEPTION 'Resolve mission alerts before recording application' USING ERRCODE = '23514'; END IF;
  IF NEW.applied_at < coalesce((SELECT max(applied_at) FROM public.application_record WHERE mission_id=m.mission_id),m.started_at) THEN
    RAISE EXCEPTION 'Application events must be chronological' USING ERRCODE = '23514'; END IF;
  SELECT coalesce(sum(applied_quantity_kg),0) INTO previous FROM public.application_record WHERE item_id = i.item_id;
  IF previous + NEW.applied_quantity_kg > i.planned_quantity_kg OR NEW.applied_rate_kg_per_feddan > i.max_rate_snapshot THEN
    RAISE EXCEPTION 'Application exceeds planned quantity or configured rate' USING ERRCODE = '23514'; END IF;
  SELECT coalesce(sum(quantity_loaded_kg),0) INTO loaded FROM public.tank_load
    WHERE mission_id = m.mission_id AND product_id = i.product_id AND tank_no = i.tank_no AND loaded_at <= NEW.applied_at;
  SELECT coalesce(sum(r.applied_quantity_kg),0) INTO consumed FROM public.application_record r
    JOIN public.plan_item p USING (item_id) WHERE r.mission_id = m.mission_id AND p.product_id = i.product_id AND p.tank_no = i.tank_no;
  IF consumed + NEW.applied_quantity_kg > loaded THEN
    RAISE EXCEPTION 'Application exceeds confirmed loaded stock' USING ERRCODE = '23514'; END IF;
  NEW.completion_pct := round((previous + NEW.applied_quantity_kg) / i.planned_quantity_kg * 100,3);
  RETURN NEW;
END $fn$;
CREATE TRIGGER application_validation BEFORE INSERT ON public.application_record FOR EACH ROW EXECUTE FUNCTION nabta_private.application_guard();

CREATE FUNCTION nabta_private.alert_guard()
RETURNS trigger LANGUAGE plpgsql SECURITY INVOKER SET search_path = pg_catalog AS $fn$
BEGIN
  PERFORM 1 FROM public.mission WHERE mission_id = NEW.mission_id FOR UPDATE;
  IF NEW.zone_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM public.plan_item i
    WHERE i.mission_id = NEW.mission_id AND i.zone_id = NEW.zone_id) THEN
    RAISE EXCEPTION 'Alert zone must be assigned to this mission' USING ERRCODE = '23514'; END IF;
  IF TG_OP = 'UPDATE' AND OLD.status = 'resolved' AND NEW IS DISTINCT FROM OLD THEN
    RAISE EXCEPTION 'Resolved alerts are immutable' USING ERRCODE = '23514'; END IF;
  IF NEW.resolved_by IS NOT NULL THEN
    PERFORM nabta_private.actor_matches(NEW.resolved_by, NEW.farm_id, 'executor');
    IF NOT EXISTS (SELECT 1 FROM public.mission m WHERE m.mission_id = NEW.mission_id AND m.executor_id = NEW.resolved_by) THEN
      RAISE EXCEPTION 'Assigned executor must resolve mission alert' USING ERRCODE = '23514'; END IF;
  END IF;
  RETURN NEW;
END $fn$;
CREATE TRIGGER alert_validation BEFORE INSERT OR UPDATE ON public.alert FOR EACH ROW EXECUTE FUNCTION nabta_private.alert_guard();

-- Stable identity and source references prevent backward edits defeating composite FKs.
CREATE TRIGGER keep_profile_keys BEFORE UPDATE ON public.profiles FOR EACH ROW EXECUTE FUNCTION nabta_private.keep_keys('user_id');
CREATE TRIGGER keep_block_keys BEFORE UPDATE ON public.block FOR EACH ROW EXECUTE FUNCTION nabta_private.keep_keys('block_id','farm_id');
CREATE TRIGGER keep_zone_keys BEFORE UPDATE ON public.zone FOR EACH ROW EXECUTE FUNCTION nabta_private.keep_keys('zone_id','block_id','farm_id');
CREATE TRIGGER keep_planting_keys BEFORE UPDATE ON public.planting FOR EACH ROW EXECUTE FUNCTION nabta_private.keep_keys('planting_id','block_id','farm_id','crop_id','planting_date','growth_reference_date');
CREATE TRIGGER keep_machine_keys BEFORE UPDATE ON public.machine FOR EACH ROW EXECUTE FUNCTION nabta_private.keep_keys('machine_id','machine_type','serial_no');
CREATE TRIGGER keep_contract_keys BEFORE UPDATE ON public.contract FOR EACH ROW EXECUTE FUNCTION nabta_private.keep_keys('contract_id','farm_id');
CREATE TRIGGER keep_assignment_keys BEFORE UPDATE ON public.contract_machine FOR EACH ROW EXECUTE FUNCTION nabta_private.keep_keys('contract_id','machine_id');
CREATE TRIGGER keep_scan_keys BEFORE UPDATE ON public.scan FOR EACH ROW EXECUTE FUNCTION nabta_private.keep_keys('scan_id','farm_id','drone_id','planned_by','parent_scan_id','related_mission_id','scan_type','data_source','scheduled_at','request_key');
CREATE TRIGGER keep_plan_keys BEFORE UPDATE ON public.application_plan FOR EACH ROW EXECUTE FUNCTION nabta_private.keep_keys('plan_id','farm_id','scan_id','parent_plan_id','created_by','plan_type','revision_no','request_key');
CREATE TRIGGER keep_item_keys BEFORE UPDATE ON public.plan_item FOR EACH ROW EXECUTE FUNCTION nabta_private.keep_keys('item_id','plan_id','farm_id');
CREATE TRIGGER keep_mission_keys BEFORE UPDATE ON public.mission FOR EACH ROW EXECUTE FUNCTION nabta_private.keep_keys('mission_id','plan_id','farm_id','robot_id','executor_id','data_source','created_at','request_key');
CREATE TRIGGER keep_task_keys BEFORE UPDATE ON public.task_checklist FOR EACH ROW EXECUTE FUNCTION nabta_private.keep_keys('task_id','farm_id','scan_id','mission_id','assigned_to','task_type','task_phase','sequence_no','is_required','created_at');
CREATE TRIGGER keep_alert_keys BEFORE UPDATE ON public.alert FOR EACH ROW EXECUTE FUNCTION nabta_private.keep_keys('alert_id','farm_id','mission_id','zone_id','alert_type','severity','description','raised_at');

-- All 22 tables are deny-by-default even if project dashboard defaults change.
-- Trigger functions use invoker rights, live in an unexposed private schema, and are not RPCs.
DO $security$
DECLARE t text; sequence_name text;
BEGIN
  FOREACH t IN ARRAY ARRAY['farm','profiles','block','zone','crop','planting','crop_nutrient_target',
    'scan','zone_reading','product','application_plan','plan_item','mission','application_record',
    'alert','machine','contract','contract_machine','payment','maintenance','task_checklist','tank_load'] LOOP
    EXECUTE format('ALTER TABLE public.%I ENABLE ROW LEVEL SECURITY', t);
    EXECUTE format('REVOKE ALL ON TABLE public.%I FROM PUBLIC, anon, authenticated, service_role', t);
    -- Preserve history: draft items alone may be deleted by the trusted editor.
    IF t <> 'plan_item' THEN
      EXECUTE format('CREATE TRIGGER preserve_history BEFORE DELETE ON public.%I FOR EACH ROW EXECUTE FUNCTION nabta_private.reject_history_change()', t);
    END IF;
    EXECUTE format('CREATE TRIGGER prevent_truncate BEFORE TRUNCATE ON public.%I FOR EACH STATEMENT EXECUTE FUNCTION nabta_private.reject_history_change()', t);
    IF t IN ('zone_reading','application_record','tank_load') THEN
      EXECUTE format('CREATE TRIGGER append_only BEFORE UPDATE ON public.%I FOR EACH ROW EXECUTE FUNCTION nabta_private.reject_history_change()', t);
    END IF;
  END LOOP;
  FOR sequence_name IN SELECT format('%I.%I',n.nspname,c.relname)
    FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
    JOIN pg_depend d ON d.objid = c.oid AND d.classid = 'pg_class'::regclass AND d.deptype = 'i'
    JOIN pg_class tab ON tab.oid = d.refobjid
    WHERE c.relkind = 'S' AND n.nspname = 'public'
      AND tab.relname = ANY(ARRAY['farm','block','zone','crop','planting','crop_nutrient_target',
      'scan','zone_reading','product','application_plan','plan_item','mission','application_record',
      'alert','machine','contract','payment','maintenance','task_checklist','tank_load']) LOOP
    EXECUTE 'REVOKE ALL ON SEQUENCE ' || sequence_name || ' FROM PUBLIC, anon, authenticated, service_role';
  END LOOP;
END $security$;
REVOKE ALL ON ALL FUNCTIONS IN SCHEMA nabta_private FROM PUBLIC, anon, authenticated, service_role;
-- PUBLIC EXECUTE is a GLOBAL function default; a per-schema default REVOKE cannot
-- remove it. Do not change managed schemas' global defaults. Each future migration
-- must repeat explicit function revocation; private-schema USAGE remains denied.

COMMENT ON TABLE public.application_record IS 'Append-only incremental kg events. SUM(applied_quantity_kg) is actual mass; completion_pct is a cumulative item snapshot, never summed.';
COMMENT ON TABLE public.zone_reading IS 'Demo normalized target percentages, not laboratory mg/kg or measured nutrient concentrations. Source inherited from scan.';
COMMENT ON TABLE public.contract_machine IS 'Dates are inclusive. All noncancelled reservations exclude overlapping reservations for the same machine, including across farms.';
COMMENT ON COLUMN public.machine.owner_farm_id IS 'NULL means Nabta ownership; a lease assignment is not an ownership transfer.';
COMMENT ON COLUMN public.crop_nutrient_target.stage_end_week IS 'Exclusive end week; NULL means no upper bound. All rates are kg fertilizer product per feddan.';
COMMENT ON COLUMN public.application_plan.blanket_cost_estimate IS 'Demonstration counterfactual, not verified realized savings. Compare against recorded application only with an explicit reporting method.';
COMMENT ON SCHEMA nabta_private IS 'Internal integrity triggers only. No exposed API and no application-role grants. Future authenticated RPCs/policies require a reviewed migration.';
COMMIT;
