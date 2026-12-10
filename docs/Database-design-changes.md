# Nabta — Database Design Changes and Source Audit

This records the implemented Phase 4 decisions. No frontend files, original report or written ERD specification were changed. The original 19-entity ERD and updated visual ERD were not supplied in the repository. Consequently, an attribute-by-attribute comparison to those drawings is **unavailable**, not inferred. The user describes the original 19 entities; the written updated specification provides the auditable 22-entity baseline. No extra application entities were added.

## Structural changes from the written specification

“Mandatory” means required for the selected secure/integrity-preserving implementation, not a claim that an unavailable original drawing contained that rule.

| Original entity/attribute | Implemented modification | Reason | Associated frontend functionality | Database impact | Priority |
| --- | --- | --- | --- | --- | --- |
| USER / external AUTH_USERS.user_id | `profiles.user_id → auth.users.id`; actual Auth table is external | Supabase owns identities; no application passwords | Future login/persona access | UUID PK/FK, restricted deletion | Mandatory |
| Entity names and title-case statuses | Lowercase snake_case tables, columns, roles and statuses | One consistent SQL/API vocabulary | Every future API call | CHECK lists; no legacy frontend strings sent directly | Mandatory |
| Unspecified training/planting/maintenance/crop types | Explicit training `not_started/in_progress/completed`, planting `active/harvested/cancelled`, maintenance `scheduled/in_progress/completed/cancelled`, crop `vegetable/fruit` | Close undefined value sets without inventing extra entities | Crop library, Executor training, maintenance | CHECKs; listed as chosen assumptions | Mandatory |
| FARM | Add nullable unique `demo_key` and boolean `is_demo` | Identify a repeatable seed without forcing farm-name uniqueness | Delta Farm demo | No general business uniqueness on farm name | Optional support |
| Child operational relationships | Add `farm_id` to zone, planting, zone_reading, application_plan, plan_item, mission, application_record, alert, task_checklist and tank_load | Cross-farm safety and future RLS filtering | All four personas share one authorized farm | Composite FKs with unique parent `(id,farm_id)` targets | Mandatory |
| FARM/BLOCK/ZONE areas | NUMERIC(14,4); serialized parent-area caps | Exact sums with round-off control; incomplete onboarding permitted | Farm setup, block map | Child sum ≤ parent; seed totals equal parent exactly | Mandatory |
| FARM total size/segment | Positive area, medium/large labels, no 5,000-feddan ceiling or hard segment thresholds | Report supports large farms and fuzzy commercial boundaries | Future large-farm onboarding | Six/24 layout remains seed data only | Mandatory |
| ZONE gps_boundary | Nullable JSON object | Supplement geographic storage without claiming geometry support | Future mapping | JSON type check; topology/overlap validation deferred | Optional |
| CROP_NUTRIENT_TARGET stage_end_week | Exclusive upper bound, NULL unbounded; exclusion on overlapping crop/product windows | Remove boundary ambiguity | `stageOf`, crop-stage targets | GiST exclusion with btree_gist | Mandatory |
| PLANTING | Add farm_id and ended_date; one active row per block | Preserve seasons instead of replacing assignments | Manager crop changes | Partial unique index, ended-state validation | Mandatory |
| SCAN | Add created_at and request_key; preserve Owner approval | Ordering/history and future retry identity | Prototype scan booking | Initial pending_approval, actor/time guards, same-farm lineage | Mandatory |
| SCAN/MISSION data_source | Machine/source/date checks; simulated default | No simulated telemetry represented as field measurements | Timed simulations | Source immutable; readings/events inherit source | Mandatory |
| ZONE_READING need_rank | Retain worst-case need_rank; add generated nitrogen_rank/phosphorus_rank/potassium_rank | A single overall rank cannot represent N/K/P map tabs | `meas`, `LV0`, nutrient selectors | Unique scan/zone; explicit demo thresholds 95/80/65 | Mandatory |
| APPLICATION_PLAN | Add farm_id, farm_area_snapshot and request_key | Scoped permissions, frozen blanket baseline and retries | Budget and revisions | Submission computes frozen estimates | Mandatory |
| parent_plan_id/revision_no | Shared revision/touch-up lineage; child revision = parent+1 | Exactly 22 entities without a separate version table | Send-back, touch-up, later rounds | Previous rejected/closed rows retained; one successor per parent/revision | Mandatory |
| PLAN_ITEM | Add planting_id, target_id, growth_stage_snapshot, zone_area_snapshot, max_rate_snapshot and target_rate_snapshot (plus farm_id) | Original references alone cannot preserve historical context | Crop checks, planning/reporting | Source-reading and crop compatibility guards; snapshot values come from authoritative rows | Mandatory |
| PLAN_ITEM planned_quantity_kg | Stored generated expression `round(rate × snapshot_area,6)` | Eliminate conflicting independently supplied planned totals | `itemKg` | Cannot be directly inserted/updated; documentation diagrams mark generated | Mandatory |
| PLAN_ITEM prices | Unit-price snapshot refreshed only on draft edits and frozen after submission | Avoid repricing history | `planCost` | Product edits do not change submitted costs | Mandatory |
| PLAN_ITEM mission_id | Composite mission/plan/farm FK; assignment only after approval and before readiness | Cannot assign a plan item to another plan's robot mission | Robot task assignment | At most one mission per item preserved | Mandatory |
| MISSION | Add farm_id and request_key; completion checked against actual quantity | Avoid false “complete” on an early stop | `finish`, `endrun`, partial reports | Partial/full terminal states differ; live telemetry is not the accounting source | Mandatory |
| APPLICATION_RECORD | Add farm_id and UUID event_key; define quantity as incremental, percentage as cumulative-after-event | Avoid duplicate event mass and summing successive cumulative quantities | Simulation ticks, planned/applied report | Append-only, per-mission event uniqueness, mass/rate limits | Mandatory |
| ALERT resolution | Require assigned Executor identity, nonblank note and timestamp; freeze resolved rows | Trace corrective action | Clog/help screen | Farm/mission/zone matching and resolution checks | Mandatory |
| TASK_CHECKLIST | Add farm_id and task_phase (`preparation/post_operation`) | “Clean after run” must not block initial start | Ahmed's prep and cleaning tasks | XOR scan/mission, required task completion, unique parent/sequence | Mandatory |
| TANK_LOAD | Add farm_id; mission-wide unique batch number; enforce per-tank remaining capacity/product | Retain refills, avoid swapping incompatible product over remaining mass | `buildChunks`, `loadTank` | Append-only; mass from confirmed loads bounds application | Mandatory |
| MACHINE | Add tank_capacity_kg, tank_count and is_demo | Capacity was only a frontend constant; snapshots need explicit physical assignment | Prototype 2,000 kg batches | Robot capacity required; drone capacity NULL; ownership stays separate | Mandatory |
| CONTRACT | Add monthly_service_fee, one_time_fee and is_demo_assumption | Support-only and pilot prices have no machine-rent row | Payback, future contract screens | Four contract types retained; support contracts need no assignments | Mandatory |
| CONTRACT_MACHINE | Add assignment_status and inclusive-date exclusion | Release cancelled reservations while preserving completed periods; prevent concurrent double leases | Fleet-sizing/commercial workflows | Composite PK unchanged; no overlapping noncancelled assignments | Mandatory |
| PAYMENT | One scheduled summary per contract/due_date; paid_date iff paid | Explicit modest billing scope | Future owner payment information | Does not claim split settlements, refunds or pilot-credit accounting | Chosen limitation |
| MAINTENANCE | Add optional contract_id | A boolean cannot identify which contract covers service | Equipment history | Contract/machine/date validation; no new table | Mandatory |
| Historical entities | ON DELETE RESTRICT, deletion/truncation guards; append-only readings/events/loads | Preserve lineage and prevent “new round” overwrites | `resetRun`, `nextround`, `touchup` | Draft plan items alone may be removed before submission | Mandatory |
| Database API access | Explicit RLS, zero policies, explicit grants revoked; private invoker trigger functions | Automatic dashboard defaults are insufficient security | Future Auth/API integration | Phase 4 Data API writes/reads remain closed, including no service_role table grants | Mandatory |
| Reports/savings/ROI | No extra tables; specify aggregation/query contracts | Avoid duplicate and conflicting derived records | Owner reports and payback | Reporting views/RPCs deferred; no achieved-saving field fabricated | Mandatory |

The implementation also adds explicit FK targets, uniqueness, indexes, timestamp pairing/order CHECKs, no-NaN constraints and stable-source-key triggers. Complete column definitions and all FK connectors are in [Database documentation](Database-documentation.md) and [Updated ERD](Updated-ERD.md).

## Source discrepancies and future corrections

| Source evidence | Discrepancy or risk | Phase 4 treatment | Next-phase correction |
| --- | --- | --- | --- |
| Report p.11 and p.27 swimlane; app.js `sched` | Frontend skips Owner scan approval | SQL requires approval before preparation/start | Owner scan approval queue and authenticated approval RPC |
| Report p.16 vs p.27 and written ERD | Narrative calls Manager sign-off optional, but detailed workflow and supplied Phase 4 request make it mandatory | Mandatory Manager then Owner sequence | Keep both review actions and return comments |
| Report p.12 vs pp.20–24 | Mahmoud persona has ~80 feddans; launch model starts ~100 and medium worked example is 1,000 | Seed requested 1,000-feddan medium farm, no hard 100 minimum | Clarify persona scale in presentation/report without altering original |
| Report pp.20–25; app.js size slider/segOf | UI caps size at 5,000; “large ≥6,000” branch unreachable | Database has no matching ceiling | Let medium/large farms register arbitrary valid positive area |
| Report p.24; app.js `fleet` | 8,000-feddan example says 25 robots; ceil(size/360) gives 23, with same two drones | One drone/three robots seeded for requested medium example; no universal fleet formula encoded | Select and document coverage window/utilization/throughput before fleet RPC |
| Report p.25; app.js plan-day estimate | Report round repeats ~3 weeks; UI duration uses selected item count/area, not distinct physical coverage or product-pass assumptions | Preserve ordered items and actual mass; no scheduling-capacity promise | Model per-product passes, mobilization, downtime and farm coverage |
| app.js `planCost`, simulation.js `finish` | Full planned savings added even after partial work | No stored achieved-savings counter; partial histories retained | Completion/verification-aware comparable-coverage reporting |
| app.js owner home | `farm.size × 2300 + saved` hardcodes past “season savings” | Seed no invented realized savings | Query real period/event history and label estimates |
| simulation.js `buildChunks`/`tick` | Batches grouped by product but item order follows selection; mixed N/K/N can skip final item | Separate ordered items, loads and per-product mass | One deterministic server-side sequence, consistent product switching and explicit skip/replan decisions |
| app.js plan estimate vs simulation chunks | ceil(total kg/2000) understates separate-product batch count | Refill rows retain actual product and mass | Calculate per-product/per-tank batches from execution order and remaining inventory |
| app.js checkCard/budget/map reports | Item count labelled zone count; one zone with multiple products counted more than once | Unique plan/zone/product; documentation specifies distinct zone counts | Aggregate per zone and per product separately |
| simulation.js `finish` | Early stop says mission complete; full plan savings credited | Full completion cannot pass if quantity is missing | Show partial completion and report actuals |
| app.js next rounds and resetRun | Plan, readings, loads and run overwritten/reset | Historical tables and successor lineage | Fetch persistent rounds; never delete to start again |
| app.js `rateFor` | Hold targets are zero but fallback dose can still propose fertilizer, and rounded rates can exceed stage target | Disallowed stages rejected, configured product maximum enforced | Avoid proposing held stages and revalidate work-date stage in authenticated backend |
| app.js `meas` and `LV0` | Rank palette is not an actual sensor measurement | Seed exactly 98/86/72/58, source simulated; thresholds explicitly chosen | Document actual sensor calibration/units before hardware integration |
| Crop library | No reviewed agronomic evidence or product interaction model; MAP is represented under P despite also containing N | Targets/products flagged demonstration assumptions; approval false | Agronomist review, real nutrient composition and approved-product data |
| Report pp.22–25 and prototype | Financial inputs and throughput are explicitly assumed; pilot credit is described but not represented in prototype projections | Representative contracts/payment rows, not a functioning accounting system | Billing rules, pilot-credit allocation, ownership transfer and validated financial model |
| Existing docs/API and persona switching | Local roles/buttons are not authentication; state resets on reload | No temporary broad RLS policy or exposed privileged API | Real Auth, trusted provisioning, farm policies and transactional action functions |
| Supplied phase request | Frontend/backend/database separate browsable links are a later bonus requirement | Local SQL and setup instructions only | Deploy frontend, document permitted API and restricted database viewer; never expose administrative secrets as a public database link |

## Deferred decisions requiring explicit resolution

1. Actual agronomic readings, target units, above-target readings, stage transitions and product interactions.
2. Work-date crop-stage revalidation and whether a changed calendar invalidates an approved plan.
3. Monetary baseline and equivalent-area definition for realized savings; handling partially treated zones and repeat touch-ups.
4. Fleet utilization and scheduling beyond the inconsistent report/UI heuristics.
5. Pilot credit allocation, split payments, invoice identifiers, taxes/refunds and ownership-transfer evidence.
6. Full audit/event history beyond preserved revisions and append-only application/load/reading records.
7. Machine/contract availability changes while a scan or mission is pending; consistent locking under concurrent RPCs.
8. Farm layout finalization (currently under-allocation allowed), geographic validation, and additional farm segments in future versions.
9. Authorization policies, live Auth behavior and externally browsable links. These are deliberately closed/unimplemented here.
