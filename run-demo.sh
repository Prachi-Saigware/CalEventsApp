#!/bin/bash
# Easy setup for demo mode backend

echo "🎯 CalEvents Backend - Demo Mode Setup"
echo ""

# Check if npm is installed
if ! command -v npm &> /dev/null; then
  echo "❌ npm not found. Please install Node.js first."
  exit 1
fi

cd backend

# Install dependencies
echo "📦 Installing dependencies..."
npm install express >/dev/null 2>&1

if [ $? -ne 0 ]; then
  echo "❌ npm install failed"
  exit 1
fi

echo "✅ Dependencies installed"
echo ""
echo "🚀 Starting server in DEMO mode..."
echo "   (No APNs certificate needed!)"
echo ""
echo "📱 iOS app will poll every 3 seconds for notifications"
echo ""
echo "🧪 Send test notification:"
echo "   curl -X POST http://localhost:3000/api/test-push"
echo ""

MODE=demo node server.js
