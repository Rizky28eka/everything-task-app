import 'package:task_manager/tasks/data/local/model/sub_task_model.dart';
import 'package:task_manager/tasks/data/local/model/task_priority.dart';
import 'package:task_manager/tasks/data/local/model/task_recurrence.dart';

const Object _unset = Object();

class TaskModel {
  String id;
  String title;
  String description;
  DateTime? startDateTime;
  DateTime? stopDateTime;
  bool completed;
  TaskPriority priority;
  List<SubTaskModel> subtasks;
  List<String> categoryIds;
  bool reminder;

  /// Exact moment the reminder should fire. When null (tasks saved before this
  /// field existed) the notification service falls back to 10 minutes before
  /// [startDateTime].
  DateTime? reminderAt;

  TaskRecurrence recurrence;

  TaskModel({
    required this.id,
    required this.title,
    required this.description,
    required this.startDateTime,
    required this.stopDateTime,
    this.completed = false,
    this.priority = TaskPriority.medium,
    this.subtasks = const [],
    this.categoryIds = const [],
    this.reminder = false,
    this.reminderAt,
    this.recurrence = TaskRecurrence.none,
  });

  /// True when the task is not done and its last day has already passed.
  bool isOverdue({DateTime? now}) {
    if (completed || stopDateTime == null) return false;
    final DateTime endOfStopDay = DateTime(
      stopDateTime!.year,
      stopDateTime!.month,
      stopDateTime!.day + 1,
    );
    return !(now ?? DateTime.now()).isBefore(endOfStopDay);
  }

  double get subtaskProgress {
    if (subtasks.isEmpty) return 0;
    return subtasks.where((s) => s.completed).length / subtasks.length;
  }

  TaskModel copyWith({
    String? id,
    String? title,
    String? description,
    DateTime? startDateTime,
    DateTime? stopDateTime,
    bool? completed,
    TaskPriority? priority,
    List<SubTaskModel>? subtasks,
    List<String>? categoryIds,
    bool? reminder,
    Object? reminderAt = _unset,
    TaskRecurrence? recurrence,
  }) {
    return TaskModel(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      startDateTime: startDateTime ?? this.startDateTime,
      stopDateTime: stopDateTime ?? this.stopDateTime,
      completed: completed ?? this.completed,
      priority: priority ?? this.priority,
      subtasks: subtasks ?? this.subtasks,
      categoryIds: categoryIds ?? this.categoryIds,
      reminder: reminder ?? this.reminder,
      reminderAt:
          identical(reminderAt, _unset) ? this.reminderAt : reminderAt as DateTime?,
      recurrence: recurrence ?? this.recurrence,
    );
  }

  /// Builds the next occurrence of a recurring task, or null when the task
  /// does not repeat.
  ///
  /// The dates are advanced at least once, and keep advancing until the new
  /// stop date is no longer in the past, so completing a very late task does
  /// not spawn an instantly overdue copy.
  TaskModel? nextOccurrence({DateTime? now}) {
    if (recurrence == TaskRecurrence.none ||
        startDateTime == null ||
        stopDateTime == null) {
      return null;
    }
    final DateTime reference = now ?? DateTime.now();
    final DateTime today =
        DateTime(reference.year, reference.month, reference.day);

    DateTime start = recurrence.addTo(startDateTime!);
    DateTime stop = recurrence.addTo(stopDateTime!);
    DateTime? remindAt = reminderAt == null ? null : recurrence.addTo(reminderAt!);

    int guard = 0;
    while (stop.isBefore(today) && guard++ < 1000) {
      start = recurrence.addTo(start);
      stop = recurrence.addTo(stop);
      if (remindAt != null) remindAt = recurrence.addTo(remindAt);
    }

    return TaskModel(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      title: title,
      description: description,
      startDateTime: start,
      stopDateTime: stop,
      completed: false,
      priority: priority,
      subtasks: subtasks
          .map((s) => SubTaskModel(
                id: '${DateTime.now().microsecondsSinceEpoch}_${s.id}',
                title: s.title,
              ))
          .toList(),
      categoryIds: List<String>.from(categoryIds),
      reminder: reminder,
      reminderAt: remindAt,
      recurrence: recurrence,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'completed': completed,
      'startDateTime': startDateTime?.toIso8601String(),
      'stopDateTime': stopDateTime?.toIso8601String(),
      'priority': priority.name,
      'subtasks': subtasks.map((subtask) => subtask.toJson()).toList(),
      'categoryIds': categoryIds,
      'reminder': reminder,
      'reminderAt': reminderAt?.toIso8601String(),
      'recurrence': recurrence.name,
    };
  }

  factory TaskModel.fromJson(Map<String, dynamic> json) {
    DateTime? parseDate(dynamic value) =>
        value is String ? DateTime.tryParse(value) : null;

    return TaskModel(
      id: json['id'].toString(),
      title: json['title'] ?? '',
      description: json['description'] ?? '',
      completed: json['completed'] ?? false,
      startDateTime: parseDate(json['startDateTime']),
      stopDateTime: parseDate(json['stopDateTime']),
      priority: TaskPriority.values.firstWhere(
        (e) => e.name == json['priority'],
        orElse: () => TaskPriority.medium,
      ),
      subtasks: (json['subtasks'] as List<dynamic>? ?? [])
          .map((subtaskJson) => SubTaskModel.fromJson(subtaskJson))
          .toList(),
      categoryIds: (json['categoryIds'] as List<dynamic>? ?? []).cast<String>(),
      reminder: json['reminder'] ?? false,
      reminderAt: parseDate(json['reminderAt']),
      recurrence: TaskRecurrence.fromName(json['recurrence']),
    );
  }

  @override
  String toString() {
    return 'TaskModel{id: $id, title: $title, description: $description, '
        'startDateTime: $startDateTime, stopDateTime: $stopDateTime, '
        'completed: $completed, priority: $priority, subtasks: $subtasks, '
        'categoryIds: $categoryIds, reminder: $reminder, '
        'reminderAt: $reminderAt, recurrence: $recurrence}';
  }
}
