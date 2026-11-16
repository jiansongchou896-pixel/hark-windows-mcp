# One-click disconnect: stop only the tunnel and MCP processes this tool started
# (verified by PID + creation time + start-script path). Other Codex/MCP services are untouched.
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'session-common.ps1')
$mutex = New-Object Threading.Mutex($false, 'Local\HarkDesktopConnection8000')
if (-not $mutex.WaitOne(0)) { throw 'Another connect/disconnect is running. Retry shortly.' }
try {
    StopOwned 'tunnel'
    StopOwned 'server'
    Remove-Item -LiteralPath (Join-Path $root 'address.txt') -Force -ErrorAction SilentlyContinue
    Write-Host 'Disconnected. Tunnel and desktop service stopped.'
} catch {
    Write-Host "Disconnect failed: $($_.Exception.Message)" -ForegroundColor Red
    exit 1
} finally {
    $mutex.ReleaseMutex(); $mutex.Dispose()
}
