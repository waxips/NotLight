@echo off
setlocal
chcp 65001 >nul
cd /d "%~dp0"
title NotLight Python Compute Setup

echo.
echo NotLight - Python Compute Runtime installer
echo -------------------------------------------
echo This installs ONLY the separate local computation runtime used by Formula Actions:
echo   CPython 3.13.15 embeddable x64 ^(official python-3.13.15-embed-amd64.zip^)
echo   SymPy 1.14.0
echo   mpmath 1.3.0
echo.
echo The runtime is stored inside this NotLight checkout under:
echo   tools\python_compute\windows\python
echo.
echo It does NOT use Formula OCR's Python, does NOT install Python into Windows,
echo does NOT change PATH, and does NOT require administrator rights.
echo Downloads are pinned and SHA-256 verified before the live runtime is replaced.
echo.

where powershell.exe >nul 2>&1
if errorlevel 1 (
  echo Windows PowerShell was not found. Setup cannot continue.
  echo.
  pause
  exit /b 1
)

call "%~dp0tools\python_compute\windows\INSTALL_COMPUTE_RUNTIME.bat" %*
set "EXIT_CODE=%ERRORLEVEL%"
echo.
if not "%EXIT_CODE%"=="0" (
  echo Python Compute setup failed with exit code %EXIT_CODE%.
  echo The previous verified runtime, if one existed, was kept/restored.
) else (
  echo Python Compute Runtime is ready for local project testing.
  echo You can open project.godot in Godot 4.4.1 without running START_NOTLIGHT.bat.
)
echo.
pause
exit /b %EXIT_CODE%
