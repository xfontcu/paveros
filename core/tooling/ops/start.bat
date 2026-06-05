@echo off
setlocal enabledelayedexpansion
chcp 65001 >nul 2>&1
title PaverBD - Sistema de Gestion Industrial

echo.
echo   ╔══════════════════════════════════════════╗
echo   ║            PaverBD by Fontcu             ║
echo   ║     Sistema de Gestion Industrial        ║
echo   ║           46 Expertos PGO                ║
echo   ╚══════════════════════════════════════════╝
echo.

:: ─── 0. Detectar raiz del proyecto (relativa al script) ─────
set "SCRIPT_DIR=%~dp0"
:: Subir un nivel: scripts/ -> production/
for %%I in ("%SCRIPT_DIR%..") do set "ROOT=%%~fI"

:: ─── 0b. Cargar config.env ──────────────────────────────────
set BACKEND_PORT=8012
set FRONTEND_PORT=3001
set OLLAMA_HOST=127.0.0.1
set OLLAMA_PORT=11434
set HTTPS_ENABLED=0
set WATCHDOG_ENABLED=1
set BACKUP_ON_START=0
set "CONFIG_FILE=%ROOT%\config.env"
if exist "%CONFIG_FILE%" (
    for /f "usebackq tokens=1,2 delims==" %%a in ("%CONFIG_FILE%") do (
        set "LINE=%%a"
        if not "!LINE:~0,1!"=="#" (
            set "KEY=%%a"
            set "VAL=%%b"
            :: Trim spaces
            for /f "tokens=*" %%c in ("!KEY!") do set "KEY=%%c"
            for /f "tokens=*" %%d in ("!VAL!") do set "VAL=%%d"
            if defined VAL set "!KEY!=!VAL!"
        )
    )
    echo   [INFO] Config cargada de config.env
) else (
    echo   [WARN] config.env no encontrado, usando valores por defecto
)

:: ─── 0c. Detectar puerto de vite.config.ts (override si difiere) ──
set "VITE_CFG=%ROOT%\frontend\vite.config.ts"
if exist "%VITE_CFG%" (
    for /f "tokens=2 delims=:" %%a in ('findstr /C:"127.0.0.1:" "%VITE_CFG%" 2^>nul') do (
        set "RAW=%%a"
        set "RAW=!RAW:'=!"
        set "RAW=!RAW:,=!"
        set "RAW=!RAW: =!"
        for /f "delims=abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ" %%b in ("!RAW!") do (
            if %%b GEQ 8000 if %%b LEQ 8099 set BACKEND_PORT=%%b
        )
    )
)
echo   [INFO] Backend port: %BACKEND_PORT%
echo   [INFO] Frontend port: %FRONTEND_PORT%
echo   [INFO] Root: %ROOT%
echo.

:: ─── 1. SQL Server ───────────────────────────────────────
echo [1/6] Verificando SQL Server...
sc query MSSQLSERVER 2>nul | find "RUNNING" >nul 2>&1
if %ERRORLEVEL% NEQ 0 (
    echo       SQL Server parado. Intentando arrancar...
    net start MSSQLSERVER >nul 2>&1
    if !ERRORLEVEL! NEQ 0 (
        echo       [!] No se pudo arrancar SQL Server.
        echo       [!] Ejecuta start.bat como administrador
        pause
        exit /b 1
    )
    timeout /t 5 /nobreak >nul
    echo       [OK] SQL Server arrancado
) else (
    echo       [OK] SQL Server en ejecucion
)

:: ─── 2. Ollama IA ────────────────────────────────────────
echo [2/6] Verificando Ollama IA...
curl -s --max-time 3 http://%OLLAMA_HOST%:%OLLAMA_PORT%/ >nul 2>&1
if %ERRORLEVEL% NEQ 0 (
    echo       Ollama no responde. Intentando arrancar...
    set "OLLAMA_MODELS=F:\PaverOS\GrupPaver\empresas\Paver\Ingenieria\IAs-Locales\ollama\models"
    start "Ollama" /min cmd /c "set OLLAMA_MODELS=F:\PaverOS\GrupPaver\empresas\Paver\Ingenieria\IAs-Locales\ollama\models && ollama serve"
    timeout /t 5 /nobreak >nul
    curl -s --max-time 3 http://%OLLAMA_HOST%:%OLLAMA_PORT%/ >nul 2>&1
    if !ERRORLEVEL! EQU 0 (
        echo       [OK] Ollama arrancado
    ) else (
        echo       [WARN] Ollama no disponible - IA local desactivada
    )
) else (
    echo       [OK] Ollama en ejecucion
)

:: ─── 3. Matar zombies ───────────────────────────────────
echo [3/6] Limpiando procesos zombie...
set KILLED=0
FOR /L %%p IN (8000,1,8020) DO (
    FOR /F "tokens=5" %%a IN ('netstat -ano 2^>nul ^| findstr ":%%p.*LISTENING"') DO (
        taskkill /F /PID %%a >nul 2>&1
        if !ERRORLEVEL! EQU 0 (
            echo       Zombie PID %%a en puerto %%p eliminado
            set /a KILLED+=1
        )
    )
)
FOR /F "tokens=5" %%a IN ('netstat -ano 2^>nul ^| findstr ":%FRONTEND_PORT%.*LISTENING"') DO (
    taskkill /F /PID %%a >nul 2>&1
    if !ERRORLEVEL! EQU 0 (
        echo       Zombie PID %%a en puerto %FRONTEND_PORT% eliminado
        set /a KILLED+=1
    )
)
if !KILLED! GTR 0 (
    echo       [OK] %KILLED% procesos zombie eliminados
    timeout /t 3 /nobreak >nul
) else (
    echo       [OK] Sin procesos zombie
)

:: ─── 4. Backend API ──────────────────────────────────────
echo [4/6] Arrancando Backend API (puerto %BACKEND_PORT%)...
start "PaverBD-Backend" /min cmd /c "cd /d "%ROOT%\backend" && python -m uvicorn app.main:app --port %BACKEND_PORT% --host 0.0.0.0 --workers 4 --worker-class uvicorn.workers.UvicornWorker --max-requests 1000 --max-requests-jitter 100 --timeout 120 --graceful-timeout 30 --keep-alive 5 2>&1 | findstr /V httpx"
timeout /t 8 /nobreak >nul

:: Health check con reintentos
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
if !BACKEND_OK! EQU 1 (
    echo       [OK] Backend operativo en puerto %BACKEND_PORT%
) else (
    echo       [!] Backend aun arrancando... espera unos segundos
)

:: ─── 5. Frontend Vite ────────────────────────────────────
echo [5/6] Arrancando Frontend (puerto %FRONTEND_PORT%)...
start "PaverBD-Frontend" /min cmd /c "cd /d "%ROOT%\frontend" && npx vite --port %FRONTEND_PORT% --host 0.0.0.0"
timeout /t 4 /nobreak >nul
echo       [OK] Frontend listo

:: ─── 6. Servicios opcionales ─────────────────────────────
echo [6/6] Servicios opcionales...

:: Nginx HTTPS
set "NGINX_EXE=%ROOT%\nginx\nginx.exe"
set HTTPS_ACTIVE=0
if %HTTPS_ENABLED% EQU 1 (
    if exist "%NGINX_EXE%" (
        if exist "%ROOT%\certs\paverbd.pem" (
            taskkill /F /IM nginx.exe >nul 2>&1
            timeout /t 1 /nobreak >nul
            copy /Y "%ROOT%\nginx\nginx.conf" "%ROOT%\nginx\conf\nginx.conf" >nul 2>&1
            start "PaverBD-Nginx" /min /D "%ROOT%\nginx" cmd /c "nginx.exe"
            timeout /t 2 /nobreak >nul
            echo       [OK] Nginx HTTPS activo en puerto 443
            set HTTPS_ACTIVE=1
        ) else (
            echo       [SKIP] HTTPS habilitado pero sin certificado TLS
        )
    ) else (
        echo       [SKIP] HTTPS habilitado pero nginx no instalado
    )
) else (
    echo       [INFO] HTTPS desactivado (config.env HTTPS_ENABLED=0)
)

:: Watchdog
if %WATCHDOG_ENABLED% EQU 1 (
    if exist "%ROOT%\watchdog.bat" (
        start "PaverBD-Watchdog" /min cmd /c "%ROOT%\watchdog.bat"
        echo       [OK] Watchdog arrancado
    )
)

:: IA Quality Monitor
if exist "%ROOT%\tools\ai_quality_monitor.py" (
    start "PaverBD-AI-Quality" /min cmd /c "python "%ROOT%\tools\ai_quality_monitor.py""
    echo       [OK] AI Quality Monitor arrancado
)

:: ─── URLs y credenciales ──────────────────────────────
echo.

:: Obtener IP de red local
set LOCAL_IP=
for /f "tokens=2 delims=:" %%a in ('ipconfig ^| findstr /C:"IPv4" ^| findstr "192.168"') do (
    set "IP=%%a"
    set "IP=!IP: =!"
    if "!LOCAL_IP!"=="" set "LOCAL_IP=!IP!"
)

echo   ╔══════════════════════════════════════════════════╗
echo   ║              PaverBD OPERATIVO                   ║
echo   ╠══════════════════════════════════════════════════╣
echo   ║                                                  ║
if !HTTPS_ACTIVE! EQU 1 (
echo   ║  ACCESO LOCAL:  https://localhost                 ║
echo   ║  ACCESO RED:    https://PAVER-TEC-6               ║
if defined LOCAL_IP (
echo   ║                 https://!LOCAL_IP!                 ║
)
) else (
echo   ║  ACCESO LOCAL:  http://localhost:%FRONTEND_PORT%               ║
if defined LOCAL_IP (
echo   ║  ACCESO RED:    http://!LOCAL_IP!:%FRONTEND_PORT%              ║
)
)
echo   ║                                                  ║
echo   ╠══════════════════════════════════════════════════╣
echo   ║  SERVICIOS:                                      ║
echo   ║    SQL Server .... PAVER-TEC-6                    ║
echo   ║    Backend ....... http://127.0.0.1:%BACKEND_PORT%          ║
echo   ║    Frontend ...... http://localhost:%FRONTEND_PORT%           ║
echo   ║    Ollama IA ..... http://%OLLAMA_HOST%:%OLLAMA_PORT%          ║
if !HTTPS_ACTIVE! EQU 1 (
echo   ║    Nginx HTTPS ... https://localhost:443           ║
)
echo   ║                                                  ║
echo   ╠══════════════════════════════════════════════════╣
echo   ║  IA LOCAL: 46 Expertos PGO via Ollama             ║
echo   ║  IDIOMAS:  Catala / Castellano / English          ║
echo   ╚══════════════════════════════════════════════════╝
echo.
echo   Pulsa cualquier tecla para abrir en el navegador...
pause >nul

:: Abrir navegador
if !HTTPS_ACTIVE! EQU 1 (
    start https://localhost
) else (
    start http://localhost:%FRONTEND_PORT%
)
