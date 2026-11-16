# One-click connect: start MCP + Quick Tunnel, verify auth, copy the MCP address.
$ErrorActionPreference = 'Stop'
Import-Module "$env:WINDIR\System32\WindowsPowerShell\v1.0\Modules\Microsoft.PowerShell.Security\Microsoft.PowerShell.Security.psd1"
. (Join-Path $PSScriptRoot 'session-common.ps1')

$mutex = New-Object Threading.Mutex($false, 'Local\HarkDesktopConnection8000')
if (-not $mutex.WaitOne(0)) { throw 'Another connect/disconnect is running. Retry shortly.' }
$started = @()
try {
    $server = Owned 'server'; $tunnel = Owned 'tunnel'
    $addressFile = Join-Path $root 'address.txt'

    # Reuse a healthy existing session instead of starting a second one.
    if ($server -and $tunnel -and (Test-Path -LiteralPath $addressFile)) {
        $address = (Get-Content -LiteralPath $addressFile -Raw).Trim()
        if (-not (Healthy $address)) { throw 'Existing session is unhealthy. Run disconnect, then connect again.' }
        try { Set-Clipboard -Value $address } catch { }
        Write-Host "Already connected. Address copied: $address"
        return
    }
    if ($server -or $tunnel) { throw 'Partial session exists. Run disconnect, then connect again.' }

    if (Get-NetTCPConnection -LocalPort $Port -State Listen -ErrorAction SilentlyContinue) {
        throw "Port $Port is already in use by another program. Nothing was started or stopped."
    }
    foreach ($file in @('token.dpapi', 'cloudflared.exe', 'uv\uvx.exe', 'start-server.ps1', 'start-tunnel.ps1')) {
        if (-not (Test-Path -LiteralPath (Join-Path $root $file))) { throw "Missing $file (see README: Install)." }
    }
    Remove-Item -LiteralPath $addressFile -Force -ErrorAction SilentlyContinue

    StartOwned 'server'; $started += 'server'
    $ready = $false
    for ($i = 0; $i -lt 120; $i++) {   # up to 60 s (first run downloads windows-mcp)
        if (-not (Owned 'server')) { throw 'MCP server exited. See server-error.log.' }
        if (Healthy "http://127.0.0.1:$Port/mcp") { $ready = $true; break }
        Start-Sleep -Milliseconds 500
    }
    if (-not $ready) { throw 'MCP server startup timed out. See server-error.log.' }

    StartOwned 'tunnel'; $started += 'tunnel'
    $address = $null
    for ($i = 0; $i -lt 90; $i++) {    # up to 45 s
        if (-not (Owned 'tunnel')) { throw 'Tunnel exited. See tunnel-error.log.' }
        $log = Get-Content -LiteralPath (Join-Path $root 'tunnel-error.log') -Raw -ErrorAction SilentlyContinue
        if ($log -match 'https://[a-z0-9-]+\.trycloudflare\.com') {
            $candidate = $Matches[0] + '/mcp'      # no trailing slash
            if (Healthy $candidate) { $address = $candidate; break }
        }
        Start-Sleep -Milliseconds 500
    }
    if (-not $address) { throw 'Tunnel not reachable in time. See tunnel-error.log.' }

    Set-Content -LiteralPath $addressFile -Value $address -Encoding UTF8
    try { Set-Clipboard -Value $address } catch { Write-Warning 'Clipboard unavailable. Copy the address below.' }
    Write-Host "Connected. MCP address: $address"
    Write-Host 'Address copied. The existing Hark token stays valid. Disconnect when done.'
} catch {
    # Clean up only what THIS run started.
    foreach ($name in @('tunnel', 'server')) { if ($started -contains $name) { try { StopOwned $name } catch { } } }
    Write-Host "Connect failed: $($_.Exception.Message)" -ForegroundColor Red
    exit 1
} finally {
    $mutex.ReleaseMutex(); $mutex.Dispose()
}
