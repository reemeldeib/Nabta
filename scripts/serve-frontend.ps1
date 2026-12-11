#Requires -Version 5.1
<# Local development only. Serves frontend files on loopback; no SQL/API proxy. #>
[CmdletBinding()]
param([ValidateRange(1024,65535)][int]$Port = 8000, [switch]$Tests, [string]$PGlitePath = '', [switch]$Production)
$ErrorActionPreference = 'Stop'
$frontendRoot = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\frontend'))
if ($Production) {
    if ($Tests) { throw 'Production and Tests modes cannot be combined.' }
    $frontendRoot = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\dist'))
    if (-not [IO.File]::Exists((Join-Path $frontendRoot 'index.html'))) { throw 'Run node scripts/build-explorers.cjs first.' }
}
$prefix = $frontendRoot.TrimEnd('\') + '\'
$repoRoot = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$responseHeaders = "X-Content-Type-Options: nosniff`r`nReferrer-Policy: strict-origin-when-cross-origin`r`n"
if ($Production) {
    $deploymentConfig = Get-Content -LiteralPath (Join-Path $repoRoot 'vercel.json') -Raw | ConvertFrom-Json
    $responseHeaders = ''
    foreach ($entry in $deploymentConfig.headers[0].headers) {
        if ($entry.key -ne 'Cache-Control') { $responseHeaders += ('{0}: {1}' -f $entry.key,$entry.value) + "`r`n" }
    }
}
$fixtures = @{
    'initial.sql'='supabase\migrations\20261210000100_initial_schema.sql'
    'authorization.sql'='supabase\migrations\20261210000200_authorization.sql'
    'workflows.sql'='supabase\migrations\20261210000300_backend_workflows.sql'
    'seed.sql'='supabase\seed.sql'; 'auth-seed.sql'='supabase\seed_authenticated_demo.sql'
}
$listener = New-Object Net.Sockets.TcpListener -ArgumentList ([Net.IPAddress]::Loopback),$Port
$types = @{ '.html'='text/html; charset=utf-8'; '.js'='text/javascript; charset=utf-8'; '.css'='text/css; charset=utf-8'; '.txt'='text/plain; charset=utf-8'; '.svg'='image/svg+xml'; '.png'='image/png'; '.ico'='image/x-icon' }
try {
    $listener.Start()
    Write-Host ('Nabta: http://localhost:{0}/  (Ctrl+C to stop)' -f $Port)
    while ($true) {
        $connection = $listener.AcceptTcpClient()
        $stream = $null; $reader = $null
        try {
            $connection.ReceiveTimeout = 5000
            $stream = $connection.GetStream()
            $reader = New-Object IO.StreamReader -ArgumentList $stream,([Text.Encoding]::ASCII),$false,1024,$true
            $request = $reader.ReadLine()
            if ([string]::IsNullOrEmpty($request)) { continue }
            $parts = $request.Split(' ')
            $headerLength = $request.Length
            while ($true) {
                $header = $reader.ReadLine()
                if ([string]::IsNullOrEmpty($header)) { break }
                $headerLength += $header.Length
                if ($headerLength -gt 32768) { throw 'Oversized local request' }
            }
            $status = '200 OK'; $contentType = 'text/plain; charset=utf-8'; $body = [byte[]]@()
            if ($parts.Length -lt 2 -or $parts[0] -notin @('GET','HEAD')) {
                $status = '405 Method Not Allowed'
            } else {
                $relative = [Uri]::UnescapeDataString($parts[1].Split('?')[0]).TrimStart('/')
                if ($relative -eq '') { $relative = 'index.html' }
                elseif ($relative.EndsWith('/')) { $relative += 'index.html' }
                elseif ($relative -in @('backend','database')) { $relative += '/index.html' }
                $target = [IO.Path]::GetFullPath((Join-Path $frontendRoot $relative))
                $extension = [IO.Path]::GetExtension($target).ToLowerInvariant()
                if ($Tests -and $relative.StartsWith('__fixtures/')) {
                    $name = $relative.Substring(11)
                    if ($fixtures.ContainsKey($name)) { $target=Join-Path $repoRoot $fixtures[$name]; $body=[IO.File]::ReadAllBytes($target) }
                    else { $status='404 Not Found' }
                } elseif ($Tests -and $PGlitePath -and $relative.StartsWith('__runtime/')) {
                    $runtimeRoot=[IO.Path]::GetFullPath($PGlitePath).TrimEnd('\')+'\'
                    $target=[IO.Path]::GetFullPath((Join-Path $runtimeRoot $relative.Substring(10)))
                    if (-not $target.StartsWith($runtimeRoot,[StringComparison]::OrdinalIgnoreCase) -or -not [IO.File]::Exists($target)) { $status='404 Not Found' }
                    else {
                        $body=[IO.File]::ReadAllBytes($target)
                        $contentType=if($target.EndsWith('.js')){'text/javascript'}elseif($target.EndsWith('.wasm')){'application/wasm'}else{'application/octet-stream'}
                    }
                } elseif (-not $target.StartsWith($prefix,[StringComparison]::OrdinalIgnoreCase) -or -not $types.ContainsKey($extension)) {
                    $status = '403 Forbidden'
                } elseif (-not [IO.File]::Exists($target)) {
                    $status = '404 Not Found'
                } else {
                    $body = [IO.File]::ReadAllBytes($target)
                    $contentType = $types[$extension]
                }
            }
            if ($status -ne '200 OK') { $body = [Text.Encoding]::UTF8.GetBytes($status) }
            $headers = "HTTP/1.1 $status`r`nContent-Type: $contentType`r`nContent-Length: $($body.Length)`r`nConnection: close`r`nCache-Control: no-store`r`n" + $responseHeaders + "`r`n"
            $bytes = [Text.Encoding]::ASCII.GetBytes($headers)
            $stream.Write($bytes,0,$bytes.Length)
            if ($parts[0] -ne 'HEAD') { $stream.Write($body,0,$body.Length) }
            $stream.Flush()
        } catch {
            # Disconnected/idle clients are normal; never print request headers.
        } finally {
            if ($null -ne $reader) { $reader.Dispose() }
            if ($null -ne $stream) { $stream.Dispose() }
            $connection.Dispose()
        }
    }
} finally { $listener.Stop() }
