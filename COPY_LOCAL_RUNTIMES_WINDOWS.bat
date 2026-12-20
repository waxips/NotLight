@echo off
setlocal
cd /d "%~dp0"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\copy_local_optional_windows.ps1" %*
exit /b %ERRORLEVEL%
