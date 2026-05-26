@echo off
setlocal enabledelayedexpansion
title PaverBD - Instalar Servicio Backend

echo.
echo   ============================================
echo    PaverBD - Instalacion Servicio Windows
echo    Auto-reinicio, auto-arranque, logs rotados
echo   ============================================
echo.

:: Verificar admin
net session >nul 2>&1
if %ERRORLEVEL% NEQ 0 (
    echo [ERROR] Ejecuta este script como ADMINISTRADOR
    echo         Clic derecho - Ejecutar como administrador
    echo.
    pause
    exit /b 1
)

set "NSSM=F:\PaverBD\production\tools\nssm.exe"
set "SERVICE_NAME=PaverBD-Backend"
set "BACKEND_DIR=F:\PaverBD\production\backend"
set "LOG_DIR=F:\PaverBD\production\logs"
set "BACKEND_PORT=8012"

:: Detectar Python accesible para LocalSystem (NO puede usar WindowsApps)
:: Prioridad: C:\Python314 > C:\Python311 > Program Files > where python
set "PYTHON_EXE="
if exist "C:\Python314\python.exe" (
    set "PYTHON_EXE=C:\Python314\python.exe"
) else if exist "C:\Python311\python.exe" (
    set "PYTHON_EXE=C:\Python311\python.exe"
) else if exist "C:\Program Files\Python311\python.exe" (
    set "PYTHON_EXE=C:\Program Files\Python311\python.exe"
) else (
    where python >nul 2>&1
    if !ERRORLEVEL! EQU 0 (
        for /f "delims=" %%x in ('where python') do (
            echo %%x | findstr /i "WindowsApps" >nul
            if !ERRORLEVEL! NEQ 0 (
                if "!PYTHON_EXE!"=="" set "PYTHON_EXE=%%x"
            )
        )
    )
)
if "%PYTHON_EXE%"=="" (
    echo [ERROR] No se encuentra Python en ruta global
    echo         Python de Microsoft Store NO sirve para servicios
    echo         Instala Python desde python.org en C:\Python3XX
    pause
    exit /b 1
)

:: Verificar dependencias
echo   Verificando dependencias...
"%PYTHON_EXE%" -c "import uvicorn, fastapi, pyodbc, pydantic" >nul 2>&1
if %ERRORLEVEL% NEQ 0 (
    echo [ERROR] Faltan dependencias en %PYTHON_EXE%
    echo         Ejecuta: %PYTHON_EXE% -m pip install -r %BACKEND_DIR%\requirements.txt
    pause
    exit /b 1
)
echo   [OK] Dependencias verificadas
echo.
echo   Python:  %PYTHON_EXE%
echo   Puerto:  %BACKEND_PORT%
echo   Logs:    %LOG_DIR%
echo.

:: Crear directorio de logs
if not exist "%LOG_DIR%" mkdir "%LOG_DIR%"

:: -- Paso 1: Matar backend actual --
echo [1/4] Parando backend actual...
for /f "tokens=5" %%a in ('netstat -ano 2^>nul ^| findstr ":%BACKEND_PORT%.*LISTENING"') do (
    taskkill /F /PID %%a >nul 2>&1
    echo       Proceso %%a eliminado
)
"%NSSM%" stop %SERVICE_NAME% >nul 2>&1
timeout /t 2 /nobreak >nul
echo       [OK] Backend parado

:: -- Paso 2: Eliminar servicio anterior si existe --
echo [2/4] Limpiando servicio anterior...
"%NSSM%" remove %SERVICE_NAME% confirm >nul 2>&1
timeout /t 2 /nobreak >nul
echo       [OK] Limpio

:: -- Paso 3: Instalar servicio nuevo --
echo [3/4] Instalando servicio %SERVICE_NAME%...

"%NSSM%" install %SERVICE_NAME% "%PYTHON_EXE%" -m uvicorn app.main:app --host 0.0.0.0 --port %BACKEND_PORT% --timeout-keep-alive 30
if %ERRORLEVEL% NEQ 0 (
    echo [ERROR] No se pudo instalar el servicio
    pause
    exit /b 1
)

:: Directorio de trabajo
"%NSSM%" set %SERVICE_NAME% AppDirectory "%BACKEND_DIR%"

:: Nombre y descripcion
"%NSSM%" set %SERVICE_NAME% DisplayName "PaverBD Backend API"
"%NSSM%" set %SERVICE_NAME% Description "FastAPI backend - PaverBD puerto %BACKEND_PORT%"

:: Arranque automatico
"%NSSM%" set %SERVICE_NAME% Start SERVICE_AUTO_START
"%NSSM%" set %SERVICE_NAME% ObjectName LocalSystem

:: Auto-reinicio en fallo
"%NSSM%" set %SERVICE_NAME% AppExit Default Restart
"%NSSM%" set %SERVICE_NAME% AppRestartDelay 5000
"%NSSM%" set %SERVICE_NAME% AppThrottle 60000

:: Logs rotados
"%NSSM%" set %SERVICE_NAME% AppStdout "%LOG_DIR%\backend_stdout.log"
"%NSSM%" set %SERVICE_NAME% AppStderr "%LOG_DIR%\backend_stderr.log"
"%NSSM%" set %SERVICE_NAME% AppStdoutCreationDisposition 4
"%NSSM%" set %SERVICE_NAME% AppStderrCreationDisposition 4
"%NSSM%" set %SERVICE_NAME% AppRotateFiles 1
"%NSSM%" set %SERVICE_NAME% AppRotateSeconds 86400
"%NSSM%" set %SERVICE_NAME% AppRotateBytes 10485760

:: Variables de entorno - incluir site-packages del usuario para LocalSystem
:: Detectar donde estan los paquetes pip
set "USER_SITE="
for /f "delims=" %%s in ('"%PYTHON_EXE%" -m pip show uvicorn 2^>nul ^| findstr Location') do (
    set "LINE=%%s"
)
if defined LINE (
    set "USER_SITE=!LINE:Location: =!"
)
echo   Site-packages: !USER_SITE!
"%NSSM%" set %SERVICE_NAME% AppEnvironmentExtra "PYTHONPATH=%BACKEND_DIR%;!USER_SITE!"

echo       [OK] Servicio configurado

:: -- Paso 4: Arrancar --
echo [4/4] Arrancando servicio...
"%NSSM%" start %SERVICE_NAME%
timeout /t 8 /nobreak >nul

:: Health check
set BACKEND_OK=0
for /L %%i in (1,1,8) do (
    if !BACKEND_OK! EQU 0 (
        curl -s --max-time 3 http://127.0.0.1:%BACKEND_PORT%/health >nul 2>&1
        if !ERRORLEVEL! EQU 0 (
            set BACKEND_OK=1
        ) else (
            timeout /t 3 /nobreak >nul
        )
    )
)

echo.
if !BACKEND_OK! EQU 1 (
    echo   ============================================
    echo    SERVICIO INSTALADO CORRECTAMENTE
    echo   ============================================
    echo.
    echo   Nombre:       %SERVICE_NAME%
    echo   Puerto:       %BACKEND_PORT%
    echo   Estado:       RUNNING
    echo   Auto-start:   SI - arranca solo con Windows
    echo   Auto-restart: SI - 5 segundos si se cae
    echo   Logs:         %LOG_DIR%\backend_*.log
    echo.
    echo   Comandos utiles:
    echo     nssm stop PaverBD-Backend
    echo     nssm start PaverBD-Backend
    echo     nssm restart PaverBD-Backend
    echo     nssm edit PaverBD-Backend
    echo     nssm remove PaverBD-Backend confirm
    echo.
    echo   Ya no necesitas arrancar el backend manualmente.
    echo   Arranca solo con Windows. Si se cae, vuelve en 5s.
) else (
    echo   [!!] El servicio se instalo pero no responde aun.
    echo.
    echo   Revisa los logs:
    echo     type "%LOG_DIR%\backend_stderr.log"
    echo.
    echo   Diagnosticar:
    echo     "%NSSM%" status %SERVICE_NAME%
    echo     "%NSSM%" edit %SERVICE_NAME%
)

echo.
echo   ============================================
echo   Pulsa cualquier tecla para cerrar...
pause >nul
