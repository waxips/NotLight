@echo off
setlocal
cd /d "%~dp0"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\measure_windows_size.ps1"
if exist "dist\NotLight.exe" powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\measure_windows_size.ps1" -Root "%~dp0dist"
pause
