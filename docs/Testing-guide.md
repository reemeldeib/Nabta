# Testing guide

## Scope

Validate the browser demo in a current Chrome or Edge browser. No frontend authentication/API integration is active. No test dependencies are required by the application.

Phase 4 adds separate database checks in `supabase/tests/schema_validation.sql`. Run them after reviewing/applying the migration and independent seed in an isolated administrative environment. Operational cases explicitly skip until the authenticated seed exists. The script rolls back fixtures. See [Database validation results](Database-validation-results.md) for executed local PostgreSQL/WASM checks and limitations, and [Supabase setup guide](Supabase-setup-guide.md) for later manual execution. The browser regression results below are prior-phase evidence; Phase 4 did not rerun or modify the frontend.

## Manual regression walkthrough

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
