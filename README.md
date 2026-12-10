# Nabta
Precision Agriculture Management System. The project owner reports the initial database/Auth setup and both Phase 6 migrations are deployed on hosted Supabase. Reported live SQL results: 502 authorization PASS, 78 workflow PASS with one expected onboarding SKIP, and 524 final authorization PASS. The agent has not executed remote SQL or API tests. The existing frontend remains a browser-only prototype until API integration.

## Run locally

Open `frontend/index.html` in a modern browser. No installation, framework, package manager, build step or environment variables are needed. For clipboard testing, use a localhost static server and allow clipboard access; direct-file behavior varies by browser.

If Python is installed, an optional server is:

```sh
python -m http.server 8000 --directory frontend
```

Then open `http://localhost:8000`. Google Fonts requires internet access; system fonts are used when unavailable. Use a recent browser supporting the existing `light-dark()` CSS.

## Project layout

```text
Nabta/
├── frontend/
│   ├── index.html          # Existing shell and ordered script loading
│   ├── styles.css          # Original CSS and responsive rules
│   ├── app.js              # Demo state, calculations, screens and events
│   ├── auth.js             # Inactive authentication placeholder
│   ├── api.js              # Inactive data access placeholder
│   └── simulation.js       # Drone scans, robot runs, tank loads and timers
├── supabase/
│   ├── migrations/         # Initial schema plus ordered authorization/workflow migrations
│   ├── functions/          # Future Edge Functions; currently a placeholder
│   ├── tests/              # Read-only hosted preflight, authorization/workflow suites, historical baseline
│   ├── seed.sql            # Independent demo configuration; no Auth users required
│   └── seed_authenticated_demo.sql  # Later real-Auth-dependent simulated history
├── docs/
│   ├── API-documentation.md
│   ├── Database-documentation.md     # Complete SQL-derived data dictionary/rules
│   ├── Database-design-changes.md    # ERD deviations and source/calculation audit
│   ├── Database-validation-results.md
│   ├── Updated-ERD.md                # Complete implemented Mermaid ERD
│   ├── ERD-*.md                     # Four readable module views
│   ├── Supabase-setup-guide.md       # Review and manual execution instructions
│   ├── ERD-specification.md          # Original written design reference
│   ├── Nabta.pdf                     # Original 32-page project report
│   └── Testing-guide.md
├── .gitignore
└── README.md
```

## Frontend boundaries

`index.html` loads `styles.css`, then defers the classic scripts `simulation.js` and `app.js` in that order. Classic scripts keep direct-file use working without a build step. `auth.js` and `api.js` contain comments only and are not loaded yet.

`app.js` retains the original private state and all 17 persona screens. It constructs the simulation with a state getter, rendering and notification callbacks, calculation helpers, and tank capacity. The getter is essential: restarting the demo replaces the state object. The simulation owns scan and robot intervals; reset stops both and clears the UI notification timeout.

The four personas remain Mahmoud (owner), Dr. Omar (manager), Mostafa (operator), and Ahmed (executor). Their journey covers setup, crop targets, scan booking/prep, zone planning, review and budget approval, robot application, refills and clogs, reports, verification scans, touch-ups and subsequent rounds. Arabic/RTL executor mode and both payback models remain available.

## Changing the design

Edit `frontend/styles.css` for layout and styling. Existing `:root` variables control the presentation-board palette; `data-theme="light"` or `data-theme="dark"` on the root selects a theme. Phone components retain their fixed palette. Dynamic markup, including existing per-element inline styles and SVG icons, remains in `app.js`; the static shell and brand SVG remain in `index.html`. These details are preserved to avoid visual changes.

## Backend Phase 6

The domain remains 22 public tables, now 233 columns/52 foreign keys with RLS. A separate private receipt table prevents request replay from duplicating operations. Four public RPCs (`nabta_context`, `nabta_command`, `nabta_read`, `nabta_payback`) provide 34 role-checked actions and 16 scoped read resources. All direct client writes remain denied.

The backend supports Owner-approved scans, Executor preparation, persisted deterministic readings, versioned plans, Manager/Owner approvals, assigned robot missions, ordered product loading/refills, incremental actual application, pause/alerts/corrections, partial/full reporting, follow-up comparisons/touch-up recommendations and Owner-only commercial projections. Hardware/financial assumptions stay labelled demonstration data; no payment processing is implemented.

Start with [Authorization matrix](docs/Authorization-matrix.md), [API contract](docs/API-documentation.md), [Backend architecture](docs/Backend-architecture.md), [Setup guide](docs/Backend-setup-guide.md) and [Executed validation](docs/Backend-validation-results.md).

Historical Phase 6 SQL installation order (now reported completed; **do not rerun migrations**):

1. Read-only `supabase/tests/hosted_preflight.sql`; resolve BLOCKED rows and complete MANUAL configuration checks.
2. `supabase/migrations/20261210000200_authorization.sql`
3. `supabase/tests/authorization_validation.sql`
4. `supabase/migrations/20261210000300_backend_workflows.sql`
5. `supabase/tests/backend_workflow_validation.sql`, then authorization regression again.

The corrected authorization migration uses a private postgres-owned auth.uid() wrapper; backend needs no managed Auth-schema grants or managed/client role membership. Record-specific maintenance isolation applies from that first migration. Local restricted-permission validation passed 502 authorization checks, 80 workflow checks and 524 final authorization checks; actual hosted Auth/PostgREST behavior is still unverified. See the validation report for fingerprints and test conditions.

The next manual test is the interactive Windows PowerShell runner, requiring no external dependencies:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\test-live-api.ps1
```

It prompts for the project URL/key and masked passwords, checks real Auth sessions and read-only RPC access, then signs out only its own test sessions. It never changes business data. Hosted API execution remains pending; see [running instructions and coverage](docs/Testing-guide.md#manual-live-auth-and-api-validation).

**Do not reset or rerun the initial migration/seeds.** No migration was remotely applied, committed or pushed by the agent. New RPCs require normal authenticated user sessions, not privileged frontend keys. Private schemas must stay unexposed.

## Existing database references

[Database documentation](docs/Database-documentation.md), [design changes](docs/Database-design-changes.md) and [ERDs](docs/Updated-ERD.md) describe the data model. The initial seeds remain unchanged. `schema_validation.sql` and its [Phase 4 evidence](docs/Database-validation-results.md) are historical; their deny-all access assertions are superseded by the new suites.

## Next frontend integration

Connect Supabase Auth/session lifecycle, trusted context, role/assignment views, pending approvals, RPC retry UUIDs, persisted history and simulation-step polling. Replace transient browser-authoritative state only in the next phase. Do not use the unrestricted persona selector as authorization, or copy a service-role key/password into JavaScript. Live Auth/PostgREST, native concurrent/load testing and later deployment/review links remain pending.

`.gitignore` excludes local environment files, secrets, private keys, Supabase metadata and optional tooling output. Example environment files must contain placeholders only. Privileged service-role keys and database passwords must stay server-side. Ignore rules do not remove previously tracked credentials.

See [Testing guide](docs/Testing-guide.md) for validation results, a regression walkthrough and inherited limitations.
