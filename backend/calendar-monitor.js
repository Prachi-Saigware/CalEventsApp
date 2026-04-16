/**
 * Google Calendar Integration Script
 * Run this periodically (every 1-2 minutes) to check for new events
 * and send push notifications
 * 
 * Setup as a CronJob or Cloud Scheduler task
 */

const fetch = require('node-fetch');
const { google } = require('googleapis');
const fs = require('fs');
require('dotenv').config();

// Configuration
const BACKEND_URL = process.env.BACKEND_URL || 'http://localhost:3000';
const GOOGLE_CALENDAR_API_KEY = process.env.GOOGLE_CALENDAR_API_KEY;

// This would come from your user authentication
const USER_CREDENTIALS = {};

/**
 * Check Google Calendar for new events and send notifications
 * Call this function every 1-2 minutes via cron or Cloud Scheduler
 */
async function checkAndNotifyNewEvents(userId, credentialsPath) {
  try {
    console.log(`🔍 Checking calendar for new events (userId: ${userId})`);

    // Load credentials from file
    const credentials = JSON.parse(fs.readFileSync(credentialsPath, 'utf8'));
    
    // Authenticate
    const auth = new google.auth.OAuth2(
      process.env.GOOGLE_CLIENT_ID,
      process.env.GOOGLE_CLIENT_SECRET,
      process.env.GOOGLE_REDIRECT_URL
    );
    auth.setCredentials(credentials);

    // Create calendar service
    const calendar = google.calendar({ version: 'v3', auth });

    // Get last check time (or 1 minute ago if first time)
    const lastCheckTime = readLastCheckTime(userId);
    const nowTime = new Date().toISOString();

    console.log(`  Checking from: ${lastCheckTime}`);

    // Query for events updated since last check
    const response = await calendar.events.list({
      calendarId: 'primary',
      timeMin: lastCheckTime,
      maxResults: 10,
      orderBy: 'updated',
      showDeleted: true,
    });

    const events = response.data.items || [];

    if (events.length === 0) {
      console.log('  ✅ No new events');
      saveLastCheckTime(userId, nowTime);
      return;
    }

    // Process new events
    for (const event of events) {
      if (event.status === 'confirmed' && event.created === event.updated) {
        // This is a NEW event (not an update)
        console.log(`  🆕 New event: "${event.summary || 'Untitled'}"`);

        // Send push notification via backend
        await sendNotificationViaBackend(userId, event);
      }
    }

    // Update last check time
    saveLastCheckTime(userId, nowTime);
    console.log(`  ✅ Check complete`);

  } catch (error) {
    console.error(`❌ Error checking calendar: ${error.message}`);
  }
}

/**
 * Send notification via backend APNs service
 */
async function sendNotificationViaBackend(userId, event) {
  try {
    const eventTime = event.start?.dateTime 
      ? new Date(event.start.dateTime).toLocaleTimeString()
      : event.start?.date
      ? event.start.date
      : 'Unknown time';

    const response = await fetch(`${BACKEND_URL}/api/send-notification`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        userId,
        eventTitle: event.summary || 'Untitled Event',
        eventTime,
      }),
    });

    const result = await response.json();

    if (result.success) {
      console.log(`  ✅ Notification sent to ${result.sent} device(s)`);
    } else {
      console.log(`  ⚠️  Notification failed: ${result.error}`);
    }
  } catch (error) {
    console.error(`  ❌ Error sending notification: ${error.message}`);
  }
}

/**
 * Store last check time in a timestamp file
 */
function saveLastCheckTime(userId, time) {
  const filePath = `./timestamps/lastCheck_${userId}.txt`;
  try {
    const dir = './timestamps';
    if (!fs.existsSync(dir)) fs.mkdirSync(dir);
    fs.writeFileSync(filePath, time);
  } catch (error) {
    console.error(`Failed to save timestamp: ${error.message}`);
  }
}

/**
 * Get last check time (or 1 minute ago)
 */
function readLastCheckTime(userId) {
  const filePath = `./timestamps/lastCheck_${userId}.txt`;
  try {
    if (fs.existsSync(filePath)) {
      return fs.readFileSync(filePath, 'utf8');
    }
  } catch (error) {
    console.error(`Failed to read timestamp: ${error.message}`);
  }
  
  // Default to 1 minute ago
  const oneMinuteAgo = new Date(Date.now() - 60000);
  return oneMinuteAgo.toISOString();
}

// ─────────────────────────────────────────────────
// Run if called directly
// ─────────────────────────────────────────────────

if (require.main === module) {
  // Example: check user's calendar
  const userId = process.argv[2] || 'user123';
  const credentialsPath = process.argv[3] || './credentials.json';

  checkAndNotifyNewEvents(userId, credentialsPath).then(() => {
    console.log('Done!');
    process.exit(0);
  });
}

module.exports = { checkAndNotifyNewEvents };
