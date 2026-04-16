import 'package:get/get.dart';
import 'package:device_calendar/device_calendar.dart';
import 'package:flutter/material.dart';
import '../services/calendar_service.dart';

class CalendarController extends GetxController {
  final _plugin = DeviceCalendarPlugin();

  final events = <Event>[].obs;
  final isLoading = false.obs;
  final hasPermission = false.obs;
  final selectedDays = 30.obs;
  final statusMessage = 'Initializing...'.obs;
  final lastChangeTime = Rxn<DateTime>();

  @override
  void onInit() {
    super.onInit();
    _boot();
  }

  Future<void> _boot() async {
    // Only reset known events after app update (handled automatically by Swift)
    // The Swift code seedKnownEvents() uses udObserverStartKey to ensure it only runs once per install.
    // Removed automatic resetKnownEvents() call to prevent duplicate notifications.

    // Notification permission is requested natively in AppDelegate.swift
    // Just check calendar access using device_calendar (registered plugin)
    final res = await _plugin.hasPermissions();
    if (res.isSuccess && res.data == true) {
      hasPermission.value = true;
      statusMessage.value = '✅ Monitoring your calendar…';
      await _loadEvents();
      _listenForNativeSignals();
    } else {
      statusMessage.value = 'Calendar access needed';
    }
  }

  Future<void> requestAccess() async {
    statusMessage.value = 'Requesting access…';
    // device_calendar.requestPermissions() shows the iOS calendar dialog
    final res = await _plugin.requestPermissions();
    if (res.isSuccess && res.data == true) {
      hasPermission.value = true;
      statusMessage.value = '✅ Monitoring your calendar…';
      await _loadEvents();
      _listenForNativeSignals();
    } else {
      statusMessage.value = '❌ Denied — enable in Settings › CalEvents › Calendars';
    }
  }

  void _listenForNativeSignals() {
    CalendarWatcherChannel.onCalendarChanged(() {
      lastChangeTime.value = DateTime.now();
      _loadEvents();
    });
  }

  Future<void> _loadEvents() async {
    isLoading.value = true;
    try {
      final start = DateTime.now();
      final end = DateTime.now().add(Duration(days: selectedDays.value));
      final cals = await _plugin.retrieveCalendars();
      if (!cals.isSuccess || cals.data == null) return;

      final all = <Event>[];
      for (final cal in cals.data!) {
        final ev = await _plugin.retrieveEvents(
            cal.id, RetrieveEventsParams(startDate: start, endDate: end));
        if (ev.isSuccess && ev.data != null) all.addAll(ev.data!);
      }
      all.sort((a, b) => (a.start ?? DateTime.now()).compareTo(b.start ?? DateTime.now()));
      events.value = all;
      statusMessage.value = '✅ ${all.length} upcoming events';
    } catch (e) {
      statusMessage.value = 'Error loading events';
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> refreshEvents() => _loadEvents();
  void changeDateRange(int days) { selectedDays.value = days; _loadEvents(); }
  void sendTestNotification() => Get.snackbar('Monitor Active', 'Add a calendar event — you\'ll be notified instantly!',
      snackPosition: SnackPosition.BOTTOM, backgroundColor: Colors.blueAccent, colorText: Colors.white);
  
  /// Only call this if you want to reset notifications (e.g., after app update)
  Future<void> clearKnownEvents() async {
    await CalendarWatcherChannel.resetKnownEvents();
    await _loadEvents();
  }
  
  Future<void> checkPermissionAndLoadEvents() => requestAccess();
}
