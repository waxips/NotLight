@echo off
setlocal EnableExtensions DisableDelayedExpansion
cd /d "%~dp0"
title NotLight
set "SETUP_ONLY=0"
if /I "%~1"=="--setup-only" set "SETUP_ONLY=1"
if not exist "NotLight.exe" goto missing
if not exist "NotLight.pck" goto missing
if not exist "SETUP_WINDOWS_DEPENDENCIES.ps1" goto missing
rem Isolate Windows PowerShell from a parent pwsh / CI module search path.
setlocal
set "WINPS=%SystemRoot%\System32\WindowsPowerShell\v1.0"
if not exist "%WINPS%\powershell.exe" goto no_powershell
set "PSModulePath=%WINPS%\Modules"
"%WINPS%\powershell.exe" -NoLogo -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "%~dp0SETUP_WINDOWS_DEPENDENCIES.ps1" -QuietIfReady
if errorlevel 1 goto setup_failed
endlocal
if "%SETUP_ONLY%"=="1" exit /b 0
start "" "%~dp0NotLight.exe"
if errorlevel 1 goto setup_failed
exit /b 0
:missing
echo NotLight.exe, NotLight.pck or setup script is missing. Extract the entire ZIP.
goto failed
:no_powershell
echo Windows PowerShell could not be found.
goto failed
:setup_failed
echo Setup or startup failed. Review the error above and retry START_NOTLIGHT.bat.
:failed
if "%SETUP_ONLY%"=="0" pause
exit /b 1
