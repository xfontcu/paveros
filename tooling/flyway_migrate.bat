@echo off
echo ═══════════════════════════════════════════════
echo   PaverBD — Flyway Migration Runner
echo ═══════════════════════════════════════════════

:: Check if Flyway is installed
where flyway >nul 2>&1
if %ERRORLEVEL% NEQ 0 (
    echo [ERROR] Flyway no encontrado en PATH
    echo [INFO]  Descargar de https://flywaydb.org/download
    echo [INFO]  O instalar via: choco install flyway
    pause
    exit /b 1
)

:: Run migration
echo [1/3] Validando migraciones pendientes...
flyway -configFiles=flyway.conf info

echo.
echo [2/3] Ejecutando migraciones...
flyway -configFiles=flyway.conf migrate

echo.
echo [3/3] Estado final...
flyway -configFiles=flyway.conf info

echo.
echo ═══════════════════════════════════════════════
echo   Migracion completada
echo ═══════════════════════════════════════════════
pause
