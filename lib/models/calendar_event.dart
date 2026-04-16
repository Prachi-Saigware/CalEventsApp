class CalendarEvent {
  final String id;
  final String title;
  final DateTime? startDate;
  final String? notes;

  CalendarEvent({
    required this.id,
    required this.title,
    this.startDate,
    this.notes,
  });

  factory CalendarEvent.fromMap(Map<String, dynamic> m) {
    DateTime? start;
    if (m['startDate'] != null) {
      start = DateTime.fromMillisecondsSinceEpoch(m['startDate'] as int);
    }
    return CalendarEvent(
      id: m['id'] as String,
      title: m['title'] as String,
      startDate: start,
      notes: m['notes'] as String?,
    );
  }
}
