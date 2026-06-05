@echo off
setlocal EnableDelayedExpansion

:: ============================================================
::  PaverOS Backend - Windows Service Installer (via NSSM)
::  2026-06-01 v3 — multi-worker via ADR-040 BD lock, limits, log rotation
::
::  DECISION ADR-040 (accepted 2026-06-01):
::    --workers 4 habilitado tras implementar dome_core.worker_leadership_lock
::    (V657) + worker_leadership.py. Solo 1 proceso por worker gana el lock
::    en BD; los 3 restantes quedan en standby y promueven en <90s si el
::    lider cae. Race conditions eliminadas en hash_chain_watchdog,
::    embedding_queue y audit_ledger.
::    --limit-concurrency 1000
::    --limit-max-requests 10000
::    --timeout-keep-alive 30
::
::  Host  : 127.0.0.1:8012  (Nginx hace proxy externo)
::  Service: PaverOS-Backend
::  Dep   : MSSQLSERVER
:: ============================================================

echo.
echo ============================================================
echo  PaverOS Backend - Instalacion de Servicio Windows v2
echo  2026-06-01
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

:: a) Carpeta de herramientas del proyecto (preferido — version conocida 2.24)
if exist "F:\PaverOS\GrupoPaver\core\tooling\nssm.exe" (
    set "NSSM=F:\PaverOS\GrupoPaver\core\tooling\nssm.exe"
    echo [OK] NSSM encontrado en F:\PaverOS\GrupoPaver\core\tooling\nssm.exe.
    goto :nssm_found
)

:: b) En PATH del sistema
where nssm >nul 2>&1
if %errorLevel% equ 0 (
    set "NSSM=nssm"
    echo [OK] NSSM encontrado en PATH.
    goto :nssm_found
)

echo [ERROR] NSSM no encontrado.
echo.
echo  El binario debe estar en F:\PaverOS\GrupoPaver\core\tooling\nssm.exe
echo  (ya incluido en el repo — extraido de tooling\nssm-2.24.zip win64/)
echo.
pause
exit /b 1

:nssm_found

:: ----------------------------------------------------------
:: 3. Localizar Python: venv del proyecto tiene prioridad
:: ----------------------------------------------------------
set "PYTHON="
set "VENV_PYTHON=F:\PaverOS\GrupoPaver\core\backend\.venv\Scripts\python.exe"

if exist "%VENV_PYTHON%" (
    set "PYTHON=%VENV_PYTHON%"
    echo [OK] Python venv encontrado: %VENV_PYTHON%
    goto :python_found
)

:: Fallback: Python global en PATH
where python >nul 2>&1
if %errorLevel% equ 0 (
    for /f "delims=" %%i in ('where python') do (
        if not defined PYTHON set "PYTHON=%%i"
    )
    echo [WARN] Usando Python global: %PYTHON%
    echo        Recomendado: crear venv con
    echo        python -m venv F:\PaverOS\GrupoPaver\core\backend\.venv
    goto :python_found
)

echo [ERROR] Python no encontrado.
echo         Cree el venv: python -m venv F:\PaverOS\GrupoPaver\core\backend\.venv
echo         y luego: F:\PaverOS\GrupoPaver\core\backend\.venv\Scripts\pip install -r requirements.txt
pause
exit /b 1

:python_found

:: ----------------------------------------------------------
:: 4. Rutas y parametros
:: ----------------------------------------------------------
set "SERVICE_NAME=PaverOS-Backend"
set "DISPLAY_NAME=PaverOS Production Backend"
set "DESCRIPTION=PaverOS FastAPI uvicorn 127.0.0.1:8012 - workers=4 BD-lock singleton (ADR-040 V657)"
set "WORKDIR=F:\PaverOS\backend"
set "LOGDIR=F:\PaverOS\logs"

:: Logs separados stdout/stderr para facilitar diagnostico
set "LOG_OUT=%LOGDIR%\backend-service.out.log"
set "LOG_ERR=%LOGDIR%\backend-service.err.log"

:: uvicorn args — ADR-040: --workers 4 habilitado por dome_core.worker_leadership_lock (V657)
:: Cada proceso compite por el lock en BD; solo 1 lider por worker asyncio.
:: Recuperacion tras crash del lider: max 90s (TTL de sp_TryAcquireWorkerLock).
set "UVICORN_ARGS=-m uvicorn app.main:app --host 127.0.0.1 --port 8012 --workers 4 --limit-concurrency 1000 --limit-max-requests 10000 --timeout-keep-alive 30 --no-server-header"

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
    timeout /t 3 /nobreak >nul
    echo [INFO] Eliminando servicio anterior...
    %NSSM% remove "%SERVICE_NAME%" confirm >nul 2>&1
    timeout /t 2 /nobreak >nul
    echo [OK] Servicio anterior eliminado.
)

:: ----------------------------------------------------------
:: 6. Instalar el servicio
:: ----------------------------------------------------------
echo.
echo [INFO] Instalando servicio "%SERVICE_NAME%"...
echo        Python  : %PYTHON%
echo        Args    : %UVICORN_ARGS%
echo        Workdir : %WORKDIR%

%NSSM% install "%SERVICE_NAME%" "%PYTHON%" %UVICORN_ARGS%
if %errorLevel% neq 0 (
    echo [ERROR] Fallo al instalar el servicio. Codigo: %errorLevel%
    pause
    exit /b 1
)

:: ----------------------------------------------------------
:: 7. Configurar parametros del servicio
:: ----------------------------------------------------------

:: Directorio de trabajo (importante para imports relativos)
%NSSM% set "%SERVICE_NAME%" AppDirectory "%WORKDIR%"

:: Nombre para mostrar y descripcion
%NSSM% set "%SERVICE_NAME%" DisplayName "%DISPLAY_NAME%"
%NSSM% set "%SERVICE_NAME%" Description "%DESCRIPTION%"

:: Logs separados stdout y stderr
%NSSM% set "%SERVICE_NAME%" AppStdout "%LOG_OUT%"
%NSSM% set "%SERVICE_NAME%" AppStderr "%LOG_ERR%"

:: Rotacion de logs: rotar online (sin reiniciar), max 10 MB por fichero
%NSSM% set "%SERVICE_NAME%" AppRotateFiles 1
%NSSM% set "%SERVICE_NAME%" AppRotateOnline 1
%NSSM% set "%SERVICE_NAME%" AppRotateBytes 10485760

:: Modo creacion de log: append (4 = OPEN_ALWAYS append)
%NSSM% set "%SERVICE_NAME%" AppStdoutCreationDisposition 4
%NSSM% set "%SERVICE_NAME%" AppStderrCreationDisposition 4

:: Variables de entorno necesarias para workers IA y TTS
%NSSM% set "%SERVICE_NAME%" AppEnvironmentExtra ^
    "SPEECH_PIPER_BIN=F:\PaverOS\GrupoPaver\ai\piper\piper\piper.exe" ^
    "SPEECH_PIPER_MODEL=F:\PaverOS\GrupoPaver\ai\piper\voices\es_ES-davefx-medium.onnx" ^
    "OLLAMA_MODELS=F:\PaverOS\GrupPaver\empresas\Paver\Ingenieria\IAs-Locales\ollama\models" ^
    "EMBEDDING_MODEL=nomic-embed-text:latest"

:: Arranque automatico con el sistema
%NSSM% set "%SERVICE_NAME%" Start SERVICE_AUTO_START

:: Reinicio automatico en fallo con delay 5s (NSSM restart)
%NSSM% set "%SERVICE_NAME%" AppExit Default Restart
%NSSM% set "%SERVICE_NAME%" AppRestartDelay 5000

:: Throttle: si cae en menos de 10s, esperar mas antes de reintentar
%NSSM% set "%SERVICE_NAME%" AppThrottle 10000

:: Prioridad normal
%NSSM% set "%SERVICE_NAME%" AppPriority NORMAL_PRIORITY_CLASS

:: Dependencia: esperar a SQL Server antes de arrancar
%NSSM% set "%SERVICE_NAME%" DependOnService MSSQLSERVER

echo [OK] Servicio configurado correctamente.

:: ----------------------------------------------------------
:: 8. Iniciar el servicio
:: ----------------------------------------------------------
echo.
echo [INFO] Iniciando servicio...
%NSSM% start "%SERVICE_NAME%"
if %errorLevel% neq 0 (
    echo [WARN] El servicio no pudo iniciarse automaticamente.
    echo        Comprueba los logs:
    echo          %LOG_OUT%
    echo          %LOG_ERR%
) else (
    echo [OK] Servicio iniciado.
)

:: ----------------------------------------------------------
:: 9. Verificar puerto 8012
:: ----------------------------------------------------------
echo.
echo [INFO] Esperando 15s para que arranquen workers...
timeout /t 15 /nobreak >nul

powershell -NoProfile -Command ^
    "$p = Get-NetTCPConnection -State Listen -ErrorAction SilentlyContinue | Where-Object {$_.LocalPort -eq 8012}; if($p){Write-Host '[OK] Puerto 8012 escuchando (PID ' $p.OwningProcess ')'}else{Write-Host '[WARN] Puerto 8012 NO escucha aun'}"

:: ----------------------------------------------------------
:: 10. Resumen
:: ----------------------------------------------------------
echo.
echo ============================================================
echo  INSTALACION COMPLETADA — 2026-06-01 v3 (ADR-040)
echo ============================================================
echo.
echo  Servicio    : %SERVICE_NAME%
echo  Python      : %PYTHON%
echo  Args        : %UVICORN_ARGS%
echo  Workers     : 4 (ADR-040 — BD lock singleton V657)
echo  Workdir     : %WORKDIR%
echo  Log stdout  : %LOG_OUT%
echo  Log stderr  : %LOG_ERR%
echo  Arranque    : Automatico (con el sistema)
echo  Reinicio    : Automatico tras fallo (delay 5s)
echo  Dependencia : MSSQLSERVER
echo.
echo  NOTA: PaverOS-Nginx debe instalarse SEPARADAMENTE
echo  (Experto Redes) y escuchar en 80/443 → proxy a 8012.
echo.
echo  Comandos utiles:
echo    Estado   : sc query %SERVICE_NAME%
echo               o: Get-Service PaverOS-Backend
echo    Logs     : Get-Content "%LOG_OUT%" -Tail 50
echo    Editar   : "%NSSM%" edit "%SERVICE_NAME%"
echo    Eliminar : F:\PaverOS\GrupoPaver\core\infrastructure\windows-service\service_uninstall.bat
echo.
echo  ADR-040 IMPLEMENTADO (V657): dome_core.worker_leadership_lock activo.
echo  Prerequisito: sqlcmd -i V657_worker_leadership_lock.sql debe haberse
echo  aplicado ANTES de arrancar el servicio con --workers 4.
echo.
pause
endlocal
