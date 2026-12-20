@echo off
setlocal
cd /d "%~dp0"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\setup_windows_dependencies.ps1" -IncludeOcr -IncludeSeshat %*
set "RC=%ERRORLEVEL%"
if not "%RC%"=="0" (
  echo NotLight setup failed: %RC%
) else (
  echo NotLight setup completed successfully.
)
exit /b %RC%
