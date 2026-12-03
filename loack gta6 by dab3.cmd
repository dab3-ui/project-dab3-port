@echo off
title loack gta6 by dab3
chcp 65001 >nul
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0loack-gta6-by-dab3.ps1" %*
if errorlevel 1 (
  echo.
  echo  [X] loack launcher failed - read the message above.
  pause
)
