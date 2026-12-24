import 'package:add_2_calendar/add_2_calendar.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

typedef CalendarAddFn = Future<bool> Function(Event event);

final calendarExportServiceProvider = Provider<CalendarExportService>(
  (ref) => CalendarExportService(),
);

/// Zero-OAuth Google Calendar / native Android Calendar exporter powered by `add_2_calendar`.
///
/// Works offline and in Guest Mode by opening Android's native calendar insert screen
/// (`android.intent.action.INSERT` / `vnd.android.cursor.item/event`) pre-filled with
/// title, date/time, duration, and notes.
class CalendarExportService {
  CalendarExportService({
    CalendarAddFn? addEvent,
  }) : _addEvent = addEvent ?? Add2Calendar.addEvent2Cal;

  final CalendarAddFn _addEvent;

  /// Builds a pre-filled `Event` from FocusPath task / practice / daily plan metadata.
  Event buildEvent({
    required String title,
    String? dateStr,
    String? timeStr,
    int durationMinutes = 25,
    String? notes,
    String? categoryLabel,
    DateTime? now,
  }) {
    final current = now ?? DateTime.now();
    final safeTitle =
        title.trim().isNotEmpty ? title.trim() : 'FocusPath Focus Session';
    final safeDuration = durationMinutes.clamp(5, 360);

    final parsedDate =
        (dateStr != null && dateStr.trim().isNotEmpty)
            ? DateTime.tryParse(dateStr.trim())
            : null;
    final targetDate = parsedDate ?? current;

    int? hour;
    int? minute;
    final cleanTime = (timeStr ?? '').trim();
    if (cleanTime.contains(':')) {
      final parts = cleanTime.split(':');
      final parsedHour = int.tryParse(parts[0]);
      final parsedMinute = int.tryParse(parts[1]);
      if (parsedHour != null &&
          parsedHour >= 0 &&
          parsedHour <= 23 &&
          parsedMinute != null &&
          parsedMinute >= 0 &&
          parsedMinute <= 59) {
        hour = parsedHour;
        minute = parsedMinute;
      }
    }

    DateTime startDate;
    if (hour != null && minute != null) {
      startDate = DateTime(
        targetDate.year,
        targetDate.month,
        targetDate.day,
        hour,
        minute,
      );
    } else if (parsedDate != null &&
        (parsedDate.year != current.year ||
            parsedDate.month != current.month ||
            parsedDate.day != current.day)) {
      startDate = DateTime(
        targetDate.year,
        targetDate.month,
        targetDate.day,
        9,
        0,
      );
    } else {
      // Round up to the next 15-minute boundary for today's unscheduled items.
      final nextQuarterOffset = 15 - (current.minute % 15);
      final base = DateTime(
        current.year,
        current.month,
        current.day,
        current.hour,
        current.minute,
      );
      startDate = base.add(Duration(minutes: nextQuarterOffset));
    }

    final endDate = startDate.add(Duration(minutes: safeDuration));

    final descParts = <String>[
      if (categoryLabel != null && categoryLabel.trim().isNotEmpty)
        'FocusPath · ${categoryLabel.trim()}'
      else
        'FocusPath Focus Block',
      if (notes != null && notes.trim().isNotEmpty) notes.trim(),
    ];

    return Event(
      title: safeTitle,
      description: descParts.join('\n'),
      startDate: startDate,
      endDate: endDate,
    );
  }

  Future<bool> exportEvent(Event event) async {
    try {
      return await _addEvent(event);
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> exportTodo(Map<String, dynamic> task, {DateTime? now}) {
    final title = (task['title'] ?? 'FocusPath Task').toString();
    final date = task['date']?.toString();
    final time = task['time']?.toString();
    final duration = int.tryParse('${task['duration'] ?? 25}') ?? 25;
    final notes = (task['notes'] ?? '').toString();
    final milestone = (task['milestoneTitle'] ?? '').toString().trim();
    final fullNotes = [
      if (milestone.isNotEmpty) 'Milestone: $milestone',
      if (notes.trim().isNotEmpty) notes.trim(),
    ].join('\n');

    final event = buildEvent(
      title: title,
      dateStr: date,
      timeStr: time,
      durationMinutes: duration,
      notes: fullNotes,
      categoryLabel: 'To-Do Task',
      now: now,
    );
    return exportEvent(event);
  }

  Future<bool> exportPractice(Map<String, dynamic> item, {DateTime? now}) {
    final title = (item['title'] ?? 'FocusPath Practice').toString();
    final date = item['date']?.toString();
    final time = item['time']?.toString();
    final duration = int.tryParse('${item['duration'] ?? 25}') ?? 25;
    final plan = (item['plan'] ?? '').toString().trim();
    final cadence = (item['cadence'] ?? 'daily').toString().trim();
    final fullNotes = [
      if (cadence.isNotEmpty) 'Cadence: $cadence',
      if (plan.isNotEmpty) plan,
    ].join('\n');

    final event = buildEvent(
      title: title,
      dateStr: date,
      timeStr: time,
      durationMinutes: duration,
      notes: fullNotes,
      categoryLabel: 'Practice Session',
      now: now,
    );
    return exportEvent(event);
  }

  Future<bool> exportDailyTask({
    required String title,
    required int durationMinutes,
    String? notes,
    DateTime? now,
  }) {
    final event = buildEvent(
      title: title,
      durationMinutes: durationMinutes,
      notes: notes,
      categoryLabel: 'Daily Plan',
      now: now,
    );
    return exportEvent(event);
  }
}
