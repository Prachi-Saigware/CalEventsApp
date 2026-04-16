# 🚀 QUICKSTART - Get Notifications in <1 Minute

Follow these **exact steps** to get push notifications working.

## 📋 Prerequisites
- Apple Developer Account (free)
- Heroku or Railway account (free)

---

## ⏱️ TIME: 8 Minutes

### 1. Get APNs Certificate (2 min)

```
Go to: https://developer.apple.com/account/resources/certificates/list

1. Click "Create a Certificate"
2. Select "Apple Push Notification service (APNs)"
3. Click "Continue"
4. Select "iOS" as your platform
5. Click "Continue" → "Register"
6. Download the .p8 file
7. Save to: backend/certs/AuthKey_XXXX.p8

SAVE these values (visible on the screen):
  - Key ID: XXXXXXXXXXXXXXXX
  - Team ID: XXXXXXXXXX
```

✅ **You now have APNs credentials**


### 2. Deploy Backend to Railway (3 min)

```bash
# In your repo root
cd backend

# 1. Go to https://railway.app
# 2. Create free account
# 3. Click "New Project" → "Deploy from GitHub"
# 4. Connect repository
# 5. Wait for detection of backend/ folder
# 6. Click "Add Variables"
# 7. Add these 3 variables:

  APN_KEY_ID = XXXXXXXXXXXXXXXX    # Copy from step 1
  APN_TEAM_ID = XXXXXXXXXX         # Copy from step 1
  NODE_ENV = production

# 8. Upload APNs certificate:
#    - Settings → Variables
#    - Click "Add File"
#    - Upload backend/certs/AuthKey_XXXX.p8
#    - Name: certs/AuthKey_XXXX.p8

# 9. Click "Deploy"
# 10. Wait 2 minutes for deployment
# 11. Copy your deployment URL from Railway dashboard
```

**Example URL:**
```
https://calevents-backend-prod.up.railway.app
```

✅ **Backend is now live**


### 3. Update iOS App URL (1 min)

Open: `ios/Runner/AppDelegate.swift`

Find this line (around line 354):
```swift
guard let url = URL(string: "http://your-backend.com/api/register-device") else { return }
```

Replace with your Railway URL:
```swift
guard let url = URL(string: "https://calevents-backend-prod.up.railway.app/api/register-device") else { return }
```

✅ **iOS app now points to your backend**


### 4. Rebuild & Test (2 min)

```bash
flutter clean
flutter pub get
flutter run --release
```

When app launches:
1. **Allow notifications** (popup)
2. Check Railway logs - should see:
   ```
   ✅ Device Token: abc123def456...
   ```

✅ **Device is registered**


### 5. Test Notification

Send test push from Railway terminal:

```bash
curl -X POST https://calevents-backend-prod.up.railway.app/api/test-push \
  -H "Content-Type: application/json"
```

You should see notification on device in **1-2 seconds**! 🎉

---

## 📱 How to Actually Send Notifications

Now that backend is working, here's how to send notifications when events are added:

### Option A: Call Backend from iOS When Event Added

Add to your Dart code after creating an event:

```dart
import 'package:http/http.dart' as http;
import 'dart:convert';

Future<void> notifyBackendOfNewEvent(Event event) async {
  try {
    final response = await http.post(
      Uri.parse('https://calevents-backend-prod.up.railway.app/api/send-notification'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'eventTitle': event.title,
        'eventTime': event.start?.toString() ?? 'Unknown time',
      }),
    );
    
    if (response.statusCode == 200) {
      print('✅ Notification sent to all devices');
    }
  } catch (e) {
    print('❌ Error: $e');
  }
}
```

### Option B: Backend Monitors Google Calendar

If you want automatic detection without user action:

1. Set up Google Calendar API
2. Deploy `backend/calendar-monitor.js` as a Cloud Scheduler job
3. Runs every 1-2 minutes to check for new events
4. Automatically sends push notifications

See: `backend/README.md` for full setup


### Option C: Direct API Call from Anywhere

User added calendar event? Call backend directly:

```bash
curl -X POST https://your-backend.com/api/send-notification \
  -H "Content-Type: application/json" \
  -d '{
    "eventTitle": "Team Meeting",
    "eventTime": "2:30 PM"
  }'
```

All registered devices get notified in ~1 second! ⚡

---

## ✅ Summary

| What | Time | Status |
|------|------|--------|
| APNs Certificate | 2 min | ✅ |
| Backend Deploy | 3 min | ✅ |
| iOS App Update | 1 min | ✅ |
| Test | 2 min | ✅ |
| **Total** | **~8 minutes** | **✅** |

**Notifications now appear in 1-2 seconds!** 🚀


---

## 🐛 If Something Doesn't Work

**App not getting token:**
- Check iOS app URL matches your Railway URL
- Check notifications are allowed in Settings
- Check Network connectivity

**Notification not appearing:**
- Check device showed up in `/api/devices`
- Check APNs certificate and credentials are correct
- Check Railway logs for errors (click "Logs" tab)

**Backend won't start:**
- Check `npm install` was run
- Check `.env` has correct credentials
- Check `backend/certs/AuthKey_XXXX.p8` exists

---

## 📚 Full Documentation

- iOS App: [See ios/Runner/AppDelegate.swift](../ios/Runner/AppDelegate.swift#L353)
- Backend: [See backend/README.md](./README.md)
- Setup Details: [See backend/SETUP.md](./SETUP.md)

---

**Done! Notifications are now instant.** 🎉

Questions? Check Railway dashboard logs to debug.
