# Nabta — Operational Workflow

Generated from `supabase/migrations/20261210000100_initial_schema.sql`, including its ALTER TABLE definitions and Phase 6 migration `20261210000300_backend_workflows.sql` (scan rejection evidence/FK). Combined SQL is authoritative. The private RPC receipt is infrastructure and is documented separately in Backend architecture. `auth_users` represents existing external `auth.users(id)`; it is not an application table.

Each connector represents ONE foreign-key constraint, including composite references. Labels name the child-side foreign-key columns other than repeated `farm_id`. PK/FK labels mark all key components. Dotted connectors are non-identifying reference notation; the composite-key junction remains explicitly marked PK/FK.

Mermaid cannot encode composite-match semantics, SQL CHECKs, filtered/exclusion indexes, partial unique constraints, or state-dependent minimum children. Those rules are in the SQL and database documentation. Generated columns are labelled `generated`; their SQL expression, not diagram nullability, determines their value. A profile needs one Auth user; an Auth user may have no profile. An onboarding Owner may have no farm. Nullable actors/mission assignments are optional until workflow actions occur.

Tables outside this module show only referenced key attributes. Full attributes are in [Updated ERD](Updated-ERD.md).

```mermaid
erDiagram
    direction LR
    farm {
        bigint farm_id PK "generated"
    }
    profiles {
        uuid user_id PK, FK "required"
        bigint farm_id FK "nullable"
    }
    zone {
        bigint zone_id PK "generated"
        bigint farm_id FK "required"
    }
    product {
        bigint product_id PK "generated"
        varchar product_name "required"
        text nutrient "required"
        numeric max_rate_kg_per_feddan "required"
        numeric unit_price "required"
        boolean ministry_approved "required"
        boolean is_demo_assumption "required"
        boolean is_active "required"
    }
    crop_nutrient_target {
        bigint target_id PK "generated"
        bigint product_id FK "required"
    }
    planting {
        bigint planting_id PK "generated"
        bigint farm_id FK "required"
    }
    machine {
        bigint machine_id PK "generated"
    }
    scan {
        bigint scan_id PK "generated"
        bigint farm_id FK "required"
        bigint drone_id FK "required"
        uuid planned_by FK "required"
        uuid approved_by FK "nullable"
        bigint parent_scan_id FK "nullable"
        bigint related_mission_id FK "nullable"
        text scan_type "required"
        text data_source "required"
        timestamptz scheduled_at "required"
        timestamptz approved_at "nullable"
        timestamptz flown_at "nullable"
        timestamptz completed_at "nullable"
        text status "required"
        timestamptz created_at "required"
        uuid request_key "required"
        uuid rejected_by FK "nullable"
        timestamptz rejected_at "nullable"
        text rejection_note "nullable"
    }
    zone_reading {
        bigint reading_id PK "generated"
        bigint farm_id FK "required"
        bigint scan_id FK "required"
        bigint zone_id FK "required"
        numeric nitrogen_level "required"
        numeric phosphorus_level "required"
        numeric potassium_level "required"
        text nitrogen_rank "generated"
        text phosphorus_rank "generated"
        text potassium_rank "generated"
        text need_rank "generated"
        timestamptz recorded_at "required"
    }
    application_plan {
        bigint plan_id PK "generated"
        bigint farm_id FK "required"
        bigint scan_id FK "required"
        bigint parent_plan_id FK "nullable"
        uuid created_by FK "required"
        uuid signed_off_by FK "nullable"
        uuid approved_by FK "nullable"
        uuid rejected_by FK "nullable"
        text plan_type "required"
        integer revision_no "required"
        numeric farm_area_snapshot "required"
        numeric estimated_cost "required"
        numeric blanket_cost_estimate "required"
        text rejection_note "nullable"
        timestamptz submitted_at "nullable"
        timestamptz signed_off_at "nullable"
        timestamptz approved_at "nullable"
        timestamptz rejected_at "nullable"
        text status "required"
        timestamptz created_at "required"
        uuid request_key "required"
    }
    mission {
        bigint mission_id PK "generated"
        bigint plan_id FK "required"
        bigint farm_id FK "required"
        bigint robot_id FK "required"
        uuid executor_id FK "required"
        uuid started_by FK "nullable"
        timestamptz started_at "nullable"
        timestamptz ended_at "nullable"
        boolean load_confirmed "required"
        numeric progress_pct "required"
        numeric battery_level_pct "required"
        numeric current_tank_kg "required"
        text data_source "required"
        text status "required"
        timestamptz created_at "required"
        uuid request_key "required"
    }
    plan_item {
        bigint item_id PK "generated"
        bigint plan_id FK "required"
        bigint farm_id FK "required"
        bigint zone_id FK "required"
        bigint product_id FK "required"
        bigint mission_id FK "nullable"
        bigint planting_id FK "required"
        bigint target_id FK "required"
        varchar growth_stage_snapshot "required"
        numeric zone_area_snapshot "required"
        numeric max_rate_snapshot "required"
        numeric target_rate_snapshot "required"
        numeric planned_rate_kg_per_feddan "required"
        numeric planned_quantity_kg "generated"
        numeric unit_price_snapshot "required"
        smallint tank_no "required"
        integer sequence_no "required"
    }
    application_record {
        bigint record_id PK "generated"
        bigint mission_id FK "required"
        bigint item_id FK "required"
        bigint farm_id FK "required"
        uuid event_key "required"
        numeric applied_rate_kg_per_feddan "required"
        numeric applied_quantity_kg "required"
        numeric completion_pct "required"
        timestamptz applied_at "required"
    }
    alert {
        bigint alert_id PK "generated"
        bigint mission_id FK "required"
        bigint farm_id FK "required"
        bigint zone_id FK "nullable"
        uuid resolved_by FK "nullable"
        text alert_type "required"
        text severity "required"
        text description "required"
        timestamptz raised_at "required"
        timestamptz resolved_at "nullable"
        text resolution_note "nullable"
        text status "required"
    }
    farm ||..o{ scan : "farm_id"
    machine ||..o{ scan : "drone_id"
    profiles ||..o{ scan : "planned_by"
    profiles |o..o{ scan : "approved_by"
    scan |o..o{ scan : "parent_scan_id"
    scan ||..o{ zone_reading : "scan_id"
    zone ||..o{ zone_reading : "zone_id"
    scan ||..o{ application_plan : "scan_id"
    application_plan |o..o{ application_plan : "parent_plan_id"
    profiles ||..o{ application_plan : "created_by"
    profiles |o..o{ application_plan : "signed_off_by"
    profiles |o..o{ application_plan : "approved_by"
    profiles |o..o{ application_plan : "rejected_by"
    machine ||..o{ mission : "robot_id"
    application_plan ||..o{ mission : "plan_id"
    profiles ||..o{ mission : "executor_id"
    profiles |o..o{ mission : "started_by"
    product ||..o{ plan_item : "product_id"
    application_plan ||..o{ plan_item : "plan_id"
    zone ||..o{ plan_item : "zone_id"
    planting ||..o{ plan_item : "planting_id"
    crop_nutrient_target ||..o{ plan_item : "target_id_product_id"
    mission |o..o{ plan_item : "mission_id_plan_id"
    mission ||..o{ application_record : "mission_id"
    plan_item ||..o{ application_record : "item_id_mission_id"
    mission ||..o{ alert : "mission_id"
    zone |o..o{ alert : "zone_id"
    profiles |o..o{ alert : "resolved_by"
    mission |o..o{ scan : "related_mission_id"
    profiles |o..o{ scan : "rejected_by"
```
