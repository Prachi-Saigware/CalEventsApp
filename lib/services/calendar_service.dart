import 'package:flutter/services.dart';

// Our custom channel is RECEIVE-ONLY from the Dart side for calendarChanged signals.
// Swift sends 'calendarChanged' to us — we never call INTO Swift via this channel
// for calendar/permission ops (those use device_calendar plugin).
//
// We DO call INTO Swift via this channel for maintenance ops like resetKnownEvents.
class CalendarWatcherChannel {
  static const _ch = MethodChannel('calevents_app/calendar_watcher');

  /// Listen for native calendar-change signals.
  static void onCalendarChanged(VoidCallback callback) {
    _ch.setMethodCallHandler((call) async {
      if (call.method == 'calendarChanged') {
        callback();
      }
    });
  }

  /// Clear and re-seed the known-events list on the native side.
  /// Call this once after installing a new build to ensure the notification
  /// seed is current and events added after THIS launch are notified.
  static Future<void> resetKnownEvents() async {
    try {
      await _ch.invokeMethod('resetKnownEvents');
    } catch (_) {
      // Safe to ignore — non-critical maintenance call
    }
  }
}
