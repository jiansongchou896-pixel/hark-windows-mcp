# Shared helpers for connect.ps1 / stop.ps1.
# All files are located relative to this script's directory.
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$Port = 8000

function Get-Token {
    $file = Join-Path $root 'token.dpapi'
    if (-not (Test-Path -LiteralPath $file)) { throw 'token.dpapi not found. Run init-token.cmd first.' }
    $secure = Get-Content -LiteralPath $file | ConvertTo-SecureString
    return [System.Net.NetworkCredential]::new('', $secure).Password
}

# Returns the process this tool started for $name, or $null.
# Identity = PID + creation time + command line containing our own start-<name>.ps1.
function Owned([string]$name) {
    $file = Join-Path $root "$name.session.json"
    if (-not (Test-Path -LiteralPath $file)) { return $null }
    $record = Get-Content -LiteralPath $file -Raw | ConvertFrom-Json
    $proc = Get-CimInstance Win32_Process -Filter "ProcessId=$([int]$record.pid)"
    if (-not $proc) { return $null }
    $expected = Join-Path $root "start-$name.ps1"
    $sameCmd = $proc.CommandLine -like ('*"' + $expected + '"*')
    $sameTime = $proc.CreationDate.ToUniversalTime().ToString('o') -eq $record.created
    if (-not ($sameCmd -and $sameTime)) {
        # PID was reused by an unrelated process: never touch it, just forget the stale record.
        Write-Warning "Stale $name record (PID reused by another process). Record removed, process left untouched."
        Remove-Item -LiteralPath $file -Force -ErrorAction SilentlyContinue
        return $null
    }
    return $proc
}

function StopOwned([string]$name) {
    $proc = Owned $name
    if ($proc) {
        & taskkill.exe /PID $proc.ProcessId /T /F | Out-Null
        if ($LASTEXITCODE -ne 0) { throw "Stop failed: $name (PID $($proc.ProcessId))" }
    }
    foreach ($suffix in @('.session.json', '.pid')) {
        Remove-Item -LiteralPath (Join-Path $root ($name + $suffix)) -Force -ErrorAction SilentlyContinue
    }
}

function StartOwned([string]$name) {
    $path = Join-Path $root "start-$name.ps1"
    $ps = "$env:WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe"
    $proc = Start-Process $ps -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"' + $path + '"')) `
        -WindowStyle Hidden `
        -RedirectStandardOutput (Join-Path $root "$name.log") `
        -RedirectStandardError (Join-Path $root "$name-error.log") -PassThru
    $cim = Get-CimInstance Win32_Process -Filter "ProcessId=$($proc.Id)"
    @{ pid = $proc.Id; created = $cim.CreationDate.ToUniversalTime().ToString('o') } |
        ConvertTo-Json | Set-Content -LiteralPath (Join-Path $root "$name.session.json") -Encoding UTF8
    $proc.Id | Set-Content -LiteralPath (Join-Path $root "$name.pid")
}

# MCP initialize with Bearer auth; true only on HTTP 200 with serverInfo.
function Healthy([string]$url) {
    try {
        $body = '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-03-26","capabilities":{},"clientInfo":{"name":"hark-launcher","version":"1"}}}'
        $r = Invoke-WebRequest -Uri $url -Method Post -UseBasicParsing -TimeoutSec 3 `
            -Headers @{ Authorization = ('Bearer ' + (Get-Token)); Accept = 'application/json, text/event-stream' } `
            -ContentType 'application/json' -Body $body
        return ($r.StatusCode -eq 200 -and $r.Content -match 'serverInfo')
    } catch { return $false }
}
