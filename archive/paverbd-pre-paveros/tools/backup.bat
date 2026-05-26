@echo off
REM ═══════════════════════════════════════════════════════════
REM  PaverBD Automated Backup - Windows Wrapper
REM  Schedule via Task Scheduler: daily at 02:00
REM    Action: Start a program
REM    Program: F:\PaverBD\production\tools\backup.bat
REM    Start in: F:\PaverBD\production\tools
REM ═══════════════════════════════════════════════════════════
setlocal

set SCRIPT_DIR=%~dp0
set PYTHON=python

echo.
echo   PaverBD Backup System
echo   =====================
echo   %date% %time%
echo.

REM Run full backup
%PYTHON% "%SCRIPT_DIR%backup.py" --full

if %ERRORLEVEL% EQU 0 (
    echo.
    echo   [OK] Backup completed successfully
) else (
    echo.
    echo   [ERROR] Backup failed - check logs at F:\PaverBD\production\logs\backup.log
)

exit /b %ERRORLEVEL%
