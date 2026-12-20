@echo off
setlocal
chcp 65001 >nul
cd /d "%~dp0"
echo.
echo NotLight - Seshat local runtime installer
echo -----------------------------------------
echo This script downloads the official open-source Seshat source code and builds seshat.exe locally.
echo By default ALL large setup payloads stay beside this NotLight checkout:
echo   tools\runtimes\seshat       - final Seshat runtime
echo   tools\toolchains\msys64    - one-time MSYS2 build toolchain (removed after success)
echo   tools\.notlight-setup-temp - temporary setup/build files (removed when setup ends)
echo Nothing is installed through winget and no MSYS2/Seshat payload is intentionally placed on C:.
echo Recommended free space on the NotLight drive during the one-time build: about 3 GB.
echo.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\seshat\install_windows.ps1" %*
set "EXIT_CODE=%ERRORLEVEL%"
echo.
if not "%EXIT_CODE%"=="0" (
  echo Seshat setup failed with exit code %EXIT_CODE%.
) else (
  echo Seshat setup completed successfully.
)
echo.
pause
exit /b %EXIT_CODE%
