@echo off
setlocal EnableExtensions DisableDelayedExpansion
set "PS=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
if not exist "%PS%" (
  echo Windows PowerShell not found. Run BUILD_WINDOWS.ps1 from PowerShell.
  exit /b 1
)
if not exist "%~dp0BUILD_WINDOWS.ps1" (
  echo Missing BUILD_WINDOWS.ps1. Apply the complete build patch.
  exit /b 1
)
"%PS%" -NoLogo -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "%~dp0BUILD_WINDOWS.ps1" %*
set "RC=%ERRORLEVEL%"
if not "%RC%"=="0" echo NotLight build failed with exit code %RC%. See build-logs or the error above.
exit /b %RC%
