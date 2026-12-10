# Nabta — Farm and People

Generated from `supabase/migrations/20261210000100_initial_schema.sql`, including the later ALTER TABLE definitions. SQL is authoritative. `auth_users` represents existing external `auth.users(id)`; it is not an application table.

Each connector represents ONE foreign-key constraint, including composite references. Labels name the child-side foreign-key columns other than repeated `farm_id`. PK/FK labels mark all key components. Dotted connectors are non-identifying reference notation; the composite-key junction remains explicitly marked PK/FK.

Mermaid cannot encode composite-match semantics, SQL CHECKs, filtered/exclusion indexes, partial unique constraints, or state-dependent minimum children. Those rules are in the SQL and database documentation. Generated columns are labelled `generated`; their SQL expression, not diagram nullability, determines their value. A profile needs one Auth user; an Auth user may have no profile. An onboarding Owner may have no farm. Nullable actors/mission assignments are optional until workflow actions occur.

Tables outside this module show only referenced key attributes. Full attributes are in [Updated ERD](Updated-ERD.md).

```mermaid
erDiagram
    direction LR
    auth_users {
        uuid id PK "External Supabase-managed auth.users"
    }
    farm {
        bigint farm_id PK "generated"
        varchar farm_name "required"
        varchar location "required"
        numeric total_feddans "required"
        text segment "required"
        text soil_type "required"
        text irrigation_method "required"
        date joined_date "required"
        text demo_key "nullable"
        boolean is_demo "required"
        timestamptz created_at "required"
    }
    profiles {
        uuid user_id PK, FK "required"
        bigint farm_id FK "nullable"
        varchar full_name "required"
        varchar phone "nullable"
        text role "required"
        text training_status "required"
        text preferred_language "required"
        boolean is_active "required"
        timestamptz created_at "required"
    }
    block {
        bigint block_id PK "generated"
        bigint farm_id FK "required"
        varchar block_code "required"
        numeric area_feddans "required"
    }
    zone {
        bigint zone_id PK "generated"
        bigint block_id FK "required"
        bigint farm_id FK "required"
        varchar zone_code "required"
        numeric area_feddans "required"
        jsonb gps_boundary "nullable"
    }
    crop {
        bigint crop_id PK "generated"
        varchar crop_name "required"
        text crop_type "required"
    }
    product {
        bigint product_id PK "generated"
    }
    crop_nutrient_target {
        bigint target_id PK "generated"
        bigint crop_id FK "required"
        bigint product_id FK "required"
        varchar growth_stage "required"
        integer stage_start_week "required"
        integer stage_end_week "nullable"
        numeric target_rate_kg_per_feddan "required"
        boolean application_allowed "required"
        boolean is_demo_assumption "required"
    }
    planting {
        bigint planting_id PK "generated"
        bigint block_id FK "required"
        bigint farm_id FK "required"
        bigint crop_id FK "required"
        varchar season "required"
        date planting_date "required"
        date growth_reference_date "required"
        varchar growth_stage "required"
        date expected_harvest_date "nullable"
        date ended_date "nullable"
        text status "required"
    }
    auth_users ||..o| profiles : "user_id"
    farm |o..o{ profiles : "farm_id"
    farm ||..o{ block : "farm_id"
    block ||..o{ zone : "block_id"
    crop ||..o{ crop_nutrient_target : "crop_id"
    product ||..o{ crop_nutrient_target : "product_id"
    crop ||..o{ planting : "crop_id"
    block ||..o{ planting : "block_id"
```
