@echo off
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -File "%~dp0init-token.ps1"
if errorlevel 1 echo Failed. See message above.
pause
