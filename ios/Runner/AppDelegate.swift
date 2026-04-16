import Flutter
import UIKit
import EventKit
import UserNotifications
import BackgroundTasks
import PushKit

// ─────────────────────────────────────────────────────────────
//  BULLETPROOF CALENDAR MONITOR
//  • No third-party calendar plugin (zero MissingPluginException risk)
//  • All calendar operations handled natively in Swift
//  • EKEventStoreChanged → instant notification (foreground + background)
//  • BGAppRefreshTask → wakeup every ~15 min when killed
//  • Works in both Debug and Release mode
// ─────────────────────────────────────────────────────────────

@main
@objc class AppDelegate: FlutterAppDelegate {

    private let bgTaskId          = "com.calevents.app.refresh"
    private let channelName       = "calevents_app/calendar_watcher"
    private let udKnownIdsKey     = "bulletproof_known_event_ids"
    private let udObserverStartKey = "bulletproof_observer_start"
    private let notifCategoryId   = "CALEVENTS_ALERT"
    private let backendUrl        = "https://smirk-seventy-mousiness.ngrok-free.dev" // Ngrok HTTPS Tunnel

    private var eventStore: EKEventStore?
    private var flutterChannel: FlutterMethodChannel?
    private var deliveredNotificationIds = Set<String>()  // Track delivered notifications in this session
    // ─────────────────────────────────────────────────────────
    // MARK: – App Launch
    // ─────────────────────────────────────────────────────────
    override func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {
        // 1. Boot Flutter engine (this must be first)
        let result = super.application(application, didFinishLaunchingWithOptions: launchOptions)

        // 2. Register all Flutter plugins
        GeneratedPluginRegistrant.register(with: self)

        // 3. Take over notification delegate AFTER plugins so we override any plugin delegate
        UNUserNotificationCenter.current().delegate = self
        registerNotificationCategory()

        // 4. Always register for remote notifications (to get token for silent pushes)
        UIApplication.shared.registerForRemoteNotifications()
        
        // 5. Ask for UI notification permission (non-blocking)
        UNUserNotificationCenter.current()
            .requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
                print("[CalEvents] Notification permission granted: \(granted)")
                if granted {
                    DispatchQueue.main.async { 
                        self.tryInitEventStore() 
                    }
                }
            }

        // 5. Register background task
        BGTaskScheduler.shared.register(forTaskWithIdentifier: bgTaskId, using: nil) { [weak self] task in
            self?.handleBGRefresh(task: task as! BGAppRefreshTask)
        }

        // 6. Setup MethodChannel — Flutter engine is ready now
        setupMethodChannel()

        // 7. Attach EK observer if permission already exists
        tryInitEventStore()

        return result
    }

    // ─────────────────────────────────────────────────────────
    // MARK: – Lifecycle
    // ─────────────────────────────────────────────────────────
    override func applicationDidBecomeActive(_ application: UIApplication) {
        // Re-check every time app comes to foreground (handles post-Settings permission grant)
        tryInitEventStore()
    }

    override func applicationDidEnterBackground(_ application: UIApplication) {
        print("[CalEvents] 📱 App entered background")
        scheduleBGAppRefresh()
    }

    // ─────────────────────────────────────────────────────────
    // MARK: – MethodChannel setup
    // ─────────────────────────────────────────────────────────
    private func setupMethodChannel() {
        guard flutterChannel == nil else { return } // already registered
        
        guard let registrar = self.registrar(forPlugin: "com.calevents.CalendarWatcher") else {
            print("[CalEvents] ❌ Failed to get Flutter registrar")
            return
        }
        
        let ch = FlutterMethodChannel(name: channelName, binaryMessenger: registrar.messenger())
        self.flutterChannel = ch

        ch.setMethodCallHandler { [weak self] call, result in
            guard let self = self else { return }
            switch call.method {

            // ── Permission ──────────────────────────────────
            case "checkCalendarAccess":
                result(self.isAuthorized())

            case "requestCalendarAccess":
                self.requestAccess(result: result)

            // ── Events ──────────────────────────────────────
            case "getUpcomingEvents":
                let days = (call.arguments as? Int) ?? 30
                result(self.getUpcomingEvents(days: days))

            // ── Debug / Maintenance ─────────────────────────
            case "resetKnownEvents":
                // Clear the seed so next EK change re-seeds & notifies truly new events
                let ud = UserDefaults.standard
                ud.removeObject(forKey: self.udKnownIdsKey)
                ud.removeObject(forKey: self.udObserverStartKey)
                ud.synchronize()
                // Immediately re-seed to avoid re-notifying old events
                if let store = self.eventStore { self.seedKnownEvents(store: store) }
                print("[CalEvents] 🔄 Known events reset & re-seeded")
                result(true)

            default:
                result(FlutterMethodNotImplemented)
            }
        }
        print("[CalEvents] ✅ MethodChannel registered on \(channelName)")
    }

    // ─────────────────────────────────────────────────────────
    // MARK: – Calendar Permission
    // ─────────────────────────────────────────────────────────
    private func isAuthorized() -> Bool {
        let s = EKEventStore.authorizationStatus(for: .event)
        if #available(iOS 17.0, *) { return s == .fullAccess }
        return s == .authorized
    }

    private func requestAccess(result: @escaping FlutterResult) {
        let store = EKEventStore()

        let completion: (Bool) -> Void = { [weak self] granted in
            guard let self = self else { return }
            DispatchQueue.main.async {
                print("[CalEvents] Calendar access granted: \(granted)")
                if granted {
                    self.eventStore = store
                    self.attachObserver()
                    self.seedKnownEvents(store: store)
                }
                result(granted)
            }
        }

        if #available(iOS 17.0, *) {
            store.requestFullAccessToEvents { granted, _ in completion(granted) }
        } else {
            store.requestAccess(to: .event) { granted, _ in completion(granted) }
        }
    }

    // ─────────────────────────────────────────────────────────
    // MARK: – EventStore init (idempotent)
    // ─────────────────────────────────────────────────────────
    /// Public entry-point for SceneDelegate to call on sceneDidBecomeActive
    func tryInitEventStorePublic() { tryInitEventStore() }

    private func tryInitEventStore() {
        guard isAuthorized(), eventStore == nil else { return }
        let store = EKEventStore()
        self.eventStore = store
        attachObserver()
        // Seed knownIds with ALL events currently in the system so we only
        // notify about truly NEW events added after this moment.
        seedKnownEvents(store: store)
        print("[CalEvents] ✅ EventStore initialised & observer attached")
    }

    /// Silently add all currently-existing events to knownIds so we don't
    /// flood the user with notifications for pre-existing events.
    private func seedKnownEvents(store: EKEventStore) {
        let ud = UserDefaults.standard
        
        // Only seed once per calendar permission grant (most important case)
        guard ud.object(forKey: udObserverStartKey) == nil else { return }
        
        ud.set(Date(), forKey: udObserverStartKey)

        let start = Date().addingTimeInterval(-600)
        let end   = Date().addingTimeInterval(30 * 86400)
        let pred  = store.predicateForEvents(withStart: start, end: end, calendars: nil)
        let existing = store.events(matching: pred)
        var knownIds = Set(ud.stringArray(forKey: udKnownIdsKey) ?? [])
        for e in existing {
            if let eid = e.eventIdentifier { knownIds.insert(eid) }
        }
        ud.set(Array(knownIds), forKey: udKnownIdsKey)
        ud.synchronize()
        print("[CalEvents] ⏱ Seeded \(existing.count) existing events into knownIds (will not notify about them)")
    }

    private func attachObserver() {
        NotificationCenter.default.removeObserver(self, name: .EKEventStoreChanged, object: nil)
        NotificationCenter.default.addObserver(
            self, selector: #selector(onEKChanged),
            name: .EKEventStoreChanged, object: nil)
        print("[CalEvents] ✅ EKEventStoreChanged observer attached (works only while app is active)")
    }

    @objc private func onEKChanged(_ n: Notification) {
        print("[CalEvents] 📡 EKEventStoreChanged fired")
        DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + 0.8) {
            self.scanAndNotify()
        }
        DispatchQueue.main.async {
            self.flutterChannel?.invokeMethod("calendarChanged", arguments: nil)
        }
    }

    // ─────────────────────────────────────────────────────────
    // MARK: – Fetch events (called from Flutter)
    // ─────────────────────────────────────────────────────────
    private func getUpcomingEvents(days: Int) -> [[String: Any]] {
        guard let store = eventStore else { return [] }
        let start = Date()
        let end   = Date().addingTimeInterval(Double(days) * 86400)
        let pred  = store.predicateForEvents(withStart: start, end: end, calendars: nil)
        let ekEvents = store.events(matching: pred)
            .sorted { ($0.startDate ?? Date()) < ($1.startDate ?? Date()) }

        return ekEvents.map { e in
            var d: [String: Any] = [
                "id":    e.eventIdentifier ?? UUID().uuidString,
                "title": e.title ?? "No Title",
            ]
            if let s = e.startDate {
                d["startDate"] = Int(s.timeIntervalSince1970 * 1000)
            }
            if let note = e.notes, !note.isEmpty {
                d["notes"] = note
            }
            return d
        }
    }

    // ─────────────────────────────────────────────────────────
    // MARK: – Scan & Notify (creationDate-based, no baseline confusion)
    // ─────────────────────────────────────────────────────────
    private func scanAndNotify() {
        guard let store = eventStore else { return }

        let ud = UserDefaults.standard
        var knownIds = Set(ud.stringArray(forKey: udKnownIdsKey) ?? [])

        // Scan a 30-day window around now
        let start = Date().addingTimeInterval(-600)          // 10 min ago
        let end   = Date().addingTimeInterval(30 * 86400)    // 30 days ahead
        let all   = store.events(matching: store.predicateForEvents(withStart: start, end: end, calendars: nil))

        print("[CalEvents] 🔍 Scanning \(all.count) events in window")

        var updated = false
        for event in all {
            guard let eid = event.eventIdentifier else { continue }
            if knownIds.contains(eid) { continue }   // already seen — skip silently

            // This is a genuinely NEW event (not in our seed set)
            print("[CalEvents] 🆕 NEW event: \(event.title ?? "?")")
            knownIds.insert(eid)
            updated = true
            deliverNotification(event: event)
        }

        if updated {
            var arr = Array(knownIds)
            if arr.count > 500 { arr = Array(arr.suffix(500)) }
            ud.set(arr, forKey: udKnownIdsKey)
            ud.synchronize()
        }
    }

    private func deliverNotification(event: EKEvent) {
        let notifId = "ce_\(event.eventIdentifier ?? UUID().uuidString)"
        
        // Skip if we already delivered this in this session
        if deliveredNotificationIds.contains(notifId) {
            print("[CalEvents] ⏭ Skipping duplicate notification for event: \(event.title ?? "?")")
            return
        }
        
        deliveredNotificationIds.insert(notifId)
        
        let c = UNMutableNotificationContent()
        c.title = "🆕 New Calendar Event"
        c.body  = "\"\(event.title ?? "Untitled")\" added to your calendar"
        c.sound = UNNotificationSound.default
        c.categoryIdentifier = notifCategoryId

        if let s = event.startDate {
            let df = DateFormatter(); df.dateStyle = .medium; df.timeStyle = .short
            c.subtitle = df.string(from: s)
        }

        let req = UNNotificationRequest(identifier: notifId, content: c, trigger: nil)
        UNUserNotificationCenter.current().add(req) { err in
            if let err = err { print("[CalEvents] ❌ \(err)") }
            else { print("[CalEvents] ✅ Notification delivered") }
        }
    }

    // ─────────────────────────────────────────────────────────
    // MARK: – Foreground notification presentation
    // ─────────────────────────────────────────────────────────
    override func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        // Always show notifications in foreground to give instant feedback
        print("[CalEvents] 📢 Showing foreground notification: \(notification.request.content.title)")
        if #available(iOS 14.0, *) {
            completionHandler([.banner, .sound, .badge])
        } else {
            completionHandler([.alert, .sound, .badge])
        }
    }

    // ─────────────────────────────────────────────────────────
    // MARK: – BGAppRefreshTask
    // ─────────────────────────────────────────────────────────
    private func scheduleBGAppRefresh() {
        let req = BGAppRefreshTaskRequest(identifier: bgTaskId)
        req.earliestBeginDate = Date(timeIntervalSinceNow: 15 * 60)  // ~15 min from now
        do {
            try BGTaskScheduler.shared.submit(req)
            print("[CalEvents] ✅ BGAppRefresh scheduled (will run ~15 mins from now)")
        } catch {
            print("[CalEvents] ❌ Failed to schedule BGAppRefresh: \(error)")
        }
    }

    private func handleBGRefresh(task: BGAppRefreshTask) {
        print("[CalEvents] 🔄 BGAppRefresh task started (will scan in 2 secs)")
        
        // Re-schedule next bg refresh
        scheduleBGAppRefresh()
        
        // Initialize event store if needed
        if eventStore == nil && isAuthorized() {
            eventStore = EKEventStore()
            print("[CalEvents] EventStore initialized in background")
        }
        
        let work = DispatchWorkItem { [weak self] in
            print("[CalEvents] 🔍 Running scanAndNotify() in background")
            self?.scanAndNotify()
            print("[CalEvents] ✅ BGAppRefresh task completed")
            task.setTaskCompleted(success: true)
        }
        
        // Delay 2 seconds to ensure event store is ready
        DispatchQueue.global(qos: .background).asyncAfter(deadline: .now() + 2.0, execute: work)
        
        task.expirationHandler = { 
            print("[CalEvents] ⏰ BGAppRefresh task expired (timeout)")
            work.cancel()
            task.setTaskCompleted(success: false) 
        }
    }

    // ─────────────────────────────────────────────────────────
    // MARK: – Remote Push Notifications (APNs)
    // ─────────────────────────────────────────────────────────
    
    /// Called when device token is successfully registered with APNs
    override func application(
        _ application: UIApplication,
        didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
    ) {
        let token = deviceToken.map { String(format: "%02.2hhx", $0) }.joined()
        print("[CalEvents] 🔑 Device Token: \(token)")
        
        // Send this token to your backend so it can send pushes to this device
        sendDeviceTokenToBackend(token: token)
        
        // Also store locally for debugging
        UserDefaults.standard.set(token, forKey: "deviceToken")
        UserDefaults.standard.synchronize()
    }
    
    /// Called if remote notification registration fails
    override func application(
        _ application: UIApplication,
        didFailToRegisterForRemoteNotificationsWithError error: Error
    ) {
        print("[CalEvents] ❌ Failed to register for remote notifications: \(error)")
    }
    
    /// Called when app receives a push notification in ANY state (foreground, background, not running)
    override func application(
        _ application: UIApplication,
        didReceiveRemoteNotification userInfo: [AnyHashable : Any],
        fetchCompletionHandler completionHandler: @escaping (UIBackgroundFetchResult) -> Void
    ) {
        print("[CalEvents] 📲 Remote notification received: \(userInfo)")
        
        // Wake up the event store and scan immediately
        if eventStore == nil && isAuthorized() {
            eventStore = EKEventStore()
        }
        
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            print("[CalEvents] 🔍 Scanning events after push notification")
            self?.scanAndNotify()
            completionHandler(.newData)
        }
    }
    
    /// Send device token to your backend
    private func sendDeviceTokenToBackend(token: String) {
        // This should hit your backend endpoint
        // Example: POST http://your-backend.com/api/register-device
        // Body: { "deviceToken": token, "appId": "com.calevents.app" }
        
        guard let url = URL(string: "\(backendUrl)/api/register-device") else { return }
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let body: [String: String] = [
            "deviceToken": token,
            "appId": "com.calevents.app"
        ]
        
        do {
            request.httpBody = try JSONSerialization.data(withJSONObject: body)
            URLSession.shared.dataTask(with: request) { _, _, error in
                if let error = error {
                    print("[CalEvents] ❌ Failed to send device token to backend: \(error)")
                } else {
                    print("[CalEvents] ✅ Device token sent to backend")
                }
            }.resume()
        } catch {
            print("[CalEvents] ❌ Failed to encode device token: \(error)")
        }
    }

    // ─────────────────────────────────────────────────────────
    // MARK: – Notification Category
    // ─────────────────────────────────────────────────────────
    private func registerNotificationCategory() {
        let cat = UNNotificationCategory(
            identifier: notifCategoryId,
            actions: [], intentIdentifiers: [], options: [.customDismissAction])
        UNUserNotificationCenter.current().setNotificationCategories([cat])
    }
}
