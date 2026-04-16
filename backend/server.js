/**
 * CalEvents Backend Server - DEMO MODE ✅ (No APNs needed!)
 * Perfect for testing/demo without paid Apple Developer account
 * 
 * Run locally: npm start
 * Notifications appear in 1-2 seconds even in background!
 */

const express = require('express');
const fs = require('fs');
const path = require('path');
require('dotenv').config();

const app = express();
app.use(express.json());

// Mode: 'demo' (no APNs) or 'production' (with APNs)
const MODE = process.env.MODE || 'demo';

let apnProvider = null;
const apn = require('apn');
if (MODE === 'production') {
  try {
    apnProvider = new apn.Provider({
      token: {
        key: process.env.APN_KEY_PATH || './certs/AuthKey_XXXXX.p8',
        keyId: process.env.APN_KEY_ID,
        teamId: process.env.APN_TEAM_ID,
      },
      production: process.env.NODE_ENV === 'production',
    });
    console.log('✅ APNs Provider initialized (production mode)');
  } catch (e) {
    console.log('⚠️  APNs not available - falling back to DEMO mode');
  }
}

// ─────────────────────────────────────────────────
// Demo Mode: Store pending notifications
// ─────────────────────────────────────────────────
const pendingNotifications = [];

// Store device tokens mapping user_id -> [device_tokens]
const deviceTokens = new Map();

// Mapping channelId -> calendarId (to know which calendar to fetch events from upon webhook)
const channelMappings = new Map([
  ['cal-watch-1776335291634', 'prachi.saigeware@gmail.com']
]);

// ─────────────────────────────────────────────────
// API Routes
// ─────────────────────────────────────────────────

/**
 * POST /api/register-device
 * Called by iOS app on launch to register its device token
 */
app.post('/api/register-device', (req, res) => {
  const { deviceToken, appId, userId } = req.body;

  if (!deviceToken) {
    return res.status(400).json({ error: 'deviceToken required' });
  }

  console.log(`✅ Device registered: ${deviceToken.substring(0, 10)}...`);

  // Store token (in production, use database)
  const tokens = deviceTokens.get(userId || 'default') || [];
  if (!tokens.includes(deviceToken)) {
    tokens.push(deviceToken);
    deviceTokens.set(userId || 'default', tokens);
  }

  // Save to JSON for persistence (optional)
  saveDeviceTokens();

  res.json({ success: true, message: 'Device registered', mode: MODE });
});

/**
 * POST /api/send-notification
 * Called from your calendar monitoring service to send push notification
 * 
 * Body: {
 *   "userId": "user123",  // or omit for all users
 *   "eventTitle": "Team Meeting",
 *   "eventTime": "2:30 PM"
 * }
 */
app.post('/api/send-notification', async (req, res) => {
  const { userId, eventTitle, eventTime } = req.body;

  if (!eventTitle) {
    return res.status(400).json({ error: 'eventTitle required' });
  }

  if (MODE === 'demo') {
    console.log(`📤 [DEMO] Queuing push notification...`);
    pendingNotifications.push({ title: '🆕 New Calendar Event', body: `"${eventTitle}" added to your calendar` });
    return res.json({ success: true, mode: 'demo' });
  }

  // Get tokens for this user (or all if no userId)
  const tokensToNotify = userId
    ? (deviceTokens.get(userId) || [])
    : Array.from(deviceTokens.values()).flat();

  if (tokensToNotify.length === 0) {
    console.log('⚠️  No device tokens found');
    return res.status(404).json({ error: 'No registered devices' });
  }

  console.log(`📤 [PROD] Sending push to ${tokensToNotify.length} device(s)...`);

  // Create push notification
  const notification = new apn.Notification({
    alert: {
      title: '🆕 New Calendar Event',
      body: `"${eventTitle}" added to your calendar`,
      ...(eventTime && { subtitle: `At ${eventTime}` }),
    },
    sound: 'default',
    badge: 1,
    topic: 'com.calevents.app', // Your app bundle ID
    pushType: 'alert',
    contentAvailable: true, // Background push
  });

  try {
    // Send to all devices
    const result = await apnProvider.send(notification, tokensToNotify);

    console.log(`✅ Push sent: ${result.sent.length} succeeded, ${result.failed.length} failed`);

    // Clean up failed tokens
    result.failed.forEach((failure) => {
      console.log(`  ❌ Failed: ${failure.error} for token ${failure.device.substring(0, 10)}...`);
      removeDeviceToken(failure.device);
    });

    res.json({
      success: true,
      sent: result.sent.length,
      failed: result.failed.length,
    });
  } catch (error) {
    console.error('❌ Error sending notification:', error);
    res.status(500).json({ error: error.message });
  }
});

/**
 * GET /api/get-pending-notifications
 * Called by iOS app every 3 seconds to poll for mock notifications in demo mode
 */
app.get('/api/get-pending-notifications', (req, res) => {
  if (pendingNotifications.length > 0) {
    console.log(`📥 Sending ${pendingNotifications.length} mock notifications to iOS app`);
    const notifs = [...pendingNotifications];
    pendingNotifications.length = 0; // Clear them
    return res.json({ notifications: notifs });
  }
  return res.json({ notifications: [] });
});

/**
 * GET /api/devices
 * List all registered devices (for debugging)
 */
app.get('/api/devices', (req, res) => {
  const summary = Array.from(deviceTokens.entries()).map(([userId, tokens]) => ({
    userId,
    deviceCount: tokens.length,
    tokens: tokens.map(t => t.substring(0, 10) + '...'),
  }));

  res.json({ devices: summary, totalDevices: Array.from(deviceTokens.values()).flat().length });
});

/**
 * POST /api/test-push
 * Send test notification (for debugging)
 */
app.post('/api/test-push', async (req, res) => {
  console.log('🧪 Sending test notification...');
  return await app._router.stack
    .find(r => r.route && r.route.path === '/api/send-notification')
    .route.stack[0]
    .handle(
      {
        body: {
          eventTitle: '📋 Test Event from Backend',
          eventTime: new Date().toLocaleTimeString(),
        },
      },
      res
    );
});

/**
 * POST /api/clear-devices
 * Clear all registered devices (for debugging)
 */
app.post('/api/clear-devices', (req, res) => {
  deviceTokens.clear();
  saveDeviceTokens();
  res.json({ success: true, message: 'All devices cleared' });
});

// ─────────────────────────────────────────────────
// Google Calendar Webhook Integrations
// ─────────────────────────────────────────────────
const { google } = require('googleapis');

let auth;
try {
  // Requires a service account credentials.json file from Google Cloud
  // Make sure to add calendar read scopes to the service account
  auth = new google.auth.GoogleAuth({
    keyFile: process.env.GOOGLE_CREDENTIALS_PATH || './credentials.json',
    scopes: ['https://www.googleapis.com/auth/calendar.readonly', 'https://www.googleapis.com/auth/calendar.events.readonly'],
  });
  console.log('✅ Google Auth configured');
} catch (error) {
  console.log('⚠️  Google Auth skipped: credentials.json not found');
}

/**
 * POST /api/subscribe-calendar
 * Ask Google to watch a specific calendar for changes and notify our webhook
 * Required Body: { "calendarId": "user@gmail.com", "webhookUrl": "https://yourdomain.com/webhooks/google-calendar" }
 */
app.post('/api/subscribe-calendar', async (req, res) => {
  const { calendarId, webhookUrl } = req.body;
  if (!auth) return res.status(500).json({ error: 'Google Auth not configured' });
  if (!calendarId || !webhookUrl) return res.status(400).json({ error: 'Missing calendarId or webhookUrl' });

  try {
    const calendar = google.calendar({ version: 'v3', auth });

    // Create a unique channel for this user's watch subscription
    const channelId = `cal-watch-${Date.now()}`;

    const response = await calendar.events.watch({
      calendarId: calendarId,
      requestBody: {
        id: channelId,
        type: 'web_hook',
        address: webhookUrl,
      },
    });

    console.log(`✅ Subscribed to calendar ${calendarId}! Channel ID: ${channelId}`);
    
    // Store mapping so we know which calendar to query when this channel pings us
    channelMappings.set(channelId, calendarId);
    
    res.json({ success: true, channelId, expiration: response.data.expiration });
  } catch (error) {
    console.error('❌ Failed to subscribe:', error);
    res.status(500).json({ error: error.message });
  }
});

/**
 * POST /webhooks/google-calendar
 * THIS is the instant trigger! Google automatically posts here when a change occurs
 */
app.post('/webhooks/google-calendar', async (req, res) => {
  console.log('📡 🚨 Received Webhook from Google Calendar!');

  // Google requires we respond with a 200 OK immediately
  res.status(200).send('OK');

  const channelId = req.headers['x-goog-channel-id'];
  const resourceState = req.headers['x-goog-resource-state']; // (e.g. 'sync', 'exists', 'update')

  if (resourceState === 'sync') {
    console.log(`[Google Webhook] Channel ${channelId} synced/connected successfully`);
    return;
  }

  console.log(`[Google Webhook] Calendar updated! Triggering APNs push to devices...`);

  // We loop through devices and instantly beam an APNs notification to wake up the app!
  const tokensToNotify = Array.from(deviceTokens.values()).flat();
  if (tokensToNotify.length === 0) {
    console.log('⚠️  No active devices registered for APNs push.');
    return;
  }

  if (MODE === 'demo') {
    console.log(`📤 [DEMO] Webhook received! Pushing dummy notification to pending list for demo iOS app...`);
    pendingNotifications.push({ title: '📅 Instant Update', body: `A Google Calendar change was detected by webhook!` });
    return;
  }

  try {
    // 1. Identify which calendar this belongs to
    const channelId = req.headers['x-goog-channel-id'];
    const calendarId = channelMappings.get(channelId) || 'primary';

    const calendar = google.calendar({ version: 'v3', auth });

    // Fetch the most recently updated event from the relevant calendar
    const events = await calendar.events.list({
      calendarId: calendarId,
      maxResults: 1,
      orderBy: 'updated',
      singleEvents: true
    });

    const event = events.data.items[0];
    const title = event?.summary || 'Calendar Updated';

    // 2. Build the visible APNs Push containing the exact event!
    const notification = new apn.Notification({
      alert: {
        title: '🆕 New Event has Added!',
        body: `"${title}" is now on your calendar!`,
      },
      sound: 'default',
      badge: 1,
      topic: 'com.example.caleventsApp',
      contentAvailable: true,
    });

    const result = await apnProvider.send(notification, tokensToNotify);
    console.log(`✅ APNs triggered exactly when Google pushed us: ${result.sent.length} sent`);
    if (result.failed.length > 0) {
      console.error(`❌ APNs REJECTION:`, JSON.stringify(result.failed, null, 2));
    }
  } catch (e) {
    console.error('❌ APNs failure via Webhook:', e);
  }
});

// ─────────────────────────────────────────────────
// Persistence Helpers
// ─────────────────────────────────────────────────

function saveDeviceTokens() {
  const filePath = path.join(__dirname, 'deviceTokens.json');
  try {
    const data = Object.fromEntries(deviceTokens);
    fs.writeFileSync(filePath, JSON.stringify(data, null, 2));
  } catch (error) {
    console.error('Failed to save device tokens:', error);
  }
}

function loadDeviceTokens() {
  const filePath = path.join(__dirname, 'deviceTokens.json');
  try {
    if (fs.existsSync(filePath)) {
      const data = JSON.parse(fs.readFileSync(filePath, 'utf-8'));
      Object.entries(data).forEach(([userId, tokens]) => {
        deviceTokens.set(userId, tokens);
      });
      console.log(`📋 Loaded ${Array.from(deviceTokens.values()).flat().length} device tokens`);
    }
  } catch (error) {
    console.error('Failed to load device tokens:', error);
  }
}

function removeDeviceToken(token) {
  for (const [userId, tokens] of deviceTokens.entries()) {
    const index = tokens.indexOf(token);
    if (index !== -1) {
      tokens.splice(index, 1);
      if (tokens.length === 0) {
        deviceTokens.delete(userId);
      }
      saveDeviceTokens();
      return;
    }
  }
}

// ─────────────────────────────────────────────────
// Start Server
// ─────────────────────────────────────────────────

const PORT = process.env.PORT || 3000;

app.listen(PORT, () => {
  console.log(`
╔════════════════════════════════════════════════════════╗
║  CalEvents APNs Backend Server                         ║
║  Running on port ${PORT}                                 ║
║  Node env: ${process.env.NODE_ENV || 'development'}                    ║
╚════════════════════════════════════════════════════════╝

📌 Endpoints:
  POST /api/register-device      - Register device token
  POST /api/send-notification    - Send push notification
  POST /api/test-push            - Send test notification
  GET  /api/devices              - List registered devices
  POST /api/clear-devices        - Clear all devices (debug)

🔑 Environment Variables Required:
  APN_KEY_ID         - APNs Key ID from Apple Developer
  APN_TEAM_ID        - Team ID from Apple Developer
  APN_KEY_PATH       - Path to AuthKey_XXXXX.p8 file
  NODE_ENV           - Set to 'production' for prod (else uses sandbox)

📚 Docs: See README.md for setup instructions
  `);
  loadDeviceTokens();
});

// Graceful shutdown
process.on('SIGINT', () => {
  saveDeviceTokens();
  process.exit(0);
});

module.exports = app;
