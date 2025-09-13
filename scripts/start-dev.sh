#!/bin/bash

set -e

echo "🚀 Starting Keystone AI Development Environment"

# Check if .env file exists
if [ ! -f .env ]; then
    echo "⚠️  .env file not found. Copying from .env.example..."
    cp .env.example .env
    echo "📝 Please edit .env file with your API keys and configuration"
    exit 1
fi

# Create necessary directories
echo "📁 Creating necessary directories..."
mkdir -p data/vectors data/sources logs models

# Start services with Docker Compose
echo "🐳 Starting services with Docker Compose..."
docker-compose up -d postgres redis

# Wait for services to be healthy
echo "⏳ Waiting for database and Redis to be ready..."
timeout 60s bash -c 'until docker-compose ps postgres | grep healthy; do sleep 2; done'
timeout 60s bash -c 'until docker-compose ps redis | grep healthy; do sleep 2; done'

echo "✅ Database and Redis are ready!"

# Check if Python virtual environment exists
if [ ! -d "venv" ]; then
    echo "🐍 Creating Python virtual environment..."
    python -m venv venv
fi

# Activate virtual environment
echo "🔧 Activating virtual environment..."
source venv/bin/activate

# Install Python dependencies
echo "📦 Installing Python dependencies..."
pip install -r requirements.txt

# Run database migrations
echo "🗃️  Running database migrations..."
cd backend
python -c "
import asyncio
from core.database import init_db
asyncio.run(init_db())
"

# Start backend server
echo "🖥️  Starting backend server..."
uvicorn main:app --reload --host 0.0.0.0 --port 8000 &
BACKEND_PID=$!

cd ../frontend

# Install Node.js dependencies if needed
if [ ! -d "node_modules" ]; then
    echo "📦 Installing Node.js dependencies..."
    npm install
fi

# Start frontend development server
echo "🎨 Starting frontend development server..."
npm start &
FRONTEND_PID=$!

echo ""
echo "🎉 Keystone AI is starting up!"
echo ""
echo "📍 Services:"
echo "   Frontend: http://localhost:3000"
echo "   Backend:  http://localhost:8000"
echo "   API Docs: http://localhost:8000/docs"
echo ""
echo "💡 To stop all services, press Ctrl+C or run:"
echo "   docker-compose down"
echo "   kill $BACKEND_PID $FRONTEND_PID"
echo ""

# Wait for user interrupt
trap 'echo "🛑 Shutting down..."; kill $BACKEND_PID $FRONTEND_PID 2>/dev/null; docker-compose down; exit 0' INT

wait