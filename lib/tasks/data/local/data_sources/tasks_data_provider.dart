import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task_manager/tasks/data/local/model/category_model.dart';
import 'package:task_manager/tasks/data/local/model/task_model.dart';
import 'package:task_manager/tasks/data/local/model/task_priority.dart';
import 'package:task_manager/utils/exception_handler.dart';

import '../../../../utils/constants.dart';

class TaskDataProvider {
  List<TaskModel> tasks = [];
  List<CategoryModel> categories = [];
  SharedPreferences? prefs;

  TaskDataProvider(this.prefs);

  Future<void> _persistTasks() async {
    final List<String> taskJsonList =
        tasks.map((task) => json.encode(task.toJson())).toList();
    await prefs!.setStringList(Constants.taskKey, taskJsonList);
  }

  Future<void> _persistCategories() async {
    final List<String> categoryJsonList =
        categories.map((cat) => json.encode(cat.toJson())).toList();
    await prefs!.setStringList(Constants.categoryKey, categoryJsonList);
  }

  /// Pending tasks first; stable otherwise.
  void _sortPendingFirst() {
    tasks.sort((a, b) {
      if (a.completed == b.completed) return 0;
      return a.completed ? 1 : -1;
    });
  }

  Future<List<TaskModel>> getTasks() async {
    try {
      final List<String>? savedTasks = prefs!.getStringList(Constants.taskKey);
      if (savedTasks != null) {
        tasks = savedTasks
            .map((taskJson) => TaskModel.fromJson(json.decode(taskJson)))
            .toList();
        _sortPendingFirst();
      }
      return tasks;
    } catch (e) {
      throw Exception(handleException(e));
    }
  }

  Future<List<TaskModel>> sortTasks(int sortOption) async {
    final DateTime fallback = DateTime.fromMillisecondsSinceEpoch(0);
    switch (sortOption) {
      case 0:
        // Sort by start date
        tasks.sort((a, b) => (a.startDateTime ?? fallback)
            .compareTo(b.startDateTime ?? fallback));
        break;
      case 1:
        // Completed tasks first
        tasks.sort((a, b) {
          if (a.completed == b.completed) return 0;
          return a.completed ? -1 : 1;
        });
        break;
      case 2:
        // Pending tasks first
        _sortPendingFirst();
        break;
      case 3:
        // Highest priority first
        tasks.sort((a, b) => b.priority.index.compareTo(a.priority.index));
        break;
    }
    return tasks;
  }

  Future<void> createTask(TaskModel taskModel) async {
    try {
      tasks.add(taskModel);
      await _persistTasks();
    } catch (exception) {
      throw Exception(handleException(exception));
    }
  }

  Future<List<TaskModel>> updateTask(TaskModel taskModel) async {
    try {
      final int index = tasks.indexWhere((e) => e.id == taskModel.id);
      if (index == -1) {
        throw StateError('Task not found');
      }
      tasks[index] = taskModel;
      _sortPendingFirst();
      await _persistTasks();
      return tasks;
    } catch (exception) {
      throw Exception(handleException(exception));
    }
  }

  Future<List<TaskModel>> deleteTask(TaskModel taskModel) async {
    try {
      tasks.removeWhere((e) => e.id == taskModel.id);
      await _persistTasks();
      return tasks;
    } catch (exception) {
      throw Exception(handleException(exception));
    }
  }

  /// Merges [incomingTasks] and [incomingCategories] into the stored data.
  /// Items whose id already exists are left untouched, so importing is never
  /// destructive. Returns the items that were actually added.
  Future<({List<TaskModel> tasks, List<CategoryModel> categories})> mergeData({
    required List<TaskModel> incomingTasks,
    required List<CategoryModel> incomingCategories,
  }) async {
    try {
      await getTasks();
      await getCategories();
      final Set<String> knownTaskIds = tasks.map((t) => t.id).toSet();
      final Set<String> knownCategoryIds = categories.map((c) => c.id).toSet();

      final addedTasks =
          incomingTasks.where((t) => knownTaskIds.add(t.id)).toList();
      final addedCategories =
          incomingCategories.where((c) => knownCategoryIds.add(c.id)).toList();

      tasks.addAll(addedTasks);
      categories.addAll(addedCategories);
      _sortPendingFirst();
      await _persistTasks();
      await _persistCategories();
      return (tasks: addedTasks, categories: addedCategories);
    } catch (exception) {
      throw Exception(handleException(exception));
    }
  }

  Future<List<TaskModel>> searchTasks(String keywords) async {
    var searchText = keywords.toLowerCase();
    return tasks.where((task) {
      final titleMatches = task.title.toLowerCase().contains(searchText);
      final descriptionMatches =
          task.description.toLowerCase().contains(searchText);
      return titleMatches || descriptionMatches;
    }).toList();
  }

  Future<List<CategoryModel>> getCategories() async {
    try {
      final List<String>? savedCategories =
          prefs!.getStringList(Constants.categoryKey);
      if (savedCategories != null) {
        categories = savedCategories
            .map((categoryJson) =>
                CategoryModel.fromJson(json.decode(categoryJson)))
            .toList();
      }
      return categories;
    } catch (e) {
      throw Exception(handleException(e));
    }
  }

  Future<void> createCategory(CategoryModel category) async {
    try {
      categories.add(category);
      await _persistCategories();
    } catch (exception) {
      throw Exception(handleException(exception));
    }
  }

  Future<List<CategoryModel>> updateCategory(CategoryModel category) async {
    try {
      final int index = categories.indexWhere((e) => e.id == category.id);
      if (index == -1) {
        throw StateError('Category not found');
      }
      categories[index] = category;
      await _persistCategories();
      return categories;
    } catch (exception) {
      throw Exception(handleException(exception));
    }
  }

  Future<List<CategoryModel>> deleteCategory(CategoryModel category) async {
    try {
      categories.removeWhere((e) => e.id == category.id);
      await _persistCategories();
      return categories;
    } catch (exception) {
      throw Exception(handleException(exception));
    }
  }

  Future<List<TaskModel>> filterTasks({
    TaskPriority? priority,
    String? categoryId,
  }) async {
    List<TaskModel> filteredTasks = await getTasks();
    if (priority != null) {
      filteredTasks =
          filteredTasks.where((task) => task.priority == priority).toList();
    }
    if (categoryId != null) {
      filteredTasks = filteredTasks
          .where((task) => task.categoryIds.contains(categoryId))
          .toList();
    }
    return filteredTasks;
  }
}
