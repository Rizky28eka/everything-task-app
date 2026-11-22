import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:task_manager/tasks/data/local/model/task_model.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

class NotificationService {
  final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
      FlutterLocalNotificationsPlugin();

  /// Legacy default: tasks saved before `reminderAt` existed are reminded this
  /// long before they start.
  static const Duration legacyLeadTime = Duration(minutes: 10);

  /// Stable 31-bit notification id derived from the task id (FNV-1a).
  ///
  /// The previous implementation used the first 9 digits of the task id, which
  /// is a millisecond timestamp, so every task created within ~2.7 hours shared
  /// the same notification id and silently overwrote each other's reminder.
  static int notificationIdFor(String taskId) {
    int hash = 0x811c9dc5;
    for (final int unit in taskId.codeUnits) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0xFFFFFFFF;
    }
    return hash & 0x7FFFFFFF;
  }

  /// The moment [task]'s reminder should fire, or null if it has no usable one.
  static DateTime? reminderTimeFor(TaskModel task) {
    return task.reminderAt ??
        task.startDateTime?.subtract(legacyLeadTime);
  }

  Future<void> init() async {
    const AndroidInitializationSettings initializationSettingsAndroid =
        AndroidInitializationSettings('@mipmap/ic_launcher');

    const DarwinInitializationSettings initializationSettingsIOS =
        DarwinInitializationSettings();

    const InitializationSettings initializationSettings = InitializationSettings(
      android: initializationSettingsAndroid,
      iOS: initializationSettingsIOS,
    );

    await flutterLocalNotificationsPlugin.initialize(initializationSettings);

    await flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();

    await flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin>()
        ?.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        );

    tz.initializeTimeZones();
  }

  Future<void> scheduleNotification(TaskModel task) async {
    if (task.completed) return;
    final DateTime? when = reminderTimeFor(task);
    // Scheduling a moment in the past throws on Android, so skip it.
    if (when == null || !when.isAfter(DateTime.now())) {
      return;
    }

    final tz.TZDateTime scheduledDate = tz.TZDateTime.from(when, tz.local);

    const NotificationDetails details = NotificationDetails(
      android: AndroidNotificationDetails(
        'task_channel',
        'Task Reminders',
        channelDescription: 'Channel for task reminders',
        importance: Importance.max,
        priority: Priority.high,
        showWhen: false,
      ),
      iOS: DarwinNotificationDetails(),
    );

    final String body = task.reminderAt != null
        ? 'Time to work on this task.'
        : 'Your task is starting in ${legacyLeadTime.inMinutes} minutes.';

    Future<void> schedule(AndroidScheduleMode mode) {
      return flutterLocalNotificationsPlugin.zonedSchedule(
        notificationIdFor(task.id),
        task.title,
        body,
        scheduledDate,
        details,
        androidScheduleMode: mode,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
      );
    }

    try {
      await schedule(AndroidScheduleMode.exactAllowWhileIdle);
    } on PlatformException {
      // Exact alarms can be denied by the user on Android 12+; an inexact
      // alarm is still far better than no reminder at all.
      await schedule(AndroidScheduleMode.inexactAllowWhileIdle);
    }
  }

  Future<void> cancelNotification(TaskModel task) async {
    await flutterLocalNotificationsPlugin.cancel(notificationIdFor(task.id));
  }
}
