# Backend API explorer

Open `/backend/` on the same origin as the Nabta application. The standalone desktop interface uses the existing green visual identity, Supabase SDK, per-tab session storage, trusted profile checks and English/Arabic language preference. It requires no additional database migration or remote setup beyond the already deployed backend.

The public documentation includes an architecture overview, exact PostgreSQL signatures/defaults for the four RPCs, all 16 read resources, all 34 command kinds, required/optional fields, permitted roles, preconditions/effects and illustrative JSON payloads. The operation directory supports text, operation-type and role filters. Command documentation is compiled from the deployed workflow migration and the existing API contract; the build refuses stale source fingerprints.

Documentation is available without signing in. Live queries require a verified existing Auth session and an active provisioned profile. Use the sign-in panel or navigate from an already signed-in application in the **same tab**. The existing client’s per-tab storage key is reused; fresh tabs authenticate independently. Passwords remain in the sign-in process and are cleared from the form. The interface never displays Auth session objects, request headers, access/refresh tokens or administrative credentials.

The explorer transport accepts only `nabta_context`, `nabta_read` and `nabta_payback`, with explicit parameter allowlists. It never calls `nabta_command`, writes a request journal, replays pending requests or sends table writes. Mutation execution is permanently disabled; there is no hidden “enable mutations” switch. The application retains its ordinary write workflows.

Every executed read uses the actual Supabase client response, displaying response JSON, HTTP status and elapsed request time. There is no production fixture, fallback success response, simulated API transport or automatically seeded record. The local test harness is separate and excluded from production. A valid query may return an empty array after an operational reset. Network, validation, expired-session and forbidden-resource failures are displayed distinctly with safe normalized messages and available error/status codes. SQL execution is not offered.

To try a read:

1. Sign in using an existing active account.
2. Select `nabta_read · scans` and run the example request.
3. For `map`, `plan`, `mission`, `report`, `comparison` or `touchups`, replace the example placeholder with an actual authorized stored ID. Use `/database/` to find IDs. A comparison/touch-up request requires a completed follow-up scan.
4. Owner accounts can run `nabta_payback`; its projections are assumptions and do not record payments or claim realized savings.
5. Select any command, such as `approve_scan`, to inspect its documented role, parameters and effects. Its execution control remains disabled.

List RPCs retain their existing newest-100 limit; use the Database explorer for server-paginated history. Records, role rules and finance restrictions come from the existing deployed RPC implementations, not the role filter. For example, an Executor’s direct request for `payments` is rejected by PostgreSQL even if the browser controls are bypassed. Command examples use placeholders; they are documentation and cannot be submitted from this explorer.

**Account boundary:** no new reviewer identity, role, profile or permission is introduced. An Owner/Manager/Operator/Executor account retains its existing authority in the main application and by direct calls to its permitted mutation RPCs. The explorer’s read-only transport does not revoke those legitimate permissions. Give credentials privately and choose the account appropriate to the demonstration. A separate identity that is forbidden from all mutation RPCs would require a separately reviewed server-side account/authorization design; no such account is implied here.

See [Database explorer](Database-explorer.md), [professor walkthrough](Professor-access-guide.md), [deployment](Vercel-deployment-guide.md) and [executed test results and file list](Explorer-completion-report.md). The full existing API contract remains in [API-documentation.md](API-documentation.md).
