# API documentation

## Status

Planning placeholder only. No API endpoints, Supabase clients or authentication flows are implemented. `frontend/api.js` and `frontend/auth.js` are intentionally inactive. Google Fonts is the page's only external resource provider.

## Current frontend contract

`app.js` owns demo state and rendering. `simulation.js` exposes `window.NabtaSimulation.create(dependencies)` with these dependencies:

| Dependency | Purpose |
| --- | --- |
| `getState()` | Current state, including after reset |
| `render()` | Repaint UI; `render.keep` preserves body scroll |
| `toast(message)` | Set a notification |
| `itemKg(item)` | Product rate × farm area / 24 zones |
| `planCost()` | Planned cost, blanket cost and savings |
| `clone(value)` | Copy scan readings |
| `kg(value)` | Existing display formatter |
| `tankCapacity` | Existing 2,000 kg batch limit |

The controller provides `buildChunks()`, `startScan()`, `rescan()`, `resetRun()`, `loadTank()`, `startRun()`, `fixClog()`, `finish()` and `stop()`. UI handlers call these synchronously and render afterward. Timed simulation updates render through the callback. `stop()` cancels intervals; the UI resets state separately.

## Future integration work

- Define sign-in, sign-out, session restoration and farm memberships.
- Specify data operations for farms, crops, scans/readings, plans, approvals, missions, loads and reports.
- Define identifiers, units (feddans, kg product/feddan, kg product, EGP), timestamps, validation and error shapes.
- Enforce permissions, workflow transitions and RLS server-side. Persona selection is not authorization.
- Specify concurrency, retries/idempotency, pagination and failure recovery before adopting asynchronous storage.
- Keep privileged credentials server-side.

Document actual endpoints, request/response examples and error codes when implemented. None are promised by this placeholder.
