import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:task_manager/ai/ai_config.dart';
import 'package:task_manager/ai/gemini_service.dart';
import 'package:task_manager/routes/pages.dart';
import 'package:task_manager/tasks/data/repository/task_repository.dart';
import 'package:task_manager/tasks/presentation/bloc/tasks_bloc.dart';
import 'package:task_manager/theme/theme_cubit.dart';
import 'package:task_manager/theme/theme_state.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  void _toast(String message) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
      ));
  }

  Future<void> _editGemini() async {
    final AiConfig config = context.read<AiConfig>();
    final bool? saved = await showDialog<bool>(
      context: context,
      builder: (_) => _GeminiDialog(config: config),
    );
    if (saved == true && mounted) {
      setState(() {});
      _toast(config.isConfigured
          ? 'Gemini is ready to use.'
          : 'Gemini API key removed.');
    }
  }

  Future<void> _exportBackup() async {
    try {
      final String backup = await context.read<TaskRepository>().exportBackup();
      await Clipboard.setData(ClipboardData(text: backup));
      _toast('Backup copied to the clipboard. Paste it somewhere safe.');
    } catch (_) {
      _toast('Could not create the backup.');
    }
  }

  Future<void> _importBackup() async {
    final TaskRepository repository = context.read<TaskRepository>();
    final TasksBloc bloc = context.read<TasksBloc>();
    final ImportResult? result = await showDialog<ImportResult>(
      context: context,
      builder: (_) => _ImportDialog(repository: repository),
    );
    if (result == null || !mounted) return;
    bloc.add(FetchTaskEvent());
    _toast(
      'Imported ${result.tasksAdded} task(s) and '
      '${result.categoriesAdded} categor${result.categoriesAdded == 1 ? 'y' : 'ies'}.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final AiConfig config = context.read<AiConfig>();

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        children: [
          const _SectionHeader('Appearance'),
          BlocBuilder<ThemeCubit, ThemeState>(
            builder: (context, state) {
              return RadioGroup<ThemeMode>(
                groupValue: state.themeMode,
                onChanged: (ThemeMode? value) {
                  if (value != null) {
                    context.read<ThemeCubit>().setTheme(value);
                  }
                },
                child: const Column(
                  children: [
                    RadioListTile<ThemeMode>(
                      title: Text('Light'),
                      value: ThemeMode.light,
                    ),
                    RadioListTile<ThemeMode>(
                      title: Text('Dark'),
                      value: ThemeMode.dark,
                    ),
                    RadioListTile<ThemeMode>(
                      title: Text('System'),
                      value: ThemeMode.system,
                    ),
                  ],
                ),
              );
            },
          ),
          const Divider(),
          const _SectionHeader('Organise'),
          ListTile(
            title: const Text('Manage Categories'),
            trailing: const Icon(Icons.keyboard_arrow_right),
            onTap: () {
              Navigator.pushNamed(context, Pages.categoryManagement);
            },
          ),
          const Divider(),
          const _SectionHeader('AI assistant'),
          ListTile(
            leading: const Icon(Icons.auto_awesome),
            title: const Text('Gemini'),
            subtitle: Text(
              config.isConfigured
                  ? 'Connected - model: ${config.model}'
                  : 'Not set up - add an API key to enable AI Quick Add '
                      'and sub-task suggestions',
            ),
            trailing: const Icon(Icons.keyboard_arrow_right),
            onTap: _editGemini,
          ),
          const Divider(),
          const _SectionHeader('Backup'),
          ListTile(
            leading: const Icon(Icons.upload_outlined),
            title: const Text('Export backup'),
            subtitle: const Text('Copy all tasks and categories as JSON'),
            onTap: _exportBackup,
          ),
          ListTile(
            leading: const Icon(Icons.download_outlined),
            title: const Text('Import backup'),
            subtitle: const Text(
              'Paste a backup. Existing tasks are never overwritten.',
            ),
            onTap: _importBackup,
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String text;

  const _SectionHeader(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Text(
        text.toUpperCase(),
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              letterSpacing: 1.1,
              fontWeight: FontWeight.w700,
            ),
      ),
    );
  }
}

class _GeminiDialog extends StatefulWidget {
  final AiConfig config;

  const _GeminiDialog({required this.config});

  @override
  State<_GeminiDialog> createState() => _GeminiDialogState();
}

class _GeminiDialogState extends State<_GeminiDialog> {
  late final TextEditingController _key =
      TextEditingController(text: widget.config.apiKey);
  late final TextEditingController _model =
      TextEditingController(text: widget.config.model);
  bool _obscure = true;

  @override
  void dispose() {
    _key.dispose();
    _model.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    await widget.config.save(apiKey: _key.text, model: _model.text);
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Gemini settings'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _key,
              obscureText: _obscure,
              autocorrect: false,
              enableSuggestions: false,
              decoration: InputDecoration(
                labelText: 'API key',
                helperText: 'Create one for free at aistudio.google.com',
                suffixIcon: IconButton(
                  icon: Icon(_obscure ? Icons.visibility : Icons.visibility_off),
                  onPressed: () => setState(() => _obscure = !_obscure),
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _model,
              autocorrect: false,
              decoration: InputDecoration(
                labelText: 'Model',
                helperText: 'Default: ${GeminiService.defaultModel}',
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'The key is stored only on this device. Text you send to AI '
              'features (task titles, descriptions and category names) is '
              'sent to Google.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}

class _ImportDialog extends StatefulWidget {
  final TaskRepository repository;

  const _ImportDialog({required this.repository});

  @override
  State<_ImportDialog> createState() => _ImportDialogState();
}

class _ImportDialogState extends State<_ImportDialog> {
  final TextEditingController _input = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _paste() async {
    final ClipboardData? data = await Clipboard.getData(Clipboard.kTextPlain);
    if (data?.text != null) {
      setState(() {
        _input.text = data!.text!;
        _error = null;
      });
    }
  }

  Future<void> _import() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final ImportResult result =
          await widget.repository.importBackup(_input.text);
      if (mounted) Navigator.pop(context, result);
    } on FormatException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not import that backup.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Import backup'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _input,
              minLines: 4,
              maxLines: 8,
              decoration: InputDecoration(
                hintText: 'Paste the backup JSON here',
                errorText: _error,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: _paste,
              icon: const Icon(Icons.content_paste),
              label: const Text('Paste from clipboard'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _busy ? null : _import,
          child: const Text('Import'),
        ),
      ],
    );
  }
}
