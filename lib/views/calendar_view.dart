import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/calendar_controller.dart';
import '../widgets/event_tile.dart';

class CalendarView extends StatelessWidget {
  const CalendarView({super.key});

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<CalendarController>();

    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(
        title: const Text('📅 CalEvents Monitor',
            style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
        backgroundColor: Colors.blue.shade700,
        centerTitle: true,
        elevation: 0,
        actions: [
          IconButton(icon: const Icon(Icons.refresh, color: Colors.white), onPressed: ctrl.refreshEvents),
        ],
      ),
      body: Column(
        children: [
          _filterBar(ctrl),
          Expanded(
            child: Obx(() {
              if (ctrl.isLoading.value) return const Center(child: CircularProgressIndicator());
              if (!ctrl.hasPermission.value) return _permissionState(ctrl);
              if (ctrl.events.isEmpty) return _emptyState();
              return RefreshIndicator(
                onRefresh: ctrl.refreshEvents,
                child: ListView.builder(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  itemCount: ctrl.events.length,
                  itemBuilder: (_, i) => EventTile(event: ctrl.events[i]),
                ),
              );
            }),
          ),
          Obx(() => Container(
            color: Colors.blue.shade900,
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
            child: Row(
              children: [
                const Icon(Icons.security, color: Colors.greenAccent, size: 16),
                const SizedBox(width: 8),
                Expanded(child: Text(ctrl.statusMessage.value,
                    style: const TextStyle(color: Colors.white70, fontSize: 12))),
                if (ctrl.lastChangeTime.value != null)
                  Text(_fmt(ctrl.lastChangeTime.value!),
                      style: const TextStyle(color: Colors.white38, fontSize: 10)),
              ],
            ),
          )),
        ],
      ),
    );
  }

  Widget _filterBar(CalendarController ctrl) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
      decoration: BoxDecoration(
        color: Colors.blue.shade700,
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(20)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [7, 30, 90].map((d) => _filterBtn(ctrl, d, '$d Days')).toList(),
      ),
    );
  }

  Widget _filterBtn(CalendarController ctrl, int days, String label) {
    return Obx(() {
      final sel = ctrl.selectedDays.value == days;
      return GestureDetector(
        onTap: () => ctrl.changeDateRange(days),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
              color: sel ? Colors.white : Colors.blue.shade600,
              borderRadius: BorderRadius.circular(20)),
          child: Text(label,
              style: TextStyle(
                  color: sel ? Colors.blue.shade700 : Colors.white,
                  fontWeight: FontWeight.bold)),
        ),
      );
    });
  }

  Widget _permissionState(CalendarController ctrl) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.lock_outline, size: 64, color: Colors.grey),
            const SizedBox(height: 16),
            const Text('Calendar Access Required',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            const Text(
              'Allow access to monitor your calendar and receive instant notifications for new events.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: ctrl.requestAccess,
              style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blue,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24))),
              child: const Text('Grant Calendar Access',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _emptyState() => const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.event_busy, size: 64, color: Colors.grey),
            SizedBox(height: 12),
            Text('No upcoming events', style: TextStyle(color: Colors.grey, fontSize: 16)),
          ],
        ),
      );

  String _fmt(DateTime dt) =>
      '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}:${dt.second.toString().padLeft(2, '0')}';
}
