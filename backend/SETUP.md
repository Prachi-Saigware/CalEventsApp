/**
 * Quick Integration Guide - APNs Setup
 * 
 * How to get instant push notifications within 1-2 seconds
 */

# ============================================================================
# STEP 1: Get APNs Certificate from Apple Developer (5 minutes)
# ============================================================================

1. Go to https://developer.apple.com/account
2. Click "Certificates, Identifiers & Profiles"
3. In the left menu, go to "Keys"
4. Click the + button to create a new key
5. Check "Apple Push Notifications service (APNs)"
6. Click "Continue" → "Register"
7. Download the key file (AuthKey_XXXXXXXXXX.p8)
8. Note the Key ID and Team ID shown on screen

✅ You now have APNs credentials!


# ============================================================================
# STEP 2: Update Backend URL in iOS App (2 minutes)
# ============================================================================

Open: ios/Runner/AppDelegate.swift

Find this line in the `sendDeviceTokenToBackend()` function:

    guard let url = URL(string: "http://your-backend.com/api/register-device") else { return }

Replace "http://your-backend.com" with your actual backend URL:
- Local: http://localhost:3000
- Railway: https://calevents-backend-prod.up.railway.app
- Heroku: https://calevents-backend-prod.herokuapp.com


# ============================================================================
# STEP 3: Deploy Backend Server (10 minutes)
# ============================================================================

## Option A: Deploy to Railway (Recommended - Free)

1. Go to https://railway.app
2. Create account
3. Click "New Project" → "Deploy from GitHub"
4. Connect your repository
5. Railway will detect `backend/` folder
6. Add environment variables:
   - APN_KEY_ID = XXXXXXXXXXXXXXXX (from Apple)
   - APN_TEAM_ID = XXXXXXXXXX (from Apple)
   - NODE_ENV = production

7. Upload your .p8 certificate file:
   - In Railway, go to Settings → Files
   - Upload AuthKey_XXXX.p8
   - Set path: ./certs/AuthKey_XXXX.p8

8. Click "Deploy"
9. Copy the deployment URL (e.g., https://calevents-backend-prod.up.railway.app)
10. Update this URL in iOS app's AppDelegate.swift

Your backend is now live! ✅


## Option B: Run Locally (Testing)

```bash
cd backend
npm install
cp .env.example .env
# Edit .env with APNs credentials
npm run dev
```

Backend runs on http://localhost:3000


# ============================================================================
# STEP 4: How Notifications Get Sent (The Magic)
# ============================================================================

FLOW 1: When Backend Detects Event Directly
    Event Added → Backend Notified → Backend calls /api/send-notification
    → APNs → iOS (1-2 seconds) ✅

FLOW 2: When iOS App Detects Event
    Event Added → iOS App calls /api/send-notification
    → APNs → iOS (1-2 seconds) ✅

FLOW 3: When Your Calendar Service Detects Event
    Google Calendar Updated → Your service calls /api/send-notification
    → APNs → iOS (1-2 seconds) ✅


# ============================================================================
# STEP 5: Make It Actually Work
# ============================================================================

You need to connect your calendar source to the backend. Pick one:

### Option A: Backend monitors Google Calendar (Best)
- User logs in with Google account
- Backend checks calendar every 1-2 minutes
- Sends push when new event detected
- Requires: Google API credentials

### Option B: iOS App notifies backend directly
- When user adds event in iOS Calendar
- iOS app calls backend immediately
- Backend sends push to all devices
- Simplest but requires user to add event in iOS first

### Option C: iOS App monitors & notifies
- iOS monitors calendar (already doing this)
- When new event found, call backend to notify all users
- Uses local calendar source

### Option D: Calendar webhook integration
- If your calendar provider supports webhooks
- Calendar sends event data to backend
- Backend sends push

For now Option B is easiest:

In your Dart code (when event is added):
```dart
sendEventNotificationToBackend(event) async {
  await http.post(
    Uri.parse('https://your-backend.com/api/send-notification'),
    headers: {'Content-Type': 'application/json'},
    body: jsonEncode({
      'eventTitle': event.title,
      'eventTime': event.startDate.toString(),
    }),
  );
}
```


# ============================================================================
# STEP 6: Monitoring & Debugging
# ============================================================================

Check registered devices:
```bash
curl https://your-backend.com/api/devices
```

Send test notification:
```bash
curl -X POST https://your-backend.com/api/test-push \
  -H "Content-Type: application/json"
```

View backend logs on Railway/Heroku to see if notifications are being sent


# ============================================================================
# STEP 7: Testing End-to-End
# ============================================================================

1. Build & run iOS app (release mode):
   flutter run --release

2. Allow notification permission (popup will appear)

3. Check backend logs - you should see:
   ✅ Device Token: abc123def456...

4. Test sending notification:
   curl -X POST https://your-backend.com/api/test-push

5. You should get notification on device in ~1-2 seconds! 🎉


# ============================================================================
# TROUBLESHOOTING
# ============================================================================

Q: "No device tokens found"
A: iOS app isn't sending token to backend
   - Check URL in AppDelegate.swift
   - Check backend is running
   - Check network connectivity

Q: "Notification doesn't appear"
A: Check these:
   - iOS notification permissions enabled
   - Token is valid (check /api/devices)
   - Network working
   - APNs certificate is valid

Q: "Backend crashes"
A: Check:
   - npm install completed
   - .env file has all required variables
   - APNs key file exists
   - No syntax errors in code

Q: "Too slow (takes 5+ seconds)"
A: 
   - APNs sometimes takes 2-3 seconds (normal)
   - Check backend isn't doing heavy processing
   - Check network latency


# ============================================================================
# Security Checklist
# ============================================================================

✓ Add .env to .gitignore (never commit credentials)
✓ Add *.p8 to .gitignore
✓ Don't hardcode URLs in app
✓ Use HTTPS in production
✓ Add authentication to /api/send-notification endpoint
✓ Rate limit notification sending
✓ Log all notifications for audit


# ============================================================================
# Next Steps
# ============================================================================

1. ✅ Get APNs certificate
2. ✅ Update iOS app URL
3. ✅ Deploy backend
4. ✅ Test end-to-end
5. ✅ Integrate with your calendar source
6. ✅ Monitor in production

Questions? See backend/README.md for full documentation.

Happy coding! 🚀
