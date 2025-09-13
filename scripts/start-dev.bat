@echo off
setlocal

echo 🚀 Starting Keystone AI Development Environment

REM Check if .env file exists
if not exist .env (
    echo ⚠️  .env file not found. Copying from .env.example...
    copy .env.example .env
    echo 📝 Please edit .env file with your API keys and configuration
    pause
    exit /b 1
)

REM Create necessary directories
echo 📁 Creating necessary directories...
if not exist data\vectors mkdir data\vectors
if not exist data\sources mkdir data\sources
if not exist logs mkdir logs
if not exist models mkdir models

REM Start services with Docker Compose
echo 🐳 Starting services with Docker Compose...
docker-compose up -d postgres redis

REM Wait for services to be healthy
echo ⏳ Waiting for database and Redis to be ready...
:wait_postgres
docker-compose ps postgres | findstr healthy >nul
if errorlevel 1 (
    timeout /t 2 /nobreak >nul
    goto wait_postgres
)

:wait_redis
docker-compose ps redis | findstr healthy >nul
if errorlevel 1 (
    timeout /t 2 /nobreak >nul
    goto wait_redis
)

echo ✅ Database and Redis are ready!

REM Check if Python virtual environment exists
if not exist venv (
    echo 🐍 Creating Python virtual environment...
    python -m venv venv
)

REM Activate virtual environment
echo 🔧 Activating virtual environment...
call venv\Scripts\activate.bat

REM Install Python dependencies
echo 📦 Installing Python dependencies...
pip install -r requirements.txt

REM Run database migrations
echo 🗃️  Running database migrations...
cd backend
python -c "import asyncio; from core.database import init_db; asyncio.run(init_db())"

REM Start backend server
echo 🖥️  Starting backend server...
start "Keystone AI Backend" uvicorn main:app --reload --host 0.0.0.0 --port 8000

cd ..\frontend

REM Install Node.js dependencies if needed
if not exist node_modules (
    echo 📦 Installing Node.js dependencies...
    npm install
)

REM Start frontend development server
echo 🎨 Starting frontend development server...
start "Keystone AI Frontend" npm start

echo.
echo 🎉 Keystone AI is starting up!
echo.
echo 📍 Services:
echo    Frontend: http://localhost:3000
echo    Backend:  http://localhost:8000
echo    API Docs: http://localhost:8000/docs
echo.
echo 💡 To stop all services:
echo    docker-compose down
echo.

pause