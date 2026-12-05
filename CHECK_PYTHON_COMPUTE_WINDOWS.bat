@echo off
setlocal
chcp 65001 >nul
cd /d "%~dp0"
title NotLight Python Compute Check

where powershell.exe >nul 2>&1
if errorlevel 1 (
  echo Windows PowerShell was not found.
  pause
  exit /b 1
)

powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\python_compute\windows\CHECK_RUNTIME.ps1"
set "EXIT_CODE=%ERRORLEVEL%"
echo.
if not "%EXIT_CODE%"=="0" (
  echo Python Compute Runtime check failed.
) else (
  echo Python Compute Runtime check passed.
)
echo.
pause
exit /b %EXIT_CODE%
