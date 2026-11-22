import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:task_manager/notifications/notification_service.dart';
import 'package:task_manager/tasks/data/local/data_sources/tasks_data_provider.dart';
import 'package:task_manager/tasks/data/local/model/category_model.dart';
import 'package:task_manager/tasks/data/local/model/task_model.dart';
import 'package:task_manager/tasks/data/local/model/task_priority.dart';

/// Result of [TaskRepository.importBackup].
class ImportResult {
  final int tasksAdded;
  final int categoriesAdded;

  const ImportResult({required this.tasksAdded, required this.categoriesAdded});
}

class TaskRepository {
  static const int backupVersion = 1;

  final TaskDataProvider taskDataProvider;
  final NotificationService notificationService;

  TaskRepository({
    required this.taskDataProvider,
    required this.notificationService,
  });

  /// Notifications are a convenience: a failure to (un)schedule one must never
  /// stop the task itself from being saved.
  Future<void> _tryNotify(Future<void> Function() action) async {
    try {
      await action();
    } catch (e) {
      debugPrint('Notification operation failed: $e');
    }
  }

  Future<void> _syncReminder(TaskModel task) async {
    await _tryNotify(() async {
      await notificationService.cancelNotification(task);
      if (task.reminder && !task.completed) {
        await notificationService.scheduleNotification(task);
      }
    });
  }

  Future<List<TaskModel>> getTasks() async {
    return await taskDataProvider.getTasks();
  }

  Future<void> createNewTask(TaskModel taskModel) async {
    await taskDataProvider.createTask(taskModel);
    await _syncReminder(taskModel);
  }

  Future<List<TaskModel>> updateTask(TaskModel taskModel) async {
    final TaskModel? previous = taskDataProvider.tasks
        .where((t) => t.id == taskModel.id)
        .firstOrNull;
    final bool justCompleted =
        previous != null && !previous.completed && taskModel.completed;

    await taskDataProvider.updateTask(taskModel);
    await _syncReminder(taskModel);

    if (justCompleted) {
      await _spawnNextOccurrence(taskModel);
    }
    return taskDataProvider.tasks;
  }

  /// When a recurring task is completed, queue up the next occurrence.
  Future<void> _spawnNextOccurrence(TaskModel completedTask) async {
    final TaskModel? next = completedTask.nextOccurrence();
    if (next == null) return;

    // Un-completing and re-completing a task must not create duplicates.
    final bool alreadyQueued = taskDataProvider.tasks.any((t) =>
        !t.completed &&
        t.title == next.title &&
        t.recurrence == next.recurrence &&
        t.startDateTime == next.startDateTime);
    if (alreadyQueued) return;

    await taskDataProvider.createTask(next);
    await taskDataProvider.sortTasks(2); // keep pending tasks on top
    await _syncReminder(next);
  }

  Future<List<TaskModel>> deleteTask(TaskModel taskModel) async {
    final tasks = await taskDataProvider.deleteTask(taskModel);
    await _tryNotify(() => notificationService.cancelNotification(taskModel));
    return tasks;
  }

  Future<List<TaskModel>> sortTasks(int sortOption) async {
    return await taskDataProvider.sortTasks(sortOption);
  }

  Future<List<TaskModel>> searchTasks(String search) async {
    return await taskDataProvider.searchTasks(search);
  }

  Future<List<CategoryModel>> getCategories() async {
    return await taskDataProvider.getCategories();
  }

  Future<void> createCategory(CategoryModel category) async {
    return await taskDataProvider.createCategory(category);
  }

  Future<List<CategoryModel>> updateCategory(CategoryModel category) async {
    return await taskDataProvider.updateCategory(category);
  }

  Future<List<CategoryModel>> deleteCategory(CategoryModel category) async {
    return await taskDataProvider.deleteCategory(category);
  }

  Future<List<TaskModel>> filterTasks({
    TaskPriority? priority,
    String? categoryId,
  }) async {
    return await taskDataProvider.filterTasks(
      priority: priority,
      categoryId: categoryId,
    );
  }

  // ---------------------------------------------------------------- backup

  /// Serialises every task and category to a JSON document.
  Future<String> exportBackup() async {
    final tasks = await taskDataProvider.getTasks();
    final categories = await taskDataProvider.getCategories();
    return const JsonEncoder.withIndent('  ').convert({
      'app': 'task_manager',
      'version': backupVersion,
      'exportedAt': DateTime.now().toIso8601String(),
      'tasks': tasks.map((t) => t.toJson()).toList(),
      'categories': categories.map((c) => c.toJson()).toList(),
    });
  }

  /// Merges a backup produced by [exportBackup] into the current data.
  ///
  /// Items that already exist (same id) are kept as they are, so importing
  /// can never overwrite or delete anything. Throws a [FormatException] with a
  /// readable message when [source] is not a valid backup.
  Future<ImportResult> importBackup(String source) async {
    final Object? decoded;
    try {
      decoded = json.decode(source);
    } on FormatException {
      throw const FormatException('That is not valid JSON.');
    }
    if (decoded is! Map<String, dynamic> || decoded['tasks'] is! List) {
      throw const FormatException('That is not a Task Manager backup.');
    }

    final List<TaskModel> tasks;
    final List<CategoryModel> categories;
    try {
      tasks = (decoded['tasks'] as List)
          .map((e) => TaskModel.fromJson(e as Map<String, dynamic>))
          .toList();
      categories = ((decoded['categories'] as List?) ?? const [])
          .map((e) => CategoryModel.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      throw const FormatException('The backup contains malformed entries.');
    }

    final added = await taskDataProvider.mergeData(
      incomingTasks: tasks,
      incomingCategories: categories,
    );
    for (final TaskModel task in added.tasks) {
      await _syncReminder(task);
    }
    return ImportResult(
      tasksAdded: added.tasks.length,
      categoriesAdded: added.categories.length,
    );
  }
}
