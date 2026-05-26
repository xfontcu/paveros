@echo off
:: ============================================================
:: PaverBD — Backup Retention Policy
:: Mantiene solo los últimos 3 backups. Ejecutar via Task Scheduler.
:: ============================================================
chcp 65001 >nul 2>&1
setlocal enabledelayedexpansion

set "BACKUP_DIR=F:\PaverBD\production\storage"
set "KEEP=3"
set "DELETED=0"

echo [PaverBD Backup Retention] %date% %time%
echo   Directorio: %BACKUP_DIR%
echo   Politica: mantener ultimos %KEEP% backups
echo.

:: Contar backups existentes
set "TOTAL=0"
for %%f in ("%BACKUP_DIR%\backup_PaverBD_*.bak") do set /a TOTAL+=1

echo   Backups encontrados: %TOTAL%

if %TOTAL% LEQ %KEEP% (
    echo   No hay backups que eliminar.
    goto :done
)

:: Calcular cuantos eliminar
set /a TO_DELETE=%TOTAL%-%KEEP%
echo   Backups a eliminar: %TO_DELETE% (los mas antiguos^)
echo.

:: Listar ordenados por fecha (mas antiguos primero) y eliminar los sobrantes
for /f "tokens=*" %%f in ('dir /b /od "%BACKUP_DIR%\backup_PaverBD_*.bak" 2^>nul') do (
    if !DELETED! LSS %TO_DELETE% (
        echo   [DEL] %%f
        del "%BACKUP_DIR%\%%f"
        set /a DELETED+=1
    )
)

echo.
echo   Eliminados: %DELETED% backups antiguos.

:done
echo   Backups restantes:
for %%f in ("%BACKUP_DIR%\backup_PaverBD_*.bak") do echo     %%~nxf (%%~zf bytes^)
echo.
echo [OK] Retention policy aplicada.
