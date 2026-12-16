@echo off
title RoadSafety AI Deployment Server (YOLO11n)
cd /d "%~dp0"
echo Installing/verifying Python dependencies...
pip install -r requirements.txt
echo Starting YOLO11n Detection API on http://0.0.0.0:8000 ...
python api_server.py
pause
