import 'package:flutter_test/flutter_test.dart';
import 'package:task_manager/notifications/notification_service.dart';
import 'package:task_manager/tasks/data/local/model/sub_task_model.dart';
import 'package:task_manager/tasks/data/local/model/task_model.dart';
import 'package:task_manager/tasks/data/local/model/task_priority.dart';
import 'package:task_manager/tasks/data/local/model/task_recurrence.dart';

TaskModel _task({
  String id = '1',
  DateTime? start,
  DateTime? stop,
  TaskRecurrence recurrence = TaskRecurrence.none,
  bool completed = false,
  bool reminder = false,
  DateTime? reminderAt,
}) {
  return TaskModel(
    id: id,
    title: 'Pay rent',
    description: 'Monthly rent',
    startDateTime: start ?? DateTime(2026, 1, 31),
    stopDateTime: stop ?? DateTime(2026, 1, 31),
    recurrence: recurrence,
    completed: completed,
    reminder: reminder,
    reminderAt: reminderAt,
    subtasks: [SubTaskModel(id: 's1', title: 'Transfer', completed: true)],
  );
}

void main() {
  group('TaskModel JSON', () {
    test('round-trips every field', () {
      final original = _task(
        recurrence: TaskRecurrence.weekly,
        reminder: true,
        reminderAt: DateTime(2026, 1, 31, 9, 30),
      )..priority = TaskPriority.high;

      final copy = TaskModel.fromJson(original.toJson());

      expect(copy.id, original.id);
      expect(copy.recurrence, TaskRecurrence.weekly);
      expect(copy.reminder, isTrue);
      expect(copy.reminderAt, DateTime(2026, 1, 31, 9, 30));
      expect(copy.priority, TaskPriority.high);
      expect(copy.subtasks.single.completed, isTrue);
    });

    test('loads tasks saved before recurrence/reminderAt existed', () {
      final legacy = {
        'id': '1700000000000',
        'title': 'Old task',
        'description': 'saved by an older version',
        'completed': false,
        'startDateTime': '2026-01-01T00:00:00.000',
        'stopDateTime': '2026-01-02T00:00:00.000',
        'priority': 'low',
        'subtasks': [],
        'categoryIds': [],
        'reminder': true,
      };
      final task = TaskModel.fromJson(legacy);

      expect(task.recurrence, TaskRecurrence.none);
      expect(task.reminderAt, isNull);
      // legacy tasks keep the old "10 minutes before start" behaviour
      expect(
        NotificationService.reminderTimeFor(task),
        DateTime(2026, 1, 1).subtract(const Duration(minutes: 10)),
      );
    });

    test('does not crash on null dates or missing fields', () {
      final task = TaskModel.fromJson({
        'id': 5,
        'title': 'x',
        'startDateTime': null,
        'stopDateTime': null,
      });
      expect(task.startDateTime, isNull);
      expect(task.stopDateTime, isNull);
      expect(task.description, '');
      expect(task.completed, isFalse);
      expect(task.id, '5');
    });
  });

  group('copyWith', () {
    test('keeps reminder settings when only completion changes', () {
      final task = _task(
        reminder: true,
        recurrence: TaskRecurrence.daily,
        reminderAt: DateTime(2026, 1, 31, 9),
      );
      final done = task.copyWith(completed: true);

      expect(done.completed, isTrue);
      expect(done.reminder, isTrue);
      expect(done.recurrence, TaskRecurrence.daily);
      expect(done.reminderAt, DateTime(2026, 1, 31, 9));
    });

    test('can clear reminderAt explicitly', () {
      final task = _task(reminderAt: DateTime(2026, 1, 31, 9));
      expect(task.copyWith(reminderAt: null).reminderAt, isNull);
    });
  });

  group('isOverdue', () {
    test('is false on the last day and true the day after', () {
      final task = _task(stop: DateTime(2026, 3, 10));
      expect(task.isOverdue(now: DateTime(2026, 3, 10, 23, 59)), isFalse);
      expect(task.isOverdue(now: DateTime(2026, 3, 11)), isTrue);
    });

    test('completed tasks are never overdue', () {
      final task = _task(stop: DateTime(2020, 1, 1), completed: true);
      expect(task.isOverdue(now: DateTime(2026, 1, 1)), isFalse);
    });
  });

  group('nextOccurrence', () {
    final now = DateTime(2026, 1, 20);

    test('returns null when the task does not repeat', () {
      expect(_task().nextOccurrence(now: now), isNull);
    });

    test('daily moves one day and resets progress', () {
      final next = _task(
        start: DateTime(2026, 1, 20),
        stop: DateTime(2026, 1, 20),
        recurrence: TaskRecurrence.daily,
        completed: true,
      ).nextOccurrence(now: now)!;

      expect(next.startDateTime, DateTime(2026, 1, 21));
      expect(next.stopDateTime, DateTime(2026, 1, 21));
      expect(next.completed, isFalse);
      expect(next.subtasks.single.completed, isFalse);
      expect(next.id, isNot('1'));
    });

    test('weekly moves seven days and shifts the reminder with it', () {
      final next = _task(
        start: DateTime(2026, 1, 20),
        stop: DateTime(2026, 1, 22),
        recurrence: TaskRecurrence.weekly,
        reminder: true,
        reminderAt: DateTime(2026, 1, 20, 8, 15),
      ).nextOccurrence(now: now)!;

      expect(next.startDateTime, DateTime(2026, 1, 27));
      expect(next.stopDateTime, DateTime(2026, 1, 29));
      expect(next.reminderAt, DateTime(2026, 1, 27, 8, 15));
      expect(next.reminder, isTrue);
    });

    test('monthly clamps 31 Jan to the end of February', () {
      final next = _task(
        recurrence: TaskRecurrence.monthly,
      ).nextOccurrence(now: DateTime(2026, 1, 31))!;
      expect(next.startDateTime, DateTime(2026, 2, 28));
    });

    test('monthly rolls over the year', () {
      final next = _task(
        start: DateTime(2026, 12, 15),
        stop: DateTime(2026, 12, 15),
        recurrence: TaskRecurrence.monthly,
      ).nextOccurrence(now: DateTime(2026, 12, 15))!;
      expect(next.startDateTime, DateTime(2027, 1, 15));
    });

    test('a very late task does not spawn an already-overdue copy', () {
      final next = _task(
        start: DateTime(2026, 1, 1),
        stop: DateTime(2026, 1, 1),
        recurrence: TaskRecurrence.daily,
      ).nextOccurrence(now: DateTime(2026, 1, 20, 15))!;
      expect(next.stopDateTime, DateTime(2026, 1, 20));
    });
  });

  group('notification ids', () {
    test('differ for tasks created close together', () {
      // Old scheme: first 9 digits of the id -> these two collided.
      final a = NotificationService.notificationIdFor('1758600000001');
      final b = NotificationService.notificationIdFor('1758600005000');
      expect(a, isNot(b));
    });

    test('are stable and fit in 31 bits', () {
      final id = NotificationService.notificationIdFor('1758600000001');
      expect(id, NotificationService.notificationIdFor('1758600000001'));
      expect(id, inInclusiveRange(0, 0x7FFFFFFF));
    });
  });
}
