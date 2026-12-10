# Database documentation

## Status

Planning placeholder only. No PostgreSQL schema, migrations, policies, triggers or persistent records exist. `supabase/migrations/` and `supabase/functions/` contain tracking placeholders; `supabase/seed.sql` has comments only. There is no project connection or CLI configuration.

## Existing demo data

Fixtures remain in `frontend/app.js`: product properties (`NUT`), crop stages (`CROPLIB`, `FACT`), initial readings (`LV0`), and reset defaults (`fresh()`). State lives in browser memory and resets on reload or demo restart.

Every farm has six blocks (A–F), each with four zones. A zone covers farm size / 24 feddans. Rates represent kg of fertilizer product per feddan, not elemental nutrient mass. N, K and P identify products/nutrients, not database keys.

## Candidate model for the next phase

These are design topics, not implemented tables:

| Area | Candidate records |
| --- | --- |
| Identity/access | Profiles, farms, farm memberships and roles |
| Layout | Blocks, zones, soil and irrigation |
| Cropping | Crop library, stage profiles and block assignments |
| Scanning | Bookings, prep checklists, scans and readings per zone |
| Planning | Plans, zone/product/rate items, review notes and approvals |
| Application | Missions, ordered items, batches, loads and incidents |
| Reporting | Planned/applied quantities, verification readings and rounds |

Agree on UUID relationships, decimal precision, units, timestamps, workflow transitions and historical snapshots before implementation. Scope RLS by farm membership and enforce approvals server-side. The demo's global stage and persona selector are not production access control.

## Future migrations and seeds

Add ordered, timestamped SQL migrations once the schema is approved. Include constraints, indexes and RLS with their tables. Add synthetic development seed data only after the schema exists. Keep production data, dumps, passwords and service keys outside version control. Document actual setup/migration commands when a Supabase environment is introduced.
