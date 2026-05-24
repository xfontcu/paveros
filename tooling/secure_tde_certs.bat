@echo off
:: ============================================================
:: PaverBD — Mover certificados TDE a ubicación segura
:: Los certificados NUNCA deben estar en el directorio de storage
:: accesible por la aplicación.
:: ============================================================
chcp 65001 >nul 2>&1

set "SOURCE=F:\PaverBD\production\storage"
set "DEST=F:\PaverBD\certs"

echo [PaverBD TDE Certificate Protection]
echo.

:: Crear directorio seguro fuera del árbol de producción
if not exist "%DEST%" (
    mkdir "%DEST%"
    echo   [OK] Directorio seguro creado: %DEST%
)

:: Mover certificados
if exist "%SOURCE%\PaverBD_TDE_Cert.cer" (
    move "%SOURCE%\PaverBD_TDE_Cert.cer" "%DEST%\" >nul
    echo   [OK] PaverBD_TDE_Cert.cer movido a %DEST%
) else (
    echo   [SKIP] PaverBD_TDE_Cert.cer no encontrado en storage
)

if exist "%SOURCE%\PaverBD_TDE_Cert.pvk" (
    move "%SOURCE%\PaverBD_TDE_Cert.pvk" "%DEST%\" >nul
    echo   [OK] PaverBD_TDE_Cert.pvk movido a %DEST%
) else (
    echo   [SKIP] PaverBD_TDE_Cert.pvk no encontrado en storage
)

:: Restringir permisos con icacls (solo Administradores y SYSTEM)
echo.
echo   Restringiendo permisos ACL...
icacls "%DEST%" /inheritance:r /grant:r "BUILTIN\Administrators:(OI)(CI)F" "NT AUTHORITY\SYSTEM:(OI)(CI)F" >nul 2>&1
if %ERRORLEVEL% EQU 0 (
    echo   [OK] Solo Administrators y SYSTEM pueden acceder a %DEST%
) else (
    echo   [WARN] No se pudieron restringir permisos. Ejecutar como Administrador.
)

echo.
echo   Contenido de %DEST%:
dir /b "%DEST%" 2>nul
echo.
echo [OK] Certificados TDE protegidos.
echo.
echo IMPORTANTE: Hacer backup de %DEST% en ubicacion offline (USB cifrado o HSM).
pause
