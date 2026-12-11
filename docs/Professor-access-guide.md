# Professor access and testing guide

The project owner should replace `https://YOUR-NABTA-HOST` below with the verified deployment origin after manual publishing. These are three independent links, not three running hardware systems:

1. **Functional application:** `https://YOUR-NABTA-HOST/`
2. **Backend API explorer:** `https://YOUR-NABTA-HOST/backend/`
3. **Database explorer:** `https://YOUR-NABTA-HOST/database/`

For local review, use the same paths on the local server origin. Documentation and schema references can be explored without signing in. Actual records require an existing active Nabta account with a trusted profile. Obtain credentials privately from the project owner; this guide contains no passwords or tokens. An Owner account gives the broadest view of its farm; an Executor account demonstrates assignment-limited records. Existing accounts retain their normal application permissions. There is no separately provisioned read-only reviewer identity.

Navigate between links in the same tab to reuse its session, or use fresh separate tabs and sign in independently. Do not duplicate an already signed-in tab to demonstrate different people. The **عربي / EN** control changes interface language and reading direction; database names, stored notes, identifiers and technical SQL remain as recorded. Language switching itself issues no database query.

**Backend exploration**

- Select `nabta_context` and execute the read request to inspect the verified profile/permissions and current assignments.
- Select `nabta_read · scans` and run its JSON example. Observe the actual response JSON, HTTP status and execution time. List RPCs return the latest 100 visible records.
- Search for a command such as `approve_scan` or filter by role. Inspect its payload keys, role restrictions and effects. Commands are documented but cannot execute in this explorer.
- Choose `plan`, `mission`, `map` or `report`, replacing the ID placeholder with an actual visible ID from the Database explorer. IDs are not assumed to start at 1. Completed follow-up scans support before/after comparison and touch-up recommendation reads.
- Owners may inspect `payments`, `contracts` or the payback projection. Estimates are labelled assumptions and do not demonstrate real payment processing or achieved savings. Executors receive forbidden responses for these Owner-only requests even if a request is manually constructed.

**Database exploration**

- Review the source-schema counts and provenance notice. Expand the ERD and select entities. Browse column types, nullability, primary/foreign keys, indexes, constraints and RLS policy definitions.
- Open **scan → Records → Load records**. Sort by a column and inspect a returned row. Note its scan ID, approver and status.
- Open `zone_reading`, choose the `scan_id` filter and enter that ID. Move between pages to inspect the stored nutrient readings.
- Open `application_plan` filtered by `scan_id` to follow plan versions and sign-off/approval fields. Open `plan_item` filtered by `plan_id` to see ordered doses. Protected cost columns are not exposed by raw table browsing; permitted reports remain available through the backend explorer.
- Open `mission` filtered by `plan_id`, inspect a mission, then filter `application_record`, `task_checklist`, `tank_load` and `alert` by its `mission_id`. Row-detail relationship buttons can also navigate to an outgoing referenced operation.
- Try a filter with no matching value. An empty result is displayed honestly. If the farm was operationally reset and no new journey has been performed, zero scans/plans/missions are expected; the explorer does not recreate history. Ask the project owner to perform an authorized application journey if workflow evidence is desired.

**Functional application**

The `/` link remains the working role-based farm application. Its write workflows use real authenticated, transactional database commands. If the project owner explicitly wants an operational demonstration, use the established walkthrough in [Frontend-testing-guide.md](Frontend-testing-guide.md): Operator schedules, Owner approves, Executor prepares, Operator scans/plans, Manager reviews, Owner approves budget, then the assigned team executes and records the robot mission. These actions create/update persisted records; merely browsing the explorers does not.

Do not run reset/seed SQL or paste arbitrary SQL while reviewing. The explorers provide no arbitrary SQL facility and no Auth/private-ledger browser. Account permissions and row-level policies continue to apply. Drone/robot motion, equipment telemetry, nutrient levels and related physical behavior are simulated; software authentication, authorization, records, decisions and workflow transitions are functional.
