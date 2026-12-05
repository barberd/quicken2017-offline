@echo off
rem Quicken 2017 offline patch (R20.5 / R20.6). Run as Administrator.
rem   patch.cmd                       patch, disable updater, update QUICKEN.INI
rem   patch.cmd -KeepUpdater          same, but leave quickenPatch.exe enabled
rem   patch.cmd -QuickenDir "D:\Quicken"   non-default install folder
net session >nul 2>&1
if errorlevel 1 (
  echo This script must be run as Administrator. Right-click patch.cmd and choose "Run as administrator".
  pause
  exit /b 1
)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0patch.ps1" %*
set RC=%ERRORLEVEL%
pause
exit /b %RC%
