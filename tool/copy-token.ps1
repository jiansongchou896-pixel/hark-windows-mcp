# Copies the decrypted token to the clipboard. Paste it ONLY into Hark's secure credential form.
$ErrorActionPreference = 'Stop'
Import-Module "$env:WINDIR\System32\WindowsPowerShell\v1.0\Modules\Microsoft.PowerShell.Security\Microsoft.PowerShell.Security.psd1"
$file = Join-Path $PSScriptRoot 'token.dpapi'
if (-not (Test-Path -LiteralPath $file)) { Write-Host 'token.dpapi not found. Run init-token.cmd first.' -ForegroundColor Red; exit 1 }
$secure = Get-Content -LiteralPath $file | ConvertTo-SecureString
Set-Clipboard -Value ([System.Net.NetworkCredential]::new('', $secure).Password)
Write-Host 'Token copied. Paste only into Hark''s secure credential form (token only, no "Bearer").'
