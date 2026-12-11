# Delta Farm operational reset

This is a destructive, manually executed administrative maintenance operation for the seeded **Delta Farm**, identified by `demo_key = 'delta-farm-phase4'`, `farm_name = 'Delta Farm'`, `location = 'Beheira'` and `is_demo = true`. The reset additionally requires the exact farm ID and SHA256 fingerprint from a reviewed local backup. The supplied reset file deliberately refuses execution until those acknowledgements are configured.

Nothing in this procedure creates an application reset button, installs an RPC, changes a deployed migration or changes frontend files. No hosted reset or hosted preview was executed while preparing these files. Local test results do not establish the current hosted row counts.

| File | Purpose |
| --- | --- |
| `scripts/preview_operational_reset.sql` | Read-only transaction returning one JSON manifest with every row to delete, counts, farm identity, FK/trigger inventory and preservation fingerprints. |
| `scripts/reset_operational_data.sql` | Farm-scoped transactional reset, with fail-closed acknowledgements and validation before commit. |
| `scripts/validate_operational_reset.sql` | Independent read-only validation against fingerprints from the pre-reset backup. |
| `scripts/tests/reset_operational_data.test.cjs` | Isolated PostgreSQL/WASM regression tests; no remote connection. |

**What was inspected and how the reset works**

The implementation was checked against `20261210000100_initial_schema.sql`, both deployed backend migrations (`20261210000200_authorization.sql` and `20261210000300_backend_workflows.sql`), and both seed files. These existing files remain unchanged.

All nine operational tables carry `farm_id`. Their internal foreign keys enforce the same farm on both sides and use `ON DELETE RESTRICT`. The important dependency chains are:

- `application_record` references both `plan_item` and `mission`.
- `alert`, `tank_load` and mission checklist tasks reference `mission`.
- `plan_item` references `application_plan` and optionally `mission`.
- `mission` references `application_plan`, which references `scan`.
- A follow-up `scan` references its parent scan and a related mission, completing a cycle between the three table types. Plans also reference predecessor plans.
- Readings and scan checklist tasks reference `scan`.
- The private request ledger references profiles and farms; its operational IDs are stored in JSON, without foreign keys to operations.

The reset aborts on unexpected incoming foreign keys, unvalidated constraints, disabled FK triggers, unexpected/missing/disabled operational user triggers, missing RLS safeguards, unclassified receipt actions, non-simulated operations or an unrecognized farm identity. An unexpected dependency is a reason to review the script, not disable another constraint.

It acquires the backend's farm advisory lock and both seed advisory locks, then locks the ten affected tables against concurrent writes/DDL. Preserved public tables are locked against writes as well. These are shared database tables, so other farms' activity can wait briefly; their rows are not changed. Use a quiet maintenance window for the whole demonstration project. Auth account changes are detected by the preservation comparison; do not sign in during this window.

Within the transaction it temporarily disables only:

- `scan.scan_validation` and `scan.keep_scan_keys`, while setting **only Delta Farm's** non-null `related_mission_id` values to null. Both guards are restored immediately after this step.
- `preserve_history` on the eight affected public tables that have that guard.
- `plan_item.item_validation`, which otherwise refuses deletion of submitted items.
- `rpc_request.immutable_request`, which otherwise refuses receipt deletion.

It deletes application events, alerts, checklist tasks, loads, readings, items, missions, plans and scans, followed by the matching operational receipts. Each DELETE has the explicit reviewed farm ID predicate. Parent/child plans and scans are removed by one farm-scoped DELETE statement per table, so same-table references are resolved together. No foreign key, CHECK, anti-truncation guard or append-only UPDATE guard is suspended. There is no TRUNCATE, CASCADE, identity restart, `session_replication_role` change, RLS disable or grant change. `row_security=off` requires complete administrative reads; it does not disable table RLS.

The operational receipt allowlist contains all 29 operation command kinds from the deployed dispatcher. The five retained kinds are `register_farm`, `create_block`, `create_zone`, `set_planting` and `end_planting`. All receipts for other farms remain unchanged. Removing operational receipts prevents returning obsolete cached success responses for deleted operations. An old create request could execute again as a new operation after its receipt is removed, which is why discarding browser journals before testing resumes is essential.

Before commit, SHA256 fingerprints and row counts must show that all requested operations/receipts are gone and all preserved rows remain unchanged. Preservation covers every row in the 13 retained public tables, other farms' operational rows, retained receipts and complete `auth.users` rows (including password hashes). Only fingerprints of Auth rows appear in the export. Schema fingerprints include functions, table/column grants, RLS flags, policies, constraints, indexes, trigger definitions/states, schema privileges, role memberships and default privileges. Every existing public identity sequence's value and `is_called` state must remain unchanged. A validation error aborts the transaction; PostgreSQL rolls back the trigger changes and deletions together.

**1. Stop application activity and discard old journals**

Stop automatic scan/mission stepping in every account. Do not click Retry on an old pending request. Wait for in-flight requests to settle, then use the browser console on the Nabta origin in **each existing tab** to remove its local Auth session and request journal:

```javascript
for (const key of Object.keys(sessionStorage)) {
  if (key.startsWith('nabta.pending.v1.') ||
      key.startsWith('nabta.auth.') || key === 'nabta.tab.v1') {
    sessionStorage.removeItem(key);
  }
}
location.reload();
```

Run this only on the Nabta site. It removes local tab credentials, not Supabase accounts or passwords, and preserves `nabta.language.v1`. Session storage is per tab: cleaning one tab does not clean another. Close all old application tabs after they return to sign-in. Do not duplicate or restore an old signed-in tab. Repeat cleanup on any other device/browser with pending Nabta requests. Keep everyone signed out until post-reset validation finishes.

**2. Prepare a private local backup directory and administrative connection**

Use PostgreSQL 17 client tools (`psql`) from a trusted local installation. Use the verified project's PostgreSQL **postgres administrative connection**, obtained from its connection settings. Do not use a publishable key, service-role key or application account. The scripts require both server `current_user` and `session_user` to be `postgres`, with superuser or BYPASSRLS capability; they fail if the connection cannot provide complete administrative access.

Use a password-free libpq connection string with verified TLS, for example `host=<verified-host> port=<verified-port> dbname=postgres user=<administrative-connection-user> sslmode=verify-full sslrootcert='<trusted-root-certificate-path>'`. Use the exact host/user/port appropriate to the verified connection; do not infer a project from its farm name. `-W` prompts for the database password without putting it in the command or shell history. Do not paste credentials into repository files, chat or logs.

Run these PowerShell commands manually from the repository root. Choose an **existing encrypted local directory** (BitLocker or EFS), outside the repository and outside cloud-synced folders. The ACL commands restrict the newly created directory to your Windows account; ACLs alone do not provide disk encryption.

```powershell
$ErrorActionPreference = 'Stop'
$repoRoot = (Get-Location).Path
$psqlPath = (Get-Command psql -ErrorAction Stop).Source
$privateRoot = Read-Host 'Existing encrypted local directory for the private backup'
if (-not (Test-Path -LiteralPath $privateRoot -PathType Container)) {
    throw 'Choose an existing encrypted local directory.'
}
$backupDir = Join-Path $privateRoot ('Nabta-reset-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $backupDir | Out-Null
$windowsAccount = [Security.Principal.WindowsIdentity]::GetCurrent().Name
& icacls.exe $backupDir /inheritance:r /grant:r ('{0}:(OI)(CI)F' -f $windowsAccount)
if ($LASTEXITCODE -ne 0) { throw 'Could not restrict the backup directory.' }
$connection = Read-Host 'Verified password-free PostgreSQL connection string with verified TLS'
$backupPath = Join-Path $backupDir 'operational-before.json'
```

**3. Run the read-only preview and export its exact rows locally**

This command writes on the **client filesystem**. The database executes a read-only transaction; it does not write a server-side export file.

```powershell
& $psqlPath -X -W $connection -v ON_ERROR_STOP=1 -qAt `
    -f (Join-Path $repoRoot 'scripts/preview_operational_reset.sql') -o $backupPath
if ($LASTEXITCODE -ne 0) { throw 'Preview/export failed. Do not run the reset.' }
$before = Get-Content -LiteralPath $backupPath -Raw -Encoding UTF8 | ConvertFrom-Json
$exportedCount = ($before.delete_counts.PSObject.Properties.Value | Measure-Object -Sum).Sum
if ($before.format -ne 'nabta-operational-reset-v1' -or
    $before.farm.demo_key -ne 'delta-farm-phase4' -or
    $before.farm.farm_name -ne 'Delta Farm' -or
    $before.farm.location -ne 'Beheira' -or -not $before.farm.is_demo -or
    $before.snapshot_sha256 -notmatch '^[0-9a-f]{64}$' -or
    $before.delete_rows.Count -ne $exportedCount -or $exportedCount -eq 0) {
    throw 'Backup identity, format or completeness check failed.'
}
$backupFileHash = (Get-FileHash -LiteralPath $backupPath -Algorithm SHA256).Hash
$hashPath = Join-Path $backupDir 'operational-before.file-sha256.txt'
[IO.File]::WriteAllText($hashPath, $backupFileHash, [Text.UTF8Encoding]::new($false))
$before.farm | Format-List
$before.delete_counts | Format-List
```

Open `operational-before.json` locally and review `delete_rows`: it contains **every original column of every affected row**, grouped by table, including IDs and the operational receipt actor/key/payload/response. `foreign_keys` and `history_guards` show the actual dependency/guard inventory. `preserved` contains counts/fingerprints, not preserved-row exports. Keep this file private; it can contain people’s notes and operational request details. Confirm the farm ID belongs to the intended demonstration project and the displayed deletion counts match the intended reset. Save an additional encrypted copy if required by your local backup practice.

The server's `snapshot_sha256` binds the reset to the reviewed database snapshot. The separate local file SHA256 detects subsequent backup-file changes. The export is logical JSON, not an executable restore script or a full Supabase project backup. Recovery requires an administrator to restore the exported rows with original IDs and references, omit generated columns, use `OVERRIDING SYSTEM VALUE` for identity columns, and handle the same history guards and scan/mission link in a reviewed transaction. Rehearse recovery in an isolated clone if recovery is required; do not re-run seeds as a substitute for restoring this export. Retain an existing full project backup as well if full disaster recovery is required.

**4. Prepare reviewed one-time SQL copies outside the repository**

Only proceed after reviewing the complete export and verifying it is retained securely. These commands create configured local copies; they execute no SQL:

```powershell
if ((Get-FileHash -LiteralPath $backupPath -Algorithm SHA256).Hash -ne
    (Get-Content -LiteralPath $hashPath -Raw).Trim()) {
    throw 'Backup file changed. Stop and investigate.'
}
$resetText = [IO.File]::ReadAllText((Join-Path $repoRoot 'scripts/reset_operational_data.sql'))
$resetText = $resetText.Replace("expected_farm_id='0'", "expected_farm_id='$($before.farm.farm_id)'")
$resetText = $resetText.Replace('REPLACE_FROM_VERIFIED_BACKUP', $before.snapshot_sha256)
$resetText = $resetText.Replace("backup_confirmed='NO'", "backup_confirmed='YES_LOCAL_BACKUP_VERIFIED'")
$resetCopy = Join-Path $backupDir 'reset-reviewed-once.sql'
[IO.File]::WriteAllText($resetCopy, $resetText, [Text.UTF8Encoding]::new($false))

$validationText = [IO.File]::ReadAllText((Join-Path $repoRoot 'scripts/validate_operational_reset.sql'))
$validationText = $validationText.Replace("expected_farm_id='0'", "expected_farm_id='$($before.farm.farm_id)'")
foreach ($kind in @('preserved', 'schema', 'sequences')) {
    $fingerprint = $before.($kind + '_sha256')
    $validationText = $validationText.Replace(
        "expected_${kind}_sha256='REPLACE_FROM_VERIFIED_BACKUP'",
        "expected_${kind}_sha256='$fingerprint'")
}
$validationCopy = Join-Path $backupDir 'validate-reviewed-once.sql'
[IO.File]::WriteAllText($validationCopy, $validationText, [Text.UTF8Encoding]::new($false))
```

Review the two copies. The reset must contain the reviewed numeric farm ID, snapshot hash and explicit `YES_LOCAL_BACKUP_VERIFIED` acknowledgement. The validator must contain the **original backup's** preserved/schema/sequence fingerprints. Do not obtain those fingerprints from a new post-reset preview.

**5. Execute once, then validate before reopening the app**

These are the destructive execution and the subsequent read-only check, respectively. Run each complete file, never selected fragments. Do not add another transaction wrapper: the files manage their own transactions.

```powershell
& $psqlPath -X -W $connection -v ON_ERROR_STOP=1 -f $resetCopy `
    -o (Join-Path $backupDir 'reset-result.txt')
if ($LASTEXITCODE -ne 0) { throw 'Reset failed or outcome is uncertain. Stop; do not resume testing.' }
Get-Content -LiteralPath (Join-Path $backupDir 'reset-result.txt')

& $psqlPath -X -W $connection -v ON_ERROR_STOP=1 -f $validationCopy `
    -o (Join-Path $backupDir 'validation-result.txt')
if ($LASTEXITCODE -ne 0) { throw 'Post-reset validation failed. Keep the application closed.' }
Get-Content -LiteralPath (Join-Path $backupDir 'validation-result.txt')
```

Success requires the reset's `VALIDATED:` message **and COMMIT**, then the validator's `PASS:` result. `deleted_counts` in the reset result are the original deleted counts; every targeted count is checked as zero before commit. The validator independently checks zero counts and preservation fingerprints.

If anything fails before commit, the transaction is rolled back on connection close; in a persistent SQL Editor/psql session issue `ROLLBACK;` immediately. Do not try to fix an error by enabling/disabling triggers manually or committing a partial transaction. A timeout or dropped connection around COMMIT can make the client outcome uncertain: reconnect and run the prepared read-only validator before deciding whether anything should be retried. A stale snapshot hash refuses execution, and an already-empty target refuses an unnecessary repeated reset. If data changed since export, do a new read-only preview/export/review rather than weakening the comparison.

The complete configured SQL copies can also be run manually in the verified project's SQL Editor as `postgres`, after the same local export/review. Ensure full-file execution, preserve the explicit transaction boundaries, and immediately roll back any failed transaction. The `psql` path above provides a complete local export and stop-on-error behavior without relying on editor result download limits.

**6. Restart end-to-end testing**

Discard any restored old Nabta tab's local Auth/journal keys again. Open fresh, separate tabs and sign in with the existing accounts and existing passwords. Keep the existing Arabic/English preference or switch language normally; frontend code is untouched.

Start with Mostafa scheduling one initial scan, Mahmoud approving it, Ahmed completing preparation and marking the drone ready, and Mostafa launching/completing the scan. Then continue plan creation, Manager review, Owner budget approval and mission execution. IDs continue increasing; they are not reset to 1. Existing plantings, crop stages, contracts, payments and maintenance remain present. Preserved planting reference dates still determine current crop stages; the reset does not move them to a new season.

Do **not** rerun either seed file or the deployed migrations. In particular, the authenticated seed uses an initial scan marker to decide whether to skip; removing scans removes that marker, so rerunning it can recreate historical operations or fail on preserved planting/history constraints. A clean operational reset intentionally leaves the existing setup and commercial history intact.

**Isolated test evidence**

Run with Node.js and an already extracted local PGlite **0.3.14** package (the runtime is test-only and is not added to the application):

```powershell
node scripts/tests/reset_operational_data.test.cjs 'C:\path\to\pglite-package'
```

The actual local run completed **36 checks PASS** using the original three migrations, both seeds, two independently populated farms, synthetic Auth identities/password hashes, every receipt action category, and actual authenticated workflow RPCs. Checks covered read-only/deterministic export, acknowledgement/identity/fingerprint failures, unexpected FKs/triggers, disabled safeguards, unknown receipts, rollback during suspended guards and after deletion, preservation/schema validation failures, exact preservation fingerprints, independent post-reset validation, restored history/anti-truncation/RLS protections, obsolete approval replay rejection and a fresh schedule/approval reaching `preparing`. The fixture and its modifications are discarded on process exit. It does not contact the hosted project, load the frontend, or use real Auth credentials. Native multi-session lock behavior and hosted Auth privileges were inspected in the SQL but were not exercised against a hosted service.
