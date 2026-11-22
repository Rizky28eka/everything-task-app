import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task_manager/ai/ai_config.dart';
import 'package:task_manager/ai/ai_quick_add_sheet.dart';
import 'package:task_manager/notifications/notification_service.dart';
import 'package:task_manager/tasks/data/local/data_sources/tasks_data_provider.dart';
import 'package:task_manager/tasks/data/local/model/category_model.dart';
import 'package:task_manager/tasks/data/local/model/task_model.dart';
import 'package:task_manager/tasks/data/local/model/task_priority.dart';
import 'package:task_manager/tasks/data/local/model/task_recurrence.dart';
import 'package:task_manager/tasks/data/repository/task_repository.dart';
import 'package:task_manager/tasks/presentation/bloc/tasks_bloc.dart';
import 'package:task_manager/tasks/presentation/widget/task_options_section.dart';

class _SilentNotifications extends NotificationService {
  @override
  Future<void> scheduleNotification(TaskModel task) async {}

  @override
  Future<void> cancelNotification(TaskModel task) async {}
}

http.Response _draftAnswer() => http.Response(
      json.encode({
        'candidates': [
          {
            'content': {
              'parts': [
                {
                  'text': json.encode({
                    'title': 'Pay rent',
                    'description': 'Pay the monthly rent',
                    'priority': 'high',
                    'startDate': '2026-12-01',
                    'endDate': '2026-12-01',
                    'recurrence': 'monthly',
                    'reminder': true,
                    'reminderTime': '08:30',
                    'subtasks': ['Open banking app'],
                    'categories': ['home'],
                  }),
                },
              ],
            },
          },
        ],
      }),
      200,
    );

Future<({TaskRepository repo, TasksBloc bloc, AiConfig config})> _setup({
  String? apiKey,
  http.Client? client,
}) async {
  SharedPreferences.setMockInitialValues({
    if (apiKey != null) 'gemini_api_key': apiKey,
  });
  final prefs = await SharedPreferences.getInstance();
  final repo = TaskRepository(
    taskDataProvider: TaskDataProvider(prefs),
    notificationService: _SilentNotifications(),
  );
  return (
    repo: repo,
    bloc: TasksBloc(repo),
    config: AiConfig(prefs, httpClient: client),
  );
}

Widget _host(AiConfig config, TasksBloc bloc) {
  return RepositoryProvider.value(
    value: config,
    child: BlocProvider.value(
      value: bloc,
      child: MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => showAiQuickAddSheet(
                  context,
                  categories: [CategoryModel(id: 'c1', name: 'Home')],
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('drafts a task from a sentence, previews it, then saves it',
      (tester) async {
    final s = await _setup(
      apiKey: 'k',
      client: MockClient((_) async => _draftAnswer()),
    );
    await tester.pumpWidget(_host(s.config, s.bloc));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'pay rent every month');
    await tester.tap(find.text('Create task draft'));
    await tester.pumpAndSettle();

    // preview shows what Gemini understood before anything is saved
    expect(find.text('Pay rent'), findsOneWidget);
    expect(find.text('Priority: high'), findsOneWidget);
    expect(find.text('Monthly'), findsOneWidget);
    expect(find.text('Open banking app'), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
    expect(s.repo.taskDataProvider.tasks, isEmpty);

    await tester.ensureVisible(find.text('Add task'));
    await tester.tap(find.text('Add task'));
    await tester.pumpAndSettle();

    final saved = s.repo.taskDataProvider.tasks.single;
    expect(saved.title, 'Pay rent');
    expect(saved.priority, TaskPriority.high);
    expect(saved.recurrence, TaskRecurrence.monthly);
    expect(saved.reminderAt, DateTime(2026, 12, 1, 8, 30));
    expect(saved.categoryIds, ['c1']);
    expect(saved.subtasks.single.title, 'Open banking app');
    // sheet closed
    expect(find.text('AI Quick Add'), findsNothing);
  });

  testWidgets('without an API key it points to Settings and cannot be run',
      (tester) async {
    final s = await _setup();
    await tester.pumpWidget(_host(s.config, s.bloc));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('Set up Gemini API key'), findsOneWidget);
    final button = tester.widget<FilledButton>(find.byType(FilledButton));
    expect(button.onPressed, isNull);
  });

  testWidgets('shows a readable error and saves nothing when Gemini fails',
      (tester) async {
    final s = await _setup(
      apiKey: 'bad',
      client: MockClient((_) async => http.Response(
            json.encode({
              'error': {'message': 'API key not valid.'},
            }),
            400,
          )),
    );
    await tester.pumpWidget(_host(s.config, s.bloc));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'anything');
    await tester.tap(find.text('Create task draft'));
    await tester.pumpAndSettle();

    expect(find.textContaining('API key is not valid'), findsOneWidget);
    expect(find.text('Add task'), findsNothing);
    expect(s.repo.taskDataProvider.tasks, isEmpty);
  });

  testWidgets('TaskOptionsSection only shows the time row when reminder is on',
      (tester) async {
    bool enabled = false;
    TaskRecurrence recurrence = TaskRecurrence.none;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: StatefulBuilder(
          builder: (context, setState) => TaskOptionsSection(
            recurrence: recurrence,
            onRecurrenceChanged: (v) => setState(() => recurrence = v),
            reminderEnabled: enabled,
            onReminderChanged: (v) => setState(() => enabled = v),
            reminderTime: const TimeOfDay(hour: 9, minute: 0),
            onReminderTimeChanged: (_) {},
          ),
        ),
      ),
    ));

    expect(find.text('Remind me at'), findsNothing);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(find.text('Remind me at'), findsOneWidget);
    expect(find.text('9:00 AM'), findsOneWidget);
  });
}
