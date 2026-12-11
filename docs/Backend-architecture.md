# Nabta — Phase 6 Backend Architecture

## Scope and current status

The project owner reports that the initial database/Auth setup and both Phase 6 authorization/workflow migrations are deployed, with successful hosted SQL validation. Phase 8 now connects the existing vanilla frontend to those functions through the official Supabase client. The agent's executed evidence remains local; real Auth/REST tests still need manual execution. See [Frontend integration](Frontend-integration.md) for session isolation, idempotency, synchronization and the unchanged backend boundary, and [Frontend testing](Frontend-testing-guide.md) for actual evidence.

Backend operations use Supabase Auth, the existing Data API, PostgreSQL RPCs, RLS and the existing integrity triggers. No Express/React server or Edge Function is necessary for this version. PostgreSQL functions perform real persistent transactions; hardware behavior alone is simulated.

```mermaid
flowchart TD
  Client[Future authenticated frontend] --> Auth[Supabase Auth]
  Auth --> JWT[Signed user access token]
  JWT --> API[Supabase Data API]
  API --> Reads[Authenticated SELECT projections and RLS]
  API --> RPC[Four restricted public RPCs]
  RPC --> Identity[auth.uid plus trusted active profile]
  Identity --> Scope[Role, farm, assignment and workflow validation]
  Scope --> Locks[Actor and farm transaction locks]
  Locks --> Guards[Existing integrity triggers and constraints]
  Guards --> Tables[22 public business tables]
  Locks --> Receipt[Private immutable request receipt]
  Reads --> Tables
```

The public interface is `nabta_context`, `nabta_command`, `nabta_read` and `nabta_payback`. The command function has 34 explicit actions; the read function has 16 explicit resources. Neither executes user-supplied SQL. The complete signature, payload, response, role and error inventory is in [API documentation](API-documentation.md).

## Trust boundaries

Supabase validates the access token and supplies auth.uid(). The database profile supplies the business role, farm and active status; frontend persona buttons, payload role/farm fields and JWT custom role names are not trusted. Every command repeats identity/role/farm/assignment/state validation. Fields outside an action's allowlist are rejected.

Backend-owned functions reach that UUID only through `nabta_private.current_user_id()`, a postgres-owned stable SECURITY DEFINER wrapper containing only SELECT auth.uid(). It pins search_path=pg_catalog and grants EXECUTE only to nabta_backend, with explicit PUBLIC/anon/authenticated/service revocation. Backend never receives Auth-schema grants or managed/client role membership. Ordinary authenticated SELECT policies may still call auth.uid() directly. This follows the [hosted Supabase wrapper guidance](https://supabase.com/kb/troubleshooting/permission-errors-when-granting-custom-roles-access-to-the-auth-schema-9e32e7); private schemas remain unexposed.

The dedicated `nabta_backend` function owner has NOLOGIN, NOINHERIT and NOBYPASSRLS. It has explicit table/sequence rights and its own internal RLS policies. It is not the owner of business tables and cannot disable their triggers/RLS. Authenticated/anonymous/service roles have no membership. Only the trusted migration operator `postgres` receives membership. Schema CREATE is granted temporarily for migration and revoked afterward.

Public RPCs and narrowly scoped private RLS predicates use SECURITY DEFINER with `search_path=pg_catalog`; application references are fully qualified. The old integrity functions remain SECURITY INVOKER and run with the checked RPC owner's rights. Other private helpers are invoker functions callable only by the backend owner. Function defaults for this dedicated owner revoke PUBLIC EXECUTE; explicit grants open only the reviewed interface. The original private trigger helpers are not granted to clients.

RLS stays enabled on all public tables. Clients get SELECT projections only; financial columns omitted at the column-grant level are projected only by authorized RPCs. The [authorization matrix](Authorization-matrix.md) distinguishes planning costs from Owner-only contracts/payments/payback. Private schemas must not be added to the Data API exposed schemas. No token, password or service key is stored by the code.

Maintenance uses can_maintenance from the first authorization migration: an own-farm contract, or uncontracted service on a farm-owned machine. Both direct RLS and the RPC use this record-specific predicate. Historical machine visibility never grants another farm's maintenance history. The read-only [hosted preflight](../supabase/tests/hosted_preflight.sql) checks administrative/catalog prerequisites; Dashboard configuration and actual managed runtime still need manual verification.

## Transactions, locks and retries

Each RPC call is one database transaction. Commands acquire an actor advisory lock, then the assigned farm advisory lock, then recheck/lock the profile before acting. This deliberately serializes mutations within a farm, providing a simple academic demonstration model. Different farms have independent locks; shared equipment also uses existing row locks and exclusion constraints.

`nabta_private.rpc_request` stores actor UUID, request UUID, farm, action, canonical payload, response and creation time. It uses composite actor/farm referential integrity, a per-actor request primary key, RLS/FORCE RLS, no client grants and immutable-record triggers. It is infrastructure, not a 23rd public business entity.

Identical retries return the original receipt without another scan reading, load or application event. Reusing a UUID with different input is rejected. A lost response should be retried with the same key. A new simulator tick requires a new key. Failed transactions produce no receipt/partial business rows. Sequence gaps remain normal. There is no background queue or automatic receipt deletion; pruning/archival requires a later reviewed policy.

Native multi-session locking/deadlock/retry behavior still needs verification; single-connection PostgreSQL/WASM tests cannot prove it. The next client must handle 40001/40P01 and ambiguous network failures without inventing a second logical operation.

## Operational workflow

1. A trusted onboarding Owner registers a farm and creates positive-area blocks/zones. Role provisioning is administrative; registration cannot self-promote an Auth user.
2. Manager closes an old planting and inserts a new history row. Crop stage is derived from its reference date and configured crop/product week windows.
3. Operator schedules a scan for a valid drone and Executor. Owner approves/rejects. Required drone preparation and Executor readiness precede launch.
4. Each scan step persists up to four new zone readings. Progress comes from stored reading coverage. Completion is written only when all current farm zones are recorded.
5. Operator creates a draft, adds ordered zone/product rates, and submits it. Prices, zone areas and targets are snapshotted; quantities are generated by SQL. Manager reviews, Owner approves the budget; rejections remain historical and revisions create new rows.
6. Operator creates a robot mission, assigns distinct items from that plan, and assigns a same-farm Executor. Preparation and real load rows are required for readiness/start.
7. Steps process the first unfinished stored item, consuming only confirmed matching product mass. N/K/N remains in that order. Loading cannot preload across the next product switch or overfill the tank. Refills are append-only, numbered and attributed.
8. Empty stock/low battery produces a persisted alert and pause. Operator can inject the five supported simulated fault types. Assigned Executor confirms corrective action/refill; Operator explicitly resumes.
9. Actual mass determines completed/partial state. Full work closes eligible plans; unassigned remaining items keep the plan open until explicit finish_plan marks it partial. Early ending never credits unperformed work as achieved savings.
10. Follow-up scans use explicit parent/mission lineage. Reports compare matching zone/nutrient readings; touch-up suggestions are capped by current stage/product configuration and still require a new approved plan.

Stage/limit validation occurs during item creation, submission, Manager approval, Owner approval, mission creation/start/resume and steps. If the work-date stage changes after approval, execution fails and the Operator must finish/revise/reapprove appropriately. Configuration changes by trusted administrators should be coordinated with active operations; this is not a scheduler or sensor safety certification.

## Deterministic simulation

New readings use stable MD5 of request UUID, zone code and nutrient to choose the prototype's 98/86/72/58 palette. Follow-up readings start from the parent and derive treated nutrient changes from actual dose ratio: >=99% becomes 98, a positive partial dose becomes 86, otherwise unchanged. Values are demo normalized target percentages, never laboratory measurements.

Mission steps apply at most remaining item mass, loaded matching stock and approximately one eighth of assigned planned mass. They persist an incremental application event, battery decrement and tank/progress telemetry. A simulated low-battery correction restores 100 after Executor confirmation. No wall-clock timer runs in the database: later UI timers/controls call authenticated step RPCs. No actual drone/robot, automatic navigation, physical calibration or real telemetry ingestion is claimed.

## Reporting and commercial boundaries

Actual kg are summed per item before joining other data, avoiding load/event join inflation. Zone counts are distinct across products. Historical prices/areas are used, and percentages below true completion are capped below 100. `actual_recorded_savings_egp` remains NULL without a real equivalent-coverage/control baseline. Blanket savings are a labelled planning estimate, not the difference created by stopping work early.

Payback uses the actual owned/currently assigned fleet plus explicitly assumed monthly fees and savings. This avoids silently choosing between the report's 25-robot and UI's 23-robot estimates for an 8,000-feddan example. Purchase costs remain private. Contracts/payments/maintenance are read interfaces; no charge, refund, pilot-credit allocation, automatic ownership transfer or real payment processing is implemented.

## Additive schema adjustments

| Adjustment | Purpose / preservation |
| --- | --- |
| scan.rejected_by UUID, rejected_at TIMESTAMPTZ, rejection_note TEXT | Optional Owner rejection evidence; same-farm profile FK and paired/nonblank cancelled-state CHECK. Existing rows get NULL; no historical row is rewritten. |
| plan_item_positive_generated_quantity CHECK | Prevent a positive tiny rate×area rounding to zero and causing invalid reports/division. Existing data must validate; migration fails atomically if it does not. |
| alert_one_open_type_zone partial unique index | Prevent duplicate unresolved fault records for the same mission/type/zone. Existing duplicates cause atomic migration failure; do not delete them blindly. |
| nabta_private.rpc_request | Seven-column private replay infrastructure with two FKs and composite primary key. No public API/table grant exposes it. |
| RLS policies and dedicated owner | 22 backend policies + 22 client SELECT policies; no client write policy/grant. |

The domain remains 22 public tables, now 233 columns, 52 FKs and 86 indexes. The private receipt table has a separate PK/index and two FKs. All prior business entities, IDs, constraints, triggers, seeds and Auth accounts are preserved. `schema_validation.sql` remains an unchanged Phase 4 historical baseline; its old deny-all/51-FK assumptions are not the Phase 6 security suite.

## Remaining work

Both migrations are reported applied; do not rerun them. Frontend session lifecycle, RPC forms/errors, retry UUIDs, role/task views, stored history and polling are now implemented and locally tested. Manually run the prepared live API script and full frontend walkthrough before deployment. Administrative provisioning/invitations, billing, calibrated agronomy, geometry validation, automatic scheduling, broader auditing, receipt archival and native multi-session/load testing remain outside this phase.

The original ERDs document the initial business structure; the updated scan rejection relationship is noted in the current ERDs. The private receipt is described here rather than presented as another domain entity.
