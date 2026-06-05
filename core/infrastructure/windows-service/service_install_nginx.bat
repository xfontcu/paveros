@echo off
setlocal EnableDelayedExpansion

:: ============================================================
::  PaverOS Nginx - Windows Service Installer (via NSSM)
::  2026-06-01 v1 — Experto Redes Caja-30
::
::  Instala nginx como servicio Windows "PaverOS-Nginx":
::    - Arranque automatico
::    - Reinicio automatico en fallo
::    - Logs stdout/stderr separados
::    - Dependencia: PaverOS-Backend
::
::  PREREQUISITOS:
::    1. Ejecutar primero: firewall_open_ports.ps1  (como Admin)
::    2. nginx.exe en F:\PaverOS\GrupoPaver\core\infrastructure\nginx\bin\nginx.exe
::    3. NSSM en F:\PaverOS\GrupoPaver\core\tooling\nssm.exe o en PATH
::    4. Certificados en F:\PaverOS\GrupoPaver\core\infrastructure\nginx\certs\
::
::  USO: Ejecutar como Administrador
:: ============================================================

echo.
echo ============================================================
echo  PaverOS Nginx - Instalacion de Servicio Windows v1
echo  2026-06-01 - Experto Redes Caja-30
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

if exist "F:\PaverOS\GrupoPaver\core\tooling\nssm.exe" (
    set "NSSM=F:\PaverOS\GrupoPaver\core\tooling\nssm.exe"
    echo [OK] NSSM encontrado en F:\PaverOS\GrupoPaver\core\tooling\nssm.exe
    goto :nssm_found
)

where nssm >nul 2>&1
if %errorLevel% equ 0 (
    set "NSSM=nssm"
    echo [OK] NSSM encontrado en PATH
    goto :nssm_found
)

echo [ERROR] NSSM no encontrado.
echo.
echo  Descargar de https://nssm.cc/download y colocar en:
echo    F:\PaverOS\GrupoPaver\core\tooling\nssm.exe  (binario win64)
echo.
pause
exit /b 1

:nssm_found

:: ----------------------------------------------------------
:: 3. Verificar nginx.exe
:: ----------------------------------------------------------
set "NGINX_EXE=F:\PaverOS\GrupoPaver\core\infrastructure\nginx\bin\nginx.exe"
set "NGINX_CONF=F:\PaverOS\GrupoPaver\core\infrastructure\nginx\nginx.conf"
set "NGINX_PREFIX=F:\PaverOS\GrupoPaver\core\infrastructure\nginx"
set "NGINX_WORKDIR=F:\PaverOS\GrupoPaver\core\infrastructure\nginx\bin"

if not exist "%NGINX_EXE%" (
    echo [ERROR] nginx.exe no encontrado en:
    echo         %NGINX_EXE%
    echo.
    echo  Descargar nginx 1.30.2 stable desde:
    echo    https://nginx.org/download/nginx-1.30.2.zip
    echo  Extraer y copiar contenido a:
    echo    F:\PaverOS\GrupoPaver\core\infrastructure\nginx\bin\
    echo.
    pause
    exit /b 1
)

echo [OK] nginx.exe encontrado: %NGINX_EXE%

:: Verificar configuracion
if not exist "%NGINX_CONF%" (
    echo [ERROR] nginx.conf no encontrado en %NGINX_CONF%
    pause
    exit /b 1
)

:: Verificar certificados
if not exist "F:\PaverOS\GrupoPaver\core\infrastructure\nginx\certs\paveros.crt" (
    echo [WARN] Certificado no encontrado en:
    echo         F:\PaverOS\GrupoPaver\core\infrastructure\nginx\certs\paveros.crt
    echo         Generar con: scripts\generate_cert.ps1
    echo         O ejecutar el script de instalacion inicial (Experto Redes)
    pause
    exit /b 1
)

:: Probar sintaxis nginx antes de instalar
echo [INFO] Verificando sintaxis de nginx.conf...
"%NGINX_EXE%" -t -c "%NGINX_CONF%" -p "%NGINX_PREFIX%"
if %errorLevel% neq 0 (
    echo [ERROR] nginx.conf tiene errores de sintaxis.
    echo         Revisar F:\PaverOS\GrupoPaver\logs\nginx\error.log
    pause
    exit /b 1
)
echo [OK] Sintaxis nginx.conf correcta.

:: ----------------------------------------------------------
:: 4. Rutas y parametros
:: ----------------------------------------------------------
set "SERVICE_NAME=PaverOS-Nginx"
set "DISPLAY_NAME=PaverOS Production Nginx"
set "DESCRIPTION=PaverOS Nginx reverse proxy HTTPS/TLS :443 -> backend :8012 + frontend estatico"
set "LOGDIR=F:\PaverOS\logs"
set "LOG_OUT=%LOGDIR%\nginx-service.out.log"
set "LOG_ERR=%LOGDIR%\nginx-service.err.log"

:: Argumentos nginx: -c ruta absoluta conf, -p prefix (logs relativos en prefix/logs/)
set "NGINX_ARGS=-c %NGINX_CONF% -p %NGINX_PREFIX%"

if not exist "%LOGDIR%" (
    mkdir "%LOGDIR%"
    echo [OK] Directorio logs creado: %LOGDIR%
)
if not exist "F:\PaverOS\GrupoPaver\logs\nginx" (
    mkdir "F:\PaverOS\GrupoPaver\logs\nginx"
    echo [OK] Directorio logs nginx creado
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
echo        Ejecutable : %NGINX_EXE%
echo        Args       : %NGINX_ARGS%
echo        Workdir    : %NGINX_WORKDIR%

%NSSM% install "%SERVICE_NAME%" "%NGINX_EXE%" %NGINX_ARGS%
if %errorLevel% neq 0 (
    echo [ERROR] Fallo al instalar el servicio. Codigo: %errorLevel%
    pause
    exit /b 1
)

:: ----------------------------------------------------------
:: 7. Configurar parametros del servicio
:: ----------------------------------------------------------

:: Directorio de trabajo: bin/ donde esta nginx.exe y mime.types
%NSSM% set "%SERVICE_NAME%" AppDirectory "%NGINX_WORKDIR%"

:: Nombre para mostrar y descripcion
%NSSM% set "%SERVICE_NAME%" DisplayName "%DISPLAY_NAME%"
%NSSM% set "%SERVICE_NAME%" Description "%DESCRIPTION%"

:: Logs separados stdout/stderr del proceso nginx
%NSSM% set "%SERVICE_NAME%" AppStdout "%LOG_OUT%"
%NSSM% set "%SERVICE_NAME%" AppStderr "%LOG_ERR%"

:: Rotacion de logs: max 5 MB por fichero (nginx ya rota sus access/error logs)
%NSSM% set "%SERVICE_NAME%" AppRotateFiles 1
%NSSM% set "%SERVICE_NAME%" AppRotateOnline 1
%NSSM% set "%SERVICE_NAME%" AppRotateBytes 5242880

:: Modo creacion de log: append (4 = OPEN_ALWAYS)
%NSSM% set "%SERVICE_NAME%" AppStdoutCreationDisposition 4
%NSSM% set "%SERVICE_NAME%" AppStderrCreationDisposition 4

:: Arranque automatico con el sistema
%NSSM% set "%SERVICE_NAME%" Start SERVICE_AUTO_START

:: Reinicio automatico en fallo con delay 5s
%NSSM% set "%SERVICE_NAME%" AppExit Default Restart
%NSSM% set "%SERVICE_NAME%" AppRestartDelay 5000

:: Throttle: si cae en menos de 10s, esperar mas antes de reintentar
%NSSM% set "%SERVICE_NAME%" AppThrottle 10000

:: Prioridad normal
%NSSM% set "%SERVICE_NAME%" AppPriority NORMAL_PRIORITY_CLASS

:: Dependencia: esperar a PaverOS-Backend antes de arrancar nginx
%NSSM% set "%SERVICE_NAME%" DependOnService PaverOS-Backend

echo [OK] Servicio configurado correctamente.

:: ----------------------------------------------------------
:: 8. Iniciar el servicio
:: ----------------------------------------------------------
echo.
echo [INFO] Iniciando servicio %SERVICE_NAME%...
%NSSM% start "%SERVICE_NAME%"
if %errorLevel% neq 0 (
    echo [WARN] El servicio no pudo iniciarse automaticamente.
    echo        Comprueba los logs:
    echo          %LOG_OUT%
    echo          %LOG_ERR%
    echo          F:\PaverOS\GrupoPaver\logs\nginx\error.log
) else (
    echo [OK] Servicio iniciado.
)

:: ----------------------------------------------------------
:: 9. Verificar puertos 80 y 443
:: ----------------------------------------------------------
echo.
echo [INFO] Esperando 5s para que nginx arranque...
timeout /t 5 /nobreak >nul

powershell -NoProfile -Command ^
    "$p80 = Get-NetTCPConnection -State Listen -ErrorAction SilentlyContinue | Where-Object {$_.LocalPort -eq 80}; $p443 = Get-NetTCPConnection -State Listen -ErrorAction SilentlyContinue | Where-Object {$_.LocalPort -eq 443}; if($p80){Write-Host '[OK] Puerto 80 escuchando'}else{Write-Host '[WARN] Puerto 80 NO escucha'}; if($p443){Write-Host '[OK] Puerto 443 escuchando'}else{Write-Host '[WARN] Puerto 443 NO escucha'}"

:: ----------------------------------------------------------
:: 10. Resumen final
:: ----------------------------------------------------------
echo.
echo ============================================================
echo  INSTALACION COMPLETADA — PaverOS-Nginx 2026-06-01 v1
echo ============================================================
echo.
echo  Servicio     : %SERVICE_NAME%
echo  Ejecutable   : %NGINX_EXE%
echo  Config       : %NGINX_CONF%
echo  Prefix       : %NGINX_PREFIX%
echo  Log stdout   : %LOG_OUT%
echo  Log stderr   : %LOG_ERR%
echo  Access log   : F:\PaverOS\GrupoPaver\logs\nginx\access.log
echo  Error log    : F:\PaverOS\GrupoPaver\logs\nginx\error.log
echo  Arranque     : Automatico (con el sistema)
echo  Reinicio     : Automatico tras fallo (delay 5s)
echo  Dependencia  : PaverOS-Backend
echo.
echo  SMOKE TEST desde esta maquina:
echo    curl -k https://localhost/health
echo    curl -k https://192.168.0.37/health
echo.
echo  Para confiar el cert en navegadores LAN:
echo    Ver runbook: F:\PaverOS\GrupoPaver\docs\runbooks\nginx-prod-deploy.md
echo.
echo  Comandos utiles:
echo    Estado   : sc query %SERVICE_NAME%
echo    Reload   : "%NGINX_EXE%" -s reload -p "%NGINX_PREFIX%"
echo    Stop     : %NSSM% stop "%SERVICE_NAME%"
echo    Logs     : Get-Content "F:\PaverOS\GrupoPaver\logs\nginx\error.log" -Tail 50
echo    Editar   : "%NSSM%" edit "%SERVICE_NAME%"
echo    Eliminar : %NSSM% remove "%SERVICE_NAME%" confirm
echo.
pause
endlocal
