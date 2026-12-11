# Testing guide

## Scope

Phase 8 connects the vanilla frontend to real Supabase Auth and the reviewed backend. Use [Frontend testing guide](Frontend-testing-guide.md) for local startup, isolated browser/SQL results and the complete manual multi-account walkthrough. [Frontend integration](Frontend-integration.md) documents architecture, gaps and deployment preparation. Historical browser-prototype walkthroughs below predate authentication and are not instructions for the current application.

The [language completion report](Language-support.md) documents Arabic/English coverage for login and all 18 tabs, state-preserving switching, original database text and the executed local bilingual checks.

Phase 4 adds separate database checks in `supabase/tests/schema_validation.sql`. Run them after reviewing/applying the migration and independent seed in an isolated administrative environment. Operational cases explicitly skip until the authenticated seed exists. The script rolls back fixtures. See [Database validation results](Database-validation-results.md) for executed local PostgreSQL/WASM checks and limitations, and [Supabase setup guide](Supabase-setup-guide.md) for later manual execution. The browser regression results below are prior-phase evidence; Phase 4 did not rerun or modify the frontend.

## Phase 6 backend validation

The project owner reports both Phase 6 migrations successfully executed on hosted Supabase: initial authorization **502 PASS**, workflow **78 PASS and one expected onboarding SKIP**, final authorization **524 PASS**, with no reported failures. These are owner-reported live SQL results, not agent-executed API tests. Do not rerun the migrations. The SQL suites use transaction/rollback fixtures and existing profiles; their role/JWT simulation does not verify Auth login or REST transport. See [Backend validation results](Backend-validation-results.md) for separate local and reported hosted evidence.

For historical installation/reference, the read-only [hosted preflight](../supabase/tests/hosted_preflight.sql) belongs before either Phase 6 migration; its object-collision checks will appropriately block an already installed database. The corrected suites verify the identity wrapper and maintenance isolation immediately after authorization and after workflows. Local validation used a non-superuser postgres without Auth-schema grant option and a backend without Auth-schema access.

The original schema_validation.sql is preserved unchanged as Phase 4 evidence. Do not remove its security assertions or run it as the Phase 6 acceptance suite: legitimate new read grants/policies, functions and the 52nd FK intentionally invalidate its old deny-all/51-FK assumptions. New suites explicitly test scoped access and denied writes instead.

An optional new-Owner onboarding case skips if no additional trusted Owner-without-farm profile exists. Do not invent remote Auth UUIDs to force it to pass. Native multi-session behavior and real Auth/PostgREST verification remain separate, pending tests. The frontend walkthrough/results below remain prior-phase evidence; Phase 6 does not alter or rerun frontend code.

## Manual live Auth and API validation

[scripts/test-live-api.ps1](../scripts/test-live-api.ps1) is prepared for **Windows PowerShell 5.1 or later** using built-in .NET HTTP support. No Python, Node.js, Supabase CLI, modules or package installation is required. **The agent has not run it against hosted Supabase.**

From any PowerShell directory on this workstation, run:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "C:\Users\reemw\Desktop\Nabta\scripts\test-live-api.ps1"
```

From another checkout, run the equivalent command at its root:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\test-live-api.ps1
```

ExecutionPolicy Bypass affects only this new process; the command does not change machine/user execution policy. Enter the HTTPS project root URL, then a publishable key (sb_publishable_) or legacy anon JWT key when prompted. The key is masked. The script rejects secret keys, service_role JWTs and other key types before any request. Enter each existing account's actual password in its masked prompt: owner@nabta.example, manager@nabta.example, operator@nabta.example, executor@nabta.example. Do not put credentials in command arguments, files or chat. Use an ordinary interactive console without debug tracing; the script creates no transcript or result file.

The script performs:

1. Anonymous denial checks for all four protected RPCs using only the nonprivileged API key. The command endpoint gets an unknown action that cannot write business records, even if grants regress.
2. Password sign-in through Auth; session/JWT claim sanity checks followed by server-side GET /auth/v1/user verification. Decoding claims alone is not signature verification.
3. nabta_context identity/activity/expected role checks, same-farm comparison against the Owner, and farm reads confirming the existing delta-farm-phase4 demonstration marker. Four distinct Auth identities are required; no UUIDs/farm IDs are hardcoded.
4. Permitted farm/team/catalog/scans/plans/missions/fleet reads for each persona, planning-role maintenance, and Owner-only contracts/payments. Shape/farm/projection checks include hidden Executor prices/budgets, team phones and equipment purchase costs.
5. Plan/mission/map/report/follow-up comparison/touch-up detail reads using IDs discovered from authorized lists. Missing visible history is explicitly SKIPPED; no fixture is created. Empty authorized lists are valid, while missing detail coverage is never reported PASS.
6. Exact HTTP 403 + SQLSTATE 42501 checks for unauthorized financial resources and Executor operational maps/reports/maintenance/touch-ups. A 404, missing RPC, server error, timeout or malformed response is a failure, not proof of denial. Payback must succeed only for Owner, with explicitly labelled projection fields.
7. Refresh with the same user, server verification of the refreshed token, and a second trusted-context check.
8. Session-local POST /auth/v1/logout?scope=local and rejection of the latest refresh token afterward. Other existing sessions are preserved. Access JWTs can remain valid until expiry, so immediate access-token rejection is not asserted. Failed/interrupted persona checks attempt local-session cleanup in finally blocks.

Passwords, API keys, access/refresh tokens and raw response/error bodies are never printed or written to disk. Passwords are entered as SecureString; transient plaintext/JSON and tokens necessarily exist in process memory for HTTPS requests, and references/buffers are cleared/disposed when practical. Requests enforce HTTPS, normal certificate validation, no redirects/cookies, and a 30-second timeout. Only test Auth-session lifecycle state changes; no business mutation, user creation, migration or SQL is executed.

Read the per-check results and final PASS/FAIL/SKIP table. Exit **0** means no failures among attempted checks; SKIP still means missing coverage. Exit **1** means setup, authentication, authorization, response validation or cleanup failed. Keep only the sanitized summary if recording results. Login/MFA/CAPTCHA/rate-limit failures are reported without bypass attempts; this four-account password test assumes the existing demo accounts support password sign-in.

Local verification: Windows PowerShell 5.1 syntax parsing, ten entirely mocked runner scenarios (normal flow, empty history, unexpected permission success, server errors, wrong farm, financial leak, invalid session, failed refresh revocation, secret-key and service-role-key rejection), legacy anon-key acceptance, and in-memory HTTP adapter checks. These do **not** establish live Auth/REST success. The script does not exercise permitted business writes, native concurrent requests, browser integration, or a second real farm.

Auth transport references: [Supabase Auth endpoints](https://supabase.github.io/auth/), [API-key usage](https://supabase.com/docs/guides/getting-started/api-keys), [local sign-out and JWT expiry](https://supabase.com/docs/reference/javascript/auth-signout).

## Historical prototype regression walkthrough

1. Open `frontend/index.html`. Check all four persona buttons and their tabs. Initially unavailable workflows should show waiting messages. Watch DevTools Console for errors.
2. As Mahmoud, try an empty farm name, then change name, location, size, soil and irrigation. Confirm live zone sizes and block previews. Open Payback, switch both lease options, and move all three sliders. Return to Farm and add it.
3. As Dr. Omar, open Crops. Change crops and weeks since planting/pruning; verify stages, hold flags and fertilizer targets update. Confirm the plan.
4. As Mostafa, choose a flight time and book the scan. As Ahmed, switch Arabic/English and inspect RTL. Tick all three prep items; readiness must stay disabled until complete. Mark the drone ready.
5. Launch as Mostafa. Check progress, progressive reveal and all 24 zones. Switch N/K/P; add individual and suggested zones. Check selected states, rates and the Plan tab.
6. Include a held-block zone (defaults: F2/F4 for N, D2 for K, D1 for P). Send for review; sign-off must be disabled. Send back, remove clashes and resend. Raise a rate above its limit to verify sending is disabled, then lower it.
7. Sign off as Dr. Omar, approve as Mahmoud. As Ahmed, charge, load and move the robot. Readiness must wait for all prerequisites.
8. Start as Mostafa. Use enough zones or a large farm to need multiple 2,000 kg batches. Refill as Ahmed when paused. Check loads and planned/applied amounts.
9. Repeat with the clog checkbox and at least two items. Clear the clog from Ahmed's Help. The second item intentionally finishes at 90%; verification should request a touch-up.
10. Check owner/operator reports. Fly verification, switch before/after nutrient maps, and check treated/untreated counts. Create a touch-up and repeat approval/prep/run. Book the next routine scan.
11. End another run early; check partial doses and verification. Test report copy on localhost with permission allowed and denied/unavailable.
12. Reset during scans and missions; check the farm screen returns and old timers stop. Reload and confirm state resets.
13. Check desktop/mobile stacking below 900 px, light/dark root themes, keyboard focus, executor RTL and reduced motion.

## Automated validation results

Validated on December 10, 2026 using installed Chrome 158 in headless mode:

| Check | Result |
| --- | --- |
| Original vs restructured UI | 1,123 matching DOM checkpoints; no JavaScript errors in either version |
| Screens and calculations | All 17 tabs, four personas, farm edits/escaping, crop stages, both payback models and sliders matched |
| Planning and approvals | Empty-name validation, product rate limits, held-crop rejection, send-back, clash removal and approval matched |
| Normal mission | Four items across two products; three refills; full application and follow-up confirmation matched |
| Clog and touch-up | One clog, executor Help, 90% application of the affected item, verification and a complete touch-up round matched |
| Early termination | Partial application and verification of incomplete zones matched |
| Reset | Active scans and missions stopped; the extracted version also clears the pending notification timeout |
| Unmocked browser timers | Actual `frontend/index.html` loaded from a file URL; deferred scripts and native scan/robot intervals completed a one-zone mission |
| Visual preservation | Original/restructured PNG screenshots had identical SHA-256 hashes at 1440 × 1100 and 390 × 1100 |
| Source preservation | Extracted stylesheet text exactly matched the original style block; fixtures, state, calculations, screens and renderers matched source checks |
| Credential protection | `git check-ignore` confirmed root/nested environment files, credential files, private keys and Supabase metadata are excluded; source and example files remain eligible for tracking |
| Diff hygiene | `git diff --check` passed |

The comparison harness used a temporary copy of the original HTML captured before extraction and loaded the actual extracted scripts. It dispatched DOM actions in both versions and advanced controlled scan/robot timers for deterministic comparisons. A separate smoke check used native browser timers under Chrome's virtual-time clock. Harnesses, browser profiles and screenshots were kept outside the repository in the system temporary directory; no test runner dependency was added.

Visual comparisons blocked Google Fonts in both versions to make fallback-font rendering deterministic. Live font loading, interactive clipboard permissions, keyboard/screen-reader behavior, reduced-motion preference and other browser engines were not exhaustively tested. Use the manual walkthrough for those checks. No backend or real hardware was available or introduced.

## Known prototype limitations

- State is transient; persona switching is unrestricted and unauthenticated.
- Prices, readings, rates, savings and devices are demo assumptions.
- The farm slider stops at 5,000 feddans, while payback has a large-farm branch at 6,000; that branch is unreachable through the current UI.
- Executor Arabic mode retains English secondary copy and product names.
- Phone colors, inline styles and SVG colors are not all controlled by theme variables. Google Fonts needs connectivity; `light-dark()` needs a recent browser.
- The original copy handler immediately announces success even if clipboard writing is unsupported or later rejected. Browser permissions/context affect actual copying. This behavior is preserved in this phase.
- **Reproduced simulation ordering bug:** batches are grouped by product while items execute in selection order. Selecting N/B1, K/C1, then N/B2 exhausts the grouped batches and leaves the final N item at 0% applied in both versions. Until this is fixed in a behavior-change phase, select items grouped by nutrient/product.
- **Inherited completion repaint issue:** the exhausted-batch path can finish without an immediate render, so a tab change or notification timeout is needed to display completion. The regression harness verified this path in both versions.
- **Inherited batch estimate mismatch:** Plan estimates batches from total mass, but actual batches are separated by product. For mixed-product plans its estimate can be lower than the approved checklist's batch count.

These inherited behaviors are documented rather than changed as part of the file restructuring. The only intentional reset adjustment is clearing the old notification timeout along with both simulation intervals.
