@echo off
setlocal
cd /d "%~dp0"
title NotLight Formula OCR Setup

where powershell.exe >nul 2>&1
if errorlevel 1 (
  echo Windows PowerShell was not found.
  echo Formula OCR setup cannot continue on this system.
  echo.
  pause
  exit /b 1
)

echo NotLight Formula OCR - one-time local setup
echo ===========================================
echo.
echo This downloads a private Python runtime, PaddlePaddle/PaddleX OCR,
echo and PP-FormulaNet_plus-S into THIS NotLight folder only.
echo It does not install Python into Windows or change PATH.
echo.

powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0INSTALL_CPU_RUNTIME.ps1" %*
if errorlevel 1 (
  echo.
  echo Formula OCR setup failed. Nothing was installed system-wide.
  echo Check the exact error above, then run this file again. The installer safely repairs partial setups.
  echo.
  pause
  exit /b 1
)

echo.
echo Formula OCR is ready.
pause
exit /b 0
