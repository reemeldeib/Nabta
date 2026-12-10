#Requires -Version 5.1
<#
Interactive hosted Auth/RPC checks. Windows PowerShell 5.1; no external modules.
No business writes, SQL, user creation, files, transcripts or credential logging.
Auth sign-in/refresh/local sign-out necessarily create/revoke test sessions.
Run manually: powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\test-live-api.ps1
#>
[CmdletBinding()]
param()

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'

function Get-NabtaField {
    param([AllowNull()][object]$Object, [string]$Name)
    if ($null -eq $Object) { return $null }
    $property = $Object.PSObject.Properties[$Name]
    if ($null -ne $property) { return $property.Value }
    return $null
}

function Test-NabtaField {
    param([AllowNull()][object]$Object, [string]$Name)
    return ($null -ne $Object -and $null -ne $Object.PSObject.Properties[$Name])
}

function ConvertFrom-NabtaJwt {
    param([string]$Token)
    try {
        $parts = $Token.Split('.')
        if ($parts.Count -ne 3) { return $null }
        $part = $parts[1].Replace('-', '+').Replace('_', '/')
        $part = $part.PadRight($part.Length + ((4 - $part.Length % 4) % 4), '=')
        return ([Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($part)) | ConvertFrom-Json)
    } catch { return $null }
}

function Test-NabtaPublicKey {
    param([string]$Key)
    if ($Key -cmatch '^sb_publishable_[A-Za-z0-9_-]+$') { return $true }
    # Decode only to reject privileged/wrong key types; this is NOT signature verification.
    $claims = ConvertFrom-NabtaJwt $Key
    return ($null -ne $claims -and (Get-NabtaField $claims 'role') -ceq 'anon')
}

function Read-NabtaSecret {
    param([string]$Prompt)
    $secret = Read-Host $Prompt -AsSecureString
    $pointer = [IntPtr]::Zero
    try {
        $pointer = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secret)
        # TLS/JSON requires a temporary managed string. Never output it at the call site.
        return [Runtime.InteropServices.Marshal]::PtrToStringBSTR($pointer)
    } finally {
        if ($pointer -ne [IntPtr]::Zero) { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($pointer) }
        if ($null -ne $secret) { $secret.Dispose() }
    }
}

function New-NabtaHttpClient {
    Add-Type -AssemblyName System.Net.Http
    $handler = New-Object System.Net.Http.HttpClientHandler
    $handler.AllowAutoRedirect = $false
    $handler.UseCookies = $false
    $handler.UseDefaultCredentials = $false
    $client = New-Object System.Net.Http.HttpClient -ArgumentList $handler
    $client.Timeout = [TimeSpan]::FromSeconds(30)
    return $client
}

function Invoke-NabtaHttp {
    param($Client, [string]$BaseUrl, [string]$ApiKey, [string]$Path,
          [string]$Method = 'POST', [AllowNull()][object]$Body = $null, [string]$AccessToken = '')
    $request = $null; $response = $null; $json = $null; $raw = $null
    try {
        $request = New-Object System.Net.Http.HttpRequestMessage -ArgumentList @(
            (New-Object System.Net.Http.HttpMethod -ArgumentList $Method), ($BaseUrl + $Path))
        [void]$request.Headers.TryAddWithoutValidation('apikey', $ApiKey)
        [void]$request.Headers.TryAddWithoutValidation('Accept', 'application/json')
        if (-not [string]::IsNullOrWhiteSpace($AccessToken)) {
            $request.Headers.Authorization = New-Object System.Net.Http.Headers.AuthenticationHeaderValue -ArgumentList @('Bearer', $AccessToken)
        }
        if ($null -ne $Body) {
            $json = ConvertTo-Json -InputObject $Body -Depth 30 -Compress
            $request.Content = New-Object System.Net.Http.StringContent -ArgumentList @($json, [Text.Encoding]::UTF8, 'application/json')
        }
        $response = $Client.SendAsync($request).GetAwaiter().GetResult()
        $status = [int]$response.StatusCode
        $raw = $response.Content.ReadAsStringAsync().GetAwaiter().GetResult()
        $data = $null; $shape = 'empty'
        if (-not [string]::IsNullOrWhiteSpace($raw)) {
            try {
                if ($raw.TrimStart().StartsWith('[')) {
                    # PS 5.1 and 7 enumerate root JSON arrays differently. Normalize
                    # after assignment so [] stays empty and [one] stays a list.
                    $parsed = ConvertFrom-Json -InputObject $raw
                    $data = @()
                    if ($null -ne $parsed) { $data = @($parsed) }
                    $shape = 'array'
                } elseif ($raw.TrimStart().StartsWith('{')) {
                    $data = ConvertFrom-Json -InputObject $raw; $shape = 'object'
                } else { $shape = 'invalid' }
            } catch { $shape = 'invalid' }
        }
        return [pscustomobject]@{ Status = $status; Data = $data; Shape = $shape; TransportError = $false }
    } catch {
        # Never return exception/message/request/response bodies: they can contain secrets.
        return [pscustomobject]@{ Status = 0; Data = $null; Shape = 'empty'; TransportError = $true }
    } finally {
        $json = $null; $raw = $null; $parsed = $null; $ApiKey = $null; $AccessToken = $null; $Body = $null
        if ($null -ne $response) { $response.Dispose() }
        if ($null -ne $request) { $request.Dispose() }
    }
}

function Get-NabtaSafeStatus {
    param($Response)
    if ($Response.TransportError) { return 'Network/TLS/timeout failure (details suppressed)' }
    $code = [string](Get-NabtaField $Response.Data 'error_code')
    if ([string]::IsNullOrEmpty($code)) { $code = [string](Get-NabtaField $Response.Data 'code') }
    $safeCodes = @('42501','28000','22023','P0002','invalid_credentials','email_not_confirmed',
        'refresh_token_not_found','refresh_token_already_used','refresh_token_expired','session_not_found',
        'session_expired','over_request_rate_limit','over_email_send_rate_limit','request_timeout',
        'captcha_failed','mfa_verification_required','invalid_api_key','bad_jwt','user_banned')
    if ([string]::IsNullOrEmpty($code)) { $code = 'none' }
    elseif ($code -cnotmatch '^PGRST[0-9]{3}$' -and $code -cnotin $safeCodes) { $code = 'unrecognized' }
    return ('HTTP {0}; code {1}' -f $Response.Status, $code)
}

function Add-NabtaResult {
    param($Results, [string]$Persona, [string]$Name, [ValidateSet('PASS','FAIL','SKIP')][string]$Result, [string]$Detail = '')
    [void]$Results.Add([pscustomobject]@{ Persona = $Persona; Test = $Name; Result = $Result; Detail = $Detail })
    $color = switch ($Result) { 'PASS' { 'Green' } 'FAIL' { 'Red' } default { 'Yellow' } }
    Write-Host ('[{0}] {1}: {2} {3}' -f $Result, $Persona, $Name, $Detail) -ForegroundColor $color
}

function Test-NabtaSession {
    param($Session, [string]$Email, [string]$ExpectedId = '')
    $user = Get-NabtaField $Session 'user'
    $id = [string](Get-NabtaField $user 'id')
    $guid = [Guid]::Empty
    $claims = ConvertFrom-NabtaJwt ([string](Get-NabtaField $Session 'access_token'))
    $epoch = [DateTime]::SpecifyKind([DateTime]'1970-01-01', [DateTimeKind]::Utc)
    $now = [long]([DateTime]::UtcNow.Subtract($epoch).TotalSeconds)
    $expiry = 0L; $duration = 0L
    return ([Guid]::TryParse($id, [ref]$guid) -and $guid -ne [Guid]::Empty -and
        ([string](Get-NabtaField $user 'email')) -ieq $Email -and
        ([string]::IsNullOrEmpty($ExpectedId) -or $id -eq $ExpectedId) -and
        (Get-NabtaField $Session 'token_type') -ieq 'bearer' -and
        -not [string]::IsNullOrWhiteSpace([string](Get-NabtaField $Session 'refresh_token')) -and
        [long]::TryParse([string](Get-NabtaField $Session 'expires_in'), [ref]$duration) -and $duration -gt 0 -and
        (Get-NabtaField $claims 'sub') -eq $id -and (Get-NabtaField $claims 'role') -ceq 'authenticated' -and
        [long]::TryParse([string](Get-NabtaField $claims 'exp'), [ref]$expiry) -and $expiry -gt $now)
}

function Test-NabtaReadShape {
    param($Response, [string]$Resource, [string]$FarmId, [string]$UserId, [string]$Role, [string]$Id = '')
    if ($Response.Status -ne 200) { return $false }
    $data = $Response.Data
    $lists = @('team','scans','plans','missions','fleet','contracts','payments','maintenance')
    if ($Resource -in $lists) {
        if ($Response.Shape -ne 'array') { return $false }
        $required = @{
            team = @('user_id','role'); scans = @('scan_id','farm_id','status')
            plans = @('plan_id','farm_id','status'); missions = @('mission_id','farm_id','executor_id','status')
            fleet = @('machine_id','owned_by_this_farm','available_now'); contracts = @('contract_id','farm_id')
            payments = @('payment_id','contract_id'); maintenance = @('maintenance_id','machine_id')
        }
        foreach ($row in $data) {
            foreach ($field in $required[$Resource]) {
                if (-not (Test-NabtaField $row $field)) { return $false }
            }
            if (Test-NabtaField $row 'farm_id') {
                if ([string](Get-NabtaField $row 'farm_id') -ne $FarmId) { return $false }
            }
            if ($Resource -eq 'team' -and ((Test-NabtaField $row 'phone') -or
                ($Role -eq 'executor' -and (Get-NabtaField $row 'user_id') -ne $UserId))) { return $false }
            if ($Resource -eq 'missions' -and $Role -eq 'executor' -and (Get-NabtaField $row 'executor_id') -ne $UserId) { return $false }
            if ($Resource -eq 'fleet') {
                foreach ($field in @('purchase_cost','purchase_date','owner_farm_id')) {
                    if (Test-NabtaField $row $field) { return $false }
                }
            }
            if ($Resource -eq 'maintenance' -and $Role -ne 'owner' -and (Test-NabtaField $row 'cost')) { return $false }
            if ($Resource -eq 'plans' -and $Role -eq 'executor') {
                foreach ($field in @('estimated_cost','blanket_cost_estimate','farm_area_snapshot')) {
                    if (Test-NabtaField $row $field) { return $false }
                }
            }
        }
        if ($Resource -eq 'team') {
            return (@($data | Where-Object { (Get-NabtaField $_ 'user_id') -eq $UserId }).Count -eq 1)
        }
        return $true # Empty authorized collections are valid; detail tests SKIP explicitly.
    }
    if ($Response.Shape -ne 'object') { return $false }
    switch ($Resource) {
        'farm' {
            $farm = Get-NabtaField $data 'farm'
            return ([string](Get-NabtaField $farm 'farm_id') -eq $FarmId -and
                (Get-NabtaField $farm 'demo_key') -ceq 'delta-farm-phase4' -and
                (Test-NabtaField $data 'blocks') -and (Test-NabtaField $data 'zones') -and
                (Test-NabtaField $data 'plantings') -and
                ($Role -ne 'executor' -or @(Get-NabtaField $data 'plantings').Count -eq 0))
        }
        'catalog' {
            if (-not (Test-NabtaField $data 'crops') -or -not (Test-NabtaField $data 'targets') -or
                -not (Test-NabtaField $data 'products') -or -not (Test-NabtaField $data 'units')) { return $false }
            $products = @(Get-NabtaField $data 'products')
            if ($products.Count -eq 0) { return $false }
            foreach ($product in $products) {
                if ((Test-NabtaField $product 'unit_price') -ne ($Role -ne 'executor')) { return $false }
            }
            return $true
        }
        'plan' {
            $plan = Get-NabtaField $data 'plan'
            if ([string](Get-NabtaField $plan 'farm_id') -ne $FarmId -or
                [string](Get-NabtaField $plan 'plan_id') -ne $Id -or -not (Test-NabtaField $data 'items')) { return $false }
            if ($Role -eq 'executor') {
                foreach ($field in @('estimated_cost','blanket_cost_estimate','farm_area_snapshot')) {
                    if (Test-NabtaField $plan $field) { return $false }
                }
                if (Test-NabtaField $data 'summary') { return $false }
                foreach ($item in @(Get-NabtaField $data 'items')) {
                    if (Test-NabtaField $item 'unit_price_snapshot') { return $false }
                }
            } elseif (-not (Test-NabtaField $data 'summary')) { return $false }
            return $true
        }
        'mission' {
            $mission = Get-NabtaField $data 'mission'
            if ([string](Get-NabtaField $mission 'farm_id') -ne $FarmId -or
                [string](Get-NabtaField $mission 'mission_id') -ne $Id -or
                ($Role -eq 'executor' -and (Get-NabtaField $mission 'executor_id') -ne $UserId)) { return $false }
            foreach ($field in @('items','tasks','loads','alerts','applications')) {
                if (-not (Test-NabtaField $data $field)) { return $false }
            }
            foreach ($item in @(Get-NabtaField $data 'items')) {
                if (Test-NabtaField $item 'unit_price_snapshot') { return $false }
            }
            return $true
        }
        'map' {
            $scan = Get-NabtaField $data 'scan'
            return ([string](Get-NabtaField $scan 'farm_id') -eq $FarmId -and
                [string](Get-NabtaField $scan 'scan_id') -eq $Id -and (Test-NabtaField $data 'readings'))
        }
        'report' { return ([string](Get-NabtaField $data 'plan_id') -eq $Id -and (Test-NabtaField $data 'items') -and
            (Test-NabtaField $data 'completion_pct') -and (Test-NabtaField $data 'actual_recorded_savings_egp')) }
        'comparison' { return ([string](Get-NabtaField $data 'scan_id') -eq $Id -and (Test-NabtaField $data 'parent_scan_id') -and (Test-NabtaField $data 'zones')) }
        'touchups' { return ([string](Get-NabtaField $data 'scan_id') -eq $Id -and (Test-NabtaField $data 'recommendations')) }
    }
    return $false
}

function Invoke-NabtaLiveApiValidation {
    $results = New-Object 'System.Collections.Generic.List[object]'
    $client = $null; $apiKey = $null; $session = $null; $state = $null
    $oldTls = [Net.ServicePointManager]::SecurityProtocol
    $farmAnchor = ''; $identities = @{}
    try {
        Write-Host 'Nabta live API validation: interactive Auth sessions and read-only business RPCs.'
        $urlText = (Read-Host 'Supabase project URL (https://PROJECT_REF.supabase.co)').Trim()
        $uri = $null
        if (-not [Uri]::TryCreate($urlText, [UriKind]::Absolute, [ref]$uri) -or $uri.Scheme -ne 'https' -or
            -not [string]::IsNullOrEmpty($uri.UserInfo) -or $uri.AbsolutePath -ne '/' -or
            -not [string]::IsNullOrEmpty($uri.Query) -or -not [string]::IsNullOrEmpty($uri.Fragment)) {
            Add-NabtaResult $results 'Setup' 'Project URL' 'FAIL' 'Enter an HTTPS project root URL, without credentials/path/query.'
            return 1
        }
        $baseUrl = $uri.AbsoluteUri.TrimEnd('/')
        Write-Host ('Target: {0}' -f $baseUrl)
        $apiKey = (Read-NabtaSecret 'Publishable API key or legacy anon key (hidden)').Trim()
        if (-not (Test-NabtaPublicKey $apiKey)) {
            Add-NabtaResult $results 'Setup' 'Nonprivileged API key' 'FAIL' 'Only sb_publishable_ keys or legacy JWT keys with role anon are accepted.'
            return 1
        }
        [Net.ServicePointManager]::SecurityProtocol = $oldTls -bor [Net.SecurityProtocolType]::Tls12
        $client = New-NabtaHttpClient

        foreach ($rpc in @('nabta_context','nabta_read','nabta_payback','nabta_command')) {
            $payload = @{}
            if ($rpc -eq 'nabta_read') { $payload = @{ p_resource = 'farm'; p_id = $null } }
            if ($rpc -eq 'nabta_command') {
                # Unknown action cannot mutate business rows even if anonymous grants regress.
                $payload = @{ p_action = '__live_api_negative_probe__'; p_request_key = [Guid]::NewGuid().ToString(); p_payload = @{} }
            }
            $response = Invoke-NabtaHttp $client $baseUrl $apiKey ('/rest/v1/rpc/' + $rpc) -Body $payload
            $code = [string](Get-NabtaField $response.Data 'code')
            $denied = ($response.Status -in @(401,403) -and $code -in @('42501','28000','PGRST301','PGRST302','PGRST303'))
            Add-NabtaResult $results 'Anonymous' ($rpc + ' denied') $(if ($denied) { 'PASS' } else { 'FAIL' }) (Get-NabtaSafeStatus $response)
        }

        foreach ($role in @('owner','manager','operator','executor')) {
            $email = $role + '@nabta.example'
            $session = $null; $state = @{ AccessToken = ''; RefreshToken = ''; SignedOut = $false }
            try {
                $password = $null; $loginBody = $null
                try {
                    $password = Read-NabtaSecret ('Password for ' + $email + ' (hidden)')
                    $loginBody = @{ email = $email; password = $password }
                    $response = Invoke-NabtaHttp $client $baseUrl $apiKey '/auth/v1/token?grant_type=password' -Body $loginBody
                } finally { if ($null -ne $loginBody) { $loginBody.Clear() }; $password = $null; $loginBody = $null }
                $session = $response.Data
                # Retain any issued tokens for best-effort cleanup even if validation fails.
                $state.AccessToken = [string](Get-NabtaField $session 'access_token')
                $state.RefreshToken = [string](Get-NabtaField $session 'refresh_token')
                $valid = ($response.Status -eq 200 -and (Test-NabtaSession $session $email))
                Add-NabtaResult $results $role 'Password sign-in and session claims' $(if ($valid) { 'PASS' } else { 'FAIL' }) (Get-NabtaSafeStatus $response)
                if (-not $valid) {
                    Add-NabtaResult $results $role 'Dependent persona checks' 'SKIP' 'No validated session; failure above keeps the run unsuccessful.'
                    continue
                }
                $userId = [string](Get-NabtaField (Get-NabtaField $session 'user') 'id')
                $identities[$role] = $userId
                $response = Invoke-NabtaHttp $client $baseUrl $apiKey '/auth/v1/user' -Method 'GET' -AccessToken $state.AccessToken
                $valid = ($response.Status -eq 200 -and (Get-NabtaField $response.Data 'id') -eq $userId -and
                    (Get-NabtaField $response.Data 'email') -ieq $email)
                Add-NabtaResult $results $role 'Server validates access token (GET user)' $(if ($valid) { 'PASS' } else { 'FAIL' }) (Get-NabtaSafeStatus $response)
                if (-not $valid) { continue }

                $response = Invoke-NabtaHttp $client $baseUrl $apiKey '/rest/v1/rpc/nabta_context' -Body @{} -AccessToken $state.AccessToken
                $context = $response.Data; $trustedProfile = Get-NabtaField $context 'profile'
                $farmId = [string](Get-NabtaField $trustedProfile 'farm_id')
                $valid = ($response.Status -eq 200 -and (Get-NabtaField $trustedProfile 'user_id') -eq $userId -and
                    (Get-NabtaField $trustedProfile 'role') -ceq $role -and (Get-NabtaField $trustedProfile 'is_active') -eq $true -and
                    $farmId -cmatch '^[1-9][0-9]*$' -and (Test-NabtaField $context 'permissions') -and
                    (Test-NabtaField $context 'assigned_tasks') -and (Test-NabtaField $context 'assigned_mission_ids'))
                Add-NabtaResult $results $role 'Trusted identity, active role and farm context' $(if ($valid) { 'PASS' } else { 'FAIL' }) (Get-NabtaSafeStatus $response)
                if (-not $valid) { continue }
                if ($role -eq 'owner') { $farmAnchor = $farmId }
                if ([string]::IsNullOrEmpty($farmAnchor)) {
                    Add-NabtaResult $results $role 'Same farm as Owner' 'SKIP' 'Owner context unavailable; run already has a failure.'
                } else {
                    Add-NabtaResult $results $role 'Same farm as Owner' $(if ($farmId -eq $farmAnchor) { 'PASS' } else { 'FAIL' })
                }

                $cache = @{}
                $resources = @('farm','team','catalog','scans','plans','missions','fleet')
                if ($role -ne 'executor') { $resources += 'maintenance' }
                if ($role -eq 'owner') { $resources += @('contracts','payments') }
                foreach ($resource in $resources) {
                    $response = Invoke-NabtaHttp $client $baseUrl $apiKey '/rest/v1/rpc/nabta_read' -Body @{ p_resource = $resource; p_id = $null } -AccessToken $state.AccessToken
                    $valid = Test-NabtaReadShape $response $resource $farmId $userId $role
                    Add-NabtaResult $results $role ('Read ' + $resource + ' and projection') $(if ($valid) { 'PASS' } else { 'FAIL' }) (Get-NabtaSafeStatus $response)
                    if ($valid) { $cache[$resource] = $response.Data }
                }
                $plan = $cache['plans'] | Select-Object -First 1
                $mission = $cache['missions'] | Select-Object -First 1
                $scan = $cache['scans'] | Select-Object -First 1
                $followup = $cache['scans'] | Where-Object { $null -ne (Get-NabtaField $_ 'parent_scan_id') -and (Get-NabtaField $_ 'status') -eq 'completed' } | Select-Object -First 1
                $details = @{ plan = [string](Get-NabtaField $plan 'plan_id'); mission = [string](Get-NabtaField $mission 'mission_id') }
                if ($role -ne 'executor') {
                    $details['report'] = $details['plan']; $details['map'] = [string](Get-NabtaField $scan 'scan_id')
                    $details['comparison'] = [string](Get-NabtaField $followup 'scan_id'); $details['touchups'] = $details['comparison']
                }
                foreach ($resource in @($details.Keys | Sort-Object)) {
                    $id = $details[$resource]
                    if ([string]::IsNullOrEmpty($id)) {
                        Add-NabtaResult $results $role ('Read ' + $resource) 'SKIP' 'No eligible existing visible record; no fixture is created.'
                        continue
                    }
                    $response = Invoke-NabtaHttp $client $baseUrl $apiKey '/rest/v1/rpc/nabta_read' -Body @{ p_resource = $resource; p_id = $id } -AccessToken $state.AccessToken
                    $valid = Test-NabtaReadShape $response $resource $farmId $userId $role $id
                    Add-NabtaResult $results $role ('Read ' + $resource + ' detail') $(if ($valid) { 'PASS' } else { 'FAIL' }) (Get-NabtaSafeStatus $response)
                }

                $forbidden = @()
                if ($role -ne 'owner') { $forbidden += @('contracts','payments') }
                if ($role -eq 'executor') { $forbidden += @('maintenance','map','report','comparison','touchups') }
                foreach ($resource in $forbidden) {
                    # Role gates precede ID lookups. A null ID must still yield 42501, not P0002.
                    $response = Invoke-NabtaHttp $client $baseUrl $apiKey '/rest/v1/rpc/nabta_read' -Body @{ p_resource = $resource; p_id = $null } -AccessToken $state.AccessToken
                    $valid = ($response.Status -eq 403 -and (Get-NabtaField $response.Data 'code') -ceq '42501')
                    Add-NabtaResult $results $role ('Denied ' + $resource) $(if ($valid) { 'PASS' } else { 'FAIL' }) (Get-NabtaSafeStatus $response)
                }
                $response = Invoke-NabtaHttp $client $baseUrl $apiKey '/rest/v1/rpc/nabta_payback' -Body @{
                    p_spend_per_feddan = 25000; p_saving_pct = 20; p_workers = 6; p_model = 'lease_to_own'
                } -AccessToken $state.AccessToken
                if ($role -eq 'owner') {
                    $valid = ($response.Status -eq 200 -and (Get-NabtaField $response.Data 'is_projection') -eq $true -and
                        (Get-NabtaField $response.Data 'is_demo_assumption') -eq $true -and (Test-NabtaField $response.Data 'drones') -and
                        (Test-NabtaField $response.Data 'robots') -and (Test-NabtaField $response.Data 'annual_net_estimate_egp'))
                } else { $valid = ($response.Status -eq 403 -and (Get-NabtaField $response.Data 'code') -ceq '42501') }
                Add-NabtaResult $results $role 'Payback Owner-only access' $(if ($valid) { 'PASS' } else { 'FAIL' }) (Get-NabtaSafeStatus $response)

                $response = Invoke-NabtaHttp $client $baseUrl $apiKey '/auth/v1/token?grant_type=refresh_token' -Body @{ refresh_token = $state.RefreshToken }
                $refreshed = $response.Data
                $valid = ($response.Status -eq 200 -and (Test-NabtaSession $refreshed $email $userId))
                if ($response.Status -eq 200 -and -not [string]::IsNullOrWhiteSpace([string](Get-NabtaField $refreshed 'access_token'))) {
                    $state.AccessToken = [string](Get-NabtaField $refreshed 'access_token'); $state.RefreshToken = [string](Get-NabtaField $refreshed 'refresh_token')
                }
                Add-NabtaResult $results $role 'Refresh session with same identity' $(if ($valid) { 'PASS' } else { 'FAIL' }) (Get-NabtaSafeStatus $response)
                if ($valid) {
                    $response = Invoke-NabtaHttp $client $baseUrl $apiKey '/auth/v1/user' -Method 'GET' -AccessToken $state.AccessToken
                    $validUser = ($response.Status -eq 200 -and (Get-NabtaField $response.Data 'id') -eq $userId -and (Get-NabtaField $response.Data 'email') -ieq $email)
                    Add-NabtaResult $results $role 'Refreshed token validated by Auth' $(if ($validUser) { 'PASS' } else { 'FAIL' }) (Get-NabtaSafeStatus $response)
                    $response = Invoke-NabtaHttp $client $baseUrl $apiKey '/rest/v1/rpc/nabta_context' -Body @{} -AccessToken $state.AccessToken
                    $p = Get-NabtaField $response.Data 'profile'
                    $same = ($response.Status -eq 200 -and (Get-NabtaField $p 'user_id') -eq $userId -and
                        (Get-NabtaField $p 'role') -ceq $role -and [string](Get-NabtaField $p 'farm_id') -eq $farmId -and (Get-NabtaField $p 'is_active') -eq $true)
                    Add-NabtaResult $results $role 'Refreshed token retains trusted context' $(if ($same) { 'PASS' } else { 'FAIL' }) (Get-NabtaSafeStatus $response)
                }
                $response = Invoke-NabtaHttp $client $baseUrl $apiKey '/auth/v1/logout?scope=local' -Body @{} -AccessToken $state.AccessToken
                $signedOut = ($response.Status -in @(200,204))
                Add-NabtaResult $results $role 'Sign out this test session only' $(if ($signedOut) { 'PASS' } else { 'FAIL' }) (Get-NabtaSafeStatus $response)
                if ($signedOut) {
                    $response = Invoke-NabtaHttp $client $baseUrl $apiKey '/auth/v1/token?grant_type=refresh_token' -Body @{ refresh_token = $state.RefreshToken }
                    $code = [string](Get-NabtaField $response.Data 'error_code')
                    $oauthError = [string](Get-NabtaField $response.Data 'error')
                    $revoked = ($response.Status -in @(400,401,403) -and ($code -in @('refresh_token_not_found','refresh_token_already_used','session_not_found','session_expired','refresh_token_expired') -or $oauthError -eq 'invalid_grant'))
                    Add-NabtaResult $results $role 'Refresh rejected after local sign-out' $(if ($revoked) { 'PASS' } else { 'FAIL' }) (Get-NabtaSafeStatus $response)
                    $state.SignedOut = $revoked
                    if ($response.Status -eq 200) {
                        $state.AccessToken = [string](Get-NabtaField $response.Data 'access_token'); $state.RefreshToken = [string](Get-NabtaField $response.Data 'refresh_token')
                    }
                }
            } catch {
                Add-NabtaResult $results $role 'Persona checks interrupted' 'FAIL' 'Unexpected local/response error; sensitive details suppressed.'
            } finally {
                if (-not $state.SignedOut -and -not [string]::IsNullOrWhiteSpace($state.AccessToken)) {
                    $cleanup = Invoke-NabtaHttp $client $baseUrl $apiKey '/auth/v1/logout?scope=local' -Body @{} -AccessToken $state.AccessToken
                    Add-NabtaResult $results $role 'Best-effort session cleanup' $(if ($cleanup.Status -in @(200,204)) { 'PASS' } else { 'FAIL' }) (Get-NabtaSafeStatus $cleanup)
                }
                $state.Clear(); $session = $null; $refreshed = $null; $response = $null; $cleanup = $null
            }
        }
        $unique = @($identities.Values | Select-Object -Unique)
        Add-NabtaResult $results 'Accounts' 'Four distinct authenticated identities' $(if ($identities.Count -eq 4 -and $unique.Count -eq 4) { 'PASS' } else { 'FAIL' })
    } catch {
        Add-NabtaResult $results 'Setup' 'Validation interrupted' 'FAIL' 'Local/setup error; sensitive details suppressed.'
    } finally {
        $apiKey = $null; $session = $null; $state = $null
        if ($null -ne $client) { $client.Dispose() }
        [Net.ServicePointManager]::SecurityProtocol = $oldTls
        Write-Host ''
        Write-Host 'PASS/FAIL summary (no credentials or business records printed)'
        $results | Select-Object Persona,Test,Result,Detail | Format-Table -AutoSize -Wrap | Out-Host
        $passes = @($results | Where-Object { $_.Result -eq 'PASS' }).Count
        $failures = @($results | Where-Object { $_.Result -eq 'FAIL' }).Count
        $skips = @($results | Where-Object { $_.Result -eq 'SKIP' }).Count
        Write-Host ('PASS: {0}  FAIL: {1}  SKIP: {2}' -f $passes, $failures, $skips)
        Write-Host 'SKIP is not PASS. Existing access JWTs may remain valid until expiry after sign-out.'
    }
    if (@($results | Where-Object { $_.Result -eq 'FAIL' }).Count -gt 0) { return 1 }
    return 0
}

exit (Invoke-NabtaLiveApiValidation)
