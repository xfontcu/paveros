@echo off
:: ============================================================
::  PaverBD - Reiniciar Backend (requiere Administrador)
::  Doble-clic como Admin para reiniciar el servicio en 8012
:: ============================================================

:: Verificar que somos admin
net session >nul 2>&1
if %ERRORLEVEL% NEQ 0 (
    echo.
    echo  [ERROR] Este script NECESITA permisos de Administrador.
    echo.
    echo  Instrucciones:
    echo    1. Clic derecho sobre este archivo
    echo    2. "Ejecutar como administrador"
    echo.
    pause
    exit /b 1
)

set "NSSM=F:\PaverBD\production\tools\nssm.exe"
set "SERVICE_NAME=PaverBD-Backend"
set "PORT=8012"

echo.
echo  ============================================================
echo   PaverBD - Reiniciando Backend (puerto %PORT%)
echo  ============================================================
echo.

:: Matar procesos alternativos que puedan estar en otros puertos
echo [1/3] Limpiando instancias de uvicorn alternativas...
for /f "tokens=5" %%a in ('netstat -ano 2^>nul ^| findstr ":8013.*LISTENING\|:8014.*LISTENING\|:8015.*LISTENING"') do (
    taskkill /F /PID %%a >nul 2>&1
)
echo       OK

:: Reiniciar servicio principal
echo [2/3] Reiniciando servicio %SERVICE_NAME%...
"%NSSM%" restart %SERVICE_NAME%
if %ERRORLEVEL% NEQ 0 (
    echo       nssm fallo, intentando con sc...
    net stop %SERVICE_NAME% >nul 2>&1
    timeout /t 3 /nobreak >nul
    net start %SERVICE_NAME%
)
echo       OK

:: Health check
echo [3/3] Verificando que el backend responde...
set TRIES=0
:WAIT_LOOP
set /a TRIES+=1
if %TRIES% GTR 20 (
    echo.
    echo  [!!] El backend no responde despues de 20s.
    echo       Revisa: F:\PaverBD\production\logs\backend_stderr.log
    pause
    exit /b 1
)
curl -s --max-time 2 http://127.0.0.1:%PORT%/health >nul 2>&1
if %ERRORLEVEL% NEQ 0 (
    timeout /t 1 /nobreak >nul
    goto WAIT_LOOP
)

echo.
echo  ============================================================
echo   Backend reiniciado correctamente en puerto %PORT%
echo   Tiempo: %TRIES% segundos
echo  ============================================================
echo.
pause
