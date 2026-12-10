# Nabta — Authorization Matrix

Phase 6 grants SELECT projections and controlled RPC execution to the Supabase authenticated database role. Business role/farm come only from `profiles` for auth.uid(); JWT role strings or frontend persona labels do not grant business privileges. Inactive/unprovisioned callers cannot use the API. All 22 public application tables retain RLS; each has an internal backend policy and one client SELECT policy (44 public policies total).

| Capability | Owner | Manager | Operator | Executor |
| --- | --- | --- | --- | --- |
| Own context | Yes | Yes | Yes | Yes |
| Farm basics | Own farm | Own farm | Own farm | Own farm; layout assignment-filtered |
| Farm registration | Trusted Owner with no farm | No | No | No |
| Create blocks/zones | Own farm | No | No | No |
| Planting/history/stage management | Read | Write | Read | No planting history |
| Crop/target library | Read | Read | Read | Read |
| Product prices / planning budgets | Read via RPC | Read via RPC | Read via RPC | Hidden |
| Schedule/launch/step scans | No | No | Own farm | No |
| Scan approval/rejection | Own farm | No | No | No |
| Scan preparation/readiness | No | No | No | Assigned tasks/scan |
| Nutrient maps/comparisons/touch-ups | Read | Read | Read | No |
| Draft create/edit/submit | No | No | Creator-owned draft | No |
| Manager review | No | Own farm | No | No |
| Budget approval/rejection | Own farm | No | No | No |
| Mission create/assign/start/step/pause/resume/end | No | No | Own farm | No |
| Mission/item/event reads | Own farm | Own farm | Own farm | Assigned mission/items only |
| Load/refill / task / corrective action | No | No | No | Assigned Executor only |
| Operational alerts | Read | Read | Raise simulated faults | Resolve assigned alerts |
| Planned-vs-actual financial report | Read | Read | Read | Mission actuals only, no costs |
| Contracts/payments/payback | Own farm | No | No | No |
| Maintenance | Own farm with costs | Own relevant records, no cost | Own relevant records, no cost | No |
| Machine purchase cost | Hidden | Hidden | Hidden | Hidden |
| Other profile phones | Hidden | Hidden | Hidden | Hidden |
| Direct table writes / role/farm changes | No | No | No | No |
| Another farm | No | No | No | No |

“Own farm” never means all farms. Executors retain assigned operational history, but historical drone assignments expose only zones actually read (new active assigned scans can cover current farm zones). Context excludes pending tasks belonging to cancelled/completed operations, except relevant post-operation tasks.

Commercial finance is Owner-only. Product price and plan budget are operational planning information available to Owner/Manager/Operator through checked RPCs. Raw purchase cost is not exposed even to farm Owners because Nabta owns leased equipment. Direct table grants omit price/budget/cost columns for all clients; checked RPCs return authorized projections. Selecting `*` on column-restricted tables is intentionally unsupported.

## Database role boundaries

- `anon`: no public Nabta table/sequence/RPC access.
- `authenticated`: SELECT projections under RLS and EXECUTE on four public RPCs/eight safe scoped RLS predicates; no direct writes, identity sequence privileges, schema CREATE, unsafe helper execution or backend-role membership.
- `service_role`: no Nabta table/RPC grant. It is not needed for normal backend operations and must never be embedded in the frontend.
- `nabta_backend`: dedicated NOLOGIN/NOINHERIT/NOBYPASSRLS function owner. Only trusted SQL Editor postgres has membership. It has explicit business-table DML/sequence permissions and dedicated RLS policies, not table ownership or BYPASSRLS. Public/private schema CREATE is revoked after migration. Its function defaults deny PUBLIC EXECUTE.
- SQL Editor `postgres`: trusted migration/provisioning operator; not a client identity.

The private receipt table has RLS/FORCE RLS, an internal-only policy and no client grants. Safe helper EXECUTE does not expose it. `nabta_private` must remain outside the Data API exposed schemas. Triggers and historical guards remain enabled. An Auth user alone does not create a privileged application profile; use trusted administration for profile provisioning.

The one-value `nabta_private.current_user_id()` bridge is the sole new postgres-owned SECURITY DEFINER exception. Only nabta_backend (plus the owner) may execute it; PUBLIC/anon/authenticated/service_role are explicitly denied. Backend-owned functions use it instead of directly accessing auth.uid(). Backend receives no Auth-schema/managed-function grant or authenticated/supabase_admin/supabase_auth_admin membership. Ordinary authenticated policies may still call auth.uid().

Maintenance is record-specific from the authorization migration onward: the service contract must belong to the caller's farm, or an uncontracted service must be on a machine owned by that farm. Historical machine assignments do not expose another farm's maintenance. Manager/Operator can read their relevant records without gaining commercial contract access; costs remain Owner-only through the checked RPC.

See [API contract](API-documentation.md), [backend architecture](Backend-architecture.md) and [executed validation](Backend-validation-results.md).
