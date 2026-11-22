import 'dart:math' as math;

/// How often a task repeats once it has been completed.
enum TaskRecurrence {
  none,
  daily,
  weekly,
  monthly;

  String get label {
    switch (this) {
      case TaskRecurrence.none:
        return 'Does not repeat';
      case TaskRecurrence.daily:
        return 'Daily';
      case TaskRecurrence.weekly:
        return 'Weekly';
      case TaskRecurrence.monthly:
        return 'Monthly';
    }
  }

  static TaskRecurrence fromName(String? name) {
    return TaskRecurrence.values.firstWhere(
      (e) => e.name == name,
      orElse: () => TaskRecurrence.none,
    );
  }

  /// Returns [date] moved forward by one recurrence step.
  ///
  /// Monthly steps clamp to the last day of the target month
  /// (31 Jan -> 28/29 Feb).
  DateTime addTo(DateTime date) {
    switch (this) {
      case TaskRecurrence.none:
        return date;
      case TaskRecurrence.daily:
        return DateTime(date.year, date.month, date.day + 1, date.hour,
            date.minute, date.second);
      case TaskRecurrence.weekly:
        return DateTime(date.year, date.month, date.day + 7, date.hour,
            date.minute, date.second);
      case TaskRecurrence.monthly:
        final int month = date.month == 12 ? 1 : date.month + 1;
        final int year = date.month == 12 ? date.year + 1 : date.year;
        final int lastDay = DateTime(year, month + 1, 0).day;
        return DateTime(year, month, math.min(date.day, lastDay), date.hour,
            date.minute, date.second);
    }
  }
}
