import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:task_manager/ai/ai_config.dart';
import 'package:task_manager/ai/ai_task_draft.dart';
import 'package:task_manager/ai/gemini_exception.dart';
import 'package:task_manager/ai/gemini_service.dart';
import 'package:task_manager/tasks/data/local/model/category_model.dart';
import 'package:task_manager/tasks/data/local/model/task_priority.dart';
import 'package:task_manager/tasks/data/local/model/task_recurrence.dart';

/// Wraps a model answer the way the Gemini REST API does.
http.Response _answer(Object modelJson) => http.Response(
      json.encode({
        'candidates': [
          {
            'content': {
              'parts': [
                {'text': json.encode(modelJson)},
              ],
            },
          },
        ],
      }),
      200,
    );

GeminiService _service(MockClient client, {String model = 'test-model'}) =>
    GeminiService(apiKey: 'SECRET-KEY', model: model, client: client);

final DateTime _now = DateTime(2026, 11, 21, 10); // a Saturday

void main() {
  group('request', () {
    test('sends the key in a header, never in the URL, and asks for JSON',
        () async {
      late http.Request seen;
      final service = _service(MockClient((request) async {
        seen = request;
        return _answer({'subtasks': ['Book venue']});
      }));

      await service.suggestSubtasks(title: 'Plan party');

      expect(seen.url.toString(), isNot(contains('SECRET-KEY')));
      expect(seen.url.query, isEmpty);
      expect(seen.url.path, endsWith('/test-model:generateContent'));
      expect(seen.headers['x-goog-api-key'], 'SECRET-KEY');

      final body = json.decode(seen.body) as Map<String, dynamic>;
      final config = body['generationConfig'] as Map<String, dynamic>;
      expect(config['responseMimeType'], 'application/json');
      expect(config['responseSchema'], isA<Map>());
    });

    test('puts today\'s date and the categories in the prompt', () async {
      late String prompt;
      final service = _service(MockClient((request) async {
        final body = json.decode(request.body) as Map<String, dynamic>;
        prompt = body['contents'][0]['parts'][0]['text'] as String;
        return _answer({
          'title': 'Meeting',
          'description': 'Team meeting',
          'priority': 'medium',
          'startDate': '2026-11-22',
          'endDate': '2026-11-22',
          'recurrence': 'none',
          'reminder': false,
          'subtasks': [],
        });
      }));

      await service.draftTaskFromText(
        'rapat besok',
        now: _now,
        categoryNames: ['Work', 'Home'],
      );

      expect(prompt, contains('2026-11-21'));
      expect(prompt, contains('Saturday'));
      expect(prompt, contains('"Work", "Home"'));
      expect(prompt, contains('rapat besok'));
    });
  });

  group('suggestSubtasks', () {
    test('cleans, de-duplicates and caps the list', () async {
      final service = _service(MockClient((_) async => _answer({
            'subtasks': [
              '  Book   venue ',
              'Book venue',
              '',
              42,
              'A' * 200,
              'c', 'd', 'e', 'f', 'g',
            ],
          })));

      final result =
          await service.suggestSubtasks(title: 'Plan party', maxItems: 4);

      expect(result, hasLength(4));
      expect(result.first, 'Book venue');
      expect(result[1].length, lessThanOrEqualTo(80));
    });

    test('refuses an empty title without calling the network', () async {
      var called = false;
      final service = _service(MockClient((_) async {
        called = true;
        return _answer({'subtasks': []});
      }));
      await expectLater(
        service.suggestSubtasks(title: '   '),
        throwsA(isA<GeminiException>()),
      );
      expect(called, isFalse);
    });

    test('an empty suggestion list is reported, not silently accepted',
        () async {
      final service =
          _service(MockClient((_) async => _answer({'subtasks': []})));
      await expectLater(
        service.suggestSubtasks(title: 'Plan party'),
        throwsA(isA<GeminiException>()),
      );
    });
  });

  group('draftTaskFromText', () {
    test('maps a full answer onto a task', () async {
      final service = _service(MockClient((_) async => _answer({
            'title': 'Pay rent',
            'description': 'Pay the monthly rent',
            'priority': 'high',
            'startDate': '2026-12-01',
            'endDate': '2026-12-01',
            'recurrence': 'monthly',
            'reminder': true,
            'reminderTime': '08:30',
            'subtasks': ['Open banking app', 'Transfer'],
            'categories': ['home', 'Nonexistent'],
          })));

      final draft = await service.draftTaskFromText('pay rent', now: _now);
      final task = draft.toTaskModel(categories: [
        CategoryModel(id: 'c1', name: 'Home'),
        CategoryModel(id: 'c2', name: 'Work'),
      ]);

      expect(task.title, 'Pay rent');
      expect(task.priority, TaskPriority.high);
      expect(task.recurrence, TaskRecurrence.monthly);
      expect(task.startDateTime, DateTime(2026, 12, 1));
      expect(task.reminder, isTrue);
      expect(task.reminderAt, DateTime(2026, 12, 1, 8, 30));
      expect(task.subtasks.map((s) => s.title),
          ['Open banking app', 'Transfer']);
      // case-insensitive match; unknown categories are ignored, not created
      expect(task.categoryIds, ['c1']);
    });

    test('falls back to safe defaults for malformed fields', () {
      final draft = AiTaskDraft.fromJson({
        'title': 'Do thing',
        'description': '',
        'priority': 'URGENT!!!',
        'startDate': '2026-02-31', // does not exist
        'endDate': 'tomorrow',
        'recurrence': 'hourly',
        'reminder': true,
        'reminderTime': '99:99',
      }, now: _now);

      expect(draft.priority, TaskPriority.medium);
      expect(draft.startDate, DateTime(2026, 11, 21));
      expect(draft.endDate, DateTime(2026, 11, 21));
      expect(draft.recurrence, TaskRecurrence.none);
      expect(draft.description, 'Do thing'); // never blank
      expect(draft.reminderHour, 9);
      expect(draft.reminderMinute, 0);
    });

    test('never lets the end date fall before the start date', () {
      final draft = AiTaskDraft.fromJson({
        'title': 'x',
        'startDate': '2026-12-10',
        'endDate': '2026-12-01',
      }, now: _now);
      expect(draft.endDate, draft.startDate);
    });

    test('truncates an over-long title', () {
      final draft =
          AiTaskDraft.fromJson({'title': 'T' * 500}, now: _now);
      expect(draft.title.length, AiTaskDraft.maxTitleLength);
    });

    test('a missing title is a friendly error', () {
      expect(
        () => AiTaskDraft.fromJson({'title': '  '}, now: _now),
        throwsA(isA<GeminiException>()),
      );
    });
  });

  group('errors are readable', () {
    Future<String> messageFor(http.Response response) async {
      final service = _service(MockClient((_) async => response));
      try {
        await service.suggestSubtasks(title: 'x');
      } on GeminiException catch (e) {
        return e.message;
      }
      fail('expected a GeminiException');
    }

    http.Response error(int status, String message) => http.Response(
          json.encode({
            'error': {'code': status, 'message': message},
          }),
          status,
        );

    test('invalid key (HTTP 400)', () async {
      expect(await messageFor(error(400, 'API key not valid. Please pass a valid API key.')),
          contains('API key is not valid'));
    });

    test('forbidden (403)', () async {
      expect(await messageFor(error(403, 'denied')), contains('API key'));
    });

    test('unknown model (404)', () async {
      expect(await messageFor(error(404, 'not found')), contains('model'));
    });

    test('rate limit (429)', () async {
      expect(await messageFor(error(429, 'quota')), contains('rate limit'));
    });

    test('server trouble (503)', () async {
      expect(await messageFor(http.Response('oops', 503)),
          contains('trouble'));
    });

    test('non-JSON body on success', () async {
      expect(await messageFor(http.Response('<html>', 200)),
          contains('unreadable'));
    });

    test('blocked prompt', () async {
      expect(
        await messageFor(http.Response(
            json.encode({'promptFeedback': {'blockReason': 'SAFETY'}}), 200)),
        contains('declined'),
      );
    });

    test('model answers with something that is not JSON', () async {
      final response = http.Response(
        json.encode({
          'candidates': [
            {
              'content': {
                'parts': [
                  {'text': 'Sure! Here are some ideas...'},
                ],
              },
            },
          ],
        }),
        200,
      );
      expect(await messageFor(response), contains('unexpected format'));
    });

    test('network failure', () async {
      final service = _service(
        MockClient((_) async => throw http.ClientException('offline')),
      );
      await expectLater(
        service.suggestSubtasks(title: 'x'),
        throwsA(isA<GeminiException>().having(
            (e) => e.message, 'message', contains('internet connection'))),
      );
    });
  });

  group('AiConfig', () {
    test('is unconfigured until a key is saved, and returns no service',
        () async {
      SharedPreferences.setMockInitialValues({});
      final config = AiConfig(await SharedPreferences.getInstance());

      expect(config.isConfigured, isFalse);
      expect(config.createService(), isNull);
      expect(config.model, GeminiService.defaultModel);
    });

    test('saves, trims and clears the key and model', () async {
      SharedPreferences.setMockInitialValues({});
      final config = AiConfig(await SharedPreferences.getInstance());

      await config.save(apiKey: '  abc  ', model: ' my-model ');
      expect(config.apiKey, 'abc');
      expect(config.model, 'my-model');
      expect(config.createService(), isNotNull);

      await config.save(apiKey: '', model: '');
      expect(config.isConfigured, isFalse);
      expect(config.model, GeminiService.defaultModel);
    });
  });
}
