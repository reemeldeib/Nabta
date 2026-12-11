# Nabta — Phase 6 Backend Completion and Validation

Date: 10 December 2026. Status: both corrected Phase 6 migrations and SQL validation are now **reported successfully executed on hosted Supabase by the project owner**. The agent executed the local tests below, not the hosted deployment/tests. Real Auth/REST testing remains unexecuted; the interactive PowerShell runner is prepared.

**Phase 8 note, 11 December 2026:** this report preserves the Phase 6 validation and file fingerprints. The frontend has since been integrated and tested locally with an Auth double: 71 browser/SQL assertions PASS across all 34 command kinds. Earlier statements below about unchanged frontend files describe the Phase 6 checkpoint only. Current code/evidence is in [Frontend integration](Frontend-integration.md) and [Frontend testing](Frontend-testing-guide.md). Phase 8 preserves all deployed SQL/seeds and the live API script; hosted Auth/API execution remains unverified.

Hosted-compatibility correction: the two unexecuted Phase 6 migrations were corrected directly. A narrow postgres-owned Auth identity wrapper replaces backend-role Auth grants/direct calls. Maintenance uses record-specific isolation from the first migration, with the same predicate in the RPC. The hosted privilege review and new read-only preflight are documented in the setup guide. The fingerprints and counts below supersede the earlier Phase 6 versions.

## 1. Implemented functionality

The backend supports the complete Scan → Map → Plan → Manager review → Owner budget approval → Apply → Report workflow. It includes trusted user context, controlled farm onboarding/layout, planting history and stage checks, approved/prepared drone scans, persisted deterministic readings, draft/revised plans, snapshotted quantities/costs, assigned robot missions, ordered loading/refills, persisted incremental application, interruptions/corrections, partial/full completion, follow-up comparisons, touch-up recommendations, fleet/maintenance/commercial reads and assumed payback projections.

Four public RPCs expose 34 command actions and 16 read resources. Hardware behavior is simulated; operational rows and transaction handling are real PostgreSQL operations. The frontend was unchanged at the Phase 6 checkpoint; its later integration is documented in the Phase 8 note above.

## 2. Files created or modified

| File | Change / purpose |
| --- | --- |
| [20261210000200_authorization.sql](../supabase/migrations/20261210000200_authorization.sql) | New: dedicated backend owner, explicit grants, farm/role/assignment RLS, trusted context. |
| [20261210000300_backend_workflows.sql](../supabase/migrations/20261210000300_backend_workflows.sql) | New: additive schema adjustments, checked command/read/payback RPCs, simulations and reports. |
| [authorization_validation.sql](../supabase/tests/authorization_validation.sql) | New: rollback-safe privilege, isolation, identity and disclosure tests. |
| [backend_workflow_validation.sql](../supabase/tests/backend_workflow_validation.sql) | New: rollback-safe end-to-end and rejected-operation tests. |
| [hosted_preflight.sql](../supabase/tests/hosted_preflight.sql) | New: read-only administrative, role, schema, RLS, configuration and data-quality checks before remote review/execution. |
| [Authorization-matrix.md](Authorization-matrix.md) | New: persona and database-role boundaries. |
| [Backend-architecture.md](Backend-architecture.md) | New: transactions, trust boundaries, simulation and schema design. |
| [Backend-setup-guide.md](Backend-setup-guide.md) | New: exact manual application and verification instructions. |
| Backend-validation-results.md | New: this completion/evidence report. |
| [API-documentation.md](API-documentation.md) | Updated: all public/private function contracts, command payloads, read projections and errors. |
| [Database-documentation.md](Database-documentation.md) | Updated: Phase 6 schema/security and historical baseline distinctions. |
| [Testing-guide.md](Testing-guide.md) | Updated: current authorization/workflow suites and limits of local evidence. |
| [README.md](../README.md) | Updated: backend status, documentation and migration order. |
| [Updated-ERD.md](Updated-ERD.md) | Updated: additive scan rejection fields and relationship. |
| [ERD-Operational-Workflow.md](ERD-Operational-Workflow.md) | Updated: matching operational schema adjustment. |

The initial migration, both seeds, original schema_validation.sql and all six frontend files retain their pre-task SHA-256 hashes (10 protected files). No reset, Auth account recreation, remote migration, commit or push was performed.

## 3. Authorization matrix

| Responsibility | Owner | Manager | Operator | Executor |
| --- | --- | --- | --- | --- |
| Farm layout / planting | Create layout; read planting | Maintain planting | Read | Assigned layout only |
| Drone scan | Approve/reject | Read | Schedule/launch/step | Assigned preparation/readiness |
| Application plan | Budget approve/reject | Review/return | Create/edit/submit/revise | Assigned mission items, no prices |
| Mission | Read | Read | Create/assign/start/step/pause/resume/finish | Assigned preparation/load/refill/resolve |
| Operational financial reports | Read | Read | Read | Hidden |
| Contracts/payments/payback | Read | Denied | Denied | Denied |
| Direct writes / role/farm reassignment | Denied | Denied | Denied | Denied |

All permissions are within the trusted profile's farm. Inactive/unprovisioned users are denied. Executors are additionally assignment-scoped. Purchase costs remain private; team projections hide other users' phones. See the [complete matrix](Authorization-matrix.md) for table/column and database-role details.

## 4. Backend function inventory

Public interface:

- `nabta_context()` → trusted profile, permissions, relevant tasks and mission assignments.
- `nabta_command(p_action text, p_request_key uuid, p_payload jsonb DEFAULT '{}')` → transactional action response and replay indication.
- `nabta_read(p_resource text, p_id bigint DEFAULT NULL)` → authorized JSON projection.
- `nabta_payback(p_spend_per_feddan numeric DEFAULT 25000, p_saving_pct numeric DEFAULT 20, p_workers integer DEFAULT 6, p_model text DEFAULT 'lease_to_own')` → Owner-only assumed projection.

Command actions (34):

```text
register_farm create_block create_zone set_planting end_planting
schedule_scan approve_scan reject_scan complete_task ready_scan launch_scan step_scan
create_plan revise_plan add_plan_item update_plan_item remove_plan_item submit_plan
review_plan approve_budget reject_budget create_mission assign_items load_tank ready_mission
start_mission step_mission pause_mission resume_mission raise_alert resolve_alert
finish_mission cancel_mission finish_plan
```

Read resources (16): farm, team, catalog, scans, map, plans, plan, missions, mission, report, comparison, touchups, fleet, contracts, payments, maintenance.

New private helpers (17): current_user_id, require_actor, in_farm, has_profile, can_scan, can_mission, can_plan, can_zone, can_machine, can_maintenance, stage_at, validate_plan, tank_balance, open_alert, close_plan_if_done, action_spec, plan_report. Eight narrow predicates are executable by authenticated users to support RLS; mutating/calculation/identity helpers are backend-only. current_user_id is the postgres-owned exception returning only auth.uid() as UUID/NULL, with no inputs, table reads or mutations and EXECUTE restricted to backend plus its owner. Existing integrity helpers are preserved.

The [API reference](API-documentation.md) documents exact parameters, responses, allowed roles, preconditions, affected rows and errors for these functions/actions. No arbitrary SQL or caller-supplied identity is executed/trusted.

## 5. Security implementation

Identity comes from auth.uid() through the private postgres-owned current_user_id wrapper; active status, business role and farm come from trusted profiles. Ordinary authenticated-user policies retain direct supported auth.uid() calls. SQL role/JWT custom role labels cannot change the business role. Payload allowlists, ID scoping, machine eligibility and Executor assignments are checked before mutation. Existing triggers enforce approval/state, quantity, history and equipment integrity.

All 22 business tables retain RLS. There are 22 backend policies and 22 client SELECT policies. Clients have column-restricted reads and no direct DML/sequence access. Commercial data is Owner-only; operational prices/budgets use checked projections. Anon/service-role clients receive no Nabta table/RPC grants.

Public RPCs and scoped RLS SECURITY DEFINER functions belong to `nabta_backend` (NOLOGIN, NOINHERIT, NOBYPASSRLS); the one-value identity bridge belongs to postgres. All definers use search_path=pg_catalog and qualified object references. The bridge explicitly denies PUBLIC/anon/authenticated/service_role execution and grants only backend. Backend receives no Auth-schema/auth.uid() grant or authenticated/supabase_admin/supabase_auth_admin membership. The role has explicit application grants/internal RLS policies and does not own the business tables. Client membership and schema CREATE are denied. Private helpers and schemas have restricted access; nabta_private must remain outside Data API exposed schemas.

Maintenance RLS is narrow immediately after migration 002, not just after 003: a service contract must belong to the caller's farm, or uncontracted service must be on a farm-owned machine. Historical shared-machine visibility cannot reveal another farm's service records. Owner/Manager/Operator direct reads and maintenance RPCs have regression coverage; Executor access remains denied. See the [hosted compatibility review](Backend-setup-guide.md#hosted-compatibility-review) for CREATE ROLE, SET ROLE, ownership, grants/default ACLs, REFERENCES, RLS and PostgREST assumptions, and [Supabase's wrapper guidance](https://supabase.com/kb/troubleshooting/permission-errors-when-granting-custom-roles-access-to-the-auth-schema-9e32e7).

Commands use actor/farm transaction advisory locks, row locks and immutable per-actor request receipts. Identical retries return the recorded response; changed inputs under the same UUID fail. Failed commands commit neither a receipt nor partial workflow rows. Concurrent-session behavior requires native testing below.

## 6. Schema adjustments

- Add optional scan.rejected_by, rejected_at and rejection_note, a same-farm profile FK, and a paired/nonblank cancellation constraint.
- Add a positive generated plan-item quantity CHECK, preventing positive input rounding to zero.
- Add an unresolved-alert unique index per mission/type/zone.
- Add private seven-column rpc_request infrastructure with actor/request composite PK, two FKs, RLS/FORCE RLS and immutable history guards. This is separate from the public business ERD.
- Add reviewed grants, policies and functions; preserve the original schema, seeds and integrity machinery.

Final local catalog: **22 public tables, 233 public columns, 52 public FKs, 86 public indexes, 44 public RLS policies**. The private receipt table, its PK/index, two FKs and policy are counted separately. Custom pre-existing zero generated quantities or duplicate unresolved alerts cause atomic migration failure and require review, not history deletion.

## 7. Actual executed results

### Reported hosted SQL results

The project owner reports both corrected Phase 6 migrations completed successfully, with no reported validation failures:

| Hosted stage | Owner-reported result |
| --- | --- |
| Initial authorization | 502 PASS |
| Backend workflow | 78 PASS, 1 expected onboarding SKIP |
| Final authorization regression | 524 PASS |

The expected skip reflects the four existing accounts: no extra trusted Owner awaiting onboarding was provisioned. These are live SQL suite results using simulated SQL roles/JWT claims, **not real Auth login, refresh, sign-out or HTTP/PostgREST tests**. No raw hosted execution logs were independently inspected by the agent. Do not rerun the already applied migrations.

### Agent-executed local SQL results

Both complete corrected migrations, both suites and the preflight executed against a fresh isolated local PostgreSQL 17.5 WASM instance (PGlite 0.3.14 with btree_gist). The harness loaded the unchanged initial schema/seeds and supplied local stand-in Auth users/auth.uid() with simulated SQL roles/JWT claims. It did not connect to Supabase or create live Auth accounts.

The migration/test session was a **non-superuser postgres with CREATEROLE and NOBYPASSRLS**. Auth schema was owned by a stand-in supabase_admin, Auth function/table by supabase_auth_admin. postgres had schema USAGE without grant option, plus the access needed for existing profile/Auth references and seed reads. Backend had no Auth-schema access and no managed/client role membership. Existing API roles were SET-capable for postgres test helpers; backend objects were created under SET LOCAL ROLE as in the real files. This exercises the previously hidden role/grant/ownership boundary, but cannot reproduce all managed Supabase event triggers/configuration/runtime behavior.

| Stage | Result | Evidence / scope |
| --- | --- | --- |
| Read-only hosted preflight | 19 PASS, 1 MANUAL | Catalog/data prerequisites passed in the local model. Hosted Dashboard exposure/automatic grants/runtime still require manual verification. |
| Auth negative control | PASS: direct auth.uid() fails with 42501 | Backend Auth usage false, postgres Auth grant option false, backend authenticated membership false; wrapper-mediated operations then succeed. |
| Preflight negative control | PASS | A transaction-local exposed-schema setting containing nabta_private produces the expected BLOCKED row; no persistent setting is changed. |
| Authorization migration, then authorization suite | 502 PASS | Includes wrapper ownership/body/ACLs, no backend direct Auth calls, historical shared-machine maintenance isolation, denied writes, finance disclosure, RLS, spoofing and farm/assignment isolation. |
| Workflow migration, then workflow suite | 80 PASS | Existing complete workflow plus Owner/Manager/Operator maintenance RPC isolation and Executor denial. |
| Authorization suite after workflow migration | 524 PASS | Full regression includes new workflow functions, wrapper restrictions and maintenance boundaries. |
| Rollback verification | PASS for preflight and all three suite executions | Compared row counts and content digests of all public/private application tables before/after each rolled-back script. Identity sequences may advance normally. |
| Mermaid 11.12.0 syntax parse | 6/6 PASS | Architecture and five ERDs; syntax only, not a visual layout review. |
| Protected-file SHA-256 comparison | 10/10 unchanged | Initial migration, original baseline suite, both seeds, six frontend files. |

The 502 and 524 checks overlap; they are separate stages, not 1,026 distinct security scenarios. Earlier 479/76/501 results describe superseded files, not these corrected fingerprints. The workflow local harness supplied one additional pending Owner fixture, so the onboarding branch ran locally. With only the four existing remote profiles that branch explicitly reports SKIPPED unless a separately trusted onboarding Owner exists (two onboarding PASS assertions become one SKIPPED row). Neither test script creates Auth users to force coverage.

Tested SQL artifacts (SHA-256):

```text
20261210000200_authorization.sql
195B24F1D9B1A4CFF00A5F45F7EA34CA83B3EE8E2CE8FD6ED9B3E6BD43FB21B9
20261210000300_backend_workflows.sql
822E85C6FF49BC945E246FDC3FAF8173D5CC6D744640C012993C9D15E23ABECB
authorization_validation.sql
23FFB573D9A4A393D41A4D2E769BC7F0087E8805888566A99F2196A3B4071C54
backend_workflow_validation.sql
99F41F5A087C7B392C1137FD743F8590E49EED2CEDC0220A82ABA80CFB509B45
hosted_preflight.sql
0F181FD98889E4E056661CD063F2D52ECF4E0A215D707272C6F3724464A3A16C
```

The suites are committed-file candidates that reproduce the assertions; the temporary local browser/server harness is not an application dependency. SQL-level claim simulation tests database authorization, not JWT authenticity.

### Prepared live API runner and local script verification

[test-live-api.ps1](../scripts/test-live-api.ps1) uses Windows PowerShell 5.1 and built-in .NET only. It interactively authenticates the four existing accounts, checks server-validated sessions/context, authorized/denied read projections, anonymous RPC denial, Owner-only payback, refresh and session-local sign-out. It never writes business records, recreates users or executes SQL. Passwords/tokens are neither printed nor persisted. Instructions and exact commands are in the [testing guide](Testing-guide.md#manual-live-auth-and-api-validation).

The agent executed Windows PowerShell 5.1 syntax parsing and ten offline mocked runner scenarios, plus legacy anon-key acceptance and five in-memory HTTP adapter checks (empty/single-item arrays, malformed JSON, sanitized HTTP errors and transport failure). All passed. Mock scenarios include failure paths, credential-output suppression and privileged-key rejection before any request. The mocks replace prompts/transport with synthetic values and make no network requests; they are script checks, not live API evidence. **The new hosted API tests remain NOT EXECUTED.**

## 8. Tests not executed

The agent executed no remote preflight/migration/query; the owner-reported hosted SQL successes are recorded separately above. Real Supabase Auth login/refresh/sign-out/JWT authenticity, HTTP/PostgREST, remote schema-cache behavior, a second real farm, native concurrency/load, live frontend integration and hardware tests remain unexecuted. Phase 8 local frontend/SQL checks are recorded separately. Hosted DDL compatibility is now reported successful, while managed-platform runtime/API behavior is still pending. PostgreSQL 15/16 compatibility was reviewed, not locally executed; the restricted local runtime is PostgreSQL 17.5. The unchanged historical schema_validation.sql is not a Phase 6 acceptance suite.

## 9. Known limitations

- Farm-wide command serialization favors simplicity over throughput; real concurrent-session behavior is unverified.
- Simulator ticks require authenticated calls; no scheduler, physical machine control, real sensor ingestion or navigation is implemented.
- Nutrient percentages, stage windows, rates, savings and lease/payback fees are demonstration assumptions, requiring agronomic/commercial validation. Product regulatory flags remain unverified.
- Reports distinguish planned estimates from actual mass; actual_recorded_savings_egp remains NULL without an equivalent-coverage baseline. Partial work is never presented as realized savings.
- Read lists return the latest 100 records. Longer history needs explicit authorized Data API queries; SELECT * is unsuitable on column-restricted tables.
- Profile provisioning/invitations remain trusted administrative work. No public self-promotion or staff transfer endpoint exists.
- Private request receipts have no automatic retention/archival policy. Broader auditing, production monitoring and disaster recovery/failover testing remain future work.
- No real payments, refunds, pilot-credit accounting or automatic ownership transfer is implemented.

## 10. Frontend integration hand-off (Phase 6 checkpoint)

This hand-off is now implemented in Phase 8: real SDK sessions and trusted context, role/task views, the four RPCs and permitted projections, discovered IDs, stored histories, UUID retry protection, preparation/loading/correction views, polling and backend simulation controls. The local frontend suite uses an Auth double and unchanged SQL. Test each real account against the authorization matrix and complete the manual live walkthrough before deployment; those hosted results remain unclaimed.

## 11. Exact migration execution order

The following is the historical installation sequence, **now reported completed by the project owner**. Do not repeat it on the existing project. The next step is the manually invoked live API script in the testing guide.

1. Run read-only **hosted_preflight.sql** as postgres; resolve BLOCKED rows and complete MANUAL Dashboard checks.
2. Review and manually run corrected **20261210000200_authorization.sql** as the trusted SQL Editor administrator.
3. Run **authorization_validation.sql** and inspect its results.
4. Review and manually run corrected **20261210000300_backend_workflows.sql**.
5. Run **backend_workflow_validation.sql**.
6. Rerun **authorization_validation.sql** as the final regression.
7. Record results/migration history, verify Data API configuration and test actual authenticated API calls before accepting the integrated frontend for deployment.

Do not rerun the initial migration or seeds, reset the database, recreate the existing Auth accounts or run the historical baseline as a current security suite. See the [setup guide](Backend-setup-guide.md) for complete queries, preflight, failure handling and migration tracking. The agent has performed only the local steps documented above.
