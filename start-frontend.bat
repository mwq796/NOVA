@echo off
setlocal
cd /d "%~dp0frontend"

where npm >nul 2>&1
if errorlevel 1 (
  echo [ERROR] Node.js/npm was not found. Install Node.js first.
  pause
  exit /b 1
)

if not exist "node_modules" (
  echo Installing frontend dependencies...
  call npm install
  if errorlevel 1 goto :failed
)

echo Starting NOVA admin panel...
echo URL: http://localhost:3000
echo API requests are proxied to http://localhost:8000
echo.
call npm run dev
if errorlevel 1 goto :failed
exit /b 0

:failed
echo.
echo [ERROR] Frontend failed to start.
pause
exit /b 1
