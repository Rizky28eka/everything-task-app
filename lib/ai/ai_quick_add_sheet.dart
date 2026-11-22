import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:task_manager/ai/ai_config.dart';
import 'package:task_manager/ai/ai_task_draft.dart';
import 'package:task_manager/ai/gemini_exception.dart';
import 'package:task_manager/ai/gemini_service.dart';
import 'package:task_manager/routes/pages.dart';
import 'package:task_manager/tasks/data/local/model/category_model.dart';
import 'package:task_manager/tasks/data/local/model/task_model.dart';
import 'package:task_manager/tasks/data/local/model/task_recurrence.dart';
import 'package:task_manager/tasks/presentation/bloc/tasks_bloc.dart';
import 'package:task_manager/utils/color_palette.dart';

/// Opens the "describe a task in plain words" sheet.
Future<void> showAiQuickAddSheet(
  BuildContext context, {
  required List<CategoryModel> categories,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (sheetContext) => Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(sheetContext).viewInsets.bottom,
      ),
      child: _AiQuickAddSheet(categories: categories),
    ),
  );
}

class _AiQuickAddSheet extends StatefulWidget {
  final List<CategoryModel> categories;

  const _AiQuickAddSheet({required this.categories});

  @override
  State<_AiQuickAddSheet> createState() => _AiQuickAddSheetState();
}

class _AiQuickAddSheetState extends State<_AiQuickAddSheet> {
  final TextEditingController _input = TextEditingController();
  final ScrollController _scroll = ScrollController();
  bool _loading = false;
  String? _error;
  AiTaskDraft? _draft;

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// Brings the preview and its buttons into view once they have been laid out.
  void _revealPreview() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _generate() async {
    FocusScope.of(context).unfocus(); // close the keyboard so the result is visible
    final GeminiService? service = context.read<AiConfig>().createService();
    if (service == null) {
      setState(() => _error = 'Add your Gemini API key in Settings first.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
      _draft = null;
    });
    try {
      final AiTaskDraft draft = await service.draftTaskFromText(
        _input.text,
        categoryNames: widget.categories.map((c) => c.name).toList(),
      );
      if (mounted) {
        setState(() => _draft = draft);
        _revealPreview();
      }
    } on GeminiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Something went wrong while contacting Gemini.');
      }
    } finally {
      service.dispose();
      if (mounted) setState(() => _loading = false);
    }
  }

  void _save() {
    final AiTaskDraft? draft = _draft;
    if (draft == null) return;
    final TaskModel task = draft.toTaskModel(categories: widget.categories);
    context.read<TasksBloc>().add(AddNewTaskEvent(taskModel: task));
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final bool needsKey = !context.read<AiConfig>().isConfigured;

    return SingleChildScrollView(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const Icon(Icons.auto_awesome, color: kPrimaryColor),
              const SizedBox(width: 8),
              Text('AI Quick Add', style: theme.textTheme.titleLarge),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Describe the task in your own words. Gemini fills in the dates, '
            'priority, repeat and reminder for you to review.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _input,
            minLines: 2,
            maxLines: 4,
            maxLength: 500,
            textInputAction: TextInputAction.newline,
            decoration: InputDecoration(
              hintText: 'e.g. Besok jam 3 sore rapat tim, ingatkan saya\n'
                  'or: pay rent every month, high priority',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
          if (needsKey) ...[
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: () {
                Navigator.pop(context);
                Navigator.pushNamed(context, Pages.settings);
              },
              icon: const Icon(Icons.key),
              label: const Text('Set up Gemini API key'),
            ),
          ],
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _loading || needsKey ? null : _generate,
              icon: _loading
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.auto_awesome),
              label: Text(_loading ? 'Thinking...' : 'Create task draft'),
              style: FilledButton.styleFrom(
                backgroundColor: kPrimaryColor,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
          ],
          if (_draft != null) ...[
            const SizedBox(height: 16),
            _DraftPreview(draft: _draft!, categories: widget.categories),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _loading ? null : _generate,
                    child: const Text('Try again'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: _save,
                    style: FilledButton.styleFrom(backgroundColor: kPrimaryColor),
                    child: const Text('Add task'),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _DraftPreview extends StatelessWidget {
  final AiTaskDraft draft;
  final List<CategoryModel> categories;

  const _DraftPreview({required this.draft, required this.categories});

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final DateFormat date = DateFormat('EEE, dd MMM yyyy');
    final String when = draft.startDate == draft.endDate
        ? date.format(draft.startDate)
        : '${date.format(draft.startDate)} - ${date.format(draft.endDate)}';
    final Set<String> wanted =
        draft.categoryNames.map((n) => n.toLowerCase()).toSet();
    final List<String> matchedCategories = categories
        .where((c) => wanted.contains(c.name.toLowerCase()))
        .map((c) => c.name)
        .toList();

    Widget row(IconData icon, String text) => Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 16, color: kPrimaryColor),
              const SizedBox(width: 8),
              Expanded(child: Text(text, style: theme.textTheme.bodySmall)),
            ],
          ),
        );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kPrimaryColor.withAlpha(20),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: kPrimaryColor.withAlpha(60)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(draft.title,
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w600)),
          const SizedBox(height: 2),
          Text(draft.description, style: theme.textTheme.bodySmall),
          row(Icons.event, when),
          row(Icons.flag_outlined, 'Priority: ${draft.priority.name}'),
          if (draft.recurrence != TaskRecurrence.none)
            row(Icons.repeat, draft.recurrence.label),
          if (draft.reminder)
            row(
              Icons.alarm,
              'Reminder at ${TimeOfDay(hour: draft.reminderHour, minute: draft.reminderMinute).format(context)}',
            ),
          if (matchedCategories.isNotEmpty)
            row(Icons.label_outline, matchedCategories.join(', ')),
          if (draft.subtasks.isNotEmpty) ...[
            const SizedBox(height: 8),
            for (final String s in draft.subtasks)
              row(Icons.check_box_outline_blank, s),
          ],
        ],
      ),
    );
  }
}
