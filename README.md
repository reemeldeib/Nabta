# Nabta

Nabta is a vanilla JavaScript precision-agriculture application connected to Supabase Authentication, PostgreSQL RPCs and farm/role/assignment authorization. The original green/gold UI, phone presentation, tabs, cards and nutrient maps are retained. Hardware is simulated by the backend; operational records are persistent.

The project owner reports both Phase 6 migrations deployed successfully: **502 authorization PASS; 78 workflow PASS + one expected onboarding SKIP; 524 final authorization PASS**. These are reported SQL results. The agent has executed isolated local frontend/SQL tests, not hosted sign-in or live business-data mutations. The live API PowerShell script still has no recorded hosted result.

## Run locally on Windows

From this repository root:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\serve-frontend.ps1
```

Open **http://localhost:8000/**. No Node.js, Python, package manager or build step is required. Use a current Chrome/Edge browser and localhost/HTTPS, not file://. Supabase needs internet access; the official SDK is vendored and system fonts work if Google Fonts is unavailable. Ctrl+C stops the loopback development server.

Sign in with the existing account's actual password: owner@nabta.example, manager@nabta.example, operator@nabta.example or executor@nabta.example. Passwords are not supplied in the repository. Open fresh tabs or separate browser profiles for four independent users. Reload restores that tab's SDK session and retrieves its trusted profile and persisted records; it never changes your role from a persona button.

The public project URL and publishable key are centralized in frontend/supabase-client.js. No service-role/secret key or administrative credential is present.

The three interfaces are **[/](http://localhost:8000/)** (application), **[/backend/](http://localhost:8000/backend/)** (API explorer) and **[/database/](http://localhost:8000/database/)** (database explorer). Restart any previously running local server to load the new routes. The explorers share the existing per-tab sign-in and language preference when navigating in the same tab. Documentation is public; actual reads require an active provisioned account. Mutation commands are documented but cannot execute inside the explorers. Existing accounts retain their normal application permissions.

Use the compact **عربي / EN** button inside the phone's page header, beside the profile icon, or in the login header. Arabic mirrors the workspace and localizes controls, messages, units and reports. Each tab remembers its language after refresh; switching preserves forms and sessions and sends no database request. Saved names/notes retain their original text. See the [language completion report](docs/Language-support.md).

## Integrated workflow

- Owner: stored farm/layout, permitted onboarding, scan and budget approvals/rejections, histories, contracts/payments/fleet/maintenance, server payback projections and reports.
- Manager: planting history/reference dates, configured stages/targets, maps, review/return/revision decisions and reports.
- Operator: scan scheduling/approval tracking, persistent simulated readings, draft/revised/touch-up plans, item editing, approved mission assignment, execution/refills/alerts and actual reports.
- Executor: assigned preparation/readiness, ordered product/tank instructions, safe load/refill confirmation, correction notes and task history, with protected finance excluded.

The four public RPCs are nabta_context, nabta_command, nabta_read and nabta_payback. All 34 command kinds and 16 read resources are connected. An explicit-column RLS-protected Data API query retrieves Executor task history. Commands have UUID replay protection and duplicate-submit guards; uncertain outcomes retain their original request for Retry. Refresh and controlled polling synchronize accounts. Automatic simulation controls request backend steps, never fabricate data.

## Tests and documentation

For explorer checks, start the same test server and open `/tests/explorers.html`. The explorer suite uses actual isolated PostgreSQL with a synthetic Auth/HTTP adapter, not mock production responses. See the [completion report and executed test evidence](docs/Explorer-completion-report.md).

Prepare a curated static deployment with `node scripts/build-explorers.cjs`. `vercel.json` selects its `dist` output; no packages, SQL execution or privileged credentials are required by the build. See the [Vercel guide](docs/Vercel-deployment-guide.md), [Backend explorer](docs/Backend-explorer.md), [Database explorer](docs/Database-explorer.md) and [professor access guide](docs/Professor-access-guide.md). No new SQL migration or reviewer account is introduced.

Start the isolated browser tests:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\serve-frontend.ps1 -Port 8001 -Tests
```

Open http://localhost:8001/tests/index.html and click **Run isolated checks**. The optional PGlite test runtime loads from its public CDN, or use -PGlitePath for an extracted local package. The runner creates a disposable local database from the unchanged SQL files and uses synthetic Auth accounts; it does not contact the hosted project. **Latest run: 141 assertions PASS across all 34 command kinds, including all 18 tabs in both languages and occupied-drone approval recovery.** This is separate from real Supabase Auth/REST verification.

The project owner can separately run the prepared read-only-business live API checks:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\test-live-api.ps1
```

No live API success is assumed. See:

- [Frontend integration, architecture, files, gaps and deployment plan](docs/Frontend-integration.md)
- [Actual frontend test evidence and complete manual multi-account walkthrough](docs/Frontend-testing-guide.md)
- [Original feature inventory and integration/test traceability](docs/Feature-traceability-matrix.md)
- [Testing guide and historical evidence](docs/Testing-guide.md)
- [Backend API contract](docs/API-documentation.md), [authorization matrix](docs/Authorization-matrix.md), [backend architecture](docs/Backend-architecture.md)
- [SQL validation evidence](docs/Backend-validation-results.md), [database documentation](docs/Database-documentation.md), [ERD](docs/Updated-ERD.md)

## Repository layout

```text
frontend/
  index.html, styles.css    Existing visual shell and extended states
  supabase-client.js       Public config and official SDK initialization
  i18n.js                  Shared English/Arabic dictionary and locale formatting
  auth.js, api.js           Sessions, trusted RPC service and request receipts
  app.js, views.js          Dashboard controller and render-only pages
  simulation.js             Authenticated backend step scheduling
  vendor/                   Pinned Supabase SDK and MIT license
  tests/                    Explicit isolated browser/PostgreSQL fixture runner
scripts/
  serve-frontend.ps1         Loopback development/test server
  test-live-api.ps1          Manually invoked live Auth/read-only RPC checks
supabase/
  migrations/               Existing deployed schema/authorization/workflows
  seed*.sql                 Existing demonstration seeds, preserved
  tests/                    Existing SQL suites and historical baseline
  functions/                Reserved for future reviewed server functions
```

## Deployment status

No Vercel/public deployment, backend reset, Auth recreation, commit or push was performed. Do not rerun already applied migrations or seeds. The original schema_validation.sql remains historical Phase 4 evidence; use the current authorization/workflow suites for Phase 6.

The authenticated read-only API/database explorers and curated HTTPS deployment configuration are implemented. Hosted signed-in explorer checks and Vercel publication still require manual verification; two anonymous hosted read probes returned HTTP 401/SQLSTATE 42501, without changing data. Follow the deployment and professor guides above. Real hardware, calibrated agronomy, billing, invitations and a realized-savings baseline remain outside this phase.
