#!/bin/bash
# Quick test script to verify backend is working

BACKEND_URL="${1:-http://localhost:3000}"

echo "🧪 Testing CalEvents Backend..."
echo ""

# Test 1: Health check (if you add a simple health endpoint)
echo "1️⃣  Testing backend connection..."
response=$(curl -s -X GET "$BACKEND_URL/api/devices" -w "\n%{http_code}")
http_code=$(echo "$response" | tail -n1)

if [ "$http_code" -eq 200 ]; then
  echo "✅ Backend is responding"
else
  echo "❌ Backend is not responding (HTTP $http_code)"
  echo "   Make sure backend is running: npm start"
  exit 1
fi

echo ""
echo "2️⃣  Testing device registration..."

# Generate a test token
TEST_TOKEN="test_$(date +%s)_abc123def456xyz789"

register_response=$(curl -s -X POST "$BACKEND_URL/api/register-device" \
  -H "Content-Type: application/json" \
  -d "{\"deviceToken\": \"$TEST_TOKEN\", \"userId\": \"testuser\"}")

echo "Response: $register_response"

# Check if success
if echo "$register_response" | grep -q '"success":true'; then
  echo "✅ Device registration works"
else
  echo "❌ Device registration failed"
fi

echo ""
echo "3️⃣  Testing notification sending..."

test_response=$(curl -s -X POST "$BACKEND_URL/api/test-push" \
  -H "Content-Type: application/json")

echo "Response: $test_response"

if echo "$test_response" | grep -q '"success":true'; then
  echo "✅ Notification endpoint works"
else
  echo "❌ Notification endpoint failed"
  echo "   This might be due to APNs certificate configuration"
fi

echo ""
echo "4️⃣  Listing registered devices..."

list_response=$(curl -s -X GET "$BACKEND_URL/api/devices")
echo "Response: $list_response"

echo ""
echo "✅ Backend testing complete!"
echo ""
echo "Next steps:"
echo "  1. Get APNs certificate from Apple Developer"
echo "  2. Deploy backend to Railway/Heroku"
echo "  3. Update iOS app URL"
echo "  4. Run iOS app"
