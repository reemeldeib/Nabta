# Nabta — Phase 8 frontend integration

The existing vanilla frontend now uses the deployed Supabase interface. The original green/gold branding, phone presentation, cards, maps, role tabs and responsive layout remain. Prototype persona switching and operational state have been replaced with real Auth/session handling, trusted context, stored records and controlled commands. No deployed migration, seed, Auth account or backend function was changed during this phase. Nothing was deployed, committed or pushed by the agent.

## Files and responsibilities

| File | Responsibility |
| --- | --- |
| frontend/index.html | Existing shell, authenticated account controls and ordered scripts. |
| frontend/styles.css | Original stylesheet plus forms, login, errors, loading, disabled and responsive states. |
| frontend/vendor/supabase-2.120.0.js | Unmodified official Supabase JavaScript UMD client, pinned and vendored; MIT license included alongside it. No package manager/build step. |
| frontend/supabase-client.js | One configured client for the supplied project URL/publishable key, tab-specific session storage and 30-second fetch timeout. |
| frontend/i18n.js | Central English/Arabic dictionary, known-code labels, locale formatting, validation messages and per-tab language preference. |
| frontend/auth.js | Password sign-in, verified restoration, local sign-out and deferred Auth events. |
| frontend/api.js | Four RPCs, role allowlists, normalized errors, UUIDs, in-flight protection and uncertain-request replay journal. |
| frontend/views.js | Render-only pages, current calendar/target hints, next-load instructions and escaped database text. |
| frontend/app.js | Trusted routing, snapshot reads, form handling, refresh/polling and user actions. |
| frontend/simulation.js | Sequential requests for real backend simulation steps; no fabricated readings, doses or completion. |
| frontend/tests/index.html, fixture.js, integration.js, language.js | Explicitly invoked isolated browser/SQL and bilingual checks; never loaded by the application. |
| scripts/serve-frontend.ps1 | Windows-only built-in development server; normal mode serves frontend files on loopback, test mode also serves a fixed SQL-fixture allowlist. |

[Feature traceability](Feature-traceability-matrix.md) preserves the original page/action inventory and maps replacements, gaps and test evidence. [Frontend testing](Frontend-testing-guide.md) provides exact commands, actual results and the manual multi-account sequence.

The later [Arabic/English completion report](Language-support.md) covers all four personas and login, with per-tab preference, RTL, localized validation/reporting and preservation of entered text. It supersedes Phase 8's initial partial Executor-only language coverage.

## Authentication and isolation

The supplied project URL and publishable key are public browser configuration. No service/secret key, database password or user password is embedded. Passwords are passed only to the official signInWithPassword API and cleared from the login form; they are not logged or saved by application code. Browser password-manager behavior is the user's own choice.

The official SDK persists access/refresh sessions in sessionStorage with a randomly generated per-tab storage key. Reloading that tab restores its session; closing the tab ends its local persistence. Four **fresh** tabs can use four accounts independently without manually changing a role. Duplicating a tab can clone sessionStorage; use fresh tabs or separate browser profiles when testing independent users. No business snapshots, approval flags, generated maps or mission actuals are stored as local authority.

Restoration uses getSession followed by server-verified getUser, then nabta_context. The profile from PostgreSQL supplies identity, activity, role, farm and permissions. Names/roles are not inferred from email addresses or persona constants. Missing/inactive profiles and expired sessions lose their cached role pages. Auth-event callbacks defer work with setTimeout; no Supabase operation is awaited under the Auth callback lock. Logout uses scope local and removes business data from the UI, without signing out other test tabs.

## Pages and operations

| Persona | Integrated pages |
| --- | --- |
| Owner | Home with live workload, scan requests/decisions and budget hand-offs; Farm with stored layout, permitted onboarding and explicit block/zone creation; Budget with plan history/approvals/reasons; Payback with server projections, actual contracts/assignments and payment history; Report with persisted planned/actual results. Fleet/maintenance appear on Farm. |
| Manager | Home workload; Crops with active/historical plantings, reference dates, calendar-derived stages and configured targets; Map with stored nutrient readings and follow-up comparisons; Review with approvals/return reasons/history; Report. |
| Operator | Scan scheduling, approval/readiness/history and deterministic scan steps; Map with stored values, held stages, product/zone/rate proposals and explicit draft creation; Plan with item editing/removal/submission/revision and mission creation; Run with assignments/preparation, start/step/pause/resume/fault/end/cancel controls; Report and follow-up/touch-up flows. |
| Executor | Today with assigned task queues, preparation/readiness and recorded history; Tank with the next contiguous product/tank run, actual capacity/remaining work, safe loading/refill and load history; Help with assigned alerts, notes/correction confirmation and explicit Operator resumption. English/Arabic navigation and RTL remain available. |

All 34 command actions are connected through nabta_command. All 16 read resources are used by the appropriate role, plus nabta_context and Owner-only nabta_payback. UI guards improve usability; PostgreSQL remains the authorization/validation boundary. Existing valid plans are selected from server lists, and payloads contain the documented action fields, not caller role/farm overrides.

Executor scan-task history needs an authorized Data API read because no scan-detail RPC exposes checklists to Executors. api.tasks selects only task_id, farm_id, scan_id, mission_id, assigned_to, task_type, task_description, sequence_no, status, task_phase, is_required, completed_at, completed_by and created_at from task_checklist; it filters farm and assigned user, sorts by task_id and limits to 300. RLS still enforces assignments. There are no direct client writes or select('*') calls.

## Transactions, retries and synchronization

Each new logical command gets crypto.randomUUID (or crypto.getRandomValues fallback). Before sending, the API layer stores its actor, farm, action, UUID and canonical payload in a **per-actor, per-tab sessionStorage request journal**. This is a retry receipt, not business state or proof of success. Identical in-flight calls share a promise; different concurrent calls are rejected rather than silently reported successful. Forms disable during requests.

Transient/ambiguous failures get one automatic retry with the identical UUID/payload. If still uncertain, a visible Retry banner remains after reload. Other writes are blocked until it is resolved. Retry always sends the original payload; the backend receipt prevents duplicate scan readings, loads or application events. Known transaction rejections clear the journal so corrected inputs use a new UUID. Account changes cannot replay another actor's pending request. Successful onboarding can replay after its profile becomes bound to the new farm.

Bulk suggested additions and draft clearing are **sequential individual commands**, not a new atomic batch endpoint. The confirmation says so; failures stop the batch, and refresh reveals completed changes. Revisions intentionally start as empty drafts, preserving predecessor records. No local success flag advances a workflow.

Every successful command is followed by authoritative reads. Refresh is always available without another login. Controlled 15-second polling revalidates context and reloads visible records while the tab is visible and no form/request/automatic simulation is active. Form values survive ordinary rerenders; explicit successful submissions reset to stored values. Connection failure shows the last successful snapshot and disables writes until refresh succeeds. History selectors and pending-request/task queues expose hand-offs between accounts.

## Simulation and reporting

Launch/start/step/fault operations call the backend. An optional 1.8-second sequential loop requests one step at a time and reads persisted progress; it stops on pause, completion, errors, selection changes, logout or page exit. Stopping the loop stops requesting ticks; the separate Pause command changes the stored mission status. Reload never invents progress or automatically resumes simulation. Return to Scan/Run and choose the existing record to continue.

Tank instructions derive the **next contiguous** product run from ordered approved items and actual event/load rows, including N/K/N. Displayed additional-load limits are bounded by remaining work and the assigned robot capacity; SQL validates again. Alerts are resolved by the assigned Executor with a note/confirmation, then explicitly resumed by the Operator.

Quantities, price/area snapshots, completion and comparisons come from read RPCs. Frontend calendar/rate suggestions are clearly proposed inputs and are revalidated by SQL. Reports never turn unfinished work or a financial projection into realized savings; actual_recorded_savings_egp remains unestablished without a control baseline. Clipboard export contains only the fetched report and reports browser refusal honestly.

## Exact gaps and proposed future additions

| Gap | Current behavior / future reviewed additive work |
| --- | --- |
| Editing farm metadata or existing layout | Display stored values and explicitly create new blocks/zones only. A future migration could add Owner-only update_farm/update_block/update_zone command actions with the same farm checks, locks, area/history constraints and idempotency. Do not rewrite deployed migrations. |
| Staff onboarding/invitations/transfers | Trusted administrative provisioning remains outside the browser. A future reviewed invitation flow needs server-side administrative Auth access and controlled role assignment, never a privileged browser key. |
| Automatic splitting, GPS editing and geographic topology | No fake six-block layout is saved. Actual stored blocks/zones are shown; optional boundary editing/geometry validation needs a reviewed endpoint and specification. |
| Cleanup tasks and certification | Complete actual supplied tasks and show training_status. Existing create_mission generates preparation tasks, not a new post-operation cleanup task or certification score. A future additive workflow change could generate a mandatory post_operation cleanup task and a separately authorized training/certification workflow. |
| Support call/ticketing | The old fictional hotline/success toast is removed. No verified contact or support endpoint was supplied; Help states this clearly. Configure a real contact or add an assigned support-ticket endpoint later. |
| Automatic scheduled scans | Scheduling records an approved/prepared request; an explicit Operator launch is still required. A later trusted scheduler would need its own reviewed authorization and operational policy. |
| Billing, pilot credits, ownership transfer | Read records and labelled projections only; no payment/refund/credit processing is implied. |
| Real hardware/agronomy and achieved savings | Remain outside scope; normalized readings and assumptions are labelled, with no fabricated realized ROI. |
| Long history and large IDs | Read lists expose the backend's latest 100 records and tasks latest 300. Further pagination needs scoped Data API keyset reads or a reviewed paginated RPC. Current demonstration IDs are safely within JavaScript's integer range; full-range BIGINT JSON should use a reviewed lossless/text-ID transport before large-scale use. |
| Original-language database text | All interface pages now support Arabic/English and RTL. Known generated instructions/statuses are mapped; user-entered and historical free text remains in its recorded language. See [Language support](Language-support.md) for exact coverage and exceptions. |

No backend gap in the required scan → approvals → application → report workflow was bypassed. Edge cancellation/reassignment cases continue to obey existing SQL; history cannot be unlocked by the browser.

## Professor/deployment preparation

Do not deploy yet. A subsequent deployment phase should publish only frontend application assets over HTTPS, configure Auth site/redirect URLs and security headers, verify the pinned SDK/license and exclude test assets/SQL fixtures. Provide demonstration passwords privately, not in public documentation. Verify actual Auth/REST and the complete authorized workflow before sharing the URL.

An authenticated **API explorer** can allowlist nabta_context, role-permitted nabta_read resources and Owner-only nabta_payback, display sanitized errors and redact tokens. Keep mutating commands in their checked workflow forms. It must not accept arbitrary SQL, role overrides or privileged credentials.

A **read-only database explorer** can use authenticated, explicit-column Data API projections with existing RLS, pagination and the same financial/assignment boundaries. Column-restricted tables cannot use select('*'). Do not expose auth, nabta_private, request receipts, administrator dashboards, database credentials or an unrestricted SQL console. Cross-farm and Executor-denial tests are prerequisites. These explorers and the public URL are subsequent deliverables, not falsely reported as deployed here.

A read-only explorer interface does not reduce the underlying signed-in account's existing command privileges. If the professor needs credentials that are technically incapable of writes, add a separately reviewed viewer role/profile policy and RPC grants in a future additive migration, then test that role's write denials. Never distribute a privileged credential to implement the explorer.

## Completion report

1. **Work completed:** the preserved vanilla UI now connects trusted sessions, scoped snapshots, transactional commands, polling, persistent backend simulation and reports. Hosted credentials were not used by the agent.
2. **Files:** the responsibility table above lists application, vendor, test and server files. README, Frontend-integration, Frontend-testing-guide, Feature-traceability-matrix, Testing-guide, API-documentation, Backend-architecture, Backend-setup-guide, Backend-validation-results and Database-documentation describe the final implementation and evidence. Supabase-setup-guide and Database-validation-results now explicitly mark their Phase 4 instructions/results as historical.
3. **Authentication:** official SDK password sign-in, verified restoration, refresh and local sign-out; role/farm identity comes from nabta_context. No persona switcher or embedded password.
4. **Pages:** Owner 5, Manager 5, Operator 5 and Executor 3 tabs, detailed above; all 18 were loaded in local checks.
5. **Backend:** all four public RPCs, all 34 command kinds and all 16 read resources connected; explicit-column RLS-protected Executor task history supplements the RPCs.
6. **Prototype removal:** fabricated metrics/readings/approval flags, local mission completion, role switching, fake support calls and destructive reset controls replaced or removed with traceable reasons.
7. **Unsupported features:** exact gaps and reviewed additive proposals are listed above. Existing deployed SQL remains unchanged.
8. **Executed tests:** the original Phase 8 run passed 71 local browser/SQL assertions; the later bilingual regression passed **128**, covering all 34 command kinds and all 18 tabs in both languages, plus 36 separate mobile view checks. Official SDK startup, independent fresh-tab preferences and desktop/mobile visuals also passed. The Auth double does not prove real JWT/HTTP behavior. See [evidence](Frontend-testing-guide.md#arabicenglish-extension).
9. **Manual tests remaining:** real Auth/API runner, hosted multi-account workflow, native concurrency and real-device coverage. Owner-reported SQL results are preserved separately.
10. **Run locally:** from the repository root, execute `powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\serve-frontend.ps1` and open http://localhost:8000/.
11. **End-to-end sequence:** follow the complete 19-step [manual walkthrough](Frontend-testing-guide.md#manual-end-to-end-live-walkthrough), including return/revision, alert/refill, partial completion and follow-up.
12. **Deployment remaining:** public HTTPS hosting, Auth URL/header configuration, private credential delivery, actual live validation and the reviewed read-only explorer implementation above. No Vercel deployment, commit or push was performed.

Final local static checks passed: SHA-256 comparison of all **10 protected non-frontend files** (three migrations, four SQL test/preflight files, two seeds and the live API runner); Windows PowerShell 5.1 syntax for both scripts; local Markdown file links; whitespace checks; preservation of the original CSS before extensions; exact command-to-role agreement with the SQL action specification; and all 16 distinct read resources. Development-server GET/HEAD succeeded, POST was denied, normal-mode SQL fixtures/traversal were denied, and a missing asset returned 404. `git diff --check` passed. None of these checks contacts the hosted database.

Official references: [Supabase browser installation](https://supabase.com/docs/reference/javascript/installing), [session retrieval](https://supabase.com/docs/reference/javascript/auth-getsession), [Auth callback deadlock guidance](https://supabase.com/kb/troubleshooting/why-is-my-supabase-api-call-not-returning-PGzXw0), [local sign-out](https://supabase.com/docs/reference/javascript/auth-signout).
