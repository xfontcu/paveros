@echo off
setlocal enabledelayedexpansion
:: ═══════════════════════════════════════════════════════
::  PaverBD — Backup Offsite + Integrity Check
::  Ejecutar diariamente via Task Scheduler
:: ═══════════════════════════════════════════════════════

set "SOURCE=F:\PaverBD\production\storage"
set "OFFSITE=\\NAS\backups\paverbd"
set "CLOUD_CMD=az storage blob upload-batch"
set "DATE=%date:~6,4%%date:~3,2%%date:~0,2%"
set "LOG=F:\PaverBD\production\logs\backup_%DATE%.log"
set "KEEP=7"

echo [%DATE%] Backup offsite iniciado >> "%LOG%"

:: 1. SQL Server backup con checksum
sqlcmd -S PAVER-TEC-6 -E -Q "BACKUP DATABASE PaverBD TO DISK = 'F:\PaverBD\production\storage\PaverBD_%DATE%.bak' WITH CHECKSUM, COMPRESSION, STATS = 10" >> "%LOG%" 2>&1
if %ERRORLEVEL% NEQ 0 (
    echo [ERROR] Backup SQL fallido >> "%LOG%"
    exit /b 1
)

:: 2. Verify integrity
sqlcmd -S PAVER-TEC-6 -E -Q "RESTORE VERIFYONLY FROM DISK = 'F:\PaverBD\production\storage\PaverBD_%DATE%.bak' WITH CHECKSUM" >> "%LOG%" 2>&1
if %ERRORLEVEL% NEQ 0 (
    echo [ERROR] Verificacion integridad fallida >> "%LOG%"
    exit /b 1
)

:: 3. Copy to NAS (offsite)
if exist "%OFFSITE%" (
    copy /Y "F:\PaverBD\production\storage\PaverBD_%DATE%.bak" "%OFFSITE%\" >> "%LOG%" 2>&1
    echo [OK] Backup copiado a NAS >> "%LOG%"
) else (
    echo [WARN] NAS no accesible: %OFFSITE% >> "%LOG%"
)

:: 4. Purge old backups (keep last KEEP)
for /F "skip=%KEEP% delims=" %%f in ('dir /b /o-d "%SOURCE%\PaverBD_*.bak" 2^>nul') do (
    del "%SOURCE%\%%f" >> "%LOG%" 2>&1
    echo [PURGE] %%f eliminado >> "%LOG%"
)

echo [%DATE%] Backup offsite completado >> "%LOG%"
