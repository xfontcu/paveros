@echo off
title PaverBD Watchdog (Resilient)
chcp 65001 >nul 2>&1
setlocal enabledelayedexpansion

:: ═══════════════════════════════════════════════════════
::  PaverBD — Resilient Watchdog with Exponential Backoff
::  Monitors: SQL Server, Backend (8002), Frontend (3001)
::  Backoff:  30s → 60s → 120s → 300s max
::  Threshold: 5 restarts in 10 minutes → STOP + alert
:: ═══════════════════════════════════════════════════════

set "LOGFILE=F:\PaverBD\production\logs\watchdog.log"
set "ENVFILE=F:\PaverBD\production\.env"
set "INTERVAL=30"
set "BACKOFF=30"
set "BACKOFF_MAX=300"
set "RESTART_COUNT=0"
set "RESTART_WINDOW_SEC=600"
set "RESTART_THRESHOLD=5"
set "FIRST_RESTART_TIME=0"

:: Ensure logs directory exists
mkdir "F:\PaverBD\production\logs" 2>nul

echo.
echo   PaverBD Resilient Watchdog
echo   Backoff: 30s - 60s - 120s - 300s max
echo   Threshold: %RESTART_THRESHOLD% restarts in %RESTART_WINDOW_SEC%s = STOP
echo   Log: %LOGFILE%
echo   Ctrl+C para detener
echo.

call :LOG "Watchdog iniciado"

:LOOP
set "HEALTHY=1"

:: ─── Check SQL Server ───
sc query MSSQLSERVER | find "RUNNING" >nul 2>&1
if %ERRORLEVEL% NEQ 0 (
    call :LOG "[WARN] SQL Server caido. Reiniciando..."
    net start MSSQLSERVER >nul 2>&1
    timeout /t 5 /nobreak >nul
    set "HEALTHY=0"
    call :COUNT_RESTART
    if !RESTART_COUNT! GEQ %RESTART_THRESHOLD% goto :THRESHOLD_EXCEEDED
)

:: ─── Check Backend (8002) ───
curl -s --max-time 5 http://127.0.0.1:8002/health >nul 2>&1
if %ERRORLEVEL% NEQ 0 (
    call :LOG "[WARN] Backend (8002) caido. Reiniciando..."
    FOR /F "tokens=5" %%a IN ('netstat -ano 2^>nul ^| find "8002" ^| find "LISTENING"') DO (
        taskkill /F /PID %%a >nul 2>&1
    )
    timeout /t 2 /nobreak >nul
    start "PaverBD-Backend" /min cmd /c "cd /d F:\PaverBD\production\backend && python -m uvicorn app.main:app --port 8002 --host 0.0.0.0"
    timeout /t 10 /nobreak >nul
    call :LOG "[OK] Backend reiniciado"
    set "HEALTHY=0"
    call :COUNT_RESTART
    if !RESTART_COUNT! GEQ %RESTART_THRESHOLD% goto :THRESHOLD_EXCEEDED
)

:: ─── Check Frontend (3001) ───
curl -s --max-time 5 http://127.0.0.1:3001 >nul 2>&1
if %ERRORLEVEL% NEQ 0 (
    call :LOG "[WARN] Frontend (3001) caido. Reiniciando..."
    FOR /F "tokens=5" %%a IN ('netstat -ano 2^>nul ^| find "3001" ^| find "LISTENING"') DO (
        taskkill /F /PID %%a >nul 2>&1
    )
    timeout /t 2 /nobreak >nul
    start "PaverBD-Frontend" /min cmd /c "cd /d F:\PaverBD\production\frontend && npx vite --port 3001 --host 0.0.0.0"
    timeout /t 5 /nobreak >nul
    call :LOG "[OK] Frontend reiniciado"
    set "HEALTHY=0"
    call :COUNT_RESTART
    if !RESTART_COUNT! GEQ %RESTART_THRESHOLD% goto :THRESHOLD_EXCEEDED
)

:: ─── Backoff Logic ───
if "!HEALTHY!"=="1" (
    :: All healthy — reset backoff
    if !BACKOFF! GTR 30 (
        call :LOG "[OK] Todo saludable. Backoff reseteado a 30s"
    )
    set "BACKOFF=30"
) else (
    :: Something restarted — increase backoff
    call :LOG "[BACKOFF] Esperando !BACKOFF!s antes de siguiente check"
    if !BACKOFF! LSS %BACKOFF_MAX% (
        set /a "BACKOFF=!BACKOFF! * 2"
        if !BACKOFF! GTR %BACKOFF_MAX% set "BACKOFF=%BACKOFF_MAX%"
    )
)

timeout /t !BACKOFF! /nobreak >nul
goto LOOP

:: ═══════════════════════════════════════════════════════
::  THRESHOLD EXCEEDED — too many restarts, stop watchdog
:: ═══════════════════════════════════════════════════════
:THRESHOLD_EXCEEDED
call :LOG "[CRITICAL] %RESTART_THRESHOLD% restarts en %RESTART_WINDOW_SEC%s. Watchdog DETENIDO."
echo.
echo   *** CRITICAL: Demasiados reinicios (%RESTART_THRESHOLD% en %RESTART_WINDOW_SEC%s) ***
echo   *** Watchdog DETENIDO. Revisar logs: %LOGFILE% ***
echo.
call :SEND_ALERT "PaverBD Watchdog CRITICAL" "Se alcanzaron %RESTART_THRESHOLD% reinicios en %RESTART_WINDOW_SEC% segundos. Watchdog detenido. Revisar servidor PAVER-TEC-6."
pause
exit /b 1

:: ═══════════════════════════════════════════════════════
::  Subroutines
:: ═══════════════════════════════════════════════════════

:LOG
echo [%date% %time%] %~1
echo [%date% %time%] %~1 >> "%LOGFILE%"
goto :eof

:COUNT_RESTART
:: Track restarts within the window
:: Get current time as seconds since midnight (approximate)
for /F "tokens=1-3 delims=:." %%a in ("%time: =0%") do (
    set /a "NOW_SEC=%%a*3600 + %%b*60 + %%c"
)
if !RESTART_COUNT! EQU 0 (
    set "FIRST_RESTART_TIME=!NOW_SEC!"
)
set /a "RESTART_COUNT+=1"
:: Check if we're still within the window
set /a "ELAPSED=!NOW_SEC! - !FIRST_RESTART_TIME!"
if !ELAPSED! LSS 0 set /a "ELAPSED=!ELAPSED! + 86400"
if !ELAPSED! GTR %RESTART_WINDOW_SEC% (
    :: Window expired, reset counter
    set "RESTART_COUNT=1"
    set "FIRST_RESTART_TIME=!NOW_SEC!"
    call :LOG "[INFO] Ventana de reinicio reseteada (>%RESTART_WINDOW_SEC%s)"
)
call :LOG "[INFO] Restart count: !RESTART_COUNT!/%RESTART_THRESHOLD% (ventana: !ELAPSED!s/%RESTART_WINDOW_SEC%s)"
goto :eof

:SEND_ALERT
:: Send SMTP alert if SMTP_HOST is configured in .env
set "SMTP_HOST="
if exist "%ENVFILE%" (
    for /F "tokens=1,2 delims==" %%a in ('findstr /I "SMTP_HOST" "%ENVFILE%" 2^>nul') do (
        set "SMTP_HOST=%%b"
    )
)
if not defined SMTP_HOST (
    call :LOG "[INFO] SMTP no configurado en .env. Alerta solo en log."
    goto :eof
)
set "SMTP_TO="
for /F "tokens=1,2 delims==" %%a in ('findstr /I "SMTP_ALERT_TO" "%ENVFILE%" 2^>nul') do (
    set "SMTP_TO=%%b"
)
if not defined SMTP_TO (
    call :LOG "[INFO] SMTP_ALERT_TO no configurado. Alerta solo en log."
    goto :eof
)
:: Try to send via PowerShell (available on all Windows)
powershell -NoProfile -Command ^
    "try { Send-MailMessage -From 'watchdog@paverbd.local' -To '%SMTP_TO%' -Subject '%~1' -Body '%~2' -SmtpServer '%SMTP_HOST%' -ErrorAction Stop; Write-Host 'Email sent' } catch { Write-Host ('Email failed: ' + $_.Exception.Message) }" >> "%LOGFILE%" 2>&1
call :LOG "[INFO] Alerta SMTP enviada a %SMTP_TO%"
goto :eof
