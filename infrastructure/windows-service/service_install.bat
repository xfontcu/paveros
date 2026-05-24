@echo off
setlocal EnableDelayedExpansion

:: ============================================================
::  PaverOS Backend - Windows Service Installer (via NSSM)
::  Service name : PaverOS-Backend
::  Backend port : 8012
:: ============================================================

echo.
echo ============================================================
echo  PaverOS Backend - Instalacion de Servicio Windows
echo ============================================================
echo.

:: ----------------------------------------------------------
:: 1. Verificar que se ejecuta como Administrador
:: ----------------------------------------------------------
net session >nul 2>&1
if %errorLevel% neq 0 (
    echo [ERROR] Este script debe ejecutarse como Administrador.
    echo         Haz clic derecho sobre el archivo y elige
    echo         "Ejecutar como administrador".
    pause
    exit /b 1
)

:: ----------------------------------------------------------
:: 2. Localizar NSSM
:: ----------------------------------------------------------
set "NSSM="

:: a) ¿Está en PATH?
where nssm >nul 2>&1
if %errorLevel% equ 0 (
    set "NSSM=nssm"
    echo [OK] NSSM encontrado en PATH.
    goto :nssm_found
)

:: b) ¿Está en la carpeta de herramientas del proyecto?
if exist "F:\PaverOS\tooling\nssm.exe" (
    set "NSSM=F:\PaverOS\tooling\nssm.exe"
    echo [OK] NSSM encontrado en F:\PaverOS\tooling\nssm.exe.
    goto :nssm_found
)

echo [ERROR] NSSM no encontrado.
echo.
echo  Opciones:
echo   1. Instalar NSSM con: winget install nssm  (RECOMENDADO)
echo      (quedara disponible en PATH automaticamente)
echo   2. O descarga NSSM desde https://nssm.cc/download
echo      y coloca nssm.exe en F:\PaverOS\tooling\nssm.exe
echo.
pause
exit /b 1

:nssm_found

:: ----------------------------------------------------------
:: 3. Localizar Python
:: ----------------------------------------------------------
set "PYTHON="

where python >nul 2>&1
if %errorLevel% equ 0 (
    for /f "delims=" %%i in ('where python') do (
        set "PYTHON=%%i"
        goto :python_found
    )
)

echo [ERROR] Python no encontrado en PATH.
echo         Asegurate de que el entorno virtual o Python esta activo.
pause
exit /b 1

:python_found
echo [OK] Python encontrado en: %PYTHON%

:: ----------------------------------------------------------
:: 4. Rutas del proyecto
:: ----------------------------------------------------------
set "SERVICE_NAME=PaverOS-Backend"
set "DISPLAY_NAME=PaverOS Production Backend"
set "DESCRIPTION=Backend FastAPI de PaverOS - uvicorn puerto 8012"
set "WORKDIR=F:\PaverOS\backend"
set "LOGDIR=F:\PaverOS\logs"
set "LOGFILE=%LOGDIR%\backend_service.log"
set "UVICORN_ARGS=-m uvicorn app.main:app --host 127.0.0.1 --port 8012"

:: Crear directorio de logs si no existe
if not exist "%LOGDIR%" (
    mkdir "%LOGDIR%"
    echo [OK] Directorio de logs creado: %LOGDIR%
)

:: ----------------------------------------------------------
:: 5. Detener y eliminar servicio anterior si existe
:: ----------------------------------------------------------
sc query "%SERVICE_NAME%" >nul 2>&1
if %errorLevel% equ 0 (
    echo [INFO] Servicio existente detectado. Deteniendolo...
    %NSSM% stop "%SERVICE_NAME%" >nul 2>&1
    timeout /t 2 /nobreak >nul
    echo [INFO] Eliminando servicio anterior...
    %NSSM% remove "%SERVICE_NAME%" confirm >nul 2>&1
    timeout /t 1 /nobreak >nul
    echo [OK] Servicio anterior eliminado.
)

:: ----------------------------------------------------------
:: 6. Instalar el servicio
:: ----------------------------------------------------------
echo.
echo [INFO] Instalando servicio "%SERVICE_NAME%"...

%NSSM% install "%SERVICE_NAME%" "%PYTHON%" %UVICORN_ARGS%
if %errorLevel% neq 0 (
    echo [ERROR] Fallo al instalar el servicio.
    pause
    exit /b 1
)

:: ----------------------------------------------------------
:: 7. Configurar parametros del servicio
:: ----------------------------------------------------------

:: Directorio de trabajo
%NSSM% set "%SERVICE_NAME%" AppDirectory "%WORKDIR%"

:: Nombre para mostrar y descripcion
%NSSM% set "%SERVICE_NAME%" DisplayName "%DISPLAY_NAME%"
%NSSM% set "%SERVICE_NAME%" Description "%DESCRIPTION%"

:: Logs stdout y stderr (ambos al mismo archivo para simplificar)
%NSSM% set "%SERVICE_NAME%" AppStdout "%LOGFILE%"
%NSSM% set "%SERVICE_NAME%" AppStderr "%LOGFILE%"

:: Rotacion de log: reemplazar en cada inicio (evitar logs infinitos)
%NSSM% set "%SERVICE_NAME%" AppStdoutCreationDisposition 4
%NSSM% set "%SERVICE_NAME%" AppStderrCreationDisposition 4

:: Arranque automatico
%NSSM% set "%SERVICE_NAME%" Start SERVICE_AUTO_START

:: Reinicio automatico en fallo con delay de 5 segundos
%NSSM% set "%SERVICE_NAME%" AppExit Default Restart
%NSSM% set "%SERVICE_NAME%" AppRestartDelay 5000

:: Throttle: si el proceso cae muy rapido, esperar mas
%NSSM% set "%SERVICE_NAME%" AppThrottle 10000

:: Prioridad normal
%NSSM% set "%SERVICE_NAME%" AppPriority NORMAL_PRIORITY_CLASS

echo [OK] Servicio configurado correctamente.

:: ----------------------------------------------------------
:: 8. Iniciar el servicio
:: ----------------------------------------------------------
echo.
echo [INFO] Iniciando servicio...
%NSSM% start "%SERVICE_NAME%"
if %errorLevel% neq 0 (
    echo [WARN] El servicio no pudo iniciarse automaticamente.
    echo        Verifica los logs en: %LOGFILE%
) else (
    echo [OK] Servicio iniciado.
)

:: ----------------------------------------------------------
:: 9. Resumen
:: ----------------------------------------------------------
echo.
echo ============================================================
echo  INSTALACION COMPLETADA
echo ============================================================
echo.
echo  Servicio : %SERVICE_NAME%
echo  Python   : %PYTHON%
echo  Args     : %UVICORN_ARGS%
echo  Workdir  : %WORKDIR%
echo  Log      : %LOGFILE%
echo  Arranque : Automatico (con el sistema)
echo  Reinicio : Automatico tras fallo (delay 5s)
echo.
echo  Comandos utiles:
echo    Iniciar  : sc start %SERVICE_NAME%
echo               o: nssm start %SERVICE_NAME%
echo    Detener  : sc stop %SERVICE_NAME%
echo               o: nssm stop %SERVICE_NAME%
echo    Estado   : sc query %SERVICE_NAME%
echo    Logs     : type "%LOGFILE%"
echo    Editar   : nssm edit %SERVICE_NAME%
echo    Eliminar : service_uninstall.bat (como Admin)
echo.
echo  URL Backend: http://127.0.0.1:8012
echo  Docs API  : http://127.0.0.1:8012/docs
echo.
pause
endlocal
