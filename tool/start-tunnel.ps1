# Starts a Cloudflare Quick Tunnel (random *.trycloudflare.com address) to the local MCP.
# Launched hidden by connect.ps1; the public address is read from tunnel-error.log.
$ErrorActionPreference = 'Stop'
Set-Location -LiteralPath $PSScriptRoot
& (Join-Path $PSScriptRoot 'cloudflared.exe') tunnel --no-autoupdate --url http://127.0.0.1:8000 --http-host-header 127.0.0.1:8000
