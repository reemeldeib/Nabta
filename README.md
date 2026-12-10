# Nabta
Precision Agriculture Management System. Phase 4 adds a local PostgreSQL/Supabase schema, secure database foundations, demonstration seeds, SQL integrity tests and ERDs. The frontend remains the existing browser-only prototype; authentication/API integration and remote SQL execution have not been performed.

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
│   ├── migrations/         # 20261210000100_initial_schema.sql (review before execution)
│   ├── functions/          # Future Edge Functions; currently a placeholder
│   ├── tests/              # schema_validation.sql; rollback-safe integrity checks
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

## Database Phase 4

The migration defines 22 application tables plus references to external Supabase `auth.users`. It includes 51 foreign-key constraints, historical plan/price/area snapshots, approval/preparation/execution guards, actual application events, lease-overlap exclusions and explicit RLS on every table. Zero client policies/grants are enabled; the frontend remains unable to access these records until a reviewed later authorization migration.

Start with [Database documentation](docs/Database-documentation.md), [design changes](docs/Database-design-changes.md) and the [manual Supabase guide](docs/Supabase-setup-guide.md). **Review `supabase/migrations/20261210000100_initial_schema.sql` first.** Only after approval, manually run that complete file once in the correct project's SQL Editor, followed by `supabase/seed.sql` and the validation script. Do not disable RLS or execute the authenticated seed before its four actual Auth accounts exist.

The independent seed has Delta Farm (1,000 feddans, six blocks/24 zones), seven crops/99 stage-product targets, three products, four machines and representative commercial records. Agricultural readings, limits, prices and financial projections remain demonstration assumptions. The separate authenticated seed resolves actual user IDs by email; it never creates Auth passwords or invents deployed users.

See [database validation results](docs/Database-validation-results.md) for executed local checks and their limits. No remote schema, deployment, secret configuration or Git commit/push was performed by Phase 4.

## Future backend work

Next: Supabase Auth, trusted onboarding/role provisioning, farm-specific grants/RLS, authenticated transaction functions, persistent simulation/reporting and frontend API integration. [API documentation](docs/API-documentation.md) remains a planning reference. No SDK or authentication/persistence is active in the frontend; its demo state still resets on reload. Separate hosted frontend/API/database review links remain future work.

`.gitignore` excludes local environment files, secrets, private keys, Supabase metadata and optional tooling output. Example environment files must contain placeholders only. Privileged service-role keys and database passwords must stay server-side. Ignore rules do not remove previously tracked credentials.

See [Testing guide](docs/Testing-guide.md) for validation results, a regression walkthrough and inherited limitations.
