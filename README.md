<div align="right">

**English** · [Bahasa Indonesia](README.id.md)

</div>

# Everything Task — Task Manager

![Everything Task](docs/screenshots/cover.jpg)

[![Flutter](https://img.shields.io/badge/Flutter-02569B?style=flat-square&logo=flutter&logoColor=white)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-0175C2?style=flat-square&logo=dart&logoColor=white)](https://dart.dev)
[![Gemini](https://img.shields.io/badge/Gemini-8E75B2?style=flat-square&logo=googlegemini&logoColor=white)](https://ai.google.dev)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow?style=flat-square)](LICENSE)

**Everything Task** is an offline-first task manager for iOS and Android. It covers the daily basics (tasks, subtasks, categories, priorities, repeating tasks and reminders), adds a calendar and analytics, and can draft a task from a plain sentence with **Google Gemini**.

## Features

- **Tasks and subtasks** with priority (low, medium, high), start/stop time, and a progress bar driven by the subtasks.
- **Categories** you create and manage yourself, with filtering and sorting.
- **Repeating tasks** (daily, weekly, monthly): completing one creates the next occurrence.
- **Reminders** through local notifications.
- **Calendar** view of everything scheduled.
- **Analytics**: totals, completion, and charts by priority and category.
- **AI Quick Add**: type "Study for the quiz tomorrow at 2pm" and Gemini drafts the task, with subtasks, for you to review before saving. **You bring your own API key**; it is stored on the device only and never bundled with the app.
- **Light, dark and system themes**, plus **backup and restore** as JSON.

## Screenshots

All screenshots use **fictional demo data**.

| Tasks | Analytics | Calendar |
|---|---|---|
| ![Tasks](docs/screenshots/tasks-light.jpg) | ![Analytics](docs/screenshots/analytics-light.jpg) | ![Calendar](docs/screenshots/calendar-light.jpg) |

| New task | Dark theme | AI Quick Add |
|---|---|---|
| ![New task](docs/screenshots/new-task-light.jpg) | ![Dark](docs/screenshots/tasks-dark.jpg) | ![AI](docs/screenshots/ai-quick-add-dark.jpg) |

## Tech stack

| Area | Technology |
|---|---|
| App | Flutter, Dart |
| State management | `flutter_bloc` (BLoC and Cubit) |
| Storage | `shared_preferences` (on-device, JSON) |
| Notifications | `flutter_local_notifications`, `timezone` |
| Charts and calendar | `fl_chart`, `table_calendar` |
| AI | Gemini `generateContent` REST API over `http` |
| Tests | `flutter_test`, `mocktail`, `integration_test` |

## Getting started

```bash
git clone https://github.com/Rizky28eka/everything-task-app.git
cd everything-task-app
flutter pub get
flutter run
```

Requires Flutter 3.44+ (Dart SDK ^3.8). The iOS deployment target is 15.0.

### Enable AI Quick Add

1. Create a free API key in [Google AI Studio](https://aistudio.google.com/apikey).
2. In the app open **Settings, Gemini** and paste the key. The default model is `gemini-2.5-flash` and can be changed there.

The key stays in the device's local storage. Without a key the rest of the app works normally.

## Testing

```bash
flutter analyze
flutter test        # 54 unit and widget tests
```

Covered: the task model and recurrence, the repository, the Gemini client (including error handling), and the AI quick-add flow.

### Regenerating the screenshots

The screenshots are produced by an integration test that seeds fictional data:

```bash
flutter drive \
  --driver=test_driver/integration_test.dart \
  --target=integration_test/screenshots_test.dart \
  -d <simulator-id>
```

## Project structure

```text
lib/
├── ai/              Gemini client, settings and the quick-add sheet
├── analytics/       Charts and totals
├── calendar/        Calendar screen
├── notifications/   Local notification scheduling
├── settings/        Theme, categories, Gemini, backup and restore
├── tasks/           data (models, storage, repository) and presentation (bloc, pages, widgets)
├── theme/           Light and dark themes
└── routes/          Named routes
integration_test/    Screenshot pipeline with demo data
test/                Unit and widget tests
```

## License

Released under the [MIT License](LICENSE).

## Author

**Rizky Eka Haryadi**  
[GitHub](https://github.com/Rizky28eka) · [LinkedIn](https://www.linkedin.com/in/rizky28eka/) · [Portfolio](https://heyeka.vercel.app/projects/everything-task)
