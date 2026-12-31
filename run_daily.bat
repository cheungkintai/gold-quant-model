@echo off
cd /d "%~dp0"
set "PATH=C:\Ruby33-x64\bin;%PATH%"
ruby scripts\fetch_and_compute.rb
if errorlevel 1 (
  echo.
  echo [ERROR] Script exited with error code %errorlevel%.
  pause
  exit /b %errorlevel%
)
echo.
echo [OK] Gold quant signals, dashboard, report & WhatsApp card updated!
