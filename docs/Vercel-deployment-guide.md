# Vercel preparation and manual deployment

No deployment, Git push, remote migration or database reset was performed for this implementation. The repository is prepared to publish three independently accessible paths on one origin:

| Path | Interface |
| --- | --- |
| `/` | Existing functional Nabta application. |
| `/backend/` | Read-only API explorer and mutation documentation. |
| `/database/` | Schema reference and authorized record browser. |

`vercel.json` is located at the repository root and selects no framework, `node scripts/build-explorers.cjs`, the `dist` output directory and trailing-slash directory routes. Select the repository root in Vercel’s project settings. Vercel’s documented [build/output settings](https://vercel.com/docs/builds/configure-a-build) and [static configuration](https://vercel.com/docs/project-configuration/vercel-json) support these configuration fields. Only output-directory files are served. No SPA catch-all rewrite is used: each interface has its own `index.html`, and unknown paths remain missing.

The dependency-free build verifies schema/API source fingerprints and JavaScript syntax, then copies only an explicit list of browser assets. It excludes tests, fixture/runtime routes, SQL, reset scripts, seeds, documentation, backups and environment files. `dist` is ignored by Git. No PostgreSQL runtime, service-role credential or server component is deployed. The public Supabase URL and publishable key remain centralized in `frontend/supabase-client.js`. Neither is a database administrator credential.

**Local production check**

```powershell
node scripts/build-explorers.cjs
powershell.exe -NoProfile -ExecutionPolicy Bypass -File scripts/serve-frontend.ps1 -Port 8004 -Production
```

Open `http://localhost:8004/`, `/backend/` and `/database/`. Production mode serves `dist`, reproduces the configured security headers, and refuses `-Tests`. Restart any server that was running before this implementation: an old PowerShell process does not reload its route-handling code when the file changes.

In a second terminal:

```powershell
node scripts/tests/explorer-build.test.cjs http://localhost:8004
```

This checks the curated artifact, metadata provenance, transport input guards, all three HTTP routes, referenced assets, navigation targets, security headers and refusal of test/SQL/admin paths. It is a local compatibility check, not evidence of a hosted Vercel deployment. Use a supported Node LTS runtime; the executed local build used Node 24.22.2. No npm dependencies are required for production builds.

**Manual publishing steps**

1. Review the complete source and [test report](Explorer-completion-report.md). Commit/push only when you choose; this work has not done either automatically.
2. In Vercel, select the intended repository/project. Set **Root Directory** to the repository root, not `frontend`. Use **Other** for the framework. Keep the configured build command and `dist` output directory. Do not use a framework preset that overrides these settings.
3. Do not add Auth passwords, database passwords, service-role keys or secret API keys to client-side environment variables or files. The application already contains only the browser-safe publishable configuration. Keep Vercel project/source/build-log visibility appropriate to the academic review; production assets are public.
4. Verify the Supabase project is the intended existing project. Do not rerun its migrations/seeds. Keep `nabta_private` and `auth` outside the Data API exposed schemas. No new database migration is required by these explorers.
5. In [Supabase Authentication URL configuration](https://supabase.com/docs/guides/auth/redirect-urls), set the intended production Site URL and only required redirect URLs. These password-based interfaces use `detectSessionInUrl:false` and do not require a new OAuth flow, but recovery/email links must still point to the intended origin. Avoid broad preview-domain patterns unless intentionally needed.
6. Start a deployment manually when ready. If Vercel Deployment Protection requires an account/login, provide the professor an appropriate authorized access route or adjust the project’s audience deliberately. Merely knowing the URL must not be confused with being granted private application data access.
7. Verify HTTPS and open all three exact paths directly, including reloads and same-tab navigation. Confirm HTML/JS/CSS/SDK assets load, the console has no CSP errors, sign-in/restore/sign-out work, and actual authorized reads succeed. Confirm unapproved test/SQL paths return 403/404. Do not run the reset or seed as part of deployment validation.
8. Privately provide the professor the three URLs and existing account credentials. Run the [professor guide](Professor-access-guide.md). Keep the distinction between software behavior and simulated drone/robot hardware explicit.

The headers deny framing, prevent MIME sniffing, avoid referrer/token leakage, disable unneeded browser device permissions and limit script/network origins with CSP. Google Fonts remain optional for the original app; explorer layouts use system fonts. If you intentionally change the Supabase project or external asset origins, review the CSP and centralized client configuration together. The local production mode reads these headers from `vercel.json`; Vercel’s actual edge behavior and hosted sign-in remain manual release checks.

For source-mode local work, the existing server command still works without Node or a build:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File scripts/serve-frontend.ps1 -Port 8000
```

Restart that server after script changes. All three source routes work on the chosen local origin. `-Tests` is explicit and must never be enabled for a public deployment.
