import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task_manager/notifications/notification_service.dart';
import 'package:task_manager/tasks/data/local/data_sources/tasks_data_provider.dart';
import 'package:task_manager/tasks/data/local/model/category_model.dart';
import 'package:task_manager/tasks/data/local/model/task_model.dart';
import 'package:task_manager/tasks/data/local/model/task_recurrence.dart';
import 'package:task_manager/tasks/data/repository/task_repository.dart';

class FakeNotificationService extends NotificationService {
  final List<String> scheduled = [];
  final List<String> cancelled = [];

  @override
  Future<void> init() async {}

  @override
  Future<void> scheduleNotification(TaskModel task) async =>
      scheduled.add(task.id);

  @override
  Future<void> cancelNotification(TaskModel task) async =>
      cancelled.add(task.id);
}

class ThrowingNotificationService extends FakeNotificationService {
  @override
  Future<void> scheduleNotification(TaskModel task) async =>
      throw StateError('exact alarms denied');
}

TaskModel _task(
  String id, {
  TaskRecurrence recurrence = TaskRecurrence.none,
  bool reminder = false,
  String title = 'Task',
}) {
  final today = DateTime.now();
  final day = DateTime(today.year, today.month, today.day);
  return TaskModel(
    id: id,
    title: title,
    description: 'desc',
    startDateTime: day,
    stopDateTime: day,
    recurrence: recurrence,
    reminder: reminder,
  );
}

Future<TaskRepository> _repo(
  FakeNotificationService notifications, {
  Map<String, Object> initial = const {},
}) async {
  SharedPreferences.setMockInitialValues(initial);
  final prefs = await SharedPreferences.getInstance();
  return TaskRepository(
    taskDataProvider: TaskDataProvider(prefs),
    notificationService: notifications,
  );
}

void main() {
  late FakeNotificationService notifications;
  late TaskRepository repo;

  setUp(() async {
    notifications = FakeNotificationService();
    repo = await _repo(notifications);
  });

  group('recurring tasks', () {
    test('completing a daily task queues tomorrow\'s copy', () async {
      final task = _task('a', recurrence: TaskRecurrence.daily);
      await repo.createNewTask(task);

      final tasks = await repo.updateTask(task.copyWith(completed: true));

      expect(tasks, hasLength(2));
      final next = tasks.firstWhere((t) => !t.completed);
      expect(next.id, isNot('a'));
      expect(next.startDateTime,
          TaskRecurrence.daily.addTo(task.startDateTime!));
      // pending tasks are listed before completed ones
      expect(tasks.first.completed, isFalse);
    });

    test('completing a normal task does not create anything', () async {
      final task = _task('a');
      await repo.createNewTask(task);
      final tasks = await repo.updateTask(task.copyWith(completed: true));
      expect(tasks, hasLength(1));
    });

    test('editing a task that is already completed does not spawn copies',
        () async {
      final task = _task('a', recurrence: TaskRecurrence.daily);
      await repo.createNewTask(task);
      await repo.updateTask(task.copyWith(completed: true));
      final tasks =
          await repo.updateTask(task.copyWith(completed: true, title: 'Renamed'));
      expect(tasks, hasLength(2));
    });

    test('un-completing and re-completing does not duplicate the next copy',
        () async {
      final task = _task('a', recurrence: TaskRecurrence.daily);
      await repo.createNewTask(task);
      await repo.updateTask(task.copyWith(completed: true));
      await repo.updateTask(task.copyWith(completed: false));
      final tasks = await repo.updateTask(task.copyWith(completed: true));
      expect(tasks, hasLength(2));
    });
  });

  group('reminders', () {
    test('keep their reminder through completion, then stop firing', () async {
      final task = _task('a', reminder: true);
      await repo.createNewTask(task);
      expect(notifications.scheduled, ['a']);

      await repo.updateTask(task.copyWith(completed: true));
      // cancelled on update and NOT rescheduled for a finished task
      expect(notifications.cancelled, contains('a'));
      expect(notifications.scheduled, ['a']);
    });

    test('a notification failure never stops the task being saved', () async {
      final repo = await _repo(ThrowingNotificationService());
      await repo.createNewTask(_task('a', reminder: true));
      expect(await repo.getTasks(), hasLength(1));
    });
  });

  group('delete', () {
    test('removes by id even for a different instance', () async {
      await repo.createNewTask(_task('a'));
      final cancelledBefore = notifications.cancelled.length;

      final tasks = await repo.deleteTask(_task('a'));

      expect(tasks, isEmpty);
      expect(notifications.cancelled.length, cancelledBefore + 1);
      expect(notifications.cancelled.last, 'a');
    });
  });

  group('backup', () {
    test('export then import into an empty app restores everything',
        () async {
      await repo.createCategory(CategoryModel(id: 'c1', name: 'Work'));
      await repo.createNewTask(
          _task('a', recurrence: TaskRecurrence.weekly, reminder: true));
      final backup = await repo.exportBackup();

      final fresh = await _repo(FakeNotificationService());
      final result = await fresh.importBackup(backup);

      expect(result.tasksAdded, 1);
      expect(result.categoriesAdded, 1);
      final restored = (await fresh.getTasks()).single;
      expect(restored.recurrence, TaskRecurrence.weekly);
      expect(restored.reminder, isTrue);
      expect((await fresh.getCategories()).single.name, 'Work');
    });

    test('importing twice never duplicates or overwrites', () async {
      await repo.createNewTask(_task('a', title: 'Original'));
      final backup = await repo.exportBackup();

      // change the live task, then import the old backup over it
      await repo.updateTask(_task('a', title: 'Edited later'));
      final result = await repo.importBackup(backup);

      expect(result.tasksAdded, 0);
      expect((await repo.getTasks()).single.title, 'Edited later');
    });

    test('rejects text that is not a backup, with a readable message',
        () async {
      expect(
        () => repo.importBackup('hello'),
        throwsA(isA<FormatException>()
            .having((e) => e.message, 'message', contains('not valid JSON'))),
      );
      expect(
        () => repo.importBackup('{"foo": 1}'),
        throwsA(isA<FormatException>()
            .having((e) => e.message, 'message', contains('not a Task Manager'))),
      );
      expect(
        () => repo.importBackup('{"tasks": [42]}'),
        throwsA(isA<FormatException>()
            .having((e) => e.message, 'message', contains('malformed'))),
      );
      expect(await repo.getTasks(), isEmpty);
    });
  });
}
