@echo off
setlocal EnableDelayedExpansion

:: ============================================================
::  PaverOS Backend - Windows Service Uninstaller
::  Service name : PaverOS-Backend
:: ============================================================

echo.
echo ============================================================
echo  PaverOS Backend - Desinstalacion de Servicio Windows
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

set "SERVICE_NAME=PaverOS-Backend"

:: ----------------------------------------------------------
:: 2. Verificar que el servicio existe
:: ----------------------------------------------------------
sc query "%SERVICE_NAME%" >nul 2>&1
if %errorLevel% neq 0 (
    echo [INFO] El servicio "%SERVICE_NAME%" no esta instalado.
    echo        Nada que hacer.
    pause
    exit /b 0
)

:: ----------------------------------------------------------
:: 3. Confirmar desinstalacion
:: ----------------------------------------------------------
echo  Se va a eliminar el servicio: %SERVICE_NAME%
echo.
set /p "CONFIRM=¿Confirmas la desinstalacion? (S/N): "
if /i "%CONFIRM%" neq "S" (
    echo [INFO] Operacion cancelada.
    pause
    exit /b 0
)

:: ----------------------------------------------------------
:: 4. Localizar NSSM (igual que en install)
:: ----------------------------------------------------------
set "NSSM="

where nssm >nul 2>&1
if %errorLevel% equ 0 (
    set "NSSM=nssm"
    goto :nssm_found
)

if exist "F:\PaverOS\GrupoPaver\core\tooling\nssm.exe" (
    set "NSSM=F:\PaverOS\GrupoPaver\core\tooling\nssm.exe"
    goto :nssm_found
)

:: Si no hay NSSM, usar sc.exe directamente
echo [WARN] NSSM no encontrado. Usando sc.exe para eliminar el servicio.
echo [INFO] Deteniendo servicio...
sc stop "%SERVICE_NAME%" >nul 2>&1
timeout /t 3 /nobreak >nul
echo [INFO] Eliminando servicio con sc.exe...
sc delete "%SERVICE_NAME%"
if %errorLevel% equ 0 (
    echo [OK] Servicio eliminado con sc.exe.
) else (
    echo [ERROR] No se pudo eliminar el servicio.
)
pause
exit /b %errorLevel%

:nssm_found

:: ----------------------------------------------------------
:: 5. Detener el servicio
:: ----------------------------------------------------------
echo.
echo [INFO] Deteniendo servicio "%SERVICE_NAME%"...
%NSSM% stop "%SERVICE_NAME%" >nul 2>&1
timeout /t 3 /nobreak >nul
echo [OK] Servicio detenido.

:: ----------------------------------------------------------
:: 6. Eliminar el servicio
:: ----------------------------------------------------------
echo [INFO] Eliminando servicio...
%NSSM% remove "%SERVICE_NAME%" confirm
if %errorLevel% neq 0 (
    echo [ERROR] Fallo al eliminar el servicio con NSSM.
    echo         Intentando con sc.exe...
    sc delete "%SERVICE_NAME%"
    if %errorLevel% neq 0 (
        echo [ERROR] Tampoco con sc.exe. Puede que necesites reiniciar.
        pause
        exit /b 1
    )
)

:: ----------------------------------------------------------
:: 7. Resumen
:: ----------------------------------------------------------
echo.
echo ============================================================
echo  DESINSTALACION COMPLETADA
echo ============================================================
echo.
echo  El servicio "%SERVICE_NAME%" ha sido eliminado.
echo.
echo  Nota: Los archivos de log se conservan en:
echo        F:\PaverOS\GrupoPaver\logs\backend_service.log
echo.
echo  Para volver a instalar el servicio ejecuta:
echo    service_install.bat (como Administrador)
echo.
pause
endlocal
