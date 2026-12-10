# Nabta
Precision Agriculture Management System. This phase reorganizes the existing interactive prototype for future Supabase and PostgreSQL development. It remains a browser-only demo with sample data; no backend integration has been implemented.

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
│   ├── migrations/         # Empty; .gitkeep retains the directory
│   ├── functions/          # Empty; .gitkeep retains the directory
│   └── seed.sql            # Comment-only placeholder
├── docs/
│   ├── API-documentation.md
│   ├── Database-documentation.md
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

## Future backend work

Start with [API documentation](docs/API-documentation.md) and [Database documentation](docs/Database-documentation.md). No SDK, SQL schema, authentication or persistence is active. Demo state resets on reload.

`.gitignore` excludes local environment files, secrets, private keys, Supabase metadata and optional tooling output. Example environment files must contain placeholders only. Privileged service-role keys and database passwords must stay server-side. Ignore rules do not remove previously tracked credentials.

See [Testing guide](docs/Testing-guide.md) for validation results, a regression walkthrough and inherited limitations.
