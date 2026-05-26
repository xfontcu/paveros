@echo off
REM PaverOS backend launcher (doble-click amigable)
REM Big Bang ADR-002: solo sesion interactiva del Director puede arrancar backend con SQL Server
cd /d "F:\PaverOS\backend"
echo ============================
echo  PaverOS Backend - puerto 8012
echo ============================
echo Para parar: Ctrl+C
echo.
python -m uvicorn app.main:app --host 127.0.0.1 --port 8012
pause
