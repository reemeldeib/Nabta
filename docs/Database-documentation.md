# Nabta — PostgreSQL Database Documentation
## Scope and sources

The project owner reports the initial database/Auth setup and both Phase 6 migrations deployed, with hosted SQL suites returning 502 PASS, 78 PASS/one expected onboarding SKIP, and 524 PASS. Phase 6 provides four public RPCs, 34 authenticated actions and 16 read resources. Phase 8 now integrates the frontend without changing those SQL files; see [Frontend integration](Frontend-integration.md). The agent did not execute remote SQL or real Auth/REST tests. Backend sources remain [architecture](Backend-architecture.md), [API](API-documentation.md), [authorization](Authorization-matrix.md) and [SQL validation](Backend-validation-results.md).

The data dictionary below preserves the initial table definitions and records the additive Phase 6 scan fields separately. Use all three ordered migrations as the technical source of truth. Phase 4 testing/security statements are historical evidence; Phase 6 policies and tests supersede its deny-all access assumptions.

Read sources: all 32 pages of `docs/Nabta.pdf` (text extraction plus visual process/swimlane images on pp.26–27), the complete `ERD-specification.md`, all six frontend files, existing API/database/testing documents. The original 19-entity ERD and an updated visual ERD were NOT present; their exact attributes/connectors cannot be independently audited. The written 22-entity specification is the available design baseline. The report defines business intent; frontend calculations are prototype evidence, not validated agriculture or finance.

Supabase PostgreSQL hosts the schema; Supabase Auth owns existing `auth.users`. The initial migration uses identity BIGINTs, UUID Auth references, fixed-precision NUMERIC, dates, TIMESTAMPTZ, optional JSONB and the `btree_gist` extension. No new application framework or runtime dependency is added.
## Table inventory (22 application tables; auth.users external)

| Table | Purpose |
| --- | --- |
| `farm` | Farm identity, positive total area, onboarding configuration and optional demo marker. |
| `profiles` | One Auth-linked person, one role and at most one farm; only Owner onboarding permits no farm. |
| `block` | Farm subdivision; codes unique inside a farm. |
| `zone` | Treatment/reading unit; codes unique inside a block, with optional JSON boundary. |
| `crop` | Shared crop catalogue. |
| `product` | Shared fertilizer product, proxy nutrient, price and configured dose limit; no regulatory approval is asserted. |
| `crop_nutrient_target` | Crop/product-specific stage windows and configured demonstration dose targets. |
| `planting` | Historical crop assignment and reference dates; at most one active planting per block. |
| `machine` | Nabta-owned or farm-owned drone/robot; ownership is separate from lease assignment. |
| `contract` | Farm commercial agreement including equipment leases, pilots and support-only terms. |
| `contract_machine` | Composite-key equipment assignment with inclusive dates and overlap exclusion. |
| `payment` | Scheduled contract invoice/payment summary; one obligation per contract/due date. |
| `maintenance` | Equipment service history and optional covering equipment contract. |
| `scan` | Owner-approved drone scan and optional previous-scan/mission links. |
| `zone_reading` | Append-only per-zone N/P/K target percentages and derived per-nutrient/worst-case classes. |
| `application_plan` | Versioned operator plan, manager sign-off, Owner budget approval and frozen cost estimates. |
| `mission` | One robot executing part of an approved plan with assigned Executor, start Operator and telemetry. |
| `plan_item` | Ordered zone/product treatment with historical area, crop-stage, target, price and rate-limit snapshots. |
| `application_record` | Append-only incremental application event; cumulative item completion is derived, not additive. |
| `alert` | Traceable mission interruption and Executor resolution. |
| `task_checklist` | Required/optional preparation or post-operation task with exactly one scan/mission parent. |
| `tank_load` | Append-only safe load/refill event, product, batch, tank, timestamp and assigned Executor. |

After Phase 6 there are **52 public foreign-key constraints** and **233 public columns**. The business composite primary key remains `contract_machine(contract_id, machine_id)`. All public FKs retain ON DELETE RESTRICT. All 22 public tables retain RLS. An additional private infrastructure table `nabta_private.rpc_request` has seven columns, two FKs and composite primary key `(actor_id,request_key)`; it is not a new domain entity and has no client grants.

## Units, dates and configuration

Areas are feddans with four decimal places. Rates are **kg fertilizer product/feddan**, quantities kg product (six decimals for event/plan totals), prices EGP/kg, costs EGP. Product proxy `N`, `P`, `K` follows the prototype; MAP actually contains multiple nutrients, so this is not a chemical mass-balance model. Financial NUMERIC columns exclude NaN and negative values; percentages are bounded 0–100.

Readings are **synthetic normalized percentages of a crop target**, not elemental mass or laboratory mg/kg. Independent classifications use >=95 on_target, >=80 slightly_low, >=65 low, else very_low. `need_rank` is their worst classification. These cutoffs are an explicit new DEMONSTRATION interpretation of the frontend's 98/86/72/58 palette, not agronomic evidence. The parent scan labels source. Above-target real measurements and alternative hardware units require a reviewed later design.

Stage windows use `[start_week,end_week)` and nonoverlapping windows per crop/product. Last stage has NULL end. The prototype's exact JS Math.round(base×factor) rates are seeded (not Python banker rounding). Planting stages are configured labels, not automatically recomputed by a scheduled database process. Future RPCs must calculate the stage from growth_reference_date and work date, validate planting applicability, and recheck restrictions immediately before a start.

TIMESTAMPTZ stores an instant; clients should format in Africa/Cairo. Calendar dates use DATE. Seed history is anchored to December 10–11, 2026 and remains historical when executed later. Demo prices and commercial terms are assumptions from report pp.22–25. No permits, product approval or field suitability have been verified.

## Complete data dictionary

Required means SQL NOT NULL or primary key. Nullable means SQL allows NULL, subject to CHECKs and state-specific triggers. Generated outputs are not user-writable. PK/FK lists and complete declarative table constraints follow each dictionary; additional request-key constraints and trigger rules are described below. Defaults are shown in the SQL definition column. Every actual column is included.

### `farm`

Farm identity, positive total area, onboarding configuration and optional demo marker.

| Attribute | Type | Requirement / keys | Meaning / default |
| --- | --- | --- | --- |
| `farm_id` | `bigint` | Required; PK | Farm boundary; repeated on operational children to support composite foreign keys and future RLS. |
| `farm_name` | `varchar(120)` | Required | Farm name. |
| `location` | `varchar(160)` | Required | Location. |
| `total_feddans` | `numeric(14,4)` | Required | Total feddans. |
| `segment` | `text` | Required | Segment. |
| `soil_type` | `text` | Required | Soil type. |
| `irrigation_method` | `text` | Required | Irrigation method. |
| `joined_date` | `date` | Required | Joined date. Default: `CURRENT_DATE`. |
| `demo_key` | `text` | Nullable | Demo key. |
| `is_demo` | `boolean` | Required | Synthetic/example farm or machine; no real hardware proof. Default: `false`. |
| `created_at` | `timestamptz` | Required | Record creation instant; TIMESTAMPTZ. Default: `now()`. |

Foreign keys: none.

Exact column constraints/defaults and table constraints:

```sql
farm_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY;
farm_name varchar(120) NOT NULL CHECK (btrim(farm_name) <> '');
location varchar(160) NOT NULL CHECK (btrim(location) <> '');
total_feddans numeric(14,4) NOT NULL CHECK (total_feddans > 0 AND total_feddans <> 'NaN'::numeric);
segment text NOT NULL CHECK (segment IN ('medium','large'));
soil_type text NOT NULL CHECK (soil_type IN ('sandy','clay','loam'));
irrigation_method text NOT NULL CHECK (irrigation_method IN ('drip','pivot','flood'));
joined_date date NOT NULL DEFAULT CURRENT_DATE;
demo_key text UNIQUE;
is_demo boolean NOT NULL DEFAULT false;
created_at timestamptz NOT NULL DEFAULT now();
```

### `profiles`

One Auth-linked person, one role and at most one farm; only Owner onboarding permits no farm.

| Attribute | Type | Requirement / keys | Meaning / default |
| --- | --- | --- | --- |
| `user_id` | `uuid` | Required; PK; FK | User id. |
| `farm_id` | `bigint` | Nullable; FK | Farm boundary; repeated on operational children to support composite foreign keys and future RLS. |
| `full_name` | `varchar(160)` | Required | Full name. |
| `phone` | `varchar(30)` | Nullable | Phone. |
| `role` | `text` | Required | Role. |
| `training_status` | `text` | Required | Training status. Default: `'not_started'`. |
| `preferred_language` | `text` | Required | Preferred language. Default: `'en'`. |
| `is_active` | `boolean` | Required | Is active. Default: `true`. |
| `created_at` | `timestamptz` | Required | Record creation instant; TIMESTAMPTZ. Default: `now()`. |

Foreign keys: `(user_id) → auth.users(id)`; `(farm_id) → farm(farm_id)`.

Exact column constraints/defaults and table constraints:

```sql
user_id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE RESTRICT;
farm_id bigint REFERENCES public.farm(farm_id) ON DELETE RESTRICT;
full_name varchar(160) NOT NULL CHECK (btrim(full_name) <> '');
phone varchar(30);
role text NOT NULL CHECK (role IN ('owner','manager','operator','executor'));
training_status text NOT NULL DEFAULT 'not_started' CHECK (training_status IN ('not_started','in_progress','completed'));
preferred_language text NOT NULL DEFAULT 'en' CHECK (preferred_language IN ('en','ar'));
is_active boolean NOT NULL DEFAULT true;
created_at timestamptz NOT NULL DEFAULT now();
UNIQUE (user_id, farm_id);
CHECK (farm_id IS NOT NULL OR role = 'owner');
```

### `block`

Farm subdivision; codes unique inside a farm.

| Attribute | Type | Requirement / keys | Meaning / default |
| --- | --- | --- | --- |
| `block_id` | `bigint` | Required; PK | Block id. |
| `farm_id` | `bigint` | Required; FK | Farm boundary; repeated on operational children to support composite foreign keys and future RLS. |
| `block_code` | `varchar(20)` | Required | Block code. |
| `area_feddans` | `numeric(14,4)` | Required | Area feddans. |

Foreign keys: `(farm_id) → farm(farm_id)`.

Exact column constraints/defaults and table constraints:

```sql
block_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY;
farm_id bigint NOT NULL REFERENCES public.farm(farm_id) ON DELETE RESTRICT;
block_code varchar(20) NOT NULL CHECK (btrim(block_code) <> '');
area_feddans numeric(14,4) NOT NULL CHECK (area_feddans > 0 AND area_feddans <> 'NaN'::numeric);
UNIQUE (farm_id, block_code);
UNIQUE (block_id, farm_id);
```

### `zone`

Treatment/reading unit; codes unique inside a block, with optional JSON boundary.

| Attribute | Type | Requirement / keys | Meaning / default |
| --- | --- | --- | --- |
| `zone_id` | `bigint` | Required; PK | Zone id. |
| `block_id` | `bigint` | Required; FK | Block id. |
| `farm_id` | `bigint` | Required; FK | Farm boundary; repeated on operational children to support composite foreign keys and future RLS. |
| `zone_code` | `varchar(20)` | Required | Zone code. |
| `area_feddans` | `numeric(14,4)` | Required | Area feddans. |
| `gps_boundary` | `jsonb` | Nullable | Optional JSON object; no PostGIS geometry/topology validation in Phase 4. |

Foreign keys: `(block_id, farm_id) → block(block_id, farm_id)`.

Exact column constraints/defaults and table constraints:

```sql
zone_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY;
block_id bigint NOT NULL;
farm_id bigint NOT NULL;
zone_code varchar(20) NOT NULL CHECK (btrim(zone_code) <> '');
area_feddans numeric(14,4) NOT NULL CHECK (area_feddans > 0 AND area_feddans <> 'NaN'::numeric);
gps_boundary jsonb CHECK (gps_boundary IS NULL OR jsonb_typeof(gps_boundary) = 'object');
FOREIGN KEY (block_id, farm_id) REFERENCES public.block(block_id, farm_id) ON DELETE RESTRICT;
UNIQUE (block_id, zone_code);
UNIQUE (zone_id, farm_id);
```

### `crop`

Shared crop catalogue.

| Attribute | Type | Requirement / keys | Meaning / default |
| --- | --- | --- | --- |
| `crop_id` | `bigint` | Required; PK | Crop id. |
| `crop_name` | `varchar(100)` | Required | Crop name. |
| `crop_type` | `text` | Required | Crop type. |

Foreign keys: none.

Exact column constraints/defaults and table constraints:

```sql
crop_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY;
crop_name varchar(100) NOT NULL UNIQUE CHECK (btrim(crop_name) <> '');
crop_type text NOT NULL CHECK (crop_type IN ('vegetable','fruit'));
```

### `product`

Shared fertilizer product, proxy nutrient, price and configured dose limit; no regulatory approval is asserted.

| Attribute | Type | Requirement / keys | Meaning / default |
| --- | --- | --- | --- |
| `product_id` | `bigint` | Required; PK | Product id. |
| `product_name` | `varchar(120)` | Required | Product name. |
| `nutrient` | `text` | Required | Nutrient. |
| `max_rate_kg_per_feddan` | `numeric(12,4)` | Required | Max rate kg per feddan. |
| `unit_price` | `numeric(14,4)` | Required | Unit price. |
| `ministry_approved` | `boolean` | Required | Unverified demo flag; seeded false, never proof of regulatory approval. Default: `false`. |
| `is_demo_assumption` | `boolean` | Required | Marks unvalidated configuration and financial/agricultural assumptions. Default: `true`. |
| `is_active` | `boolean` | Required | Is active. Default: `true`. |

Foreign keys: none.

Exact column constraints/defaults and table constraints:

```sql
product_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY;
product_name varchar(120) NOT NULL UNIQUE CHECK (btrim(product_name) <> '');
nutrient text NOT NULL CHECK (nutrient IN ('N','P','K'));
max_rate_kg_per_feddan numeric(12,4) NOT NULL CHECK (max_rate_kg_per_feddan > 0 AND max_rate_kg_per_feddan <> 'NaN'::numeric);
unit_price numeric(14,4) NOT NULL CHECK (unit_price >= 0 AND unit_price <> 'NaN'::numeric);
ministry_approved boolean NOT NULL DEFAULT false;
is_demo_assumption boolean NOT NULL DEFAULT true;
is_active boolean NOT NULL DEFAULT true;
```

### `crop_nutrient_target`

Crop/product-specific stage windows and configured demonstration dose targets.

| Attribute | Type | Requirement / keys | Meaning / default |
| --- | --- | --- | --- |
| `target_id` | `bigint` | Required; PK | Target id. |
| `crop_id` | `bigint` | Required; FK | Crop id. |
| `product_id` | `bigint` | Required; FK | Product id. |
| `growth_stage` | `varchar(60)` | Required | Growth stage. |
| `stage_start_week` | `integer` | Required | Stage start week. |
| `stage_end_week` | `integer` | Nullable | Exclusive upper bound; NULL means unbounded. |
| `target_rate_kg_per_feddan` | `numeric(12,4)` | Required | Target rate kg per feddan. |
| `application_allowed` | `boolean` | Required | Application allowed. |
| `is_demo_assumption` | `boolean` | Required | Marks unvalidated configuration and financial/agricultural assumptions. Default: `true`. |

Foreign keys: `(crop_id) → crop(crop_id)`; `(product_id) → product(product_id)`.

Exact column constraints/defaults and table constraints:

```sql
target_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY;
crop_id bigint NOT NULL REFERENCES public.crop(crop_id) ON DELETE RESTRICT;
product_id bigint NOT NULL REFERENCES public.product(product_id) ON DELETE RESTRICT;
growth_stage varchar(60) NOT NULL CHECK (btrim(growth_stage) <> '');
stage_start_week integer NOT NULL CHECK (stage_start_week >= 0);
stage_end_week integer CHECK (stage_end_week > stage_start_week);
target_rate_kg_per_feddan numeric(12,4) NOT NULL CHECK (target_rate_kg_per_feddan >= 0 AND target_rate_kg_per_feddan <> 'NaN'::numeric);
application_allowed boolean NOT NULL;
is_demo_assumption boolean NOT NULL DEFAULT true;
UNIQUE (crop_id, product_id, growth_stage);
UNIQUE (target_id, product_id);
CHECK (application_allowed OR target_rate_kg_per_feddan = 0);
EXCLUDE USING gist (crop_id WITH =, product_id WITH =,
    int4range(stage_start_week, stage_end_week, '[)') WITH &&);
```

### `planting`

Historical crop assignment and reference dates; at most one active planting per block.

| Attribute | Type | Requirement / keys | Meaning / default |
| --- | --- | --- | --- |
| `planting_id` | `bigint` | Required; PK | Planting id. |
| `block_id` | `bigint` | Required; FK | Block id. |
| `farm_id` | `bigint` | Required; FK | Farm boundary; repeated on operational children to support composite foreign keys and future RLS. |
| `crop_id` | `bigint` | Required; FK | Crop id. |
| `season` | `varchar(80)` | Required | Season. |
| `planting_date` | `date` | Required | Planting date. |
| `growth_reference_date` | `date` | Required | Planting/pruning anchor; future backend computes time-derived stage and revalidates before execution. |
| `growth_stage` | `varchar(60)` | Required | Growth stage. |
| `expected_harvest_date` | `date` | Nullable | Expected harvest date. |
| `ended_date` | `date` | Nullable | Ended date. |
| `status` | `text` | Required | Status. Default: `'active'`. |

Foreign keys: `(crop_id) → crop(crop_id)`; `(block_id, farm_id) → block(block_id, farm_id)`.

Exact column constraints/defaults and table constraints:

```sql
planting_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY;
block_id bigint NOT NULL;
farm_id bigint NOT NULL;
crop_id bigint NOT NULL REFERENCES public.crop(crop_id) ON DELETE RESTRICT;
season varchar(80) NOT NULL CHECK (btrim(season) <> '');
planting_date date NOT NULL;
growth_reference_date date NOT NULL;
growth_stage varchar(60) NOT NULL;
expected_harvest_date date CHECK (expected_harvest_date >= planting_date);
ended_date date CHECK (ended_date >= planting_date);
status text NOT NULL DEFAULT 'active' CHECK (status IN ('active','harvested','cancelled'));
FOREIGN KEY (block_id, farm_id) REFERENCES public.block(block_id, farm_id) ON DELETE RESTRICT;
UNIQUE (planting_id, farm_id);
CHECK (status = 'active' OR ended_date IS NOT NULL);
```

### `machine`

Nabta-owned or farm-owned drone/robot; ownership is separate from lease assignment.

| Attribute | Type | Requirement / keys | Meaning / default |
| --- | --- | --- | --- |
| `machine_id` | `bigint` | Required; PK | Machine id. |
| `owner_farm_id` | `bigint` | Nullable; FK | NULL = Nabta owns equipment; farm ID after an explicit trusted ownership transfer. |
| `machine_type` | `text` | Required | Machine type. |
| `model` | `varchar(120)` | Required | Model. |
| `serial_no` | `varchar(100)` | Required | Serial no. |
| `purchase_cost` | `numeric(16,2)` | Required | Purchase cost. |
| `purchase_date` | `date` | Required | Purchase date. |
| `tank_capacity_kg` | `numeric(14,4)` | Nullable | Demo robot capacity per tank; required for robots, NULL for drones. |
| `tank_count` | `smallint` | Required | Number of separately numbered robot tanks; prototype seed uses one. Default: `1`. |
| `is_demo` | `boolean` | Required | Synthetic/example farm or machine; no real hardware proof. Default: `false`. |
| `status` | `text` | Required | Status. Default: `'available'`. |

Foreign keys: `(owner_farm_id) → farm(farm_id)`.

Exact column constraints/defaults and table constraints:

```sql
machine_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY;
owner_farm_id bigint REFERENCES public.farm(farm_id) ON DELETE RESTRICT;
machine_type text NOT NULL CHECK (machine_type IN ('drone','robot'));
model varchar(120) NOT NULL CHECK (btrim(model) <> '');
serial_no varchar(100) NOT NULL UNIQUE CHECK (btrim(serial_no) <> '');
purchase_cost numeric(16,2) NOT NULL CHECK (purchase_cost >= 0 AND purchase_cost <> 'NaN'::numeric);
purchase_date date NOT NULL;
tank_capacity_kg numeric(14,4);
tank_count smallint NOT NULL DEFAULT 1 CHECK (tank_count > 0);
is_demo boolean NOT NULL DEFAULT false;
status text NOT NULL DEFAULT 'available' CHECK (status IN ('available','assigned','in_use','under_maintenance','retired'));
CHECK ((machine_type = 'robot' AND tank_capacity_kg IS NOT NULL AND tank_capacity_kg > 0 AND tank_capacity_kg <> 'NaN'::numeric)
    OR (machine_type = 'drone' AND tank_capacity_kg IS NULL));
```

### `contract`

Farm commercial agreement including equipment leases, pilots and support-only terms.

| Attribute | Type | Requirement / keys | Meaning / default |
| --- | --- | --- | --- |
| `contract_id` | `bigint` | Required; PK | Contract id. |
| `farm_id` | `bigint` | Required; FK | Farm boundary; repeated on operational children to support composite foreign keys and future RLS. |
| `contract_type` | `text` | Required | Contract type. |
| `start_date` | `date` | Required | Start date. |
| `end_date` | `date` | Required | End date. |
| `term_months` | `integer` | Required | Term months. |
| `buyout_price` | `numeric(16,2)` | Nullable | Buyout price. |
| `monthly_service_fee` | `numeric(16,2)` | Required | Support-only monthly charge, independent of equipment rent. Default: `0`. |
| `one_time_fee` | `numeric(16,2)` | Required | Pilot or other fixed contract fee; not a payment receipt. Default: `0`. |
| `is_demo_assumption` | `boolean` | Required | Marks unvalidated configuration and financial/agricultural assumptions. Default: `true`. |
| `status` | `text` | Required | Status. Default: `'pending'`. |

Foreign keys: `(farm_id) → farm(farm_id)`.

Exact column constraints/defaults and table constraints:

```sql
contract_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY;
farm_id bigint NOT NULL REFERENCES public.farm(farm_id) ON DELETE RESTRICT;
contract_type text NOT NULL CHECK (contract_type IN ('operating_lease','lease_to_own','pilot','support_plan'));
start_date date NOT NULL;
end_date date NOT NULL CHECK (end_date >= start_date);
term_months integer NOT NULL CHECK (term_months > 0);
buyout_price numeric(16,2) CHECK (buyout_price >= 0 AND buyout_price <> 'NaN'::numeric);
monthly_service_fee numeric(16,2) NOT NULL DEFAULT 0 CHECK (monthly_service_fee >= 0 AND monthly_service_fee <> 'NaN'::numeric);
one_time_fee numeric(16,2) NOT NULL DEFAULT 0 CHECK (one_time_fee >= 0 AND one_time_fee <> 'NaN'::numeric);
is_demo_assumption boolean NOT NULL DEFAULT true;
status text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending','active','completed','expired','cancelled'));
UNIQUE (contract_id, farm_id);
```

### `contract_machine`

Composite-key equipment assignment with inclusive dates and overlap exclusion.

| Attribute | Type | Requirement / keys | Meaning / default |
| --- | --- | --- | --- |
| `contract_id` | `bigint` | Required; PK; FK | Contract id. |
| `machine_id` | `bigint` | Required; PK; FK | Machine id. |
| `monthly_rate` | `numeric(16,2)` | Required | Monthly rate. |
| `start_date` | `date` | Required | Start date. |
| `end_date` | `date` | Required | End date. |
| `assignment_status` | `text` | Required | Reserved/active/completed reservations exclude date overlaps; cancelled reservations do not. Default: `'reserved'`. |

Foreign keys: `(contract_id) → contract(contract_id)`; `(machine_id) → machine(machine_id)`.

Exact column constraints/defaults and table constraints:

```sql
contract_id bigint NOT NULL REFERENCES public.contract(contract_id) ON DELETE RESTRICT;
machine_id bigint NOT NULL REFERENCES public.machine(machine_id) ON DELETE RESTRICT;
monthly_rate numeric(16,2) NOT NULL CHECK (monthly_rate >= 0 AND monthly_rate <> 'NaN'::numeric);
start_date date NOT NULL;
end_date date NOT NULL CHECK (end_date >= start_date);
assignment_status text NOT NULL DEFAULT 'reserved' CHECK (assignment_status IN ('reserved','active','completed','cancelled'));
PRIMARY KEY (contract_id, machine_id);
EXCLUDE USING gist (machine_id WITH =, daterange(start_date, end_date, '[]') WITH &&)
    WHERE (assignment_status <> 'cancelled');
```

### `payment`

Scheduled contract invoice/payment summary; one obligation per contract/due date.

| Attribute | Type | Requirement / keys | Meaning / default |
| --- | --- | --- | --- |
| `payment_id` | `bigint` | Required; PK | Payment id. |
| `contract_id` | `bigint` | Required; FK | Contract id. |
| `due_date` | `date` | Required | Due date. |
| `paid_date` | `date` | Nullable | Present exactly when status is paid; splitting/credits/settlement require later billing operations. |
| `amount` | `numeric(16,2)` | Required | Amount. |
| `status` | `text` | Required | Status. Default: `'pending'`. |

Foreign keys: `(contract_id) → contract(contract_id)`.

Exact column constraints/defaults and table constraints:

```sql
payment_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY;
contract_id bigint NOT NULL REFERENCES public.contract(contract_id) ON DELETE RESTRICT;
due_date date NOT NULL;
paid_date date;
amount numeric(16,2) NOT NULL CHECK (amount >= 0 AND amount <> 'NaN'::numeric);
status text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending','paid','overdue'));
UNIQUE (contract_id, due_date);
CHECK ((status = 'paid') = (paid_date IS NOT NULL));
```

### `maintenance`

Equipment service history and optional covering equipment contract.

| Attribute | Type | Requirement / keys | Meaning / default |
| --- | --- | --- | --- |
| `maintenance_id` | `bigint` | Required; PK | Maintenance id. |
| `machine_id` | `bigint` | Required; FK | Machine id. |
| `contract_id` | `bigint` | Nullable; FK | Contract id. |
| `service_date` | `date` | Required | Service date. |
| `issue` | `text` | Required | Issue. |
| `cost` | `numeric(16,2)` | Required | Cost. |
| `covered_by_contract` | `boolean` | Required | Covered by contract. Default: `false`. |
| `status` | `text` | Required | Status. Default: `'scheduled'`. |

Foreign keys: `(machine_id) → machine(machine_id)`; `(contract_id) → contract(contract_id)`.

Exact column constraints/defaults and table constraints:

```sql
maintenance_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY;
machine_id bigint NOT NULL REFERENCES public.machine(machine_id) ON DELETE RESTRICT;
contract_id bigint REFERENCES public.contract(contract_id) ON DELETE RESTRICT;
service_date date NOT NULL;
issue text NOT NULL CHECK (btrim(issue) <> '');
cost numeric(16,2) NOT NULL CHECK (cost >= 0 AND cost <> 'NaN'::numeric);
covered_by_contract boolean NOT NULL DEFAULT false;
status text NOT NULL DEFAULT 'scheduled' CHECK (status IN ('scheduled','in_progress','completed','cancelled'));
UNIQUE (machine_id, service_date, issue);
CHECK (NOT covered_by_contract OR contract_id IS NOT NULL);
```

### `scan`


Phase 6 additive scan attributes (existing rows remain NULL; no historical operation is rewritten):

| Attribute | Type | Requirement / reference | Meaning |
| --- | --- | --- | --- |
| `rejected_by` | `uuid` | Nullable; composite FK `(rejected_by,farm_id) → profiles(user_id,farm_id)` | Actual authenticated Owner rejecting the schedule |
| `rejected_at` | `timestamptz` | Nullable | Rejection instant |
| `rejection_note` | `text` | Nullable | Nonblank reason required with rejection identity/time |

`scan_rejection_complete` permits either all three NULL, or all present/nonblank while status is cancelled. The backend binds the reviewer to auth.uid(). This is in migration `20261210000300_backend_workflows.sql`, not a rewrite of the initial definition below.

Owner-approved drone scan and optional previous-scan/mission links.

| Attribute | Type | Requirement / keys | Meaning / default |
| --- | --- | --- | --- |
| `scan_id` | `bigint` | Required; PK | Scan id. |
| `farm_id` | `bigint` | Required; FK | Farm boundary; repeated on operational children to support composite foreign keys and future RLS. |
| `drone_id` | `bigint` | Required; FK | Drone id. |
| `planned_by` | `uuid` | Required; FK | Planned by. |
| `approved_by` | `uuid` | Nullable; FK | Approved by. |
| `parent_scan_id` | `bigint` | Nullable; FK | Parent scan id. |
| `related_mission_id` | `bigint` | Nullable; FK | Optional finished mission evaluated by a follow-up scan. |
| `scan_type` | `text` | Required | Scan type. Default: `'initial'`. |
| `data_source` | `text` | Required | simulated or real_hardware; children inherit their source through the parent. Default: `'simulated'`. |
| `scheduled_at` | `timestamptz` | Required | Scheduled at. |
| `approved_at` | `timestamptz` | Nullable | Approved at. |
| `flown_at` | `timestamptz` | Nullable | Flown at. |
| `completed_at` | `timestamptz` | Nullable | Completed at. |
| `status` | `text` | Required | Status. Default: `'pending_approval'`. |
| `created_at` | `timestamptz` | Required | Record creation instant; TIMESTAMPTZ. Default: `now()`. |
| `request_key` | `uuid` | Required | Client-supplied stable operation UUID; unique per farm. The random default alone does not make retried RPCs idempotent. Default: `gen_random_uuid()`. |

Foreign keys: `(farm_id) → farm(farm_id)`; `(drone_id) → machine(machine_id)`; `(planned_by, farm_id) → profiles(user_id, farm_id)`; `(approved_by, farm_id) → profiles(user_id, farm_id)`; `(parent_scan_id, farm_id) → scan(scan_id, farm_id)`; `(related_mission_id, farm_id) → mission(mission_id, farm_id)`.

Exact column constraints/defaults and table constraints:

```sql
scan_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY;
farm_id bigint NOT NULL REFERENCES public.farm(farm_id) ON DELETE RESTRICT;
drone_id bigint NOT NULL REFERENCES public.machine(machine_id) ON DELETE RESTRICT;
planned_by uuid NOT NULL;
approved_by uuid;
parent_scan_id bigint;
related_mission_id bigint;
scan_type text NOT NULL DEFAULT 'initial' CHECK (scan_type IN ('initial','follow_up','routine'));
data_source text NOT NULL DEFAULT 'simulated' CHECK (data_source IN ('simulated','real_hardware'));
scheduled_at timestamptz NOT NULL;
approved_at timestamptz;
flown_at timestamptz;
completed_at timestamptz;
status text NOT NULL DEFAULT 'pending_approval' CHECK (status IN ('pending_approval','scheduled','preparing','ready','in_progress','completed','cancelled'));
created_at timestamptz NOT NULL DEFAULT now();
request_key uuid NOT NULL DEFAULT gen_random_uuid(); UNIQUE (farm_id, request_key);
FOREIGN KEY (planned_by, farm_id) REFERENCES public.profiles(user_id, farm_id) ON DELETE RESTRICT;
FOREIGN KEY (approved_by, farm_id) REFERENCES public.profiles(user_id, farm_id) ON DELETE RESTRICT;
FOREIGN KEY (parent_scan_id, farm_id) REFERENCES public.scan(scan_id, farm_id) ON DELETE RESTRICT;
UNIQUE (scan_id, farm_id);
CHECK (parent_scan_id IS NULL OR parent_scan_id <> scan_id);
CHECK ((approved_by IS NULL) = (approved_at IS NULL));
CHECK (status IN ('pending_approval','cancelled') OR approved_at IS NOT NULL);
CHECK (status NOT IN ('in_progress','completed') OR flown_at IS NOT NULL);
CHECK (status <> 'completed' OR completed_at IS NOT NULL);
CHECK (completed_at IS NULL OR (flown_at IS NOT NULL AND completed_at >= flown_at));
CHECK (flown_at IS NULL OR (approved_at IS NOT NULL AND flown_at >= approved_at));
CHECK (scan_type <> 'follow_up' OR parent_scan_id IS NOT NULL);
```

### `zone_reading`

Append-only per-zone N/P/K target percentages and derived per-nutrient/worst-case classes.

| Attribute | Type | Requirement / keys | Meaning / default |
| --- | --- | --- | --- |
| `reading_id` | `bigint` | Required; PK | Reading id. |
| `farm_id` | `bigint` | Required; FK | Farm boundary; repeated on operational children to support composite foreign keys and future RLS. |
| `scan_id` | `bigint` | Required; FK | Scan id. |
| `zone_id` | `bigint` | Required; FK | Zone id. |
| `nitrogen_level` | `numeric(7,3)` | Required | Nitrogen level. |
| `phosphorus_level` | `numeric(7,3)` | Required | Phosphorus level. |
| `potassium_level` | `numeric(7,3)` | Required | Potassium level. |
| `nitrogen_rank` | `text` | Generated | Nitrogen rank. |
| `phosphorus_rank` | `text` | Generated | Phosphorus rank. |
| `potassium_rank` | `text` | Generated | Potassium rank. |
| `need_rank` | `text` | Generated | Worst of the three individual nutrient classifications. |
| `recorded_at` | `timestamptz` | Required | Recorded at. Default: `now()`. |

Foreign keys: `(scan_id, farm_id) → scan(scan_id, farm_id)`; `(zone_id, farm_id) → zone(zone_id, farm_id)`.

Exact column constraints/defaults and table constraints:

```sql
reading_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY;
farm_id bigint NOT NULL;
scan_id bigint NOT NULL;
zone_id bigint NOT NULL;
nitrogen_level numeric(7,3) NOT NULL CHECK (nitrogen_level BETWEEN 0 AND 100);
phosphorus_level numeric(7,3) NOT NULL CHECK (phosphorus_level BETWEEN 0 AND 100);
potassium_level numeric(7,3) NOT NULL CHECK (potassium_level BETWEEN 0 AND 100);
nitrogen_rank text GENERATED ALWAYS AS (CASE WHEN nitrogen_level >= 95 THEN 'on_target' WHEN nitrogen_level >= 80 THEN 'slightly_low' WHEN nitrogen_level >= 65 THEN 'low' ELSE 'very_low' END) STORED;
phosphorus_rank text GENERATED ALWAYS AS (CASE WHEN phosphorus_level >= 95 THEN 'on_target' WHEN phosphorus_level >= 80 THEN 'slightly_low' WHEN phosphorus_level >= 65 THEN 'low' ELSE 'very_low' END) STORED;
potassium_rank text GENERATED ALWAYS AS (CASE WHEN potassium_level >= 95 THEN 'on_target' WHEN potassium_level >= 80 THEN 'slightly_low' WHEN potassium_level >= 65 THEN 'low' ELSE 'very_low' END) STORED;
need_rank text GENERATED ALWAYS AS (CASE WHEN least(nitrogen_level,phosphorus_level,potassium_level) >= 95 THEN 'on_target' WHEN least(nitrogen_level,phosphorus_level,potassium_level) >= 80 THEN 'slightly_low' WHEN least(nitrogen_level,phosphorus_level,potassium_level) >= 65 THEN 'low' ELSE 'very_low' END) STORED;
recorded_at timestamptz NOT NULL DEFAULT now();
FOREIGN KEY (scan_id, farm_id) REFERENCES public.scan(scan_id, farm_id) ON DELETE RESTRICT;
FOREIGN KEY (zone_id, farm_id) REFERENCES public.zone(zone_id, farm_id) ON DELETE RESTRICT;
UNIQUE (scan_id, zone_id);
```

### `application_plan`

Versioned operator plan, manager sign-off, Owner budget approval and frozen cost estimates.

| Attribute | Type | Requirement / keys | Meaning / default |
| --- | --- | --- | --- |
| `plan_id` | `bigint` | Required; PK | Plan id. |
| `farm_id` | `bigint` | Required; FK | Farm boundary; repeated on operational children to support composite foreign keys and future RLS. |
| `scan_id` | `bigint` | Required; FK | Scan id. |
| `parent_plan_id` | `bigint` | Nullable; FK | Previous rejected/closed plan; successor revision number must be parent + 1. |
| `created_by` | `uuid` | Required; FK | Created by. |
| `signed_off_by` | `uuid` | Nullable; FK | Signed off by. |
| `approved_by` | `uuid` | Nullable; FK | Approved by. |
| `rejected_by` | `uuid` | Nullable; FK | Rejected by. |
| `plan_type` | `text` | Required | Plan type. Default: `'initial'`. |
| `revision_no` | `integer` | Required | Root = 1; successor = predecessor + 1. Revisions and touch-ups share this lineage. Default: `1`. |
| `farm_area_snapshot` | `numeric(14,4)` | Required | Whole-farm area used by the demonstration blanket estimate. |
| `estimated_cost` | `numeric(18,2)` | Required | Sum of planned item quantity × price snapshot, computed at submission. Default: `0`. |
| `blanket_cost_estimate` | `numeric(18,2)` | Required | Counterfactual blanket estimate, not realized savings. Default: `0`. |
| `rejection_note` | `text` | Nullable | Rejection note. |
| `submitted_at` | `timestamptz` | Nullable | Submitted at. |
| `signed_off_at` | `timestamptz` | Nullable | Signed off at. |
| `approved_at` | `timestamptz` | Nullable | Approved at. |
| `rejected_at` | `timestamptz` | Nullable | Rejected at. |
| `status` | `text` | Required | Status. Default: `'draft'`. |
| `created_at` | `timestamptz` | Required | Record creation instant; TIMESTAMPTZ. Default: `now()`. |
| `request_key` | `uuid` | Required | Client-supplied stable operation UUID; unique per farm. The random default alone does not make retried RPCs idempotent. Default: `gen_random_uuid()`. |

Foreign keys: `(scan_id, farm_id) → scan(scan_id, farm_id)`; `(parent_plan_id, farm_id) → application_plan(plan_id, farm_id)`; `(created_by, farm_id) → profiles(user_id, farm_id)`; `(signed_off_by, farm_id) → profiles(user_id, farm_id)`; `(approved_by, farm_id) → profiles(user_id, farm_id)`; `(rejected_by, farm_id) → profiles(user_id, farm_id)`.

Exact column constraints/defaults and table constraints:

```sql
plan_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY;
farm_id bigint NOT NULL;
scan_id bigint NOT NULL;
parent_plan_id bigint;
created_by uuid NOT NULL;
signed_off_by uuid;
approved_by uuid;
rejected_by uuid;
plan_type text NOT NULL DEFAULT 'initial' CHECK (plan_type IN ('initial','touch_up','routine'));
revision_no integer NOT NULL DEFAULT 1 CHECK (revision_no > 0);
farm_area_snapshot numeric(14,4) NOT NULL CHECK (farm_area_snapshot > 0 AND farm_area_snapshot <> 'NaN'::numeric);
estimated_cost numeric(18,2) NOT NULL DEFAULT 0 CHECK (estimated_cost >= 0 AND estimated_cost <> 'NaN'::numeric);
blanket_cost_estimate numeric(18,2) NOT NULL DEFAULT 0 CHECK (blanket_cost_estimate >= 0 AND blanket_cost_estimate <> 'NaN'::numeric);
rejection_note text;
submitted_at timestamptz;
signed_off_at timestamptz;
approved_at timestamptz;
rejected_at timestamptz;
status text NOT NULL DEFAULT 'draft' CHECK (status IN ('draft','pending_manager_approval','revision_required','pending_owner_approval','approved','in_progress','completed','partially_completed','cancelled'));
created_at timestamptz NOT NULL DEFAULT now();
request_key uuid NOT NULL DEFAULT gen_random_uuid(); UNIQUE (farm_id, request_key);
FOREIGN KEY (scan_id, farm_id) REFERENCES public.scan(scan_id, farm_id) ON DELETE RESTRICT;
FOREIGN KEY (parent_plan_id, farm_id) REFERENCES public.application_plan(plan_id, farm_id) ON DELETE RESTRICT;
FOREIGN KEY (created_by, farm_id) REFERENCES public.profiles(user_id, farm_id) ON DELETE RESTRICT;
FOREIGN KEY (signed_off_by, farm_id) REFERENCES public.profiles(user_id, farm_id) ON DELETE RESTRICT;
FOREIGN KEY (approved_by, farm_id) REFERENCES public.profiles(user_id, farm_id) ON DELETE RESTRICT;
FOREIGN KEY (rejected_by, farm_id) REFERENCES public.profiles(user_id, farm_id) ON DELETE RESTRICT;
UNIQUE (plan_id, farm_id);
UNIQUE (parent_plan_id, revision_no);
CHECK (parent_plan_id IS NULL OR parent_plan_id <> plan_id);
CHECK ((signed_off_by IS NULL) = (signed_off_at IS NULL));
CHECK ((approved_by IS NULL) = (approved_at IS NULL));
CHECK ((rejected_by IS NULL) = (rejected_at IS NULL));
CHECK (status IN ('draft','cancelled') OR submitted_at IS NOT NULL);
CHECK (status NOT IN ('pending_owner_approval','approved','in_progress','completed','partially_completed') OR signed_off_at IS NOT NULL);
CHECK (status NOT IN ('approved','in_progress','completed','partially_completed') OR approved_at IS NOT NULL);
CHECK (approved_at IS NULL OR (signed_off_at IS NOT NULL AND approved_at >= signed_off_at));
CHECK (signed_off_at IS NULL OR (submitted_at IS NOT NULL AND signed_off_at >= submitted_at));
CHECK (status <> 'revision_required' OR (rejected_at IS NOT NULL AND rejection_note IS NOT NULL AND btrim(rejection_note) <> ''));
CHECK (plan_type <> 'touch_up' OR parent_plan_id IS NOT NULL);
```

### `mission`

One robot executing part of an approved plan with assigned Executor, start Operator and telemetry.

| Attribute | Type | Requirement / keys | Meaning / default |
| --- | --- | --- | --- |
| `mission_id` | `bigint` | Required; PK | Mission id. |
| `plan_id` | `bigint` | Required; FK | Plan id. |
| `farm_id` | `bigint` | Required; FK | Farm boundary; repeated on operational children to support composite foreign keys and future RLS. |
| `robot_id` | `bigint` | Required; FK | Robot id. |
| `executor_id` | `uuid` | Required; FK | Executor id. |
| `started_by` | `uuid` | Nullable; FK | Started by. |
| `started_at` | `timestamptz` | Nullable | Started at. |
| `ended_at` | `timestamptz` | Nullable | Ended at. |
| `load_confirmed` | `boolean` | Required | Load confirmed. Default: `false`. |
| `progress_pct` | `numeric(7,3)` | Required | Telemetry during execution; recomputed from actual kg at terminal completion. Default: `0`. |
| `battery_level_pct` | `numeric(7,3)` | Required | Battery level pct. Default: `100`. |
| `current_tank_kg` | `numeric(14,4)` | Required | Current tank kg. Default: `0`. |
| `data_source` | `text` | Required | simulated or real_hardware; children inherit their source through the parent. Default: `'simulated'`. |
| `status` | `text` | Required | Status. Default: `'pending_preparation'`. |
| `created_at` | `timestamptz` | Required | Record creation instant; TIMESTAMPTZ. Default: `now()`. |
| `request_key` | `uuid` | Required | Client-supplied stable operation UUID; unique per farm. The random default alone does not make retried RPCs idempotent. Default: `gen_random_uuid()`. |

Foreign keys: `(robot_id) → machine(machine_id)`; `(plan_id, farm_id) → application_plan(plan_id, farm_id)`; `(executor_id, farm_id) → profiles(user_id, farm_id)`; `(started_by, farm_id) → profiles(user_id, farm_id)`.

Exact column constraints/defaults and table constraints:

```sql
mission_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY;
plan_id bigint NOT NULL;
farm_id bigint NOT NULL;
robot_id bigint NOT NULL REFERENCES public.machine(machine_id) ON DELETE RESTRICT;
executor_id uuid NOT NULL;
started_by uuid;
started_at timestamptz;
ended_at timestamptz;
load_confirmed boolean NOT NULL DEFAULT false;
progress_pct numeric(7,3) NOT NULL DEFAULT 0 CHECK (progress_pct BETWEEN 0 AND 100);
battery_level_pct numeric(7,3) NOT NULL DEFAULT 100 CHECK (battery_level_pct BETWEEN 0 AND 100);
current_tank_kg numeric(14,4) NOT NULL DEFAULT 0 CHECK (current_tank_kg >= 0 AND current_tank_kg <> 'NaN'::numeric);
data_source text NOT NULL DEFAULT 'simulated' CHECK (data_source IN ('simulated','real_hardware'));
status text NOT NULL DEFAULT 'pending_preparation' CHECK (status IN ('pending_preparation','ready','in_progress','paused','completed','partially_completed','cancelled'));
created_at timestamptz NOT NULL DEFAULT now();
request_key uuid NOT NULL DEFAULT gen_random_uuid(); UNIQUE (farm_id, request_key);
FOREIGN KEY (plan_id, farm_id) REFERENCES public.application_plan(plan_id, farm_id) ON DELETE RESTRICT;
FOREIGN KEY (executor_id, farm_id) REFERENCES public.profiles(user_id, farm_id) ON DELETE RESTRICT;
FOREIGN KEY (started_by, farm_id) REFERENCES public.profiles(user_id, farm_id) ON DELETE RESTRICT;
UNIQUE (mission_id, farm_id);
UNIQUE (mission_id, plan_id, farm_id);
CHECK ((started_by IS NULL) = (started_at IS NULL));
CHECK (status NOT IN ('in_progress','paused','completed','partially_completed') OR started_at IS NOT NULL);
CHECK (status NOT IN ('completed','partially_completed') OR ended_at IS NOT NULL);
CHECK (ended_at IS NULL OR (started_at IS NOT NULL AND ended_at >= started_at));
CHECK (status <> 'completed' OR progress_pct = 100);
CHECK (status <> 'partially_completed' OR progress_pct < 100);
```

### `plan_item`

Ordered zone/product treatment with historical area, crop-stage, target, price and rate-limit snapshots.

| Attribute | Type | Requirement / keys | Meaning / default |
| --- | --- | --- | --- |
| `item_id` | `bigint` | Required; PK | Item id. |
| `plan_id` | `bigint` | Required; FK | Plan id. |
| `farm_id` | `bigint` | Required; FK | Farm boundary; repeated on operational children to support composite foreign keys and future RLS. |
| `zone_id` | `bigint` | Required; FK | Zone id. |
| `product_id` | `bigint` | Required; FK | Product id. |
| `mission_id` | `bigint` | Nullable; FK | Mission id. |
| `planting_id` | `bigint` | Required; FK | Planting id. |
| `target_id` | `bigint` | Required; FK | Target id. |
| `growth_stage_snapshot` | `varchar(60)` | Required | Configured stage used for planning, preserved when the planting later changes. |
| `zone_area_snapshot` | `numeric(14,4)` | Required | Zone area when the item was last edited as a draft; frozen after submission. |
| `max_rate_snapshot` | `numeric(12,4)` | Required | Configured product maximum copied during draft edits. |
| `target_rate_snapshot` | `numeric(12,4)` | Required | Configured crop/stage/product dose target copied during draft edits. |
| `planned_rate_kg_per_feddan` | `numeric(12,4)` | Required | Planned rate kg per feddan. |
| `planned_quantity_kg` | `numeric(18,6)` | Generated | Generated rate × area, rounded to six decimals; never actual applied mass. |
| `unit_price_snapshot` | `numeric(14,4)` | Required | EGP per kg product at draft edit; frozen after submission. |
| `tank_no` | `smallint` | Required | Positive physical tank number; checked against assigned robot when assigned/loaded. Default: `1`. |
| `sequence_no` | `integer` | Required | Sequence no. |

Foreign keys: `(product_id) → product(product_id)`; `(plan_id, farm_id) → application_plan(plan_id, farm_id)`; `(zone_id, farm_id) → zone(zone_id, farm_id)`; `(planting_id, farm_id) → planting(planting_id, farm_id)`; `(target_id, product_id) → crop_nutrient_target(target_id, product_id)`; `(mission_id, plan_id, farm_id) → mission(mission_id, plan_id, farm_id)`.

Exact column constraints/defaults and table constraints:

```sql
item_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY;
plan_id bigint NOT NULL;
farm_id bigint NOT NULL;
zone_id bigint NOT NULL;
product_id bigint NOT NULL REFERENCES public.product(product_id) ON DELETE RESTRICT;
mission_id bigint;
planting_id bigint NOT NULL;
target_id bigint NOT NULL;
growth_stage_snapshot varchar(60) NOT NULL;
zone_area_snapshot numeric(14,4) NOT NULL CHECK (zone_area_snapshot > 0 AND zone_area_snapshot <> 'NaN'::numeric);
max_rate_snapshot numeric(12,4) NOT NULL CHECK (max_rate_snapshot > 0 AND max_rate_snapshot <> 'NaN'::numeric);
target_rate_snapshot numeric(12,4) NOT NULL CHECK (target_rate_snapshot >= 0 AND target_rate_snapshot <> 'NaN'::numeric);
planned_rate_kg_per_feddan numeric(12,4) NOT NULL CHECK (planned_rate_kg_per_feddan > 0 AND planned_rate_kg_per_feddan <> 'NaN'::numeric);
planned_quantity_kg numeric(18,6) GENERATED ALWAYS AS (round(planned_rate_kg_per_feddan * zone_area_snapshot, 6)) STORED;
unit_price_snapshot numeric(14,4) NOT NULL CHECK (unit_price_snapshot >= 0 AND unit_price_snapshot <> 'NaN'::numeric);
tank_no smallint NOT NULL DEFAULT 1 CHECK (tank_no > 0);
sequence_no integer NOT NULL CHECK (sequence_no > 0);
FOREIGN KEY (plan_id, farm_id) REFERENCES public.application_plan(plan_id, farm_id) ON DELETE RESTRICT;
FOREIGN KEY (zone_id, farm_id) REFERENCES public.zone(zone_id, farm_id) ON DELETE RESTRICT;
FOREIGN KEY (planting_id, farm_id) REFERENCES public.planting(planting_id, farm_id) ON DELETE RESTRICT;
FOREIGN KEY (target_id, product_id) REFERENCES public.crop_nutrient_target(target_id, product_id) ON DELETE RESTRICT;
FOREIGN KEY (mission_id, plan_id, farm_id) REFERENCES public.mission(mission_id, plan_id, farm_id) ON DELETE RESTRICT;
UNIQUE (plan_id, zone_id, product_id);
UNIQUE (plan_id, sequence_no);
UNIQUE (item_id, mission_id, farm_id);
CHECK (planned_rate_kg_per_feddan <= max_rate_snapshot);
```

### `application_record`

Append-only incremental application event; cumulative item completion is derived, not additive.

| Attribute | Type | Requirement / keys | Meaning / default |
| --- | --- | --- | --- |
| `record_id` | `bigint` | Required; PK | Record id. |
| `mission_id` | `bigint` | Required; FK | Mission id. |
| `item_id` | `bigint` | Required; FK | Item id. |
| `farm_id` | `bigint` | Required; FK | Farm boundary; repeated on operational children to support composite foreign keys and future RLS. |
| `event_key` | `uuid` | Required | Unique per mission; duplicate events fail rather than adding mass twice. |
| `applied_rate_kg_per_feddan` | `numeric(12,4)` | Required | Applied rate kg per feddan. |
| `applied_quantity_kg` | `numeric(18,6)` | Required | Incremental kg in this event; SUM across events yields actual mass. |
| `completion_pct` | `numeric(7,3)` | Required | Cumulative completion AFTER this event, derived by trigger; never SUM this field. |
| `applied_at` | `timestamptz` | Required | Applied at. Default: `now()`. |

Foreign keys: `(mission_id, farm_id) → mission(mission_id, farm_id)`; `(item_id, mission_id, farm_id) → plan_item(item_id, mission_id, farm_id)`.

Exact column constraints/defaults and table constraints:

```sql
record_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY;
mission_id bigint NOT NULL;
item_id bigint NOT NULL;
farm_id bigint NOT NULL;
event_key uuid NOT NULL;
applied_rate_kg_per_feddan numeric(12,4) NOT NULL CHECK (applied_rate_kg_per_feddan >= 0 AND applied_rate_kg_per_feddan <> 'NaN'::numeric);
applied_quantity_kg numeric(18,6) NOT NULL CHECK (applied_quantity_kg > 0 AND applied_quantity_kg <> 'NaN'::numeric);
completion_pct numeric(7,3) NOT NULL CHECK (completion_pct BETWEEN 0 AND 100);
applied_at timestamptz NOT NULL DEFAULT now();
FOREIGN KEY (mission_id, farm_id) REFERENCES public.mission(mission_id, farm_id) ON DELETE RESTRICT;
FOREIGN KEY (item_id, mission_id, farm_id) REFERENCES public.plan_item(item_id, mission_id, farm_id) ON DELETE RESTRICT;
UNIQUE (mission_id, event_key);
```

### `alert`

Traceable mission interruption and Executor resolution.

| Attribute | Type | Requirement / keys | Meaning / default |
| --- | --- | --- | --- |
| `alert_id` | `bigint` | Required; PK | Alert id. |
| `mission_id` | `bigint` | Required; FK | Mission id. |
| `farm_id` | `bigint` | Required; FK | Farm boundary; repeated on operational children to support composite foreign keys and future RLS. |
| `zone_id` | `bigint` | Nullable; FK | Zone id. |
| `resolved_by` | `uuid` | Nullable; FK | Resolved by. |
| `alert_type` | `text` | Required | Alert type. |
| `severity` | `text` | Required | Severity. |
| `description` | `text` | Required | Description. |
| `raised_at` | `timestamptz` | Required | Raised at. Default: `now()`. |
| `resolved_at` | `timestamptz` | Nullable | Resolved at. |
| `resolution_note` | `text` | Nullable | Resolution note. |
| `status` | `text` | Required | Status. Default: `'open'`. |

Foreign keys: `(mission_id, farm_id) → mission(mission_id, farm_id)`; `(zone_id, farm_id) → zone(zone_id, farm_id)`; `(resolved_by, farm_id) → profiles(user_id, farm_id)`.

Exact column constraints/defaults and table constraints:

```sql
alert_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY;
mission_id bigint NOT NULL;
farm_id bigint NOT NULL;
zone_id bigint;
resolved_by uuid;
alert_type text NOT NULL CHECK (alert_type IN ('low_tank','low_battery','off_route','nozzle_blockage','equipment_failure'));
severity text NOT NULL CHECK (severity IN ('low','medium','high','critical'));
description text NOT NULL CHECK (btrim(description) <> '');
raised_at timestamptz NOT NULL DEFAULT now();
resolved_at timestamptz;
resolution_note text;
status text NOT NULL DEFAULT 'open' CHECK (status IN ('open','acknowledged','resolved'));
FOREIGN KEY (mission_id, farm_id) REFERENCES public.mission(mission_id, farm_id) ON DELETE RESTRICT;
FOREIGN KEY (zone_id, farm_id) REFERENCES public.zone(zone_id, farm_id) ON DELETE RESTRICT;
FOREIGN KEY (resolved_by, farm_id) REFERENCES public.profiles(user_id, farm_id) ON DELETE RESTRICT;
CHECK ((status = 'resolved') = (resolved_by IS NOT NULL AND resolved_at IS NOT NULL));
CHECK (status = 'resolved' OR (resolved_by IS NULL AND resolved_at IS NULL));
CHECK (resolved_at IS NULL OR (resolved_at >= raised_at AND resolution_note IS NOT NULL AND btrim(resolution_note) <> ''));
```

### `task_checklist`

Required/optional preparation or post-operation task with exactly one scan/mission parent.

| Attribute | Type | Requirement / keys | Meaning / default |
| --- | --- | --- | --- |
| `task_id` | `bigint` | Required; PK | Task id. |
| `farm_id` | `bigint` | Required; FK | Farm boundary; repeated on operational children to support composite foreign keys and future RLS. |
| `scan_id` | `bigint` | Nullable; FK | Scan id. |
| `mission_id` | `bigint` | Nullable; FK | Mission id. |
| `assigned_to` | `uuid` | Required; FK | Assigned to. |
| `completed_by` | `uuid` | Nullable; FK | Completed by. |
| `task_type` | `varchar(60)` | Required | Task type. |
| `task_description` | `text` | Required | Task description. |
| `task_phase` | `text` | Required | preparation is checked before ready/start; post_operation supports cleaning after work. Default: `'preparation'`. |
| `sequence_no` | `integer` | Required | Sequence no. |
| `is_required` | `boolean` | Required | Is required. Default: `true`. |
| `status` | `text` | Required | Status. Default: `'pending'`. |
| `created_at` | `timestamptz` | Required | Record creation instant; TIMESTAMPTZ. Default: `now()`. |
| `completed_at` | `timestamptz` | Nullable | Completed at. |

Foreign keys: `(scan_id, farm_id) → scan(scan_id, farm_id)`; `(mission_id, farm_id) → mission(mission_id, farm_id)`; `(assigned_to, farm_id) → profiles(user_id, farm_id)`; `(completed_by, farm_id) → profiles(user_id, farm_id)`.

Exact column constraints/defaults and table constraints:

```sql
task_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY;
farm_id bigint NOT NULL;
scan_id bigint;
mission_id bigint;
assigned_to uuid NOT NULL;
completed_by uuid;
task_type varchar(60) NOT NULL CHECK (btrim(task_type) <> '');
task_description text NOT NULL CHECK (btrim(task_description) <> '');
task_phase text NOT NULL DEFAULT 'preparation' CHECK (task_phase IN ('preparation','post_operation'));
sequence_no integer NOT NULL CHECK (sequence_no > 0);
is_required boolean NOT NULL DEFAULT true;
status text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending','completed','skipped'));
created_at timestamptz NOT NULL DEFAULT now();
completed_at timestamptz;
FOREIGN KEY (scan_id, farm_id) REFERENCES public.scan(scan_id, farm_id) ON DELETE RESTRICT;
FOREIGN KEY (mission_id, farm_id) REFERENCES public.mission(mission_id, farm_id) ON DELETE RESTRICT;
FOREIGN KEY (assigned_to, farm_id) REFERENCES public.profiles(user_id, farm_id) ON DELETE RESTRICT;
FOREIGN KEY (completed_by, farm_id) REFERENCES public.profiles(user_id, farm_id) ON DELETE RESTRICT;
UNIQUE (scan_id, sequence_no);
UNIQUE (mission_id, sequence_no);
CHECK (num_nonnulls(scan_id, mission_id) = 1);
CHECK (NOT (is_required AND status = 'skipped'));
CHECK ((status = 'completed') = (completed_by IS NOT NULL AND completed_at IS NOT NULL));
CHECK (status = 'completed' OR (completed_by IS NULL AND completed_at IS NULL));
CHECK (completed_at IS NULL OR completed_at >= created_at);
```

### `tank_load`

Append-only safe load/refill event, product, batch, tank, timestamp and assigned Executor.

| Attribute | Type | Requirement / keys | Meaning / default |
| --- | --- | --- | --- |
| `load_id` | `bigint` | Required; PK | Load id. |
| `mission_id` | `bigint` | Required; FK | Mission id. |
| `farm_id` | `bigint` | Required; FK | Farm boundary; repeated on operational children to support composite foreign keys and future RLS. |
| `product_id` | `bigint` | Required; FK | Product id. |
| `loaded_by` | `uuid` | Required; FK | Loaded by. |
| `batch_no` | `integer` | Required | Positive mission-wide batch number, unique per mission; retain every refill. |
| `tank_no` | `smallint` | Required | Positive physical tank number; checked against assigned robot when assigned/loaded. Default: `1`. |
| `quantity_loaded_kg` | `numeric(18,6)` | Required | Quantity loaded kg. |
| `loaded_at` | `timestamptz` | Required | Loaded at. Default: `now()`. |
| `safety_confirmed` | `boolean` | Required | Must be true before a load is accepted by the initial load guard. Default: `false`. |

Foreign keys: `(product_id) → product(product_id)`; `(mission_id, farm_id) → mission(mission_id, farm_id)`; `(loaded_by, farm_id) → profiles(user_id, farm_id)`.

Exact column constraints/defaults and table constraints:

```sql
load_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY;
mission_id bigint NOT NULL;
farm_id bigint NOT NULL;
product_id bigint NOT NULL REFERENCES public.product(product_id) ON DELETE RESTRICT;
loaded_by uuid NOT NULL;
batch_no integer NOT NULL CHECK (batch_no > 0);
tank_no smallint NOT NULL DEFAULT 1 CHECK (tank_no > 0);
quantity_loaded_kg numeric(18,6) NOT NULL CHECK (quantity_loaded_kg > 0 AND quantity_loaded_kg <> 'NaN'::numeric);
loaded_at timestamptz NOT NULL DEFAULT now();
safety_confirmed boolean NOT NULL DEFAULT false;
FOREIGN KEY (mission_id, farm_id) REFERENCES public.mission(mission_id, farm_id) ON DELETE RESTRICT;
FOREIGN KEY (loaded_by, farm_id) REFERENCES public.profiles(user_id, farm_id) ON DELETE RESTRICT;
UNIQUE (mission_id, batch_no);
```

## Relationships and cardinalities

See [full SQL-derived ERD](Updated-ERD.md) and four module views. Every FK is represented. Nonnullable child references require one parent; nullable actor/mission/previous-version references allow zero or one; parents may have zero or many children unless the unique profile PK gives Auth a zero-or-one profile. Repeated farm_id is a constraint-bearing boundary, not another farm membership. The profile's unique `(user_id,farm_id)` supports actor/farm FKs. Mission/item and record/item composite FKs keep assignments inside their plan and farm.

## Workflow states and integrity

Status values are lowercase snake_case throughout SQL, seeds and diagrams. All complete allowed-value sets are in the dictionary CHECK definitions above.

| Record | Supported transitions / controls |
| --- | --- |
| scan | pending_approval → scheduled (Owner identity/time) → preparing → ready (nonempty required completed preparation) → in_progress (flown time) → completed (readings + completion time); cancellation exits before completion |
| application_plan | draft → pending_manager_approval → pending_owner_approval → approved → in_progress → completed/partially_completed; reviews may close a version as revision_required; a new successor draft preserves the previous version |
| mission | pending_preparation → ready → in_progress ↔ paused → completed/partially_completed; cancellation is a terminal exit; finishing from paused uses partial/cancelled |
| task_checklist | pending/completed/skipped; required tasks cannot be skipped; completion must name the assigned Executor; completed tasks are immutable |
| alert | open/acknowledged/resolved; resolution requires assigned Executor, time and nonblank note; resolved rows are immutable |
| contract_machine | reserved/active/completed/cancelled; all noncancelled date ranges exclude overlaps, including across farms |

The original triggers verify recorded actors' role/activity/farm and remain enabled. Phase 6 additionally binds RPC actions to auth.uid(), rechecks the active trusted profile, enforces role/farm/assignment/state and rejects direct client writes. Privileged SQL Editor actions are not treated as authenticated user actions. Farm-specific SELECT and safe RPC projections are described in the authorization matrix.

Farm layout permits under-allocation during onboarding but never allows child totals to exceed a parent. Seeds allocate exactly 1,000 feddans without rounding drift. Farm-scoped advisory locks plus parent locks serialize layout edits. High-contention/multi-connection behavior still needs native PostgreSQL testing and consistent future RPC lock order with deadlock/serialization retry handling.

Only drones can scan and robots can execute. Machine use checks availability, ownership, or an active lease assignment on the work date. One busy scan per drone and one ready/running/paused mission per robot are enforced by partial unique indexes. The contract-machine exclusion handles concurrent date reservations with inclusive endpoints. End one assignment before starting another on the following date. A support-only contract cannot allocate equipment. To close a contract, first close/cancel active assignments. It is the operator workflow's responsibility to update both in one later RPC; the database refuses inconsistent ordering.

Plan items require a source-scan reading, compatible active planting and allowed configured crop/product stage. Submission revalidates the configured product/planting, computes budget sums and locks contents. Snapshots retain old prices, areas, configured limits and targets; editing draft items refreshes snapshots, approved content cannot be edited. Revisions create rows, not overwrites. The blanket baseline is the prototype method (max planned rate per product × frozen farm area × price), not verified avoided spend.

Mission readiness needs approval, actual preparation tasks, safe load history and an initial load of the first ordered product. Starting/resuming checks an Operator and no unresolved alerts. Mission items cannot move once equipment is prepared. Readings, tank loads and application events are append-only. Loads/refills must fit remaining per-tank capacity, use a planned product/tank and the assigned Executor; a nonempty tank cannot change products.

Application events store **incremental mass**. Per-mission serialization prevents acceptance above the item plan or confirmed loaded product mass. completion_pct is computed after each event and is not additive. Duplicate `(mission_id,event_key)` fails; a future RPC must return the existing matching result for an idempotent retry and reject conflicting payload reuse. Full completion requires full assigned quantity; partial work cannot be labelled completed. Plan completion checks all item quantities and finished missions.

## History and reporting

Hard deletion and TRUNCATE are blocked on business tables (draft plan items alone can be deleted). Finished scans/plans/missions, resolved alerts, completed tasks, readings, loads and application events retain history. Draft contents and live operational telemetry can change within constraints. This is not a full event-sourced audit log: pending-state transitions/telemetry and master-data edits are not individually versioned.

Reporting should aggregate item-level events first, then join plans or loads, to avoid Cartesian double counting. Count treated zones with COUNT(DISTINCT zone_id), not item count across products. Compare planned kg against SUM(actual incremental kg), value each using the same price snapshot, and show incomplete work separately. Do not call unspent fertilizer on untreated/unfinished work an achieved saving. Before/after joins must use the same zone and nutrient across explicitly linked scans. Plan versions/touch-ups are separate budgets; do not count rejected versions as executed work or count the same blanket baseline repeatedly. Realized operational savings require an agreed equivalent-coverage/control baseline and completion/verification criteria, deferred to reporting RPCs.

Financial projections (20% reduction, 25,000 EGP/feddan/year, 7,000 EGP/worker/month, fleet throughput, buyout, maintenance) remain assumptions. Payments capture demonstration obligations/settlements, not a general accounting ledger. Split/partial payments, pilot credit allocation, refunds, tax, automated ownership transfer and daily rental billing require next-phase decisions and authenticated functions. The report's pilot credit must not be silently counted twice. Maintenance with contract_id must match an equipment assignment and its service date.

## Security foundation — Phase 6

All 22 application tables retain RLS, with 22 internal backend policies and 22 authenticated SELECT policies. Client writes/sequence privileges remain denied. Anonymous and service roles have no Nabta table/RPC access. Financial column grants are narrow; planning RPCs return budgets/prices only to planning roles, contracts/payments/payback only to Owners, and assigned Executor projections omit financial fields.

Four public SECURITY DEFINER RPCs and eight scoped RLS predicates are owned by dedicated NOLOGIN/NOINHERIT/NOBYPASSRLS `nabta_backend`, with search_path pinned to pg_catalog and fully qualified references. It has explicit table rights/policies, not business-table ownership or a bypass role. Only postgres has membership; clients cannot SET ROLE into it. Schema CREATE is revoked after migration. Private integrity functions stay invoker-only and are not granted to clients. New role-specific default privileges deny PUBLIC function execution; managed-role defaults are unchanged.

Hosted compatibility uses one additional postgres-owned stable SECURITY DEFINER bridge, nabta_private.current_user_id(), containing only SELECT auth.uid(). It pins search_path=pg_catalog, denies PUBLIC/anon/authenticated/service_role execution, and explicitly grants only nabta_backend. Backend functions use this bridge; no managed Auth-schema grants or managed/client-role memberships are required. Ordinary authenticated RLS policies retain supported direct auth.uid() calls. A read-only hosted_preflight.sql checks administrative/catalog prerequisites before either Phase 6 migration; live hosted behavior is still unverified.

The record-specific can_maintenance predicate is installed in the authorization migration, not deferred to workflows. Access requires an own-farm service contract or an uncontracted service on a farm-owned machine. Historical assignments that make a machine visible never grant another farm's maintenance. The maintenance RPC uses the same predicate and keeps non-Owner costs hidden.

auth.uid() and trusted profiles determine identity, activity, role and farm. Request payloads cannot override them. Profile provisioning is administrative; new Owners may register a farm only after trusted profile creation. No public self-promotion/membership edit or secret-bearing frontend configuration is introduced. Private schemas must not be exposed through the Data API.

The private replay table uses RLS/FORCE RLS, no client grants, immutable receipts and composite actor/farm integrity. Every successful logical command has one stable request key/receipt; failed commands roll back. See the API contract for retry handling and native-concurrency limitations.

## Indexes

The initial schema created 30 explicit supporting/partial indexes and 55 automatic constraint indexes. Phase 6 adds one partial open-alert uniqueness index: **86 public indexes** total, plus the private receipt primary-key index. The new generated-quantity CHECK prevents a positive tiny rate/area from rounding to zero. Run the validation catalog output for the authoritative runtime inventory. Indexes cover farm/role lookup, scoped schedules/status lists, time-ordered readings/events, mission/plan children, references and busy-machine uniqueness. Composite unique constraints also support FK targets and request/event deduplication. Optimize later from real query plans rather than claiming all possible future filters are indexed.

## Historical initial setup and seed order

**The existing project, including both Phase 6 migrations, is reported installed. Do not rerun migrations or seeds.** Use the [testing guide](Testing-guide.md#manual-live-auth-and-api-validation) for the next manual API checks. The following is the historical fresh-database procedure:

1. Review `supabase/migrations/20261210000100_initial_schema.sql`, then manually execute it ONCE only for a genuinely fresh isolated database.
2. Review/execute `supabase/seed.sql`. It creates no Auth records and can run independently: Delta Farm, exact 6/24 layout, 7 crops, 99 crop-stage-product targets, 3 products, one drone/three robots, four representative contracts, assignments, payments and maintenance.
3. Run `supabase/tests/schema_validation.sql`. Catalog/layout/security cases execute; operational cases clearly SKIP until profiles/history exist.
4. Later create four distinct real demo Auth accounts through Supabase Authentication. In `seed_authenticated_demo.sql`, replace only the four email placeholders, then review/execute it as owner. It resolves real Auth IDs, never inserts passwords/auth.users, never reassigns existing profiles, and aborts atomically for missing/wrong accounts.
5. Rerun validation for authenticated operational cases. That seed creates a rejected revision, approved successor, partial mission, refill/alert, full before/after scans and a touch-up draft.

Both seeds lock their own demo operation and skip the entire transaction's inserts if its marker already exists. They are safe repeat no-ops for a complete successful prior seed, **not repair/upsert scripts** for edited or partially imported fixtures. A collision or exception rolls the transaction back; do not delete originals to force it through. After a SQL Editor error, issue ROLLBACK before retrying a corrected, reviewed file. See [Supabase setup guide](Supabase-setup-guide.md) for detailed UI and migration-history instructions.

## SQL implementation versus remaining integration

Implemented in Phase 6: trusted context, farm/role/assignment read policies; Owner onboarding and layout; planting history/calendar; approved/prepared persisted scan simulation; draft/review/budget/revision handling; item/robot/Executor assignment; preparation, ordered loading/refills, simulated doses/telemetry, alerts and partial/full completion; historical reports/comparisons/touch-up suggestions; scoped fleet/contract/payment/maintenance reads; labelled payback projections; request replay and transactional locks. Full contracts are in API documentation.

The database remains authoritative through the integrated Phase 8 frontend. The agent executed local browser/SQL checks with an Auth double; real Auth/PostgREST verification and native multi-session/load tests remain pending. Other remaining work includes administrative invitation/provisioning tooling, calibrated agronomy/real hardware, geographic topology, economic control baselines, billing/credit/refund processing, automated ownership transfer, receipt retention and a fuller audit/event model. Hosted Phase 6 deployment is owner-reported; no payment processing or real hardware operation is claimed. See [Frontend testing](Frontend-testing-guide.md) for the precise evidence boundary.

## Validation evidence and limitations

[Phase 4 validation results](Database-validation-results.md) are preserved historical baseline evidence. The original `schema_validation.sql` is unchanged; its old deny-all and 51-FK expectations no longer describe Phase 6. Use `authorization_validation.sql` and `backend_workflow_validation.sql` after the new migrations, following [Backend validation results](Backend-validation-results.md).

The new suites simulate SQL roles/JWT claims, preserve fixtures with ROLLBACK and do not create real Auth accounts. Sequence counters may advance. Live Auth/PostgREST and native multi-session behavior remain unverified. Initial/updated visual source ERDs were unavailable; the supplied written specification/report and actual SQL were reviewed. Full assumptions and frontend discrepancies remain in [Database design changes](Database-design-changes.md); Phase 6's additional schema decisions are in Backend architecture.
