@echo off
setlocal
cd /d "%~dp0"
if "%~1"=="" (
  echo Usage: MAKE_WINDOWS_RELEASE.bat v0.3.0-rc1
  exit /b 2
)
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\make_windows_bootstrap_release.ps1" -Version "%~1"
set "RC=%ERRORLEVEL%"
exit /b %RC%
