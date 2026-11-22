// Takes the README screenshots on a simulator, using fictional demo data.
//
//   flutter drive \
//     --driver=test_driver/integration_test.dart \
//     --target=integration_test/screenshots_test.dart -d <simulator-id>
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task_manager/main.dart';
import 'package:task_manager/notifications/notification_service.dart';
import 'package:task_manager/routes/pages.dart';
import 'package:task_manager/utils/constants.dart';

Map<String, Object?> _task(
  String id,
  String title,
  String description, {
  required DateTime start,
  required DateTime stop,
  bool completed = false,
  String priority = 'medium',
  List<Map<String, Object?>> subtasks = const [],
  List<String> categories = const [],
  String recurrence = 'none',
}) =>
    {
      'id': id,
      'title': title,
      'description': description,
      'completed': completed,
      'startDateTime': start.toIso8601String(),
      'stopDateTime': stop.toIso8601String(),
      'priority': priority,
      'subtasks': subtasks,
      'categoryIds': categories,
      'reminder': false,
      'reminderAt': null,
      'recurrence': recurrence,
    };

Map<String, Object?> _sub(String id, String title, bool done) =>
    {'id': id, 'title': title, 'completed': done};

DateTime _at(int dayOffset, int hour, [int minute = 0]) {
  final DateTime n = DateTime.now();
  return DateTime(n.year, n.month, n.day + dayOffset, hour, minute);
}

Future<SharedPreferences> _seed({required ThemeMode theme}) async {
  SharedPreferences.setMockInitialValues({});
  final SharedPreferences prefs = await SharedPreferences.getInstance();
  await prefs.clear();

  final categories = [
    {'id': 'work', 'name': 'Work'},
    {'id': 'study', 'name': 'Study'},
    {'id': 'home', 'name': 'Home'},
    {'id': 'health', 'name': 'Health'},
  ];
  final tasks = [
    _task('1', 'Prepare sprint review slides', 'Summarise the demo and metrics.',
        start: _at(0, 9), stop: _at(0, 11), priority: 'high', categories: ['work'],
        subtasks: [
          _sub('1a', 'Collect metrics', true),
          _sub('1b', 'Draft outline', true),
          _sub('1c', 'Add screenshots', false),
        ]),
    _task('2', 'Study for algorithms quiz', 'Graphs and dynamic programming.',
        start: _at(0, 14), stop: _at(0, 16), priority: 'high', categories: ['study'],
        subtasks: [_sub('2a', 'Review BFS/DFS', true), _sub('2b', 'Practice DP', false)]),
    _task('3', 'Grocery shopping', 'Vegetables, rice and eggs.',
        start: _at(1, 17), stop: _at(1, 18), priority: 'low', categories: ['home']),
    _task('4', 'Morning run', '5 km, easy pace.',
        start: _at(1, 6), stop: _at(1, 7), categories: ['health'], recurrence: 'daily'),
    _task('5', 'Pay electricity bill', 'Due at the end of the week.',
        start: _at(3, 9), stop: _at(3, 10), priority: 'medium', categories: ['home']),
    _task('6', 'Review pull requests', 'Two open PRs waiting.',
        start: _at(2, 10), stop: _at(2, 11), categories: ['work'], recurrence: 'weekly'),
    _task('7', 'Book dentist appointment', 'Call the clinic.',
        start: _at(-2, 9), stop: _at(-2, 10), priority: 'medium', categories: ['health']),
    _task('8', 'Clean the workspace', 'Desk and cables.',
        start: _at(-1, 18), stop: _at(-1, 19), completed: true, priority: 'low', categories: ['home']),
    _task('9', 'Submit weekly report', 'Send to the team lead.',
        start: _at(-3, 15), stop: _at(-3, 16), completed: true, categories: ['work']),
    _task('10', 'Read a chapter', 'Clean Architecture, chapter 4.',
        start: _at(-4, 20), stop: _at(-4, 21), completed: true, categories: ['study']),
  ];

  await prefs.setStringList(Constants.categoryKey, categories.map(jsonEncode).toList());
  await prefs.setStringList(Constants.taskKey, tasks.map(jsonEncode).toList());
  await prefs.setInt(Constants.themeKey, theme.index);
  return prefs;
}

void main() {
  final IntegrationTestWidgetsFlutterBinding binding =
      IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> boot(WidgetTester tester, ThemeMode theme) async {
    final SharedPreferences prefs = await _seed(theme: theme);
    final NotificationService notifications = NotificationService();
    await tester.pumpWidget(MyApp(preferences: prefs, notificationService: notifications));
    await tester.pump(const Duration(seconds: 4)); // splash
    await tester.pumpAndSettle();
  }

  Future<void> shot(WidgetTester tester, String name) async {
    await tester.pumpAndSettle(const Duration(milliseconds: 300));
    await tester.pump(const Duration(seconds: 1)); // let list animations finish
    await binding.takeScreenshot(name);
  }

  Future<void> open(WidgetTester tester, String route) async {
    final NavigatorState nav = tester.state<NavigatorState>(find.byType(Navigator).first);
    nav.pushNamed(route);
    await tester.pumpAndSettle();
  }

  testWidgets('light theme screens', (tester) async {
    await boot(tester, ThemeMode.light);
    await shot(tester, 'tasks-light');
    await open(tester, Pages.analytics);
    await shot(tester, 'analytics-light');
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pumpAndSettle();
    await open(tester, Pages.calendar);
    await shot(tester, 'calendar-light');
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pumpAndSettle();
    await open(tester, Pages.createNewTask);
    await shot(tester, 'new-task-light');
  });

  testWidgets('dark theme screens', (tester) async {
    await boot(tester, ThemeMode.dark);
    await shot(tester, 'tasks-dark');
    await open(tester, Pages.analytics);
    await shot(tester, 'analytics-dark');
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('AI Quick Add'));
    await tester.pumpAndSettle();
    await shot(tester, 'ai-quick-add-dark');
  });
}
