@echo off
REM ============================================================================
REM  PaverBD v1.0 - Verificacion completa del sistema
REM  Ejecutar desde: F:\PaverBD\production\
REM  Requisitos: sqlcmd, curl, ollama en PATH
REM ============================================================================
setlocal EnableDelayedExpansion

set PASS=0
set FAIL=0
set TOTAL=0
set BASE_URL=http://localhost:8002
set API=%BASE_URL%/api/v1

echo.
echo ============================================================
echo   PaverBD v1.0 - VERIFICACION COMPLETA DEL SISTEMA
echo   Fecha: %date% %time%
echo ============================================================
echo.

REM ── 1. SQL Server corriendo ──────────────────────────────────
echo [1/6] Verificando SQL Server...
set /a TOTAL+=1
sqlcmd -S localhost -E -Q "SELECT 1" -h -1 >nul 2>&1
if %errorlevel% equ 0 (
    echo   [PASS] SQL Server esta corriendo
    set /a PASS+=1
) else (
    echo   [FAIL] SQL Server no responde
    set /a FAIL+=1
)

REM ── 2. Conteo de objetos BD ──────────────────────────────────
echo.
echo [2/6] Contando objetos en PaverBD...

REM Tablas
set /a TOTAL+=1
for /f "usebackq tokens=*" %%A in (`sqlcmd -S localhost -E -d PaverBD -h -1 -Q "SET NOCOUNT ON; SELECT COUNT(*) FROM sys.tables;" 2^>nul`) do (
    for /f "tokens=*" %%B in ("%%A") do set TABLE_COUNT=%%B
)
set TABLE_COUNT=%TABLE_COUNT: =%
if defined TABLE_COUNT (
    echo   [PASS] Tablas: %TABLE_COUNT%
    set /a PASS+=1
) else (
    echo   [FAIL] No se pudo contar tablas
    set /a FAIL+=1
)

REM Vistas
set /a TOTAL+=1
for /f "usebackq tokens=*" %%A in (`sqlcmd -S localhost -E -d PaverBD -h -1 -Q "SET NOCOUNT ON; SELECT COUNT(*) FROM sys.views;" 2^>nul`) do (
    for /f "tokens=*" %%B in ("%%A") do set VIEW_COUNT=%%B
)
set VIEW_COUNT=%VIEW_COUNT: =%
if defined VIEW_COUNT (
    echo   [PASS] Vistas: %VIEW_COUNT%
    set /a PASS+=1
) else (
    echo   [FAIL] No se pudo contar vistas
    set /a FAIL+=1
)

REM Schemas
set /a TOTAL+=1
for /f "usebackq tokens=*" %%A in (`sqlcmd -S localhost -E -d PaverBD -h -1 -Q "SET NOCOUNT ON; SELECT COUNT(DISTINCT s.name) FROM sys.tables t JOIN sys.schemas s ON t.schema_id = s.schema_id;" 2^>nul`) do (
    for /f "tokens=*" %%B in ("%%A") do set SCHEMA_COUNT=%%B
)
set SCHEMA_COUNT=%SCHEMA_COUNT: =%
if defined SCHEMA_COUNT (
    echo   [PASS] Schemas con tablas: %SCHEMA_COUNT%
    set /a PASS+=1
) else (
    echo   [FAIL] No se pudo contar schemas
    set /a FAIL+=1
)

REM Triggers
set /a TOTAL+=1
for /f "usebackq tokens=*" %%A in (`sqlcmd -S localhost -E -d PaverBD -h -1 -Q "SET NOCOUNT ON; SELECT COUNT(*) FROM sys.triggers WHERE is_disabled = 0;" 2^>nul`) do (
    for /f "tokens=*" %%B in ("%%A") do set TRIGGER_COUNT=%%B
)
set TRIGGER_COUNT=%TRIGGER_COUNT: =%
if defined TRIGGER_COUNT (
    echo   [PASS] Triggers activos: %TRIGGER_COUNT%
    set /a PASS+=1
) else (
    echo   [FAIL] No se pudo contar triggers
    set /a FAIL+=1
)

REM ── 3. Backend health ────────────────────────────────────────
echo.
echo [3/6] Verificando backend (health check)...
set /a TOTAL+=1
curl -s -o nul -w "%%{http_code}" %BASE_URL%/health > "%TEMP%\paver_health.tmp" 2>nul
set /p HEALTH_CODE=<"%TEMP%\paver_health.tmp"
del "%TEMP%\paver_health.tmp" 2>nul
if "%HEALTH_CODE%"=="200" (
    echo   [PASS] Backend responde en /health (200)
    set /a PASS+=1
) else (
    echo   [FAIL] Backend no responde en /health (codigo: %HEALTH_CODE%)
    set /a FAIL+=1
)

REM ── 4. Login + 15 endpoints clave ───────────────────────────
echo.
echo [4/6] Login y test de 15 endpoints clave...

REM Login
set /a TOTAL+=1
curl -s -X POST %API%/auth/login -H "Content-Type: application/json" -d "{\"email\":\"admin@paver.com\",\"password\":\"ADMIN01\"}" > "%TEMP%\paver_login.tmp" 2>nul
findstr /C:"access_token" "%TEMP%\paver_login.tmp" >nul 2>&1
if %errorlevel% equ 0 (
    echo   [PASS] Login exitoso
    set /a PASS+=1
    REM Extraer token (simplificado - busca entre comillas tras access_token)
    for /f "tokens=4 delims=:,\"" %%T in ('findstr /C:"access_token" "%TEMP%\paver_login.tmp"') do set TOKEN=%%T
) else (
    echo   [FAIL] Login fallido
    set /a FAIL+=1
    set TOKEN=
)
del "%TEMP%\paver_login.tmp" 2>nul

REM Test 15 endpoints
if defined TOKEN (
    set AUTH_HEADER=Authorization: Bearer %TOKEN%

    for %%E in (
        "/dies/"
        "/work-orders/"
        "/knowledge/"
        "/meetings/"
        "/machines/"
        "/products/"
        "/external-projects/"
        "/raw-materials/"
        "/commercial/quotations"
        "/commercial/orders"
        "/quality/amfe"
        "/quality/ncr"
        "/production/orders"
        "/production/shifts"
        "/production/workcenters"
    ) do (
        set /a TOTAL+=1
        curl -s -o nul -w "%%{http_code}" -H "!AUTH_HEADER!" %API%%%~E > "%TEMP%\paver_ep.tmp" 2>nul
        set /p EP_CODE=<"%TEMP%\paver_ep.tmp"
        del "%TEMP%\paver_ep.tmp" 2>nul
        if "!EP_CODE!"=="200" (
            echo   [PASS] GET %%~E ^(200^)
            set /a PASS+=1
        ) else (
            echo   [FAIL] GET %%~E ^(!EP_CODE!^)
            set /a FAIL+=1
        )
    )
) else (
    echo   [SKIP] No se pudo obtener token - saltando endpoints
    set /a TOTAL+=15
    set /a FAIL+=15
)

REM ── 5. Ollama + modelo ───────────────────────────────────────
echo.
echo [5/6] Verificando Ollama y modelo paverbd-experts:7b...

set /a TOTAL+=1
ollama list >"%TEMP%\paver_ollama.tmp" 2>nul
if %errorlevel% equ 0 (
    echo   [PASS] Ollama esta corriendo
    set /a PASS+=1
) else (
    echo   [FAIL] Ollama no responde
    set /a FAIL+=1
)

set /a TOTAL+=1
findstr /C:"paverbd-experts" "%TEMP%\paver_ollama.tmp" >nul 2>&1
if %errorlevel% equ 0 (
    echo   [PASS] Modelo paverbd-experts:7b encontrado
    set /a PASS+=1
) else (
    echo   [FAIL] Modelo paverbd-experts:7b NO encontrado
    set /a FAIL+=1
)
del "%TEMP%\paver_ollama.tmp" 2>nul

REM ── 6. Resumen ──────────────────────────────────────────────
echo.
echo ============================================================
echo   RESUMEN DE VERIFICACION
echo ============================================================
echo.
echo   Total checks:  %TOTAL%
echo   PASS:          %PASS%
echo   FAIL:          %FAIL%
echo.

if %FAIL% equ 0 (
    echo   *** RESULTADO GLOBAL: PASS ***
    echo   Todos los checks superados. Sistema operativo.
) else (
    echo   *** RESULTADO GLOBAL: FAIL ***
    echo   %FAIL% checks fallidos. Revisar errores arriba.
)

echo.
echo ============================================================
endlocal
