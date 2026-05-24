@echo off
cd /d F:\PaverBD\production\backend
python -m uvicorn app.main:app --port 8002 --host 0.0.0.0
