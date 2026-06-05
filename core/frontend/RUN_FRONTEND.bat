@echo off
REM ============================================================
REM RUN_FRONTEND.bat — Ejecutar Frontend PaverBD
REM PaverBD — 2026-04-20
REM ============================================================

echo.
echo ======================================================
echo PaverBD Frontend Startup
echo ======================================================
echo.

cd /d F:\PaverBD\production\frontend

if not exist "package.json" (
    echo ERROR: package.json no encontrado
    echo Ubicacion esperada: F:\PaverBD\production\frontend\package.json
    pause
    exit /b 1
)

echo Instalando dependencias (si es necesario)...
call npm install

if %ERRORLEVEL% neq 0 (
    echo ERROR: npm install fallo
    pause
    exit /b 1
)

echo.
echo ======================================================
echo Iniciando servidor frontend...
echo ======================================================
echo.
echo Acceso: http://localhost:3001
echo Presiona Ctrl+C para detener
echo.

call npm run dev

pause
