# Generates the MCP auth token locally and stores it encrypted with Windows DPAPI
# (current user only) in token.dpapi. The token is never printed or logged.
param([switch]$Force)
$ErrorActionPreference = 'Stop'
Import-Module "$env:WINDIR\System32\WindowsPowerShell\v1.0\Modules\Microsoft.PowerShell.Security\Microsoft.PowerShell.Security.psd1"
$file = Join-Path $PSScriptRoot 'token.dpapi'
if ((Test-Path -LiteralPath $file) -and -not $Force) {
    Write-Host 'token.dpapi already exists. Keeping it. (Use -Force to replace; Hark will then need the new token.)'
    exit 0
}
$bytes = New-Object byte[] 32
$rng = [System.Security.Cryptography.RandomNumberGenerator]::Create()
$rng.GetBytes($bytes); $rng.Dispose()
$token = [Convert]::ToBase64String($bytes).TrimEnd('=').Replace('+', '-').Replace('/', '_')
ConvertTo-SecureString -String $token -AsPlainText -Force | ConvertFrom-SecureString |
    Set-Content -LiteralPath $file -Encoding ASCII
Remove-Variable token, bytes
Write-Host 'Token created and encrypted for the current Windows user. Run copy-token.cmd to paste it into Hark''s secure form.'
