# Starts Windows-MCP (full desktop toolset, 15 tools) on 127.0.0.1:8000 with Bearer auth.
# Launched hidden by connect.ps1; do not run directly unless debugging.
$ErrorActionPreference = 'Stop'
Import-Module "$env:WINDIR\System32\WindowsPowerShell\v1.0\Modules\Microsoft.PowerShell.Security\Microsoft.PowerShell.Security.psd1"
Set-Location -LiteralPath $PSScriptRoot
$env:UV_CACHE_DIR = Join-Path $PSScriptRoot 'cache'
$env:UV_PYTHON_INSTALL_DIR = Join-Path $PSScriptRoot 'python'
$secure = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'token.dpapi') | ConvertTo-SecureString
$env:WINDOWS_MCP_AUTH_KEY = [System.Net.NetworkCredential]::new('', $secure).Password
$tools = 'Screenshot,Snapshot,Click,Type,Scroll,Move,Shortcut,Wait,WaitFor,App,MultiSelect,MultiEdit,DisplayInventory,PowerShell,FileSystem'
& (Join-Path $PSScriptRoot 'uv\uvx.exe') --python 3.13 windows-mcp serve `
    --transport streamable-http --host 127.0.0.1 --port 8000 --tools $tools
