@echo off
title RoadSafety - Server + App Launcher
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0start_app_with_server.ps1" %*
echo.
pause
