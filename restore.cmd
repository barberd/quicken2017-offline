@echo off
rem Undo patch.cmd: restore qwmain.dll, QuickenServices.dll, QUICKEN.INI and quickenPatch.exe. Run as Administrator.
net session >nul 2>&1
if errorlevel 1 (
  echo This script must be run as Administrator. Right-click restore.cmd and choose "Run as administrator".
  pause
  exit /b 1
)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0patch.ps1" -Restore %*
set RC=%ERRORLEVEL%
pause
exit /b %RC%
