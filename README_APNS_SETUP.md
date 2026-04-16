# Production APNs Setup Guide

Your iOS app is now perfectly configured to receive real Apple Push Notifications natively. When you build the app, it automatically retrieves an APNs `Device Token` from Apple and sends it to your Node.js backend.

To achieve the "perfect solution" where your app wakes up instantly to calendar changes, follow these steps to configure your backend:

## 1. Get Your Apple APNs Key
1. Go to the [Apple Developer Portal](https://developer.apple.com/account/).
2. Under "Certificates, Identifiers & Profiles", go to **Keys** and click the `+` button.
3. Name it "APNs Push Key", check **Apple Push Notifications service (APNs)**, and click Continue.
4. **Download the `.p8` file.** Keep this incredibly safe.
5. Take note of the **Key ID** on that page.
6. Find your **Team ID** (found in your Apple Developer Membership details).

## 2. Update Your Backend Environment
In your Node.js server directory, locate the `.env` file (or create one) and configure these values:
```env
APN_KEY_ID=YourKeyIDHere
APN_TEAM_ID=YourTeamIDHere
APN_KEY_PATH=./path/to/your/AuthKey_XXXXX.p8
NODE_ENV=production
MODE=production
```

## 3. Listen to the Provider Webhooks
Your backend must know *when* to send the push. 
If your users are syncing Google Calendars, you will implement the Google Calendar API Push Notifications (watch endpoint). 
1. Your Node.js server registers a webhook endpoint: `POST /webhooks/google-calendar`.
2. When Google pings that endpoint, your server instantly executes the push command logic that is already inside your `server.js` (`apnProvider.send()`).

Because your iPhone is registered to receive the silent/alert push notification, Apple's servers will instantly deliver the notification from your backend straight to the iPhone's screen, even if the app was completely erased from memory!
