# Nabta — Backend API

## Status and transport

Phase 6 defines a Supabase PostgreSQL backend in two additive migrations. The project owner reports both migrations successfully executed on hosted Supabase, with SQL suites returning 502 PASS, 78 PASS/one expected onboarding SKIP, and 524 PASS. These are owner-reported SQL results, not agent-executed API tests. The prepared [PowerShell live API runner](../scripts/test-live-api.ps1) remains unexecuted against hosted Supabase. Phase 8 now connects the vanilla frontend through the official JavaScript client; its isolated browser/SQL tests use an Auth double, not live JWT/HTTP proof. See [Frontend integration](Frontend-integration.md) and [Frontend testing](Frontend-testing-guide.md).

Public Data API RPCs live under `https://<PROJECT_REF>.supabase.co/rest/v1/rpc/<function>`. Supply the project's nonprivileged publishable/anon API key and the signed-in user's short-lived access token, plus `Content-Type: application/json`. Never use a service-role key/password in frontend code. No token, account password or project secret is included here.

## Public functions

All functions below return JSONB, execute with the restricted `nabta_backend` owner, pin search_path to pg_catalog, and derive identity through the private auth.uid() wrapper and active profiles from trusted tables. The caller uses database role authenticated. Anonymous/service-role execution is denied. Functions never accept caller role/farm overrides.

| Function | Parameters / defaults | Return | Preconditions | Reads / writes | Errors |
| --- | --- | --- | --- | --- | --- |
| `nabta_context()` | none | Own profile, permission flags, assigned mission IDs/pending relevant tasks | Valid Auth identity and active provisioned profile; Owner may be onboarding | Reads trusted profile and own assignments | 28000/42501 |
| `nabta_command(p_action text,p_request_key uuid,p_payload jsonb={})` | 34 allowlisted actions below; fresh request UUID per logical mutation | Action-specific IDs/status/quantities plus action, request_key, replayed | Active trusted role, farm, assignment and state checks; register_farm permits trusted Owner with no farm | Transactional mutation + immutable private receipt | 28000/42501/P0002/22023/23514/23505/23503/23P01/22P02/22001/40001/40P01 |
| `nabta_read(p_resource text,p_id bigint=NULL)` | Allowlisted resources below | Scoped JSON object or array | Active profile with farm; resource role/ID scope enforced | Read only | 28000/42501/P0002/22023/22P02 |
| `nabta_payback(p_spend_per_feddan numeric=25000,p_saving_pct numeric=20,p_workers integer=6,p_model text=lease_to_own)` | Spend 0..1,000,000, saving 0..100, workers 0..1000, model lease_to_own/operating_lease | Projection labels, actual assigned fleet counts, assumed fees/savings/net/buyout and warnings | Owner in a farm | Reads owned/active-assigned fleet; no financial writes | 28000/42501/22023 |

`nabta_context` returns only the caller's phone; team reads never expose other profiles' phone numbers. Permissions are informational; every RPC checks them again server-side. Dates use YYYY-MM-DD; scheduled instants use ISO-8601 with an explicit offset. Treat BIGINT IDs as opaque; use decimal strings in clients that need lossless BIGINT handling.

## Command contract

The signature is fixed; action-specific fields belong inside `p_payload`. Unknown fields are rejected, including role/farm/user overrides and client-supplied readings, application totals or progress. Required fields cannot be missing/null. Boolean confirmations must be JSON booleans. Payload limit: 64 KiB. Decimal rates/quantities must satisfy SQL precision and constraints. No dynamic user-supplied SQL is executed.

Each command is atomic. The per-actor request UUID identifies one logical mutation. Retry with the **identical action and canonical JSON payload** until the outcome is known; a replay returns the original response with replayed=true. Reusing the UUID with different input/farm fails. A replay is an operation receipt, not a current-state read. Fetch state afterward. Failed commands create no receipt or partially committed business rows (identity sequence gaps can occur).

Farm mutations are serialized with transaction advisory locks; actors are serialized for onboarding/replay, and profile identity/role/activity is rechecked under a row lock. Code uses existing parent/item/mission locks and uniqueness constraints. Retry a whole request with the same UUID on transient 40001/40P01/network ambiguity; validation/authorization failures need correction, not blind retries. True multi-connection behavior still needs native PostgreSQL testing.

| Action | Permitted role(s) | Required payload keys | Optional payload keys |
| --- | --- | --- | --- |
| `register_farm` | owner | `farm_name`, `location`, `total_feddans`, `segment`, `soil_type`, `irrigation_method` | none |
| `create_block` | owner | `block_code`, `area_feddans` | none |
| `create_zone` | owner | `block_id`, `zone_code`, `area_feddans` | `gps_boundary` |
| `set_planting` | manager | `block_id`, `crop_id`, `season`, `planting_date`, `growth_reference_date` | `expected_harvest_date` |
| `end_planting` | manager | `planting_id` | `status` |
| `schedule_scan` | operator | `drone_id`, `executor_id`, `scheduled_at` | `scan_type`, `parent_scan_id`, `related_mission_id` |
| `approve_scan` | owner | `scan_id` | none |
| `reject_scan` | owner | `scan_id`, `reason` | none |
| `complete_task` | executor | `task_id` | none |
| `ready_scan` | executor | `scan_id` | none |
| `launch_scan` | operator | `scan_id` | none |
| `step_scan` | operator | `scan_id` | none |
| `create_plan` | operator | `scan_id` | `parent_plan_id`, `plan_type` |
| `revise_plan` | operator | `parent_plan_id` | `scan_id`, `plan_type` |
| `add_plan_item` | operator | `plan_id`, `zone_id`, `product_id`, `rate` | `sequence_no`, `tank_no` |
| `update_plan_item` | operator | `item_id`, `rate` | `sequence_no`, `tank_no` |
| `remove_plan_item` | operator | `item_id` | none |
| `submit_plan` | operator | `plan_id` | none |
| `review_plan` | manager | `plan_id`, `approved` | `reason` |
| `approve_budget` | owner | `plan_id` | none |
| `reject_budget` | owner | `plan_id`, `reason` | none |
| `create_mission` | operator | `plan_id`, `robot_id`, `executor_id` | none |
| `assign_items` | operator | `mission_id`, `item_ids` | none |
| `load_tank` | executor | `mission_id`, `product_id`, `quantity_kg`, `safety_confirmed` | `tank_no` |
| `ready_mission` | executor | `mission_id` | none |
| `start_mission` | operator | `mission_id` | none |
| `step_mission` | operator | `mission_id` | none |
| `pause_mission` | operator | `mission_id` | none |
| `resume_mission` | operator | `mission_id` | none |
| `raise_alert` | operator | `mission_id`, `alert_type` | `zone_id`, `description`, `severity` |
| `resolve_alert` | executor | `alert_id`, `reason`, `correction_confirmed` | none |
| `finish_mission` | operator | `mission_id` | none |
| `cancel_mission` | operator | `mission_id` | none |
| `finish_plan` | operator | `plan_id` | none |

### `register_farm`

Preconditions: Trusted active Owner with no farm. This RPC does not grant the Owner role.

Effects and response: Creates farm, binds only auth.uid() profile; returns farm_id. Replays after onboarding remain valid.

### `create_block`

Preconditions: Caller already belongs to farm; positive area within farm remainder.

Effects and response: Creates one block; returns block_id. Codes unique within farm.

### `create_zone`

Preconditions: Block belongs to caller farm; positive area within block remainder.

Effects and response: Creates one zone; returns zone_id. Optional gps_boundary is a JSON object/null.

### `set_planting`

Preconditions: Own-farm block has no active planting; valid crop and dates.

Effects and response: Inserts history, derives work-date stage from configured week ranges; returns planting_id/growth_stage. Dates use YYYY-MM-DD.

### `end_planting`

Preconditions: Own active planting; optional status harvested (default) or cancelled.

Effects and response: Closes planting at Cairo work date without deleting it; returns planting_id.

### `schedule_scan`

Preconditions: Active assigned Executor; valid leased/owned drone on scheduled date; at least one zone. Future scheduled_at must include timezone offset.

Effects and response: Inserts pending_approval simulated scan and three preparation tasks; returns scan_id/status. Follow-up needs parent_scan_id plus related_mission_id from that parent, finished in full or part.

### `approve_scan`

Preconditions: Own pending_approval scan.

Effects and response: Records actual Owner/time; scheduled then preparing; returns scan_id/status.

### `reject_scan`

Preconditions: Own pending_approval scan; nonblank reason.

Effects and response: Cancels scan and retains rejected_by/rejected_at/rejection_note; returns scan_id/status.

### `complete_task`

Preconditions: Task belongs to caller farm and is assigned to auth.uid(); drone tasks require approved/preparing scan.

Effects and response: Records completion identity/time; returns task_id/status. Already completed task is a safe no-op.

### `ready_scan`

Preconditions: Caller has an assigned task on preparing scan; required tasks all completed.

Effects and response: Moves scan to ready; returns scan_id/status.

### `launch_scan`

Preconditions: Ready simulated scan; usable drone today.

Effects and response: Records flown_at and in_progress; returns scan_id/status. Explicit demo control does not wait for the scheduled wall-clock instant.

### `step_scan`

Preconditions: Own in_progress simulated scan.

Effects and response: Records next four zones in stable order. Returns counts, percentage, source and status; automatically completes after all farm zones. No browser-supplied reading values accepted.

### `create_plan`

Preconditions: Own completed source scan; optional closed predecessor; proper successor revision.

Effects and response: Creates empty draft and frozen farm-area context; returns plan_id/status/revision_no. Initial/routine/touch_up type supported.

### `revise_plan`

Preconditions: Closed/rejected predecessor in caller farm. Source scan defaults to predecessor scan.

Effects and response: Creates empty next revision; preserves predecessor and plan type unless explicitly changed; returns plan_id/status/revision_no. Re-add intended items explicitly.

### `add_plan_item`

Preconditions: Creator-owned draft; source zone was scanned; active planting and allowed work-date stage/product.

Effects and response: Derives target/area/price/limit snapshots, generates kg; returns item_id. Default sequence is max+1; tank defaults 1. Rate means kg product/feddan.

### `update_plan_item`

Preconditions: Creator-owned draft item; valid positive rate/sequence/tank.

Effects and response: Updates rate and optional order/tank; refreshes draft snapshots; returns item_id. Change zone/product by remove+add.

### `remove_plan_item`

Preconditions: Creator-owned draft item.

Effects and response: Deletes only that unsubmitted item; returns item_id/removed. Historical/submitted items remain protected.

### `submit_plan`

Preconditions: Creator-owned nonempty draft; all limits and current crop stages valid.

Effects and response: Calculates frozen budget/blanket estimate and enters pending_manager_approval; returns plan_id/status.

### `review_plan`

Preconditions: Own pending_manager_approval plan; approved is a JSON boolean. Rejection requires reason.

Effects and response: Records Manager sign-off and pending_owner_approval, or revision_required plus reviewer/reason/time; returns plan_id/status.

### `approve_budget`

Preconditions: Own pending_owner_approval plan; current limits/stages revalidated.

Effects and response: Records actual Owner/time and approved status; returns plan_id/status.

### `reject_budget`

Preconditions: Own pending_owner_approval plan; nonblank reason.

Effects and response: Closes version as revision_required with actual Owner/reason/time; returns plan_id/status.

### `create_mission`

Preconditions: Own approved/in-progress plan; valid robot lease/ownership and active same-farm Executor.

Effects and response: Creates pending_preparation simulated mission and three tasks; returns mission_id/status. Does not assign items automatically.

### `assign_items`

Preconditions: Unprepared own mission; 1–1000 distinct item_ids from same plan/farm; original guards restrict reassignment.

Effects and response: Assigns the listed items; returns mission_id/assigned_items. One item has at most one mission.

### `load_tank`

Preconditions: Assigned Executor; pending_preparation or paused mission; safety_confirmed=true.

Effects and response: Records positive quantity_kg, actual loader/time, auto batch number; returns load_id/batch_no/quantity_kg. Product/tank must be next ordered run; no cross-product preloading or overflow.

### `ready_mission`

Preconditions: Assigned Executor; preparation complete and real safe initial load recorded.

Effects and response: Moves mission to ready; returns mission_id/status.

### `start_mission`

Preconditions: Ready simulated mission; approved plan, current stages/limits and robot availability checked.

Effects and response: Starts plan if needed and mission with actual Operator/time; returns mission_id/status.

### `step_mission`

Preconditions: Own running simulated mission; current plan valid; no unresolved alerts.

Effects and response: Processes first unfinished item using server-calculated mass: min(remaining item, confirmed product stock, max(0.000001, round(mission planned kg/8,6))). Persists incremental event/telemetry. Pauses with alert for empty matching stock or battery <=20. Automatically finishes full work and eligible plan. Returns item/quantity/progress/status or pause alert.

### `pause_mission`

Preconditions: Own running mission.

Effects and response: Persists paused status; returns mission_id/status.

### `resume_mission`

Preconditions: Own paused mission; no unresolved alerts; current plan still valid.

Effects and response: Returns to in_progress; returns mission_id/status. Executor cannot resume on behalf of Operator.

### `raise_alert`

Preconditions: Own running simulated mission; valid optional assigned zone/type/severity.

Effects and response: Records operator-triggered simulated interruption and pauses. Supports low_tank, low_battery, off_route, nozzle_blockage, equipment_failure. Returns alert_id/mission_id/status.

### `resolve_alert`

Preconditions: Assigned Executor; own open/acknowledged alert; nonblank reason and correction_confirmed=true. Matching refill required for low_tank.

Effects and response: Records actual resolver/note/time. Low-battery correction resets simulated battery to 100. Returns alert_id/status/resume_required; Operator must explicitly resume.

### `finish_mission`

Preconditions: Own started in_progress/paused mission.

Effects and response: Derives completed versus partially_completed from actual mass, never browser progress. Retains unused loads/history and closes eligible plan; returns mission_id/status/actual_quantity_kg.

### `cancel_mission`

Preconditions: Own nonterminal mission.

Effects and response: If no actual dose, records cancelled (including before start); if work exists, records partial/full actual result rather than hiding it. Returns mission_id/status/actual_quantity_kg.

### `finish_plan`

Preconditions: Own in_progress plan; all missions terminal.

Effects and response: Explicitly closes remaining unassigned/unfinished work as partial, or complete if all actuals match; returns plan_id/status.

## Read resources

All IDs are resolved within the caller's farm; unknown/out-of-scope objects produce P0002 rather than revealing another farm. For resource lists the p_id value is unused. Lists are latest 100 records; use scoped Data API keyset queries for longer histories. Full scan maps are not a cached browser fixture.

| p_resource | Allowed roles / scope | p_id | Returned data |
| --- | --- | --- | --- |
| `farm` | All; Executor layout is assignment-scoped | None | Farm object, blocks, zones and planting history; Executor receives no planting history. |
| `team` | All; Executor self only | None | Same-farm IDs, names, roles, active/training status; no other users’ phones. Use returned Executor IDs for assignments. |
| `catalog` | All | None | Crops, crop-stage targets, products and units; Executor product prices removed. |
| `scans` | All; Executor assigned only | None | Latest 100 scans, persisted reading counts and derived progress. |
| `map` | Owner/Manager/Operator | scan_id | Source-labelled scan and persisted nutrient readings. Partial progress can be read. |
| `plans` | All; Executor assigned plans only | None | Latest 100 plan versions; Executor cost/blanket/area budget fields stripped. |
| `plan` | All; Executor assigned items only | plan_id | Plan/items, plus cost/actual summary for planning roles; Executor unit-price/budget fields stripped. |
| `missions` | All; Executor assigned only | None | Latest 100 mission states. |
| `mission` | All; Executor assigned only | mission_id | Persisted mission, item order, preparation, loads, alerts and application events; item prices excluded. |
| `report` | Owner/Manager/Operator | plan_id | Planned/actual quantities, bounded completion, distinct zones, price snapshots and estimated blanket comparison. actual_recorded_savings_egp is NULL without a valid control baseline. |
| `comparison` | Owner/Manager/Operator | completed follow-up scan_id | Zone-matched N/P/K before/after values and lineage/source. |
| `touchups` | Owner/Manager/Operator | completed follow-up scan_id | Still-low treated zone/product recommendations, current configured stage, allowed flag and capped demonstration rate; no automatic execution/approval. |
| `fleet` | All; Executor assigned only | None | Authorized current/historical machines and current availability flag; purchase cost/date and other owner-farm IDs excluded. |
| `contracts` | Owner | None | Own active/historical contracts and machine assignments, including support-only contracts. |
| `payments` | Owner | None | Own payment records; read only, no payment processing. |
| `maintenance` | Owner/Manager/Operator | None | Farm-relevant service records; only Owner receives costs. |

## Authenticated API request examples

These examples illustrate the API contracts used by the integrated frontend. Use your authenticated session privately; do not copy access tokens or passwords into the repository.

```http
POST /rest/v1/rpc/nabta_context
apikey: <NONPRIVILEGED_PROJECT_KEY>
Authorization: Bearer <USER_ACCESS_TOKEN>
Content-Type: application/json

{}
```

```json
{
  "p_action": "schedule_scan",
  "p_request_key": "<NEW_UUID_FOR_THIS_LOGICAL_REQUEST>",
  "p_payload": {
    "drone_id": "<AUTHORIZED_DRONE_ID>",
    "executor_id": "<TEAM_LOOKUP_EXECUTOR_UUID>",
    "scheduled_at": "2026-12-15T06:00:00+02:00"
  }
}
```

```json
{"p_resource":"mission","p_id":"<ASSIGNED_MISSION_ID>"}
```

The scheduling example must use a future actual timestamp and a valid machine assignment then; it is not a fixed test fixture. Discover IDs using context/team/catalog/fleet reads, never by hardcoding demo IDs. A simulator timer calls step_scan/step_mission with a new UUID for each intended step, reusing it only for retries. The server decides quantities and completion.

Direct table SELECT is scoped by RLS. Several tables have **column-only grants**, so `select('*')` can fail even for an Owner. Use RPC projections or explicitly permitted columns. All direct client INSERT/UPDATE/DELETE, sequence usage and privileged internal function calls remain denied. Contracts/payments are Owner-only; planned product prices/budgets are available to planning roles through checked RPCs, not to Executors.

## Error contract

PostgREST returns standard error objects including code/message/details/hint. Match SQLSTATE/code, not localized message text. HTTP status mapping is left to PostgREST and has not been live-verified in this phase.

| Code | Meaning / client response |
| --- | --- |
| 28000 | No authenticated identity; sign in |
| 42501 | Inactive/unprovisioned profile, wrong role/assignment, or denied direct access |
| P0002 | Scoped record missing/not visible; do not probe other farms |
| 22023 | Unknown action/resource, missing/extra/wrong payload, UUID reuse mismatch, invalid assumptions |
| 22P02 / 22007 / 22008 / 22001 / 22003 | Bad typed value/date, overlong text or numeric range |
| 23514 | Workflow, approval, crop-stage, preparation, loading, quantity or history invariant |
| 23505 / 23503 / 23P01 | Duplicate, invalid reference or overlapping machine reservation |
| 40001 / 40P01 | Profile/serialization change or deadlock; refresh/retry whole transaction with stable request UUID |

Reads can return an empty list under RLS rather than an error. Missing access tokens are rejected by API authentication/function grants; SQL claim tests only simulate the database side.

## Internal function inventory

These are not frontend RPCs. RLS-safe predicates are executable by authenticated only for policy evaluation/own scoped booleans; the private schema must not be added to the exposed Data API schemas. The current_user_id wrapper is postgres-owned and executable only by the backend role (plus its owner); other private functions are backend-owner only. Legacy Phase 4 trigger functions are unchanged and remain documented in the initial migration/database reference.

Hosted Supabase may deny custom roles access to the managed Auth schema even when postgres can use auth.uid(). The bridge contains only SELECT auth.uid(), has no arguments and returns only UUID/NULL. Backend functions use it without Auth-schema grants or managed/client role membership; ordinary authenticated-user RLS policies retain supported direct calls. Maintenance RLS is record-specific from migration 002, and the maintenance read resource uses the same predicate. Run the [read-only hosted preflight](../supabase/tests/hosted_preflight.sql) before either migration; see the [compatibility review](Backend-setup-guide.md#hosted-compatibility-review) and [Supabase guidance](https://supabase.com/kb/troubleshooting/permission-errors-when-granting-custom-roles-access-to-the-auth-schema-9e32e7).

| Function | Parameters | Returns | Responsibility / preconditions | Execution |
| --- | --- | --- | --- | --- |
| `nabta_private.current_user_id` | `` | `uuid` | Read only auth.uid(), returning UUID or NULL; no arguments, table reads or mutations. postgres-owned stable SECURITY DEFINER bridge; 42501 if administrator Auth access is misconfigured. | postgres-owned; backend EXECUTE only |
| `nabta_private.require_actor` | `` | `public.profiles` | Validate current_user_id() and active trusted profile; permits pending Owner onboarding. | backend only |
| `nabta_private.in_farm` | `f bigint, roles text[] DEFAULT ARRAY['owner','manager','operator','executor']` | `boolean` | Boolean current-profile farm/role match; no user-supplied identity. | authenticated scoped RLS predicate + backend |
| `nabta_private.has_profile` | `` | `boolean` | Boolean active profile with assigned farm. | authenticated scoped RLS predicate + backend |
| `nabta_private.can_scan` | `id bigint` | `boolean` | Boolean same-farm role or assigned Executor scan access. | authenticated scoped RLS predicate + backend |
| `nabta_private.can_mission` | `id bigint` | `boolean` | Boolean same-farm role or assigned Executor mission access. | authenticated scoped RLS predicate + backend |
| `nabta_private.can_plan` | `id bigint` | `boolean` | Boolean planning role or assigned Executor plan access. | authenticated scoped RLS predicate + backend |
| `nabta_private.can_zone` | `id bigint` | `boolean` | Boolean planning role, assigned mission zone, active assigned scan or historical scanned zone. | authenticated scoped RLS predicate + backend |
| `nabta_private.can_machine` | `id bigint` | `boolean` | Boolean owned/contract-related fleet or assigned Executor equipment. | authenticated scoped RLS predicate + backend |
| `nabta_private.can_maintenance` | `id bigint` | `boolean` | Boolean farm-owned or own-contract maintenance access for planning roles. | authenticated scoped RLS predicate + backend |
| `nabta_private.stage_at` | `planting_key bigint,work_day date` | `text` | Lock active planting, derive configured stage for work day and update cached stage; rejects ambiguous/missing configuration. | backend only |
| `nabta_private.validate_plan` | `plan_key bigint` | `void` | Recheck current planting calendar, product activity/limits, allowed targets and frozen stage. | backend only |
| `nabta_private.tank_balance` | `job bigint,tank smallint,product_key bigint DEFAULT NULL` | `numeric` | Confirmed loaded kg minus incremental applied kg per tank/optional product. | backend only |
| `nabta_private.open_alert` | `job bigint,kind text,zone_key bigint,message text,severity_value text DEFAULT 'high'` | `bigint` | Under mission lock, retain one unresolved alert per mission/type/zone. | backend only |
| `nabta_private.close_plan_if_done` | `plan_key bigint,force_partial boolean DEFAULT false` | `void` | Close only terminal missions; keep unassigned work open unless explicit finish_plan. | backend only |
| `nabta_private.action_spec` | `action_name text` | `jsonb` | Immutable allowlist of roles and required/optional payload keys; no dynamic SQL. | backend only |
| `nabta_private.plan_report` | `plan_key bigint` | `jsonb` | Aggregate incremental events per item first; derive mass/cost/zone counts without join inflation. | backend only |

## Assumptions and limits

Hardware readings and mission steps are deterministic **demonstration models**, not agronomic measurements. Initial/routine readings use stable MD5(request UUID + zone code + nutrient) to choose 98/86/72/58; follow-up starts with parent readings and changes a treated nutrient to 98 for >=99% dose, 86 for a positive partial dose, otherwise leaves it unchanged. Four zones per step is an API pacing choice, not drone performance.

Mission steps follow stored item order. Loading is capped to the next contiguous product run so N/K/N works without skipped items or false empty-tank/product switching. No tank-drain/waste accounting or real sensor ingestion is implemented. A partly completed mission/plan is labelled partial even when a rounded display might otherwise approach 100. Reports use actual kg, never summed cumulative percentages. Projection rates/fees are explicitly assumed; no payment, refund or realized-savings accounting is performed.

Owner onboarding requires a trusted pre-provisioned Owner profile; registration never self-assigns a role. Existing four accounts are not recreated. Staff invitation/provisioning remains an administrator responsibility. The existing demo and initial migration are not reset. The SQL Editor owner is a trusted administrative actor; manual SQL can perform actions ordinary API users cannot.

References: [Supabase RLS](https://supabase.com/docs/guides/database/postgres/row-level-security), [database functions](https://supabase.com/docs/guides/database/functions), [custom API schemas](https://supabase.com/docs/guides/api/using-custom-schemas).
