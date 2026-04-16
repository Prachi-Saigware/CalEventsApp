# Google Calendar Webhooks Implementation Guide

I have successfully added the **Google Calendar API Webhook** architecture directly into your `server.js`! 

Your backend now has an endpoint at `POST /webhooks/google-calendar`. Whenever Google detects an event was added/modified/deleted, it will hit this endpoint, and your Node.js server will instantly beam an APNs notification to your iOS device.

To test this on your local machine, you need to expose your local Node.js server to the internet so Google's servers can reach it. Follow these steps carefully:

## Step 1: Install Ngrok
Google cannot send a webhook to `192.168.x.x` (because it's a private local network). We need to create a temporary public HTTPS URL that tunnels straight to your laptop.
1. Download **Ngrok**: https://ngrok.com/download
2. Open a new terminal and run: `ngrok http 3000`
3. Ngrok will give you an HTTPS URL that looks like this: `https://1a2b-3c4d.ngrok.io`. Keep this terminal running!

## Step 2: Get Google Cloud Credentials
1. Go to the [Google Cloud Console](https://console.cloud.google.com/).
2. Create a new Project and search for **Google Calendar API** -> Click **Enable**.
3. Go to **Credentials** -> **Create Credentials** -> **Service Account**.
4. Give it a name and click **Done**.
5. Click on your newly created Service Account email -> go to the **Keys** tab.
6. Click **Add Key** -> **Create New Key** -> Choose **JSON**.
7. Download the `.json` file, rename it to `credentials.json`, and place it in the `backend/` folder right next to `server.js`.

*Important: Google Webhooks require domain verification. In Google Cloud Console, under **Domain Verification**, you MUST add the exact ngrok URL (`https://1a2b-3c4d.ngrok.io`) to verify you own the endpoint before Google will send traffic to it.*

## Step 3: Trigger the Watch Webhook
Once you start your backend (`node server.js`), you have to tell Google to start watching a specific calendar!

Run this `curl` command in a separate terminal:
```bash
curl -X POST http://localhost:3000/api/subscribe-calendar \
-H "Content-Type: application/json" \
-d '{
    "calendarId": "YOUR_GMAIL_ADDRESS@gmail.com",
    "webhookUrl": "https://YOUR_NGROK_URL.ngrok.io/webhooks/google-calendar"
}'
```

If it succeeds, it will print `✅ Subscribed to calendar`. 

## Final Step: The Perfect Test
1. Make sure your iOS App is completely force-killed.
2. Go to Google Calendar on your web browser or another phone, and add a new event.
3. Watch the Magic: Google will ping your Ngrok URL -> Your Node.js server will print `📡 🚨 Received Webhook from Google Calendar!` -> APNs will push an invisible silent trigger over the cellular network -> Your iPhone will ring with the push notification!
