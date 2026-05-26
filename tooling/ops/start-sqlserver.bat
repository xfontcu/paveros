@echo off
REM start-sqlserver.bat — Arranca SQL Server (requiere admin, auto-eleva con UAC)
REM Doble-click: pedirá permiso UAC, luego arranca MSSQLSERVER + SQLSERVERAGENT

NET FILE 1>NUL 2>NUL
IF '%ERRORLEVEL%' == '0' (
  ECHO Permisos admin OK. Arrancando SQL Server...
) ELSE (
  ECHO Re-lanzando como administrador via UAC...
  PowerShell -Command "Start-Process '%~f0' -Verb RunAs"
  EXIT /B
)

echo.
echo === Arrancando MSSQLSERVER ===
net start MSSQLSERVER
echo.
echo === Arrancando SQLSERVERAGENT (jobs nocturnos) ===
net start SQLSERVERAGENT
echo.
echo === Estado servicios ===
sc query MSSQLSERVER | findstr STATE
sc query SQLSERVERAGENT | findstr STATE
echo.
echo SQL Server arrancado. Ya puede ejecutar start-backend.bat
pause
