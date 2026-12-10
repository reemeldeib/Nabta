# Nabta — Operational Support

Generated from `supabase/migrations/20261210000100_initial_schema.sql`, including the later ALTER TABLE definitions. SQL is authoritative. `auth_users` represents existing external `auth.users(id)`; it is not an application table.

Each connector represents ONE foreign-key constraint, including composite references. Labels name the child-side foreign-key columns other than repeated `farm_id`. PK/FK labels mark all key components. Dotted connectors are non-identifying reference notation; the composite-key junction remains explicitly marked PK/FK.

Mermaid cannot encode composite-match semantics, SQL CHECKs, filtered/exclusion indexes, partial unique constraints, or state-dependent minimum children. Those rules are in the SQL and database documentation. Generated columns are labelled `generated`; their SQL expression, not diagram nullability, determines their value. A profile needs one Auth user; an Auth user may have no profile. An onboarding Owner may have no farm. Nullable actors/mission assignments are optional until workflow actions occur.

Tables outside this module show only referenced key attributes. Full attributes are in [Updated ERD](Updated-ERD.md).

```mermaid
erDiagram
    direction LR
    profiles {
        uuid user_id PK, FK "required"
        bigint farm_id FK "nullable"
    }
    product {
        bigint product_id PK "generated"
    }
    scan {
        bigint scan_id PK "generated"
        bigint farm_id FK "required"
    }
    mission {
        bigint mission_id PK "generated"
        bigint farm_id FK "required"
    }
    task_checklist {
        bigint task_id PK "generated"
        bigint farm_id FK "required"
        bigint scan_id FK "nullable"
        bigint mission_id FK "nullable"
        uuid assigned_to FK "required"
        uuid completed_by FK "nullable"
        varchar task_type "required"
        text task_description "required"
        text task_phase "required"
        integer sequence_no "required"
        boolean is_required "required"
        text status "required"
        timestamptz created_at "required"
        timestamptz completed_at "nullable"
    }
    tank_load {
        bigint load_id PK "generated"
        bigint mission_id FK "required"
        bigint farm_id FK "required"
        bigint product_id FK "required"
        uuid loaded_by FK "required"
        integer batch_no "required"
        smallint tank_no "required"
        numeric quantity_loaded_kg "required"
        timestamptz loaded_at "required"
        boolean safety_confirmed "required"
    }
    scan |o..o{ task_checklist : "scan_id"
    mission |o..o{ task_checklist : "mission_id"
    profiles ||..o{ task_checklist : "assigned_to"
    profiles |o..o{ task_checklist : "completed_by"
    product ||..o{ tank_load : "product_id"
    mission ||..o{ tank_load : "mission_id"
    profiles ||..o{ tank_load : "loaded_by"
```
