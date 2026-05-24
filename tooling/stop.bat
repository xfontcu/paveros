@echo off
echo.
echo   Parando PaverBD...
echo.
echo   [1/2] Parando Frontend...
FOR /F "tokens=5" %%a IN ('netstat -ano 2^>nul ^| find "3001" ^| find "LISTENING"') DO taskkill /F /PID %%a >nul 2>&1
FOR /F "tokens=5" %%a IN ('netstat -ano 2^>nul ^| find "3000" ^| find "LISTENING"') DO taskkill /F /PID %%a >nul 2>&1
echo         [OK]
echo   [2/2] Parando Backend...
FOR /F "tokens=5" %%a IN ('netstat -ano 2^>nul ^| find "8002" ^| find "LISTENING"') DO taskkill /F /PID %%a >nul 2>&1
echo         [OK]
echo.
echo   PaverBD parado. SQL Server sigue corriendo.
pause
