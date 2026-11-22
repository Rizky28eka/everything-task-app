import 'package:flutter/material.dart';
import 'package:task_manager/tasks/data/local/model/task_recurrence.dart';
import 'package:task_manager/utils/color_palette.dart';

/// The "Repeat" and "Reminder" controls shared by the create and edit screens.
class TaskOptionsSection extends StatelessWidget {
  final TaskRecurrence recurrence;
  final ValueChanged<TaskRecurrence> onRecurrenceChanged;
  final bool reminderEnabled;
  final ValueChanged<bool> onReminderChanged;
  final TimeOfDay reminderTime;
  final ValueChanged<TimeOfDay> onReminderTimeChanged;

  const TaskOptionsSection({
    super.key,
    required this.recurrence,
    required this.onRecurrenceChanged,
    required this.reminderEnabled,
    required this.onReminderChanged,
    required this.reminderTime,
    required this.onReminderTimeChanged,
  });

  Future<void> _pickTime(BuildContext context) async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: reminderTime,
    );
    if (picked != null) onReminderTimeChanged(picked);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Repeat', style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 10),
        DropdownButtonFormField<TaskRecurrence>(
          initialValue: recurrence,
          isExpanded: true,
          decoration: InputDecoration(
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: kGrey2),
            ),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            helperText: recurrence == TaskRecurrence.none
                ? null
                : 'A new copy is created when you complete this task.',
          ),
          items: TaskRecurrence.values
              .map((r) => DropdownMenuItem(value: r, child: Text(r.label)))
              .toList(),
          onChanged: (value) {
            if (value != null) onRecurrenceChanged(value);
          },
        ),
        const SizedBox(height: 12),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Set Reminder'),
          value: reminderEnabled,
          onChanged: onReminderChanged,
        ),
        if (reminderEnabled)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.alarm, color: kPrimaryColor),
            title: const Text('Remind me at'),
            subtitle: const Text('On the first day of the task'),
            trailing: Text(
              reminderTime.format(context),
              style: const TextStyle(
                color: kPrimaryColor,
                fontWeight: FontWeight.w600,
              ),
            ),
            onTap: () => _pickTime(context),
          ),
      ],
    );
  }
}

/// The moment a reminder should fire: [time] on the day of [start].
DateTime? reminderMomentFor({
  required bool enabled,
  required DateTime? start,
  required TimeOfDay time,
}) {
  if (!enabled || start == null) return null;
  return DateTime(start.year, start.month, start.day, time.hour, time.minute);
}
