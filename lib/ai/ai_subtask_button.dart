import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:task_manager/ai/ai_config.dart';
import 'package:task_manager/ai/gemini_exception.dart';
import 'package:task_manager/ai/gemini_service.dart';
import 'package:task_manager/routes/pages.dart';
import 'package:task_manager/utils/color_palette.dart';

/// Asks Gemini to break the current task into sub-tasks.
///
/// [titleGetter] / [descriptionGetter] are read at tap time so the button
/// always uses what is currently typed in the form.
class AiSubtaskButton extends StatefulWidget {
  final String Function() titleGetter;
  final String Function() descriptionGetter;
  final ValueChanged<List<String>> onSuggestions;

  const AiSubtaskButton({
    super.key,
    required this.titleGetter,
    required this.descriptionGetter,
    required this.onSuggestions,
  });

  @override
  State<AiSubtaskButton> createState() => _AiSubtaskButtonState();
}

class _AiSubtaskButtonState extends State<AiSubtaskButton> {
  bool _loading = false;

  void _toast(String message, {SnackBarAction? action}) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        action: action,
      ));
  }

  Future<void> _generate() async {
    final String title = widget.titleGetter().trim();
    if (title.isEmpty) {
      _toast('Enter a task title first, then let AI plan the steps.');
      return;
    }
    final GeminiService? service = context.read<AiConfig>().createService();
    if (service == null) {
      _toast(
        'Add your Gemini API key to use AI features.',
        action: SnackBarAction(
          label: 'SETTINGS',
          onPressed: () => Navigator.pushNamed(context, Pages.settings),
        ),
      );
      return;
    }

    setState(() => _loading = true);
    try {
      final List<String> suggestions = await service.suggestSubtasks(
        title: title,
        description: widget.descriptionGetter(),
      );
      if (!mounted) return;
      widget.onSuggestions(suggestions);
    } on GeminiException catch (e) {
      if (mounted) _toast(e.message);
    } catch (_) {
      if (mounted) _toast('Something went wrong while contacting Gemini.');
    } finally {
      service.dispose();
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: _loading ? null : _generate,
      icon: _loading
          ? const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.auto_awesome, color: kPrimaryColor, size: 18),
      label: Text(
        _loading ? 'Thinking...' : 'Suggest sub-tasks with AI',
        style: const TextStyle(color: kPrimaryColor, fontSize: 13),
      ),
      style: OutlinedButton.styleFrom(
        side: const BorderSide(color: kPrimaryColor),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }
}
