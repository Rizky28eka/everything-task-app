import 'package:task_manager/ai/gemini_exception.dart';
import 'package:task_manager/tasks/data/local/model/category_model.dart';
import 'package:task_manager/tasks/data/local/model/sub_task_model.dart';
import 'package:task_manager/tasks/data/local/model/task_model.dart';
import 'package:task_manager/tasks/data/local/model/task_priority.dart';
import 'package:task_manager/tasks/data/local/model/task_recurrence.dart';

/// A task proposed by Gemini from a free-form sentence.
///
/// Everything coming from the model is treated as untrusted input: it is
/// trimmed, length-limited and falls back to a safe default when malformed.
class AiTaskDraft {
  static const int maxTitleLength = 80;
  static const int maxSubtasks = 8;
  static const int defaultReminderHour = 9;

  final String title;
  final String description;
  final TaskPriority priority;
  final DateTime startDate;
  final DateTime endDate;
  final TaskRecurrence recurrence;
  final bool reminder;
  final int reminderHour;
  final int reminderMinute;
  final List<String> subtasks;
  final List<String> categoryNames;

  const AiTaskDraft({
    required this.title,
    required this.description,
    required this.priority,
    required this.startDate,
    required this.endDate,
    required this.recurrence,
    required this.reminder,
    required this.reminderHour,
    required this.reminderMinute,
    required this.subtasks,
    required this.categoryNames,
  });

  factory AiTaskDraft.fromJson(Map<String, dynamic> json, {required DateTime now}) {
    final String title = _clean(json['title'], maxTitleLength);
    if (title.isEmpty) {
      throw const GeminiException(
        'Gemini could not find a task in that text. Try rephrasing it.',
      );
    }
    final String description = _clean(json['description'], 300);

    final DateTime today = DateTime(now.year, now.month, now.day);
    final DateTime start = _parseDate(json['startDate']) ?? today;
    DateTime end = _parseDate(json['endDate']) ?? start;
    if (end.isBefore(start)) end = start;

    final bool reminder = json['reminder'] == true;
    final ({int hour, int minute}) time = _parseTime(json['reminderTime']);

    return AiTaskDraft(
      title: title,
      description: description.isEmpty ? title : description,
      priority: TaskPriority.values.firstWhere(
        (p) => p.name == json['priority'],
        orElse: () => TaskPriority.medium,
      ),
      startDate: start,
      endDate: end,
      recurrence: TaskRecurrence.fromName(json['recurrence'] as String?),
      reminder: reminder,
      reminderHour: time.hour,
      reminderMinute: time.minute,
      subtasks: cleanList(json['subtasks'], maxItems: maxSubtasks),
      categoryNames: cleanList(json['categories'], maxItems: 10),
    );
  }

  /// Trims, de-duplicates and caps a list of strings from the model.
  static List<String> cleanList(dynamic value, {required int maxItems}) {
    if (value is! List) return const [];
    final List<String> result = [];
    for (final dynamic item in value) {
      final String text = _clean(item, 80);
      if (text.isNotEmpty && !result.contains(text)) result.add(text);
      if (result.length >= maxItems) break;
    }
    return result;
  }

  static String _clean(dynamic value, int maxLength) {
    if (value is! String) return '';
    final String collapsed = value.replaceAll(RegExp(r'\s+'), ' ').trim();
    return collapsed.length <= maxLength
        ? collapsed
        : collapsed.substring(0, maxLength).trimRight();
  }

  static DateTime? _parseDate(dynamic value) {
    if (value is! String) return null;
    final RegExpMatch? match =
        RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(value.trim());
    if (match == null) return null;
    final int year = int.parse(match.group(1)!);
    final int month = int.parse(match.group(2)!);
    final int day = int.parse(match.group(3)!);
    final DateTime parsed = DateTime(year, month, day);
    // DateTime silently rolls 2026-02-31 over to March; reject that.
    if (parsed.month != month || parsed.day != day) return null;
    return parsed;
  }

  static ({int hour, int minute}) _parseTime(dynamic value) {
    if (value is String) {
      final RegExpMatch? match =
          RegExp(r'^(\d{1,2}):(\d{2})').firstMatch(value.trim());
      if (match != null) {
        final int hour = int.parse(match.group(1)!);
        final int minute = int.parse(match.group(2)!);
        if (hour < 24 && minute < 60) return (hour: hour, minute: minute);
      }
    }
    return (hour: defaultReminderHour, minute: 0);
  }

  /// Converts the draft into a task. Category names that do not match an
  /// existing category (case-insensitive) are ignored rather than created.
  TaskModel toTaskModel({List<CategoryModel> categories = const []}) {
    final int stamp = DateTime.now().microsecondsSinceEpoch;
    final Set<String> wanted = categoryNames.map((n) => n.toLowerCase()).toSet();

    return TaskModel(
      id: stamp.toString(),
      title: title,
      description: description,
      startDateTime: startDate,
      stopDateTime: endDate,
      priority: priority,
      recurrence: recurrence,
      reminder: reminder,
      reminderAt: reminder
          ? DateTime(startDate.year, startDate.month, startDate.day,
              reminderHour, reminderMinute)
          : null,
      subtasks: [
        for (int i = 0; i < subtasks.length; i++)
          SubTaskModel(id: '${stamp}_$i', title: subtasks[i]),
      ],
      categoryIds: categories
          .where((c) => wanted.contains(c.name.toLowerCase()))
          .map((c) => c.id)
          .toList(),
    );
  }
}
