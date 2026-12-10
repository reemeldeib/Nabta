# Nabta — Updated Entity Relationship Diagram

Create a comprehensive, professional relational Entity Relationship Diagram (ERD) for Nabta, a precision agriculture management system implemented using Supabase and PostgreSQL.

Nabta leases mapping drones and ground fertilizer robots to commercial farms. Its software connects four user roles — Farm Owner, Farm Manager, Operator and Executor — through the following operational workflow:

Farm Setup → Crop Planning → Scan → Map → Application Planning → Manager Sign-off → Owner Approval → Robot Application → Reporting → Follow-up Scan.

The ERD must support a functional application with persistent records, authenticated users, role-based permissions, historical operations, simulated hardware, equipment management and financial reporting.

## 1. Diagram notation and design

- Use Crow's Foot notation for all relationships.
- Clearly distinguish primary keys (PK) and foreign keys (FK).
- Underline primary keys.
- Mark composite primary keys correctly.
- Indicate optional and mandatory relationships using appropriate cardinality symbols.
- Include all attributes specified below.
- Use consistent snake_case attribute names.
- Use PostgreSQL-compatible data types where appropriate.
- Create editable ERD entities and connectors, not a static image.
- Do not create duplicate entities for different user roles.

## 2. Visual organization

Use a landscape canvas with a professional agricultural theme.

Colors:
- Entity headers: dark agricultural green #376B24.
- Entity bodies: white #FFFFFF.
- Group backgrounds: pale green #EDF5E9.
- Relationship connectors: muted dark green #526B45.
- Text: dark charcoal #233127.
- External authentication entity: muted blue-gray.

Organize the diagram into four clearly labeled sections:

1. Farm, People and Crop Management — left.
2. Precision Application Workflow — center.
3. Fleet, Contracts and Financial Management — right.
4. Operational Support and Equipment Preparation — bottom.

Place entities in logical dependency order. Minimize crossed connectors, use orthogonal lines where possible, and maintain sufficient spacing between entities.

Diagram title: **Nabta — Entity Relationship Diagram**

Subtitle: **Functional Application | PostgreSQL & Supabase**

# SECTION A — Farm, People and Crop Management

## Entity 1: FARM

- PK farm_id — bigint
- farm_name — varchar
- location — varchar
- total_feddans — decimal
- segment — varchar
- soil_type — varchar
- irrigation_method — varchar
- joined_date — date
- created_at — timestamp

Constraints:
- total_feddans must be greater than zero.
- Commercial farm segments include Medium and Large.
- Soil types include Sandy, Clay and Loam.
- Irrigation methods include Drip, Pivot and Flood.

## Entity 2: PROFILES

This entity replaces the original USER entity and integrates with Supabase Authentication.

- PK, FK user_id — UUID, references AUTH_USERS.user_id
- FK farm_id — references FARM.farm_id
- full_name — varchar
- phone — varchar
- role — varchar
- training_status — varchar
- preferred_language — varchar
- is_active — boolean
- created_at — timestamp

Allowed roles:
- Owner
- Manager
- Operator
- Executor

A newly registered Owner may initially have no farm assigned until farm registration is completed. Other operational users must belong to a farm.

Do not store passwords in PROFILES.

## External entity: AUTH_USERS

Represent this entity using a dashed border and label it as Supabase-managed authentication (auth.users).

- PK user_id — UUID, represents auth.users.id
- email
- created_at

This is an existing Supabase system-managed table, not a new application table.

Each application profile corresponds to exactly one authenticated user.

## Entity 3: BLOCK

- PK block_id — bigint
- FK farm_id — references FARM.farm_id
- block_code — varchar
- area_feddans — decimal

Constraints:
- block_code must be unique within each farm.
- area_feddans must be greater than zero.

## Entity 4: ZONE

- PK zone_id — bigint
- FK block_id — references BLOCK.block_id
- zone_code — varchar
- area_feddans — decimal
- gps_boundary — jsonb, optional

Constraints:
- zone_code must be unique within each block.
- area_feddans must be greater than zero.

## Entity 5: CROP

- PK crop_id — bigint
- crop_name — varchar
- crop_type — varchar

## Entity 6: PLANTING

- PK planting_id — bigint
- FK block_id — references BLOCK.block_id
- FK crop_id — references CROP.crop_id
- season — varchar
- planting_date — date
- growth_reference_date — date
- growth_stage — varchar
- expected_harvest_date — date
- status — varchar

The growth_reference_date supports crops whose growth stages are calculated from planting or pruning dates.

Maintain historical planting records for each block across different seasons.

## Entity 7: CROP_NUTRIENT_TARGET

New supporting entity.

- PK target_id — bigint
- FK crop_id — references CROP.crop_id
- FK product_id — references PRODUCT.product_id
- growth_stage — varchar
- stage_start_week — integer
- stage_end_week — integer, optional
- target_rate_kg_per_feddan — decimal
- application_allowed — boolean
- is_demo_assumption — boolean

This entity defines fertilizer requirements according to crop type and growth stage.

Example growth stages:
- Seedling
- Vegetative
- Flowering
- Fruiting
- Harvest
- Dormant

Different crops may have different growth stages.

Target rates must be non-negative. Growth stages in which fertilizer application is prohibited should have application_allowed set to false.

Crop-specific rates are demonstration assumptions until validated by an agronomist.

# SECTION B — Precision Application Workflow

## Entity 8: SCAN

- PK scan_id — bigint
- FK farm_id — references FARM.farm_id
- FK drone_id — references MACHINE.machine_id
- FK planned_by — references PROFILES.user_id
- FK approved_by — references PROFILES.user_id, optional
- FK parent_scan_id — references SCAN.scan_id, optional
- FK related_mission_id — references MISSION.mission_id, optional
- scan_type — varchar
- data_source — varchar
- scheduled_at — timestamp
- approved_at — timestamp
- flown_at — timestamp
- completed_at — timestamp
- status — varchar

Scan types:
- Initial
- Follow-up
- Routine

Data sources:
- Simulated
- Real Hardware

Statuses:
- Pending Approval
- Scheduled
- Preparing
- Ready
- In Progress
- Completed
- Cancelled

The Operator schedules scans. The Owner approves the scan schedule. The Executor prepares the drone.

Follow-up scans may reference an earlier scan and a completed mission.

## Entity 9: ZONE_READING

- PK reading_id — bigint
- FK scan_id — references SCAN.scan_id
- FK zone_id — references ZONE.zone_id
- nitrogen_level — decimal
- phosphorus_level — decimal
- potassium_level — decimal
- need_rank — varchar
- recorded_at — timestamp

The nutrient levels represent normalized percentages of the relevant crop target in the demonstration application.

Need classifications:
- On Target
- Slightly Low
- Low
- Very Low

Each scan produces at most one reading record per zone.

Use a composite UNIQUE constraint on scan_id and zone_id.

The data source is inherited from the associated SCAN.

## Entity 10: PRODUCT

- PK product_id — bigint
- product_name — varchar
- nutrient — varchar
- max_rate_kg_per_feddan — decimal
- unit_price — decimal
- ministry_approved — boolean
- is_demo_assumption — boolean
- is_active — boolean

Example products:
- Urea 46%
- Potassium Sulfate
- MAP 12-61-0

Unit price is expressed in EGP per kilogram.

The demonstration approval flags and application limits must not be presented as verified agricultural recommendations.

## Entity 11: APPLICATION_PLAN

- PK plan_id — bigint
- FK scan_id — references SCAN.scan_id
- FK parent_plan_id — references APPLICATION_PLAN.plan_id, optional
- FK created_by — references PROFILES.user_id
- FK signed_off_by — references PROFILES.user_id, optional
- FK approved_by — references PROFILES.user_id, optional
- FK rejected_by — references PROFILES.user_id, optional
- plan_type — varchar
- revision_no — integer
- estimated_cost — decimal
- blanket_cost_estimate — decimal
- rejection_note — text, optional
- submitted_at — timestamp
- signed_off_at — timestamp
- approved_at — timestamp
- rejected_at — timestamp
- status — varchar
- created_at — timestamp

Plan types:
- Initial
- Touch-up
- Routine

Statuses:
- Draft
- Pending Manager Approval
- Revision Required
- Pending Owner Approval
- Approved
- In Progress
- Completed
- Partially Completed
- Cancelled

The Operator creates the plan, the Manager signs it off, and the Owner approves its budget.

Rejected and revised plans must remain available historically. Use parent_plan_id to connect revised plans to previous versions or touch-up plans to their original plans.

## Entity 12: PLAN_ITEM

- PK item_id — bigint
- FK plan_id — references APPLICATION_PLAN.plan_id
- FK zone_id — references ZONE.zone_id
- FK product_id — references PRODUCT.product_id
- FK mission_id — references MISSION.mission_id, optional
- planned_rate_kg_per_feddan — decimal
- planned_quantity_kg — decimal
- unit_price_snapshot — decimal
- tank_no — integer
- sequence_no — integer

Business rules:
- Planned quantity = planned application rate × zone area.
- Application rates must not exceed configured product limits.
- Sequence numbers must be unique within each plan.
- A zone-product combination must not be duplicated within the same plan.
- Mission assignment occurs after approval.
- The assigned mission must belong to the same application plan.

The unit price snapshot preserves historical cost calculations if product prices change.

For this application version, one plan item is assigned to at most one robot mission.

## Entity 13: MISSION

- PK mission_id — bigint
- FK plan_id — references APPLICATION_PLAN.plan_id
- FK robot_id — references MACHINE.machine_id
- FK executor_id — references PROFILES.user_id
- FK started_by — references PROFILES.user_id, optional
- started_at — timestamp
- ended_at — timestamp
- load_confirmed — boolean
- progress_pct — decimal
- battery_level_pct — decimal
- current_tank_kg — decimal
- data_source — varchar
- status — varchar
- created_at — timestamp

Statuses:
- Pending Preparation
- Ready
- In Progress
- Paused
- Completed
- Partially Completed
- Cancelled

Data sources:
- Simulated
- Real Hardware

A mission cannot start until the application plan is approved and the assigned Executor has confirmed the required preparation and tank loading.

All percentage values must be between 0 and 100.

## Entity 14: APPLICATION_RECORD

- PK record_id — bigint
- FK mission_id — references MISSION.mission_id
- FK item_id — references PLAN_ITEM.item_id
- applied_rate_kg_per_feddan — decimal
- applied_quantity_kg — decimal
- completion_pct — decimal
- applied_at — timestamp

Store actual application results, including incomplete treatments.

Application records must correspond to plan items assigned to the same mission.

Planned quantities must remain separate from actual applied quantities.

## Entity 15: ALERT

- PK alert_id — bigint
- FK mission_id — references MISSION.mission_id
- FK zone_id — references ZONE.zone_id, optional
- FK resolved_by — references PROFILES.user_id, optional
- alert_type — varchar
- severity — varchar
- description — text
- raised_at — timestamp
- resolved_at — timestamp
- resolution_note — text, optional
- status — varchar

Alert types:
- Low Tank
- Low Battery
- Off Route
- Nozzle Blockage
- Equipment Failure

Severity levels:
- Low
- Medium
- High
- Critical

Statuses:
- Open
- Acknowledged
- Resolved

The system records mission interruptions and the Executor responsible for resolving them.

# SECTION C — Fleet, Contracts and Financial Management

## Entity 16: MACHINE

- PK machine_id — bigint
- FK owner_farm_id — references FARM.farm_id, nullable
- machine_type — varchar
- model — varchar
- serial_no — varchar, unique
- purchase_cost — decimal
- purchase_date — date
- status — varchar

Machine types:
- Drone
- Robot

Statuses:
- Available
- Assigned
- In Use
- Under Maintenance
- Retired

owner_farm_id remains null while Nabta owns the equipment. It references a farm after ownership transfers through lease-to-own or buyout.

Do not confuse machine ownership with contractual assignment.

## Entity 17: CONTRACT

- PK contract_id — bigint
- FK farm_id — references FARM.farm_id
- contract_type — varchar
- start_date — date
- end_date — date
- term_months — integer
- buyout_price — decimal, optional
- status — varchar

Contract types:
- Operating Lease
- Lease-to-Own
- Pilot
- Support Plan

Statuses:
- Pending
- Active
- Completed
- Expired
- Cancelled

## Entity 18: CONTRACT_MACHINE

Associative entity resolving the many-to-many relationship between CONTRACT and MACHINE.

- PK, FK contract_id — references CONTRACT.contract_id
- PK, FK machine_id — references MACHINE.machine_id
- monthly_rate — decimal
- start_date — date
- end_date — date

Composite primary key:
(contract_id, machine_id)

A contract can cover multiple machines, and a machine can participate in multiple contracts over its lifetime.

Prevent incompatible overlapping active machine assignments.

## Entity 19: PAYMENT

- PK payment_id — bigint
- FK contract_id — references CONTRACT.contract_id
- due_date — date
- paid_date — date, optional
- amount — decimal
- status — varchar

Statuses:
- Pending
- Paid
- Overdue

All monetary amounts are expressed in EGP.

## Entity 20: MAINTENANCE

- PK maintenance_id — bigint
- FK machine_id — references MACHINE.machine_id
- service_date — date
- issue — text
- cost — decimal
- covered_by_contract — boolean
- status — varchar

# SECTION D — Operational Support and Equipment Preparation

## Entity 21: TASK_CHECKLIST

New supporting entity for equipment preparation and Executor responsibilities.

- PK task_id — bigint
- FK scan_id — references SCAN.scan_id, optional
- FK mission_id — references MISSION.mission_id, optional
- FK assigned_to — references PROFILES.user_id
- FK completed_by — references PROFILES.user_id, optional
- task_type — varchar
- task_description — text
- sequence_no — integer
- is_required — boolean
- status — varchar
- created_at — timestamp
- completed_at — timestamp

Example tasks:
- Charge Drone Batteries
- Inspect Propellers
- Prepare Drone for Launch
- Charge Robot Batteries
- Fill Fertilizer Tank
- Move Robot to Assigned Block
- Clean Nozzles

Statuses:
- Pending
- Completed
- Skipped

Each task must belong to exactly one scan or one mission, never both simultaneously.

## Entity 22: TANK_LOAD

New supporting entity for fertilizer loading and refill history.

- PK load_id — bigint
- FK mission_id — references MISSION.mission_id
- FK product_id — references PRODUCT.product_id
- FK loaded_by — references PROFILES.user_id
- batch_no — integer
- tank_no — integer
- quantity_loaded_kg — decimal
- loaded_at — timestamp
- safety_confirmed — boolean

A mission can have multiple tank loads and refills.

The system must retain the identity of the Executor who performed each load.

# 3. Relationships and cardinalities

Use the following explicit relationships:

## Farm and people

- FARM (1) — (0..many) PROFILES: employs.
- FARM (1) — (0..many) BLOCK: contains.
- AUTH_USERS (1) — (0..1) PROFILES: authenticates.
- BLOCK (1) — (0..many) ZONE: contains.
- BLOCK (1) — (0..many) PLANTING: has planting history.
- CROP (1) — (0..many) PLANTING: is planted in.
- CROP (1) — (0..many) CROP_NUTRIENT_TARGET: defines requirements.
- PRODUCT (1) — (0..many) CROP_NUTRIENT_TARGET: is associated with.

A profile may temporarily belong to zero farms during Owner onboarding. Each block, zone and planting record must belong to its respective parent.

## Scanning and mapping

- FARM (1) — (0..many) SCAN: is scanned in.
- MACHINE (1) — (0..many) SCAN: drone performs.
- PROFILES (1) — (0..many) SCAN: Operator schedules.
- PROFILES (1) — (0..many) SCAN: Owner approves.
- SCAN (1) — (0..many) SCAN: precedes follow-up scan.
- MISSION (1) — (0..many) SCAN: is evaluated by.
- SCAN (1) — (0..many) ZONE_READING: generates.
- ZONE (1) — (0..many) ZONE_READING: is measured in.

Approval and follow-up references are optional until the corresponding actions occur.

## Planning and approval

- SCAN (1) — (0..many) APPLICATION_PLAN: forms the basis of.
- PROFILES (1) — (0..many) APPLICATION_PLAN: Operator creates.
- PROFILES (1) — (0..many) APPLICATION_PLAN: Manager signs off.
- PROFILES (1) — (0..many) APPLICATION_PLAN: Owner approves.
- PROFILES (1) — (0..many) APPLICATION_PLAN: reviewer rejects.
- APPLICATION_PLAN (1) — (0..many) APPLICATION_PLAN: is revised into or followed by.
- APPLICATION_PLAN (1) — (0..many) PLAN_ITEM: contains.
- ZONE (1) — (0..many) PLAN_ITEM: is targeted by.
- PRODUCT (1) — (0..many) PLAN_ITEM: is used in.

Every submitted application plan must contain at least one plan item. A draft may temporarily contain none.

## Mission execution and reporting

- APPLICATION_PLAN (1) — (0..many) MISSION: is executed through.
- MISSION (1) — (0..many) PLAN_ITEM: is assigned.
- MACHINE (1) — (0..many) MISSION: robot executes.
- PROFILES (1) — (0..many) MISSION: Executor supports.
- PROFILES (1) — (0..many) MISSION: Operator starts.
- MISSION (1) — (0..many) APPLICATION_RECORD: logs.
- PLAN_ITEM (1) — (0..many) APPLICATION_RECORD: is applied through.
- MISSION (1) — (0..many) ALERT: raises.
- ZONE (1) — (0..many) ALERT: experiences.
- PROFILES (1) — (0..many) ALERT: resolves.

A plan item may remain unassigned to a mission until the plan is approved.

## Fleet and contracts

- FARM (1) — (0..many) CONTRACT: signs.
- FARM (1) — (0..many) MACHINE: owns after ownership transfer.
- CONTRACT (1) — (0..many) CONTRACT_MACHINE: covers.
- MACHINE (1) — (0..many) CONTRACT_MACHINE: is assigned under.
- CONTRACT (1) — (0..many) PAYMENT: generates.
- MACHINE (1) — (0..many) MAINTENANCE: receives.

Each machine may have zero or one owner farm.

Support-only contracts may exist without associated machines.

## Operational support

- SCAN (1) — (0..many) TASK_CHECKLIST: requires preparation.
- MISSION (1) — (0..many) TASK_CHECKLIST: requires execution tasks.
- PROFILES (1) — (0..many) TASK_CHECKLIST: is assigned.
- PROFILES (1) — (0..many) TASK_CHECKLIST: completes.
- MISSION (1) — (0..many) TANK_LOAD: requires.
- PRODUCT (1) — (0..many) TANK_LOAD: is loaded in.
- PROFILES (1) — (0..many) TANK_LOAD: Executor loads.

# 4. Important system constraints

Add a compact note section outside the entities containing these business rules:

1. Every user has a defined role.
2. Users may only access authorized records associated with their farm.
3. Only drones can be assigned to scans.
4. Only robots can be assigned to missions.
5. The Operator creates application plans.
6. The Manager must sign off the plan before Owner approval.
7. The Owner must approve the budget before execution.
8. A mission cannot start before required preparation and tank loading.
9. Fertilizer application rates must comply with configured product limits and crop-stage restrictions.
10. Mission interruptions generate alerts.
11. Partial applications must remain distinguishable from completed applications.
12. Follow-up scans evaluate the effectiveness of previous treatments.
13. Historical scans, plans, missions, application records and contracts must be preserved.
14. Simulated hardware records must be clearly distinguishable from real hardware records.
15. Supabase Row Level Security and backend validation enforce role-based and farm-specific permissions.
16. Records linked through scans, zones, plans, missions, profiles and contracts must belong to the appropriate farm.
17. Calculated reports and dashboards must retrieve information from the underlying relational database.

# 5. Final output requirements

Generate exactly 22 application entities plus one external Supabase authentication entity.

Preserve all original business entities while incorporating the additional supporting functionality.

Ensure:
- All foreign keys have corresponding relationship connectors.
- All cardinalities are consistent with foreign key optionality.
- Composite primary keys are correctly marked.
- Self-referencing relationships are clearly displayed.
- Multiple relationships involving PROFILES have separate descriptive labels.
- No many-to-many relationship remains unresolved.
- No orphan entities exist.
- No duplicate entities exist.
- All entities remain editable.
- The diagram is visually balanced, readable and professionally organized.

Do not add unnecessary entities such as DASHBOARD, REPORT, SAVINGS, ROI or NOTIFICATION. Reports, savings estimates and dashboard indicators should be calculated from the existing operational and financial records.

The final diagram should be suitable for both academic submission and implementation as a functional PostgreSQL database in Supabase.