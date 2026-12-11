# Nabta — Manual Supabase Setup Guide

## Historical Phase 4 status and scope

This is the original installation guide. The project owner now reports the database/seeds/Auth setup and both Phase 6 migrations already deployed. **Do not repeat the installation on the existing project.** Current setup is described in [Backend setup](Backend-setup-guide.md); the integrated frontend and its manual hosted verification are described in [Frontend testing](Frontend-testing-guide.md). The instructions below preserve the Phase 4 checkpoint.

At that checkpoint, Phase 4 files were local and ready for **review**. The agent had not connected to, modified or executed SQL against the remote project. The following sequence applies to an initial reviewed installation only. The later Phase 8 frontend uses the authorization/workflow migrations, not the Phase 4 deny-all configuration alone. Keep Data API enabled, automatic grants disabled, and automatic RLS enabled; the migration explicitly protects its own tables regardless of those defaults.

## 1. Review the correct project and migration

1. Open the [Supabase dashboard](https://supabase.com/dashboard) and select your existing **Nabta** project. Confirm the project name before running anything.
2. In VS Code open `supabase/migrations/20261210000100_initial_schema.sql`. Read its comments, table definitions, integrity guards, grants and final COMMIT.
3. Confirm the application schema is clean: Supabase's `auth`, `storage`, extensions and other managed schemas are normal. Do not remove them. If Nabta tables or `nabta_private` already exist, stop and compare against the migration instead of dropping them or rerunning blindly.
4. The file is designed for one execution. It never creates `auth.users`, deletes tables or imports passwords.

## 2. Execute the reviewed migration

1. In the project sidebar open **SQL Editor**.
2. Choose a new query (the interface may label it **New query** or **+**).
3. Name it `Nabta 20261210000100 initial schema`.
4. Copy the **complete file**, including BEGIN and COMMIT, into the editor. Do not execute a selected fragment.
5. Use the administrative SQL Editor connection/role, normally `postgres`. Never copy its database password into frontend code.
6. Click **Run**. Creating the tables may return “Success. No rows returned”; that is expected for DDL.
7. If any statement errors, do not proceed to seeding. The transaction is atomic. Run `ROLLBACK;`, read the error, correct/review the file, and rerun only if the first attempt did not commit.

`btree_gist` is used for nonoverlapping date reservations and crop-stage ranges. The migration creates it if absent and detects its actual schema if already installed. Do not remove other extensions or change global search paths to work around an error.

## 3. Verify the schema in SQL and Table Editor

Run this read-only query in a separate saved query:

```sql
SELECT c.relname AS table_name, c.relrowsecurity AS rls_enabled
FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname = 'public' AND c.relkind = 'r'
ORDER BY c.relname;
```

On the intended clean project it should list exactly these **22 application tables**, all with RLS enabled:

```text
alert                 application_plan       application_record
block                 contract               contract_machine
crop                  crop_nutrient_target   farm
machine               maintenance            mission
payment               plan_item              planting
product               profiles               scan
tank_load             task_checklist         zone
zone_reading
```

Open **Table Editor** and choose the `public` schema. Inspect the tables and keys. `auth.users` is a separate Supabase-managed table and is not part of the count. A warning that RLS is enabled without policies is intentional at this stage. A dashboard administrator can inspect records; application API clients still cannot.

## 4. Insert the independent demonstration data

1. Review `supabase/seed.sql`.
2. Create another SQL Editor query named `Nabta independent demo seed`.
3. Paste and run the whole file.
4. Inspect Farm, Block, Zone, Crop, Crop Nutrient Target, Product, Machine, Contract, Contract Machine, Payment and Maintenance in Table Editor.
5. Expected data: Delta Farm, Beheira, sandy/drip, medium, 1,000 feddans; six blocks, 24 zones, seven crops, 99 targets, three products, one drone, three robots, four illustrative contracts, four payments and one maintenance record. No profiles/operations yet.

Check the area without trusting rounded UI labels:

```sql
SELECT f.farm_name, f.total_feddans,
  (SELECT sum(b.area_feddans) FROM public.block b WHERE b.farm_id=f.farm_id) AS block_total,
  (SELECT sum(z.area_feddans) FROM public.zone z WHERE z.farm_id=f.farm_id) AS zone_total
FROM public.farm f WHERE demo_key='delta-farm-phase4';
```

All three totals should be `1000.0000`. Running the complete seed a second time is a no-op. It does not reset edited records or repair a partial manual import.

## 5. Execute the validation script

1. Review/open `supabase/tests/schema_validation.sql`.
2. Paste the complete script into a new SQL Editor query.
3. Run it as the administrative editor role.
4. Inspect individual PASS results, the grouped count, constraints and index inventory. Depending on the editor, multiple result sets may appear in separate tabs; the final ROLLBACK may be the initially selected result.
5. Before the authenticated seed, the operational section explicitly reports SKIPPED. That is expected; never describe it as a passed workflow test.
6. A FAILED exception is a real problem. The script catches only expected SQLSTATEs, not arbitrary errors. Record the label, SQLSTATE and message. Run `ROLLBACK;` if the editor leaves a failed transaction open.

Fixtures roll back. Sequence counters can advance even when transactions roll back, so ID gaps are harmless. Do not reset identity sequences to make IDs consecutive.

## 6. Prepare four real demo Auth accounts later

This is a manual later action, not something Phase 4 executed remotely:

1. Open **Authentication → Users** in the selected project.
2. Use the dashboard's add/create-user flow to create **four distinct demonstration accounts** for Mahmoud, Dr. Omar, Mostafa and Ahmed. Use addresses/accounts appropriate for your test project and private passwords. Handle email confirmation according to your project's Auth settings.
3. Keep passwords outside Git and SQL files. Never INSERT into `auth.users` yourself and never use invented UUIDs as deployed accounts.
4. Review `supabase/seed_authenticated_demo.sql` and replace its four `REPLACE_..._EMAIL` placeholders with the exact four account emails. This file is only for an academic demo database.
5. The file finds each actual ID from `auth.users`; missing/duplicate users or conflicting existing profile role/farm abort the transaction. It never upgrades/reassigns an existing profile silently.
6. Paste/run the complete reviewed file as the SQL Editor owner.
7. Verify four profiles and six plantings; two historical simulated scans with 48 readings; three historical plans (rejected revision, executed partial successor, touch-up draft); one partial mission with two application events, two loads, and a resolved alert.
8. Rerun the validation script for operational cases. Seeding is not authentication/UI integration; all Data API access remains closed until Phase 5.

Do not commit real personal email addresses when editing a seed. Prefer a local SQL Editor copy of the template. The repository version should retain placeholders.

## 7. Record manually applied migration history

Running a file in SQL Editor does **not** automatically establish its local Supabase CLI migration history.

1. Save the named SQL Editor query and record project identity, migration version `20261210000100`, file SHA-256, execution time, successful commit and operator in your project execution log. No execution entry should be marked applied before it actually succeeds.
2. You can calculate the local file hash in PowerShell:

```powershell
Get-FileHash .\supabase\migrations\20261210000100_initial_schema.sql -Algorithm SHA256
```

3. When the team later adopts the CLI, obtain approval for remote linking, use the correct project, and inspect `supabase migration list --remote` and the existing remote schema before any push. These commands use the current documented CLI's `--remote` flag; check `--help` if using an older CLI release.
4. Only after confirming the complete matching migration already exists remotely, use the supported history-repair command to mark that version applied:

```sh
supabase migration repair 20261210000100 --status applied --remote
```

This records history; it does not execute the migration or repair missing objects. Check the local/remote list again. Do not hand-edit managed migration-history tables, mark failed/partial SQL as applied, or run `db push` first against an unrecorded manually applied schema. Never edit an applied migration; create a new reviewed migration for later changes.

## Troubleshooting

| Symptom | Meaning / safe next action |
| --- | --- |
| `relation/schema already exists` | Likely rerun or pre-existing app objects. Stop and inspect; do not DROP them. |
| `current transaction is aborted` | Run ROLLBACK, then fix the original error. |
| `permission denied` from app/API | Expected in Phase 4. Implement reviewed grants/RLS/RPCs next; never disable RLS. |
| Missing Auth user / `query returned no rows` | Create/check all four real Auth accounts and email spellings; do not substitute fake UUIDs. |
| “Expected active owner/manager/…” | Existing profile has incompatible role/farm/activity; inspect it. The seed will not take over the account. |
| Duplicate/exclusion violation | Inspect the named block/zone/item/event/assignment; do not delete historical data to force a duplicate. |
| Approval/preparation/rate/capacity error | A business invariant rejected the request. Follow the intended workflow or correct the reviewed seed/configuration. |
| FK violation | A referenced parent is missing or belongs to another farm/plan; check the complete composite reference. |
| Extension error | Confirm btree_gist availability/administrative privileges. Do not install arbitrary replacements or weaken the constraints. |
| Failed script after selecting part of it | The scripts require their full transaction/context. Roll back and review execution scope. |

## Next phase and access boundaries

Implement Auth onboarding, trusted farm/role provisioning, scoped read policies and transactional RPCs before frontend integration. Real hardware stays simulated. Separate frontend/API/database review links are later deliverables; do not publish an administrative database session, password or service-role key as the “database link.” Supabase Table Editor is authenticated administrative tooling, not an anonymous public database browser.

Official references checked for the guide: [RLS](https://supabase.com/docs/guides/database/postgres/row-level-security), [database functions and privileges](https://supabase.com/docs/guides/database/functions), [database migrations](https://supabase.com/docs/guides/deployment/database-migrations), and [CLI migration repair](https://supabase.com/docs/reference/cli/supabase-migration-repair). They describe the platform; they are not evidence that this project's migration was remotely applied.
