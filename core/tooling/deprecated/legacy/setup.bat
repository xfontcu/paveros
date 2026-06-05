@echo off
chcp 65001 >nul 2>&1
setlocal enabledelayedexpansion

echo ============================================================
echo   PaverBD Omega v27 — Instalacion Automatica
echo   Fecha: 2026-03-23
echo ============================================================
echo.

set "SCRIPT_DIR=%~dp0"
set "DB_DIR=%SCRIPT_DIR%database"
set "BACKEND_DIR=%SCRIPT_DIR%backend"
set "FRONTEND_DIR=%SCRIPT_DIR%frontend"
set "AI_DIR=%SCRIPT_DIR%ai"
set "ERRORS=0"

:: ============================================================
:: 1. VERIFICAR PREREQUISITOS
:: ============================================================
echo [1/7] Verificando prerequisitos...
echo.

:: Python
python --version >nul 2>&1
if %ERRORLEVEL% NEQ 0 (
    echo   [ERROR] Python no encontrado. Instalar Python 3.11+ desde https://python.org
    set /a ERRORS+=1
) else (
    for /f "tokens=2 delims= " %%v in ('python --version 2^>^&1') do echo   [OK] Python %%v
)

:: Node.js
node --version >nul 2>&1
if %ERRORLEVEL% NEQ 0 (
    echo   [ERROR] Node.js no encontrado. Instalar Node 18+ desde https://nodejs.org
    set /a ERRORS+=1
) else (
    for /f "tokens=1 delims= " %%v in ('node --version 2^>^&1') do echo   [OK] Node.js %%v
)

:: npm
npm --version >nul 2>&1
if %ERRORLEVEL% NEQ 0 (
    echo   [ERROR] npm no encontrado.
    set /a ERRORS+=1
) else (
    for /f "tokens=1 delims= " %%v in ('npm --version 2^>^&1') do echo   [OK] npm %%v
)

:: sqlcmd
sqlcmd -? >nul 2>&1
if %ERRORLEVEL% NEQ 0 (
    echo   [ERROR] sqlcmd no encontrado. Instalar SQL Server CLI Tools.
    set /a ERRORS+=1
) else (
    echo   [OK] sqlcmd disponible
)

:: Ollama
ollama --version >nul 2>&1
if %ERRORLEVEL% NEQ 0 (
    echo   [WARN] Ollama no encontrado. La IA local no se configurara.
    echo          Instalar desde https://ollama.com/download
) else (
    for /f "tokens=*" %%v in ('ollama --version 2^>^&1') do echo   [OK] %%v
)

echo.
if %ERRORS% GTR 0 (
    echo [ABORT] %ERRORS% prerequisito(s) faltante(s). Instalarlos y reintentar.
    pause
    exit /b 1
)
echo   Todos los prerequisitos OK.
echo.

:: ============================================================
:: 2. BACKEND — Instalar dependencias Python
:: ============================================================
echo [2/7] Instalando dependencias backend (pip install)...
echo.

cd /d "%BACKEND_DIR%"

if not exist "venv" (
    echo   Creando entorno virtual...
    python -m venv venv
)

call venv\Scripts\activate.bat

pip install -r requirements.txt --quiet
if %ERRORLEVEL% NEQ 0 (
    echo   [ERROR] pip install fallo.
    set /a ERRORS+=1
) else (
    echo   [OK] Dependencias backend instaladas.
)
echo.

:: ============================================================
:: 3. FRONTEND — Instalar dependencias Node
:: ============================================================
echo [3/7] Instalando dependencias frontend (npm install)...
echo.

cd /d "%FRONTEND_DIR%"

call npm install --silent 2>nul
if %ERRORLEVEL% NEQ 0 (
    echo   [ERROR] npm install fallo.
    set /a ERRORS+=1
) else (
    echo   [OK] Dependencias frontend instaladas.
)
echo.

:: ============================================================
:: 4. BASE DE DATOS — Crear si no existe
:: ============================================================
echo [4/7] Verificando base de datos PaverBD...
echo.

sqlcmd -S localhost -E -Q "IF DB_ID('PaverBD') IS NULL BEGIN CREATE DATABASE PaverBD; PRINT 'BD PaverBD creada.'; END ELSE PRINT 'BD PaverBD ya existe.';" -b
if %ERRORLEVEL% NEQ 0 (
    echo   [ERROR] No se pudo conectar a SQL Server. Verificar que esta ejecutandose.
    set /a ERRORS+=1
    goto :skip_migrations
)
echo.

:: ============================================================
:: 5. MIGRACIONES — Descubrimiento dinamico por orden alfabetico
:: ============================================================
echo [5/7] Ejecutando migraciones en orden...
echo.

cd /d "%DB_DIR%"

:: Fase 0 y 1 — base del sistema (orden estricto)
set "PHASE0_FILES=00_fase0_adn.sql 00_fase0_adn_v27.sql 01_fase1_gmao_core.sql"
set "SEED_FILES=02_seed_m2303_components.sql 03_seed_dome_permissions.sql"

set "MIG_COUNT=0"
set "MIG_OK=0"
set "MIG_ERRORS=0"

:: Ejecutar Phase 0 y seeds en orden estricto
for %%f in (%PHASE0_FILES% %SEED_FILES%) do (
    if exist "%%f" (
        set /a MIG_COUNT+=1
        echo   [!MIG_COUNT!] %%f...
        sqlcmd -S localhost -E -d PaverBD -i "%%f" -b >nul 2>&1
        if !ERRORLEVEL! NEQ 0 (
            echo          [WARN] %%f tuvo errores (posiblemente ya aplicada^).
            set /a MIG_ERRORS+=1
        ) else (
            set /a MIG_OK+=1
        )
    )
)

:: Ejecutar TODAS las migraciones numeradas (04-099) en orden alfabetico
:: El patron dir /b /on garantiza orden por nombre
for /f "tokens=*" %%f in ('dir /b /on "%DB_DIR%\0*.sql" "%DB_DIR%\1*.sql" "%DB_DIR%\2*.sql" "%DB_DIR%\3*.sql" "%DB_DIR%\4*.sql" "%DB_DIR%\5*.sql" "%DB_DIR%\6*.sql" "%DB_DIR%\7*.sql" "%DB_DIR%\8*.sql" "%DB_DIR%\9*.sql" 2^>nul ^| findstr /V /B "00_ 01_ 02_ 03_" ^| sort') do (
    if exist "%%f" (
        set /a MIG_COUNT+=1
        echo   [!MIG_COUNT!] %%f...
        sqlcmd -S localhost -E -d PaverBD -i "%%f" -b >nul 2>&1
        if !ERRORLEVEL! NEQ 0 (
            echo          [WARN] %%f tuvo errores (posiblemente ya aplicada^).
            set /a MIG_ERRORS+=1
        ) else (
            set /a MIG_OK+=1
        )
    )
)

echo.
echo   Migraciones ejecutadas: !MIG_COUNT! (!MIG_OK! OK, !MIG_ERRORS! advertencias^).
echo.

:: ============================================================
:: 6. SEEDS — Ejecutar datos maestros
:: ============================================================
echo [6/7] Ejecutando seeds...
echo.

if exist "seeds" (
    for /f "tokens=*" %%f in ('dir /b /on "%DB_DIR%\seeds\*.sql" 2^>nul') do (
        echo   Seed: %%f...
        sqlcmd -S localhost -E -d PaverBD -i "seeds\%%f" -b >nul 2>&1
        if !ERRORLEVEL! NEQ 0 (
            echo          [WARN] %%f tuvo errores.
        ) else (
            echo          [OK]
        )
    )
) else (
    echo   [SKIP] Directorio seeds no encontrado.
)
echo.

:: Verificar BD
echo   Verificando BD...
echo   ---
sqlcmd -S localhost -E -d PaverBD -Q "SET NOCOUNT ON; SELECT 'Tablas: ' + CAST(COUNT(*) AS VARCHAR) FROM sys.tables;" -h -1 -W
sqlcmd -S localhost -E -d PaverBD -Q "SET NOCOUNT ON; SELECT 'Triggers: ' + CAST(COUNT(*) AS VARCHAR) FROM sys.triggers WHERE is_disabled = 0;" -h -1 -W
sqlcmd -S localhost -E -d PaverBD -Q "SET NOCOUNT ON; SELECT 'Vistas: ' + CAST(COUNT(*) AS VARCHAR) FROM sys.views;" -h -1 -W
sqlcmd -S localhost -E -d PaverBD -Q "SET NOCOUNT ON; SELECT 'Schemas: ' + CAST(COUNT(*) AS VARCHAR) FROM sys.schemas WHERE schema_id > 4 AND schema_id < 16384;" -h -1 -W
sqlcmd -S localhost -E -d PaverBD -Q "SET NOCOUNT ON; SELECT 'Indices: ' + CAST(COUNT(*) AS VARCHAR) FROM sys.indexes WHERE type > 0;" -h -1 -W
sqlcmd -S localhost -E -d PaverBD -Q "SET NOCOUNT ON; SELECT 'CHECKs: ' + CAST(COUNT(*) AS VARCHAR) FROM sys.check_constraints;" -h -1 -W
echo   ---
echo.

:skip_migrations

:: ============================================================
:: 7. ARRANCAR BACKEND Y FRONTEND
:: ============================================================
echo [7/7] Arrancando servicios...
echo.

:: Arrancar backend en nueva ventana
cd /d "%BACKEND_DIR%"
echo   Arrancando backend en puerto 8002...
start "PaverBD Backend" cmd /k "cd /d %BACKEND_DIR% && call venv\Scripts\activate.bat && uvicorn app.main:app --host 0.0.0.0 --port 8002 --reload"

:: Esperar 3 segundos para que el backend arranque
timeout /t 3 /nobreak >nul

:: Arrancar frontend en nueva ventana
cd /d "%FRONTEND_DIR%"
echo   Arrancando frontend en puerto 3000...
start "PaverBD Frontend" cmd /k "cd /d %FRONTEND_DIR% && npm run dev"

echo.
echo ============================================================
echo   PaverBD Omega v27 — Instalacion Completada
echo ============================================================
echo.
echo   Backend:  http://localhost:8002  (API docs: /docs)
echo   Frontend: http://localhost:3000
echo.
echo   Para la IA local, ejecutar: ai\build_model_v1.bat
echo.
if %ERRORS% GTR 0 (
    echo   [WARN] Hubo %ERRORS% error(es). Revisar los mensajes anteriores.
) else (
    echo   [OK] Todo instalado correctamente.
)
echo.
pause
