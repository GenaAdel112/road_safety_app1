@echo off
title RoadSafety - Node.js API Server (MongoDB Atlas)
echo Starting RoadSafety Node.js API Server...
echo Close this window or press Ctrl+C to stop the server.
echo.
cd /d "%~dp0backend"
node server.js
echo.
echo Server stopped.
pause
