# Nabta — Phase 6 Manual Backend Setup

## Before running SQL

The project owner now reports the initial database/Auth setup and **both corrected Phase 6 migrations successfully executed** on hosted Supabase. Hosted SQL suites reportedly returned 502 PASS, 78 PASS/one expected onboarding SKIP, and 524 PASS, with no reported failures. **Do not rerun migrations or seeds, reset the project, recreate accounts or delete demonstration rows.** The agent did not execute remote SQL. Next, manually run the prepared [live API script](Testing-guide.md#manual-live-auth-and-api-validation); real Auth/REST execution remains pending.

Review [authorization matrix](Authorization-matrix.md), [architecture](Backend-architecture.md), [API contract](API-documentation.md) and [validation evidence](Backend-validation-results.md). The SQL procedure below is retained for installation history/reference, not a request to repeat it on the existing project. No password or privileged key belongs in a repository file.

## Historical Phase 6 installation order (reported completed)

1. In Supabase Dashboard select the existing Nabta project and open SQL Editor as the trusted administrative `postgres` role.
2. Run the complete read-only [hosted_preflight.sql](../supabase/tests/hosted_preflight.sql). Resolve BLOCKED rows and complete MANUAL Dashboard checks. It changes no grants/roles/objects/data and does not prove hosted execution compatibility. If initial tables are absent, stop; its final data-quality queries require the initial schema.
3. Create a named query for `20261210000200_authorization.sql`. Copy the **whole corrected file** from `supabase/migrations/`, including BEGIN/COMMIT, and run it once.
4. Run `supabase/tests/authorization_validation.sql` as a whole query. Inspect PASS results/count. It simulates SQL roles/JWT claims and rolls back all fixtures; it is not a real Auth login test.
5. Review and run the complete corrected `20261210000300_backend_workflows.sql` once.
6. Run `supabase/tests/backend_workflow_validation.sql`, then rerun `authorization_validation.sql`. Operational fixtures and receipt rows roll back; existing data remains. A new-Owner test will SKIP if no separately trusted onboarding Owner profile exists. Do not invent Auth users to force a remote test through.
7. Review results before starting frontend work. Do not run the unchanged Phase 4 `schema_validation.sql` as if its old deny-all security assertions described Phase 6.

For a fresh isolated test database only, the prerequisite order is initial schema → independent seed → real Auth accounts/profiles/authenticated seed → preflight → authorization → authorization tests → workflows → workflow tests → authorization regression. The existing remote project is reported past all these SQL steps; do not repeat the installation procedure. Continue with manual live API validation.

Both migrations are transactional and intended once. `CREATE ROLE nabta_backend` deliberately fails if an unexpected same-named role already exists. A duplicate role/function/policy/column error is a reason to inspect migration history, not DROP objects or bypass constraints. If SQL Editor leaves an aborted transaction, issue ROLLBACK before correcting/reviewing the original error.

The workflow migration validates the nonzero generated-quantity constraint and unique open-alert index against existing data. If custom historical data violates them, stop and inspect the named records with the project owner. Do not rewrite/delete history to force a migration.

## Read-only preflight / verification

The preflight checks effective/session identity, CREATEROLE, administrative schema/table/function/sequence ownership, Auth usage/uid execution, API-role switching, RLS, existing extension, Phase 6 object collisions and data that would block new constraints. It reports schema-exposure settings only, without reading arbitrary configuration or credentials. Missing SQL-visible exposure settings require Dashboard verification. It is intended **before** Phase 6; role/object-collision checks appropriately block reruns after installation.

Before application, verify existing public tables and profiles through administrative queries, without exposing password/token columns:

```sql
SELECT count(*) AS application_tables
FROM pg_class WHERE relnamespace='public'::regnamespace AND relkind='r';

SELECT role,count(*) FROM public.profiles GROUP BY role ORDER BY role;

SELECT rolname,rolcanlogin,rolbypassrls
FROM pg_roles WHERE rolname='nabta_backend';
```

The first count should be 22. Before Phase 6 the last query should normally return no row; after authorization the new role should have login/bypass disabled.

After both migrations:

```sql
SELECT c.relname,c.relrowsecurity
FROM pg_class c WHERE c.relnamespace='public'::regnamespace AND c.relkind='r'
ORDER BY c.relname;

SELECT schemaname,tablename,policyname,roles,cmd
FROM pg_policies WHERE schemaname IN('public','nabta_private')
ORDER BY schemaname,tablename,policyname;

SELECT p.proname,r.rolname AS owner,p.prosecdef,p.proconfig
FROM pg_proc p JOIN pg_roles r ON r.oid=p.proowner
WHERE p.pronamespace='public'::regnamespace AND p.proname LIKE 'nabta_%';
```

Expected: 22 RLS-enabled public tables; 44 public policies and one internal private-ledger policy; four public functions owned by nabta_backend, SECURITY DEFINER with search_path=pg_catalog. Anonymous/client direct writes must remain denied. Normal `SELECT *` may fail on column-restricted tables; this is intentional.

Verify the identity bridge separately; its owner is deliberately postgres:

```sql
SELECT pg_get_userbyid(p.proowner) AS owner,p.prosecdef,p.proconfig,
 has_function_privilege('nabta_backend',p.oid,'EXECUTE') AS backend_execute,
 has_function_privilege('authenticated',p.oid,'EXECUTE') AS authenticated_execute,
 has_schema_privilege('nabta_backend','auth','USAGE') AS backend_auth_schema_usage
FROM pg_proc p WHERE p.oid='nabta_private.current_user_id()'::regprocedure;
```

Expected wrapper owner postgres, definer true, search_path=pg_catalog, backend_execute true, authenticated_execute false. Backend Auth-schema usage is normally false on hosted Supabase; do not grant it to make the check true. The authorization suite also verifies PUBLIC/anon/service denial and the wrapper's UUID-only body.

## Hosted compatibility review

The Auth bridge follows [Supabase's narrow SECURITY DEFINER recommendation](https://supabase.com/kb/troubleshooting/permission-errors-when-granting-custom-roles-access-to-the-auth-schema-9e32e7). Hosted postgres may use auth.uid() without being able to delegate schema USAGE. The corrected migrations do not grant anything on managed Auth objects. Only postgres-owned nabta_private.current_user_id() directly calls auth.uid() for backend functions; ordinary authenticated-user policies keep supported direct calls. No Auth table/account is changed.

| Area | Requirement and implementation |
| --- | --- |
| CREATE ROLE / membership | postgres needs CREATEROLE. A new NOLOGIN/NOINHERIT/NOBYPASSRLS backend role is created and granted only to postgres, allowing migration SET ROLE and ownership. Backend receives no authenticated/supabase_admin/supabase_auth_admin membership. |
| SET LOCAL ROLE | Migrations create backend objects while acting as that owner. Test helpers switch to existing API roles outside SECURITY DEFINER functions. PostgreSQL 16+ requires SET-capable memberships; preflight checks them. Do not make backend a member of client/managed roles. |
| Schema grants / ownership | postgres must administer public/nabta_private and initial business objects. Backend receives only application-schema USAGE and temporary CREATE; CREATE is revoked at the end. Auth USAGE/uid EXECUTE delegation is removed. |
| Function ownership / execution | Four RPCs and eight predicates are backend-owned; the one-value bridge stays postgres-owned. All definers pin search_path. Bridge EXECUTE is revoked from PUBLIC/anon/authenticated/service_role and granted only to backend. |
| Default privileges | Only the new backend role's function defaults revoke PUBLIC EXECUTE. The postgres-created wrapper has explicit revocations; managed/global postgres defaults are not rewritten. |
| Private schema | Authenticated gets USAGE for eight scoped predicates, but no bridge/unsafe-helper EXECUTE. Schema USAGE alone does not expose privileged functions. Keep nabta_private outside exposed schemas. |
| REFERENCES | Workflow receipt FKs reference application farm/profiles only. Temporary column REFERENCES grants are revoked afterward; no custom-role FK references managed auth.users. The existing profile/Auth FK is preserved. |
| RLS / maintenance | Business RLS stays enabled. Non-bypass backend uses explicit internal policies; private receipt also forces RLS. Maintenance is contract-farm or uncontracted farm-owned-machine scoped from migration 002 onward; historical machine visibility alone never grants service-record access. |
| PostgREST | Keep Data API enabled/public exposed, private schema unexposed and automatic unrestricted grants disabled. Both migrations notify cache reload. SQL cannot fully observe hosted runtime/Dashboard settings. |

Both complete migrations and suites executed locally as a non-superuser postgres with CREATEROLE, Auth USAGE without grant option, and separately owned Auth schema/function/table. Backend Auth access was absent, direct auth.uid() failed with 42501, and wrapper-mediated operations succeeded. This reproduces selected permission constraints, not Supabase's complete managed platform. Actual hosted DDL, event triggers, default ACLs, JWT verification, cache reload and HTTP execution remain unverified. See [validation results](Backend-validation-results.md) for counts/fingerprints.

## Data API configuration

Keep Data API enabled. Keep `public` as the intended exposed application schema and **do not expose `nabta_private`**. Keep automatic unrestricted API grants disabled. Both migrations request a PostgREST schema-cache reload using NOTIFY; allow the service to refresh before diagnosing missing RPCs. If needed, the administrator can rerun only `NOTIFY pgrst, 'reload schema';`, not the whole migration.

Use the normal authenticated user's access token and a nonprivileged publishable/anon key for future API calls. Do not use a database password/service-role key. The four existing accounts are not recreated. No login password, access token or privileged credential should be copied into Git, chat, example files or testing reports.

## Trusted onboarding and staff provisioning

An Auth identity alone cannot assign itself Owner/Manager/Operator/Executor or a farm. The existing seeded accounts already have profiles. For an additional Owner, a trusted administrator first verifies the real `auth.users.id` and provisions one active `profiles` row with role owner and farm_id NULL. That user may then call register_farm to create/bind their own farm. Do not derive roles or farm membership from user-editable Auth metadata.

There is no public role/farm editing or staff-invitation RPC in this phase. A trusted administrator provisions verified existing Auth users to the intended farm/role; the app never accepts arbitrary membership changes. Existing assigned profiles cannot be transferred between farms by these functions. Creating extra accounts/profiles is a separately authorized administrative step, not a requirement to run the core four-person demo.

## Manual operational walkthrough after review

1. Sign in through a private authenticated test client; call nabta_context, then nabta_read farm/team/catalog/fleet. Discover IDs from results.
2. Manager maintains planting history. Do not replace historical rows. Stage/rate data remains demonstration configuration.
3. Operator calls schedule_scan with a valid drone, assigned Executor, future ISO timestamp and new request UUID. Owner approves; Executor completes the generated tasks and ready_scan; Operator launches and calls step_scan until completed.
4. Operator creates a draft from the completed scan and adds ordered items. Submit; Manager approves or returns it with a reason; a revision is a new draft. Owner approves budget after Manager sign-off.
5. Operator creates a mission/assigns items. Executor completes preparation and loads only the next ordered product run, within capacity. Confirm ready; Operator starts and steps the mission.
6. Empty stock pauses with an alert. Executor loads/refills and resolves with a reason/confirmation; Operator resumes. Test a simulated nozzle/battery interruption. Reuse the same UUID only when retrying the same logical call.
7. Finish early to test partial state, or let all recorded quantities finish. Read report/mission history. The system must not report unperformed work as achieved savings.
8. Schedule an approved/prepared follow-up linked to the original scan and finished mission. Read comparison/touchups; recommendations still need a new approved plan.

This walkthrough has been executed locally with simulated claims. Live access-token validation and the public REST transport have not been exercised by the agent. After review, test with each actual account and an unprivileged API key; compare against the matrix and record HTTP status/body without logging secrets. Cross-farm live testing requires separately authorized real test memberships and must not create/take over unrelated users.

## Migration history

Record each successful manual migration's version, local SHA-256, project, time and operator in your execution log. SQL Editor execution does not automatically synchronize CLI history. Later, after approved linking and confirming matching remote objects, use the current CLI's migration repair/history process to mark `20261210000200` and `20261210000300` applied. Do not run db push against unrecorded manually applied migrations or mark a failed/partial file applied. See the [initial setup guide](Supabase-setup-guide.md) and [official migration tracking reference](https://supabase.com/docs/guides/deployment/database-migrations).

## Troubleshooting

| Error | Action |
| --- | --- |
| Permission denied / 42501 | Check actual profile/activity/assignment and chosen action. Do not disable RLS or grant broad writes. |
| Sign in first / 28000 | Use a valid signed-in user session. SQL Editor without simulated claims is an administrator, not an app session. |
| P0002 | Requested ID is absent or outside the caller farm; fetch authorized IDs again. |
| 22023 | Fix required/extra fields, confirmation types, timestamp or nonce reuse. Reuse a nonce only for identical retries. |
| 23514 | Follow approval/preparation/crop-stage/load/state rules; read the error and current state. |
| 23505/23P01 | Check duplicate request/item/code or overlapping equipment/open-alert state. Preserve history. |
| 40001/40P01 | Retry the whole logical request with the same UUID after refreshing context. Native concurrency testing remains pending. |
| Role/object already exists | Check what committed and migration history; never rerun the initial schema or drop the existing database. |
| RPC missing from Data API | Confirm whole migration committed, public remains exposed and schema cache refreshed. Do not expose the private schema. |
| Stage changed after approval | Finish/revise/reapprove according to the actual remaining work; do not force the cached old growth stage. |

Phase 8 now implements session lifecycle, authorized views, pending approvals, errors/retries, polling and backend simulation-step controls in the existing frontend. Use [Frontend testing](Frontend-testing-guide.md) for local startup and manual hosted verification; migrations remain unchanged. Public deployment, real payments and hardware remain outside this phase.
