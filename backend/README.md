# CalEvents Backend - APNs Push Notifications

This backend service handles Apple Push Notifications (APNs) for instant calendar event notifications.

## 🚀 Quick Start

### 1. Install Dependencies
```bash
cd backend
npm install
```

### 2. Get APNs Certificate from Apple Developer

**Step 1: Create APNs Key**
1. Go to [Apple Developer Account](https://developer.apple.com/account)
2. Navigate to **Certificates, Identifiers & Profiles** → **Keys**
3. Click **+** to create new key
4. Select **Apple Push Notifications service (APNs)**
5. Click **Continue** → **Register**
6. Download the `.p8` file (save to `backend/certs/`)
7. Note your **Key ID** and **Team ID** (visible on the page)

**Step 2: Configure Environment**
```bash
cp .env.example .env
```

Edit `.env`:
```
APN_KEY_ID=XXXXXXXXXXXXXXXX      # From Apple Developer
APN_TEAM_ID=XXXXXXXXXX           # From Apple Developer
APN_KEY_PATH=./certs/AuthKey_XXXX.p8
NODE_ENV=development             # Use 'production' in prod
PORT=3000
```

### 3. Run Server Locally
```bash
npm run dev
```

You should see:
```
╔════════════════════════════════════════════════════════╗
║  CalEvents APNs Backend Server                         ║
║  Running on port 3000                                  ║
║  Node env: development                                 ║
╚════════════════════════════════════════════════════════╝
```

### 4. Test the Server Locally

**Test registering a device:**
```bash
curl -X POST http://localhost:3000/api/register-device \
  -H "Content-Type: application/json" \
  -d '{"deviceToken": "abc123def456..."}'
```

**Test sending notification:**
```bash
curl -X POST http://localhost:3000/api/test-push \
  -H "Content-Type: application/json"
```

**List registered devices:**
```bash
curl http://localhost:3000/api/devices
```

---

## 🌐 Deploy to Cloud (Production)

### Option A: Deploy to Railway (Recommended - Free Tier)

1. Go to [Railway.app](https://railway.app)
2. Create account → **New Project** → **Deploy from GitHub**
3. Select this repo
4. Add these environment variables:
   ```
   APN_KEY_ID=XXXXXXXXXXXXXXXX
   APN_TEAM_ID=XXXXXXXXXX
   NODE_ENV=production
   ```
5. Upload `.p8` file (or use Railway's file storage feature)
6. Deploy!

### Option B: Deploy to Heroku

```bash
heroku create calevents-backend
heroku config:set APN_KEY_ID=XXXXXXXXXXXXXXXX
heroku config:set APN_TEAM_ID=XXXXXXXXXX
heroku config:set NODE_ENV=production

# Add .p8 certificate
heroku config:set $(cat certs/AuthKey_XXXX.p8 | base64)

git push heroku main
```

### Option C: Deploy to AWS Lambda / Google Cloud

Create `serverless.yml`:
```yaml
service: calevents-backend
provider:
  name: aws
  runtime: nodejs18.x

functions:
  api:
    handler: server.handler
    events:
      - http:
          path: /{proxy+}
          method: ANY
```

---

## 📱 How It Works

### 1. iOS App Boots
- App sends **device token** to backend via `POST /api/register-device`
- Backend stores token in memory/database

### 2. Calendar Event Added
- Somehow trigger backend to know event was added (see options below)
- Backend receives event info

### 3. Backend Sends Push
- Backend calls `POST /api/send-notification` internally
- APNs sends push to all registered devices (~1 second)
- iOS wakes app in background
- App calls `scanAndNotify()` and shows local notification

### 4. Instant Notification
- User sees notification in ~1-2 seconds ✅

---

## 🔄 Integrating with Your Calendar System

You need a way for the backend to know when a calendar event is added. Options:

### Option 1: Your Backend Monitors User's Google Calendar (Recommended)
```python
# Python example (run every 1 min)
from google.oauth2.credentials import Credentials
from google_auth_oauthlib.flow import InstalledAppFlow
from googleapiclient.discovery import build

def check_new_events(user_id):
    service = build('calendar', 'v3', credentials=credentials)
    events = service.events().list(
        calendarId='primary',
        timeMin=last_check_time,
        orderBy='updated'
    ).execute()
    
    for event in events.get('items', []):
        # Send push notification
        requests.post('http://localhost:3000/api/send-notification', json={
            'userId': user_id,
            'eventTitle': event['summary'],
            'eventTime': event['start']['dateTime']
        })
```

### Option 2: User Adds Event → iOS App Notifies Backend
```swift
// In iOS app after creating event
requests.post('/api/send-notification', {
    eventTitle: event.name,
    eventTime: event.time
})
```

### Option 3: Use Apple Calendar Server Integration
Set up CalDAV subscriptions to monitor iCloud calendar changes.

---

## 🧪 Testing in Development

### Test Device Token Registration
```bash
NODE_ENV=development node -e "
const app = require('./server');
const request = require('supertest');

request(app)
  .post('/api/register-device')
  .send({ deviceToken: 'abc123def456xyz789' })
  .expect(200)
  .end((err, res) => {
    console.log('Response:', res.body);
  });
"
```

### Monitor Logs
```bash
npm run dev 2>&1 | grep -E '\[CalEvents\]|✅|❌'
```

---

## 📊 API Reference

### `POST /api/register-device`
Register an iOS device to receive notifications.

**Request:**
```json
{
  "deviceToken": "abc123def456...",
  "userId": "user123",
  "appId": "com.calevents.app"
}
```

**Response:**
```json
{
  "success": true,
  "message": "Device registered"
}
```

---

### `POST /api/send-notification`
Send a push notification to one or all devices.

**Request:**
```json
{
  "userId": "user123",
  "eventTitle": "Team Meeting",
  "eventTime": "2:30 PM"
}
```

**Response:**
```json
{
  "success": true,
  "sent": 1,
  "failed": 0
}
```

---

### `GET /api/devices`
List all registered devices.

**Response:**
```json
{
  "devices": [
    {
      "userId": "user123",
      "deviceCount": 2,
      "tokens": ["abc123...", "def456..."]
    }
  ],
  "totalDevices": 2
}
```

---

## 🐛 Troubleshooting

### "Failed to connect to APNs"
- ✅ Check `.env` has correct `APN_KEY_ID` and `APN_TEAM_ID`
- ✅ Check `.p8` file exists at path in `APN_KEY_PATH`
- ✅ Check `NODE_ENV` matches certificate type (development vs production)

### "No registered devices"
- ✅ Check iOS app is actually calling `register-device` endpoint
- ✅ Check device token is being sent correctly
- ✅ Check iOS app's `sendDeviceTokenToBackend()` has correct backend URL

### Notification not appearing on device
- ✅ Check notification permissions on iOS (Settings → CalEvents → Notifications)
- ✅ Check app is in background (foreground notifications need different setup)
- ✅ Check APNs certificate is valid (not expired)
- ✅ Check device token hasn't changed

### "contentAvailable: true" not waking app
- ✅ This is normal in iOS - app might not wake in background
- ✅ Use local notifications instead (already in your code)

---

## 🔐 Security

⚠️ **NEVER commit `.env` or `.p8` files to git!**

Add to `.gitignore`:
```
.env
*.p8
certs/
node_modules/
```

---

## 📈 Scaling

For production with many devices:

1. **Use Database Instead of Memory**
   ```javascript
   // Replace Map with MongoDB/PostgreSQL
   const db = require('mongodb');
   ```

2. **Use Queue System (Bull, RabbitMQ)**
   ```javascript
   // Don't send notifications synchronously
   const queue = new Bull('notifications');
   ```

3. **Use APNs Streaming API**
   For >1M devices, use HTTP/2 APNs API

---

## ❓ Questions?

See comments in `server.js` or check Apple's APNs documentation:
https://developer.apple.com/documentation/usernotifications/setting_up_a_remote_notification_server

---

**Next Step:** Update iOS app's `sendDeviceTokenToBackend()` URL to point to your deployed backend!
