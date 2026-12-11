# Nabta — Frontend testing and manual workflow

## Running the application

From the repository root on Windows, no Node.js, Python, package installation or build step is required:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\serve-frontend.ps1
```

Open **http://localhost:8000/** in a current Chrome or Edge browser. Stop the development server with Ctrl+C. From any directory on this workstation:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "C:\Users\reemw\Desktop\Nabta\scripts\serve-frontend.ps1"
```

Do not open index.html as a file:// URL. Localhost supplies a consistent origin, session storage and secure-context browser APIs. The server binds loopback only; it is not a public deployment, database proxy or production server. Internet is required for hosted Supabase and optional Google Fonts; the official Supabase SDK is vendored locally.

Sign in with the existing account's real password, entered only in the UI. Demo email addresses: owner@nabta.example, manager@nabta.example, operator@nabta.example, executor@nabta.example. The app does not supply/save passwords or permit role selection. Open four **fresh** tabs (or separate browser profiles), one per account; do not duplicate a signed-in tab when trying to isolate accounts. Each tab has its own SDK session-storage key and shows its verified identity.

## Evidence categories

| Evidence | Status / meaning |
| --- | --- |
| Hosted SQL suites | Owner reported 502 authorization PASS, 78 workflow PASS + one expected onboarding SKIP, 524 authorization regression PASS, zero reported failures. These are SQL-role/JWT-claim tests. |
| scripts/test-live-api.ps1 | Prepared previously; no actual live Auth/REST results have been supplied or executed by the agent. Its earlier offline script checks are recorded in Backend-validation-results.md. |
| Actual SDK startup | Local browser loaded the pinned official client and real login page with empty session storage. This is not a successful hosted login test. |
| Isolated browser/SQL suite | Latest regression: 141 PASS; all 34 command kinds exercised, including bilingual occupied-drone approval recovery. Auth is a test double; all workflow SQL is real local PostgreSQL. See evidence below. |
| Live frontend workflow | Requires the project owner's manual execution with real accounts. NOT executed automatically. |

Do not combine these categories or present an offline Auth double as real JWT/signature/HTTP validation. No hosted business records were created/updated by the agent in this phase.

## Isolated automated checks

Start the development server in explicit test mode:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\serve-frontend.ps1 -Port 8001 -Tests
```

Open **http://localhost:8001/tests/index.html** and click **Run isolated checks**. The optional PGlite 0.3.14 test runtime loads from its public CDN; a network failure is an error, never a PASS. If you already have that package extracted locally, it can run from that folder:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\serve-frontend.ps1 -Port 8001 -Tests -PGlitePath "C:\path\to\pglite-package"
```

Normal server mode does not expose SQL fixtures. -Tests serves only five named migration/seed files under /__fixtures/; it never executes SQL on the server. The browser initializes a disposable PostgreSQL/WASM database with btree_gist, runs all three unchanged migrations and both seeds, and substitutes synthetic Auth accounts **in memory only**. A fifth local stand-in tests trusted Owner onboarding; no real Auth user is created. The production frontend is embedded without its real SDK transport and uses a test Auth/RPC adapter. RPCs execute the actual functions under authenticated SQL role and per-user claims. There is no hosted project request or credential in the fixture.

The runner covers:

- Invalid credentials, show/hide password, four trusted dashboards, restoration, Arabic/RTL, logout, inactive/expired profiles and trusted role changes.
- Login and all 18 tabs in both languages; no Auth/RPC/table requests caused by switching, preserved forms/password visibility, per-tab preferences, localized validation/units/statuses and original database text.
- API single-flight behavior: identical in-flight requests deduplicate, different concurrent operations do not silently succeed.
- Scan approval/preparation/readiness, real stored readings, automatic backend steps and reload recovery.
- Two pending requests for one drone: Home/Budget identify the blocking active scan in both languages, stale approval returns a specific conflict without saving approval fields, the Operator can open the active scan, reload prioritizes running work, and completing it enables the waiting approval to reach preparing.
- Duplicate submission and two lost responses, including persisted request replay after reload and onboarding replay after farm binding.
- Draft creation/rate edit/removal, invalid numeric input, Manager revision, historical predecessor preservation, budget approval/rejection and unauthorized injected controls.
- Mission assignment/preparation/loading, N/K/N product order, safe refills, pauses, alerts/corrections, explicit resumption, full/partial results and automatic step recovery.
- Accurate report actuals, unperformed quantities, honest clipboard errors, follow-up comparisons and touch-up lineage.
- Owner registration/layout, scan rejection, empty unstarted mission cancellation and explicit partial-plan closure.
- All 34 command kinds exercised via UI and real isolated SQL. Assertions include repeated checks across multiple journeys; they are not all independent scenarios.

Closing/reloading the runner discards its database. Source migrations/seeds are not modified. Test-mode results are available in the page and window.NabtaTestResults; they contain no real passwords/tokens. Do not publish test assets or enable test fixture routes in the deployment phase.

## Optional read-only live API prerequisite

Before a mutating live walkthrough, the project owner can manually run:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\test-live-api.ps1
```

It prompts privately and tests real sign-in, authorized/denied reads, refresh and local sign-out without business-data mutations. Record its actual sanitized summary separately. A successful SQL suite or offline frontend run does not establish that this script passed.

## Manual end-to-end live walkthrough

These actions intentionally create/update hosted demonstration business records **only when the project owner performs them**. Use the isolated runner instead if you do not want those persistent changes. Do not rerun migrations/seeds or reset existing records. Use a descriptive new season/operation label and note the new scan/plan/mission IDs shown in history selectors.

1. **All four accounts:** sign in in fresh tabs. Confirm the displayed identity and role. Owner should have Home/Farm/Budget/Payback/Report; Manager Home/Crops/Map/Review/Report; Operator Scan/Map/Plan/Run/Report; Executor Today/Tank/Help. Try a wrong password separately and verify feedback.
2. **Manager → Crops:** review actual planting history and current stage targets. For a deliberately prepared test block, end its active planting only if intended, then insert a new season/crop/reference date. Six weeks before today's Cairo date puts Tomatoes in flowering with the current demo configuration. Other dates/crops may hold application. Do not rewrite unrelated historical rows.
3. **Operator → Scan → Schedule a scan:** choose an authorized drone, active Executor and a future local time; choose initial/routine as appropriate. Submit once. Note the new scan ID and pending_approval status.
4. **Owner → Home or Budget:** refresh. Approve that exact scan, or reject a separate test request with a reason. It should become preparing, not automatically ready. If the drone already has a preparing, ready or in-progress scan, approval is disabled with the blocking scan ID and status. The assigned Executor must finish its preparation and mark it ready; the Operator opens that active scan, launches it and completes its steps. Refresh the Owner account afterwards and approve the waiting request. Future scan requests may share a drone, but only one can prepare or run at a time.
5. **Executor → Today:** refresh and open the new task queue/scan ID. Confirm each actual preparation task. Ready must remain disabled until required tasks are completed. Mark Drone ready. Refresh after each hand-off if needed.
6. **Operator → Scan:** refresh/select the new scan. Launch, then request individual steps or automatic steps. Readings and progress must be stored. Reload after one step: return to Scan/select the same ID and confirm coverage remains, then explicitly continue; reload must not invent readings or restart the simulation.
7. **Operator → Map:** select that completed scan and create an empty draft. Choose a low zone/product, inspect its actual stage/target, and submit a proposed valid kg/feddan rate/tank. Repeat as needed. A convenient controlled fixture uses allowed Tomato zones B1/B2/B3 with N/K/N at rates within current limits, if the Manager deliberately prepared that block. Use actual visible IDs, not assumed numeric IDs.
8. **Operator → Plan:** review server-generated quantities, historical snapshots and costs. Edit/remove only draft items. Invalid numeric input must block submission; crop/limit conflicts must be explained or rejected by SQL. Send for Manager review.
9. **Manager → Review:** refresh and open the exact pending plan. Test return-with-reason, then **Operator → Plan → Create revised draft**. Confirm the predecessor/reason remains and the successor starts empty; re-add intended items. Submit the successor. Manager approves it for Owner review; Manager cannot approve its budget.
10. **Owner → Budget:** refresh/open the correct revision. Review the stored estimate and approve its budget (or test a separate rejection/revision). Approval becomes visible to Operator after refresh.
11. **Operator → Plan:** select approved plan and create a robot mission for a valid robot/Executor. On Run select the mission and assign the intended unassigned item checkboxes in stored order. Keep track of its ID. No mission should run without approval.
12. **Executor → Today/Tank:** select the mission. Confirm required robot preparation. Tank shows the next contiguous product run, exact tank, remaining work and capacity-bounded maximum. Enter the quantity actually loaded and confirm safety. Do not preload both N runs across the K switch. Mark Robot ready only after preparation and recorded loading.
13. **Operator → Run:** refresh/select mission and start it. Request one step. Reload and select the same mission; actual mass and progress must remain unchanged until another step is requested. Start automatic steps if desired; these only call the backend.
14. **Operator → Run:** while running, simulate a nozzle/battery/other fault. The mission must pause with a stored alert. **Executor → Help:** refresh/select the same mission, enter a correction note and confirmation. For low_tank, load the matching next product on Tank first. Correction must not silently restart the mission.
15. **Operator → Run:** refresh and explicitly Resume after all alerts are resolved. Continue steps/refills until completed, or explicitly End now to test a partial outcome. The backend must reject full completion without full actual quantities. Pause/cancel/finish controls preserve history. If unassigned work remains, finish active missions first, then use Plan → Close remaining plan as partial when appropriate.
16. **Owner/Manager/Operator → Report:** select the exact plan. Compare planned/actual kg, completion, distinct planned zones and snapshot-valued costs with the mission events. Partial work must retain unapplied mass; realized savings must remain unestablished. Test CSV copy only where browser permission permits; refusal must not claim success.
17. **Operator → Scan → Schedule follow-up:** choose the finished full/partial mission. Its source plan determines the parent scan. Repeat Owner approval, Executor preparation, launch and steps. On Map choose the completed follow-up and compare recorded before/after readings. A partial dose can produce remaining-deficiency recommendations; create an empty touch-up draft from its recorded predecessor and obtain new approvals before application.
18. **Owner → Payback/Farm:** switch lease models/update assumptions and verify values come from the backend, labelled projections. Inspect actual contracts, assignment rates, payments, fleet and maintenance. These are not charge/refund controls.
19. **Session/error checks:** refresh one account after another account's decision without logging in again. Try an offline read and confirm stale/error feedback and disabled writes. If a command result is uncertain, restore the connection and use Retry; do not repeat it as a new action. Logout one tab; others should remain independently signed in. Inactivity/missing-profile tests require separately authorized administration or the isolated runner, not arbitrary live account changes.

## Additional manual limits and deployment checks

Actual hosted sign-in/refresh/sign-out, token expiry, password-manager behavior, clipboard permissions, slow/offline HTTP, background tabs, multiple real browser profiles, mobile Safari and native concurrent database sessions remain manual checks. Do not infer JWT verification from the test Auth adapter. Long-history pagination, machine translation of historical free text, calibrated agronomy and real hardware are not claimed complete. Original database text is intentionally preserved; see [Language support](Language-support.md).

Before a professor-facing deployment: publish the static application over HTTPS; configure Supabase Auth site/redirect URLs; exclude test fixtures; verify public/private schema exposure and response headers; provide demo credentials privately; run the real multi-account walkthrough and record actual results. The API/database explorer designs and remaining gaps are described in [Frontend integration](Frontend-integration.md#professordeployment-preparation).

## Completion evidence

Executed locally on **11 December 2026**:

| Check | Actual result / scope |
| --- | --- |
| Original Phase 8 browser/SQL run | **71 PASS, zero failures; all 34 command kinds** executed through the production UI against PostgreSQL 17.5/WASM (PGlite 0.3.14). All 18 role tabs loaded authorized snapshots. Authentication was simulated, not hosted Supabase Auth. The later bilingual run is recorded below. |
| Final payback control check | All three range sliders rendered; changed assumptions returned the expected server projection of EGP 2,100,000, without a business-data command or UI error. This targeted check followed the last slider-only change. |
| Official SDK startup | Vendored Supabase JS 2.120.0 loaded with an empty session and rendered the real login page at 1440px desktop and 390px mobile widths. No horizontal overflow. Two fresh tabs had distinct SDK storage keys. Hosted project requests were blocked during these private previews. |
| Visual review | Inspected login and isolated-SQL Owner dashboard at desktop/mobile sizes. Original branding, phone shell and tab icons retained. This does not establish real-device or mobile Safari coverage. |

The reproducible runner is in frontend/tests; its result is available as window.NabtaTestResults. The agent's private run logs/screenshots are local temporary artifacts, not hosted evidence. Source protection and final static checks are listed in [Frontend integration](Frontend-integration.md#completion-report).

The owner's **502 / 78 + expected SKIP / 524** hosted SQL results remain a separate evidence category. Real Auth/API tests, the live multi-account workflow and public deployment remain **unexecuted by the agent**.

## Arabic/English extension

Executed locally on **11 December 2026**, following the language implementation:

| Check | Actual result |
| --- | --- |
| Expanded browser/SQL regression | **128 PASS, zero assertion failures in the final completed run; all 34 command kinds.** Includes the existing complete/partial/follow-up workflow and authorization tests, plus bilingual checks. |
| All dashboard tabs | **18 tabs × 2 languages = 36 PASS** within that suite. Each checks heading, root/workspace direction, unchanged form values and selected IDs, unchanged session identity, no new command, and unchanged Auth/RPC/table request counters during the switch. |
| Login and state | Arabic sign-in with the Auth double; login input/password/show-hide preservation; required/email/numeric validation; preference and session reload; locale formatting; known/unknown codes and original database text PASS. |
| Operational behavior | Arabic Owner approvals, Manager return/revision reason, Executor loading and Operator simulation step succeeded against real isolated SQL. Pending-request replay and automatic scan progress survived language changes. |
| Final responsive checks | **36 additional local view checks PASS at 390px**, revisiting all 18 tabs in both languages after the final responsive CSS adjustment. No page/content/tab horizontal overflow or switch-triggered API request. These checks are separate from the 128 suite assertions. |
| Official SDK login preview | Empty-session Supabase JS 2.120.0 startup at 1440px and 390px, Arabic RTL/no horizontal overflow, independent preferences in two fresh top-level tabs and preference reload PASS. Hosted project traffic was blocked. No real hosted login was attempted. |
| Visual inspection | Arabic login and isolated-SQL Owner dashboard reviewed at desktop/mobile sizes; original green/gold identity retained. |
| Dictionary audit | All statically referenced renderer keys and runtime interface/message keys covered; **zero missing keys**. Dictionary: 489 entries and 114 code labels. |

The final workflow run used a private headless Chrome with background timer/render throttling disabled. Earlier preview runs were interrupted by host offline notifications/background timeouts; their partial results are not counted as completed successes. The isolated Auth/transport fixture ignores trusted host offline notifications and injects its network-failure cases explicitly. Production offline handling is unchanged.

To reproduce the automated checks, use the same `-Tests` server and **Run isolated checks** button above; keep the runner tab in the foreground. To check responsive presentation, use 390px device emulation and visit each tab in both languages. Review the [language completion report](Language-support.md) for intentionally original-language content and browser-owned controls.

Final source checks confirmed that every file under supabase/, both PowerShell scripts, the API/Auth/client/simulation modules and vendored SDK/license match the pre-language-extension SHA-256 snapshot. Local documentation links and whitespace checks passed. No schema, function, RLS policy, privileged credential, commit, push or deployment was introduced.

### Language-button placement adjustment

The control now appears only inside the mobile application's header, beside the profile icon, and inside the login/access header. Its caption is the other language: عربي in English and EN in Arabic. The original compact Executor styling is shared across all personas; RTL mirrors the order.

Executed **114 focused local placement checks**: 18 tabs × 2 languages × 3 viewport widths, plus login × 2 languages × 3 widths (320, 390 and 1440px). All passed: one internal button, correct caption and mirrored order, profile adjacency, containment, no title/icon overlap or horizontal overflow, preserved forms/session, and no switch-triggered Auth/RPC/table calls. Login language preference survived reload; the run issued zero business commands. English/Arabic mobile screenshots were inspected. Tests used the existing isolated SQL fixture and Auth double; no hosted requests were made. The prior 128-assertion workflow results above remain historical evidence, not a new execution for this styling change.
