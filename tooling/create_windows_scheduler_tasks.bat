@echo off
REM Script: Create Windows Task Scheduler tasks for PaverBD Backend auto-restart
REM REQUIRES: Run as Administrator
REM PURPOSE: Ensure backend service restarts automatically on startup and every 30 minutes

echo.
echo ============================================================
echo  PaverBD Backend - Windows Task Scheduler Setup
echo ============================================================
echo.

REM Check for admin privileges
net session >nul 2>&1
if %errorLevel% neq 0 (
    echo [ERROR] This script MUST run as Administrator.
    echo         Right-click and select "Run as administrator"
    echo.
    pause
    exit /b 1
)

setlocal EnableDelayedExpansion

set "SCRIPT_PATH=F:\PaverBD\production\scripts\restart_backend_service.ps1"
set "LOG_PATH=F:\PaverBD\production\logs\backend_restart.log"

if not exist "%SCRIPT_PATH%" (
    echo [ERROR] PowerShell script not found: %SCRIPT_PATH%
    pause
    exit /b 1
)

REM Create log directory if needed
if not exist "F:\PaverBD\production\logs" (
    mkdir "F:\PaverBD\production\logs"
    echo [OK] Created logs directory
)

echo.
echo [INFO] Setting up Windows Task Scheduler tasks...
echo.

REM Task 1: Run at startup
echo [1/2] Creating startup task...
schtasks /create /tn "PaverBD\Backend-Startup" ^
    /tr "powershell -ExecutionPolicy Bypass -File \"%SCRIPT_PATH%\"" ^
    /sc onstart ^
    /ru SYSTEM ^
    /f /rl HIGHEST 2>nul

if %errorLevel% equ 0 (
    echo [OK] Startup task created
) else (
    echo [WARN] Could not create startup task (may already exist)
)

REM Task 2: Run every 30 minutes
echo [2/2] Creating periodic health-check task (every 30 min)...
schtasks /create /tn "PaverBD\Backend-HealthCheck" ^
    /tr "powershell -ExecutionPolicy Bypass -File \"%SCRIPT_PATH%\"" ^
    /sc minute ^
    /mo 30 ^
    /ru SYSTEM ^
    /f /rl HIGHEST 2>nul

if %errorLevel% equ 0 (
    echo [OK] Health-check task created
) else (
    echo [WARN] Could not create health-check task (may already exist)
)

echo.
echo ============================================================
echo  SETUP COMPLETE
echo ============================================================
echo.
echo  Tasks created:
echo   1. PaverBD\Backend-Startup       - Runs at Windows startup
echo   2. PaverBD\Backend-HealthCheck   - Runs every 30 minutes
echo.
echo  Log file: %LOG_PATH%
echo.
echo  To verify:
echo    schtasks /query /tn "PaverBD\Backend-Startup" /v
echo    schtasks /query /tn "PaverBD\Backend-HealthCheck" /v
echo.
echo  To remove tasks:
echo    schtasks /delete /tn "PaverBD\Backend-Startup" /f
echo    schtasks /delete /tn "PaverBD\Backend-HealthCheck" /f
echo.
pause
endlocal
