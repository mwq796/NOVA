@echo off
setlocal
cd /d "%~dp0"

rem Set to 1 to also start the optional Redis cache container.
set "NOVA_REDIS=0"

where docker >nul 2>&1
if errorlevel 1 (
  echo [ERROR] Docker CLI was not found. Install Docker Desktop first.
  pause
  exit /b 1
)

docker info >nul 2>&1
if errorlevel 1 (
  echo [ERROR] Docker Desktop is not running. Start it and try again.
  pause
  exit /b 1
)

if "%NOVA_REDIS%"=="1" (
  echo Starting optional Redis cache...
  docker compose --profile cache up -d redis
  if errorlevel 1 goto :failed
)

echo Starting NOVA database and FastAPI backend...
echo API:      http://localhost:8000/api
echo Swagger:  http://localhost:8000/docs
echo Health:   http://localhost:8000/api/health
echo.
docker compose up --build db backend
if errorlevel 1 goto :failed
exit /b 0

:failed
echo.
echo [ERROR] Backend stack failed to start.
pause
exit /b 1
