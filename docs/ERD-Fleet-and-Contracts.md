# Nabta — Fleet and Contracts

Generated from `supabase/migrations/20261210000100_initial_schema.sql`, including the later ALTER TABLE definitions. SQL is authoritative. `auth_users` represents existing external `auth.users(id)`; it is not an application table.

Each connector represents ONE foreign-key constraint, including composite references. Labels name the child-side foreign-key columns other than repeated `farm_id`. PK/FK labels mark all key components. Dotted connectors are non-identifying reference notation; the composite-key junction remains explicitly marked PK/FK.

Mermaid cannot encode composite-match semantics, SQL CHECKs, filtered/exclusion indexes, partial unique constraints, or state-dependent minimum children. Those rules are in the SQL and database documentation. Generated columns are labelled `generated`; their SQL expression, not diagram nullability, determines their value. A profile needs one Auth user; an Auth user may have no profile. An onboarding Owner may have no farm. Nullable actors/mission assignments are optional until workflow actions occur.

Tables outside this module show only referenced key attributes. Full attributes are in [Updated ERD](Updated-ERD.md).

```mermaid
erDiagram
    direction LR
    farm {
        bigint farm_id PK "generated"
    }
    machine {
        bigint machine_id PK "generated"
        bigint owner_farm_id FK "nullable"
        text machine_type "required"
        varchar model "required"
        varchar serial_no "required"
        numeric purchase_cost "required"
        date purchase_date "required"
        numeric tank_capacity_kg "nullable"
        smallint tank_count "required"
        boolean is_demo "required"
        text status "required"
    }
    contract {
        bigint contract_id PK "generated"
        bigint farm_id FK "required"
        text contract_type "required"
        date start_date "required"
        date end_date "required"
        integer term_months "required"
        numeric buyout_price "nullable"
        numeric monthly_service_fee "required"
        numeric one_time_fee "required"
        boolean is_demo_assumption "required"
        text status "required"
    }
    contract_machine {
        bigint contract_id PK, FK "required"
        bigint machine_id PK, FK "required"
        numeric monthly_rate "required"
        date start_date "required"
        date end_date "required"
        text assignment_status "required"
    }
    payment {
        bigint payment_id PK "generated"
        bigint contract_id FK "required"
        date due_date "required"
        date paid_date "nullable"
        numeric amount "required"
        text status "required"
    }
    maintenance {
        bigint maintenance_id PK "generated"
        bigint machine_id FK "required"
        bigint contract_id FK "nullable"
        date service_date "required"
        text issue "required"
        numeric cost "required"
        boolean covered_by_contract "required"
        text status "required"
    }
    farm |o..o{ machine : "owner_farm_id"
    farm ||..o{ contract : "farm_id"
    contract ||..o{ contract_machine : "contract_id"
    machine ||..o{ contract_machine : "machine_id"
    contract ||..o{ payment : "contract_id"
    machine ||..o{ maintenance : "machine_id"
    contract |o..o{ maintenance : "contract_id"
```
