import 'package:task_manager/ai/ai_subtask_button.dart';
import 'package:task_manager/tasks/data/local/model/category_model.dart';
import 'package:task_manager/tasks/data/local/model/task_recurrence.dart';
import 'package:task_manager/tasks/presentation/widget/task_options_section.dart';
import 'package:task_manager/tasks/data/local/model/sub_task_model.dart';
import 'package:task_manager/tasks/presentation/widget/category_selection_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:task_manager/components/widgets.dart';
import 'package:task_manager/tasks/data/local/model/task_model.dart';
import 'package:task_manager/tasks/data/local/model/task_priority.dart';
import 'package:task_manager/utils/font_sizes.dart';

import '../../../components/custom_app_bar.dart';
import '../../../utils/color_palette.dart';
import '../../../utils/util.dart';
import '../bloc/tasks_bloc.dart';
import '../../../components/build_text_field.dart';

class UpdateTaskScreen extends StatefulWidget {
  final TaskModel taskModel;

  const UpdateTaskScreen({super.key, required this.taskModel});

  @override
  State<UpdateTaskScreen> createState() => _UpdateTaskScreenState();
}

class _UpdateTaskScreenState extends State<UpdateTaskScreen> {
  TextEditingController title = TextEditingController();
  TextEditingController description = TextEditingController();
  final List<TextEditingController> _subtaskControllers = [];
  final List<SubTaskModel> _subtasks = [];
  List<CategoryModel> _allCategories = [];
  final List<String> _selectedCategoryIds = [];
  bool _reminderEnabled = false;
  TaskRecurrence _recurrence = TaskRecurrence.none;
  TimeOfDay _reminderTime = const TimeOfDay(hour: 9, minute: 0);

  CalendarFormat _calendarFormat = CalendarFormat.month;
  DateTime _focusedDay = DateTime.now();
  DateTime? _selectedDay;
  DateTime? _rangeStart;
  DateTime? _rangeEnd;
  late TaskPriority _selectedPriority;

  _onRangeSelected(DateTime? start, DateTime? end, DateTime focusDay) {
    setState(() {
      _selectedDay = null;
      _focusedDay = focusDay;
      _rangeStart = start;
      _rangeEnd = end;
    });
  }

  @override
  void dispose() {
    title.dispose();
    description.dispose();
    for (var controller in _subtaskControllers) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  void initState() {
    title.text = widget.taskModel.title;
    description.text = widget.taskModel.description;
    _selectedDay = _focusedDay;
    _rangeStart = widget.taskModel.startDateTime;
    _rangeEnd = widget.taskModel.stopDateTime;
    _selectedPriority = widget.taskModel.priority;
    _subtasks.addAll(widget.taskModel.subtasks);
    for (var subtask in _subtasks) {
      _subtaskControllers.add(TextEditingController(text: subtask.title));
    }
    _selectedCategoryIds.addAll(widget.taskModel.categoryIds);
    _reminderEnabled = widget.taskModel.reminder;
    _recurrence = widget.taskModel.recurrence;
    final DateTime? savedReminder = widget.taskModel.reminderAt;
    if (savedReminder != null) {
      _reminderTime =
          TimeOfDay(hour: savedReminder.hour, minute: savedReminder.minute);
    }
    if (mounted) {
      context.read<TasksBloc>().add(FetchCategoriesEvent());
    }
    super.initState();
  }

  void _addSubtask() {
    setState(() {
      final newSubtask = SubTaskModel(id: DateTime.now().millisecondsSinceEpoch.toString(), title: '');
      _subtasks.add(newSubtask);
      _subtaskControllers.add(TextEditingController());
    });
  }

  void _addSuggestedSubtasks(List<String> suggestions) {
    final Set<String> existing = _subtaskControllers
        .map((c) => c.text.trim().toLowerCase())
        .toSet();
    setState(() {
      for (final String suggestion in suggestions) {
        if (existing.add(suggestion.toLowerCase())) {
          _subtasks.add(SubTaskModel(
            id: '${DateTime.now().microsecondsSinceEpoch}_${_subtasks.length}',
            title: suggestion,
          ));
          _subtaskControllers.add(TextEditingController(text: suggestion));
        }
      }
    });
  }

  void _removeSubtask(int index) {
    setState(() {
      _subtaskControllers[index].dispose();
      _subtaskControllers.removeAt(index);
      _subtasks.removeAt(index);
    });
  }

  void _showCategoryDialog() async {
    final List<String>? result = await showDialog<List<String>>(
      context: context,
      builder: (BuildContext context) {
        return CategorySelectionDialog(
          allCategories: _allCategories,
          selectedCategoryIds: _selectedCategoryIds,
        );
      },
    );

    if (result != null) {
      setState(() {
        _selectedCategoryIds.clear();
        _selectedCategoryIds.addAll(result);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    var size = MediaQuery.of(context).size;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(statusBarColor: Colors.transparent),
      child: Scaffold(
        backgroundColor: kWhiteColor,
        appBar: const CustomAppBar(title: 'Update Task'),
        body: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => FocusScope.of(context).unfocus(),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: BlocConsumer<TasksBloc, TasksState>(
              listener: (context, state) {
                if (state is UpdateTaskFailure) {
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(getSnackBar(state.error, kRed));
                }
                if (state is UpdateTaskSuccess) {
                  Navigator.pop(context);
                }
                if (state is FetchCategoriesSuccess) {
                  setState(() {
                    _allCategories = state.categories;
                  });
                }
                if (state is CategoryOperationFailure) {
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(getSnackBar(state.error, kRed));
                }
              },
              builder: (context, state) {
                return ListView(
                  children: [
                    TableCalendar(
                      calendarFormat: _calendarFormat,
                      startingDayOfWeek: StartingDayOfWeek.monday,
                      availableCalendarFormats: const {
                        CalendarFormat.month: 'Month',
                        CalendarFormat.week: 'Week',
                      },
                      rangeSelectionMode: RangeSelectionMode.toggledOn,
                      focusedDay: _focusedDay,
                      firstDay: DateTime.utc(2023, 1, 1),
                      lastDay: DateTime.utc(2030, 1, 1),
                      onPageChanged: (focusDay) {
                        _focusedDay = focusDay;
                      },
                      selectedDayPredicate: (day) =>
                          isSameDay(_selectedDay, day),
                      rangeStartDay: _rangeStart,
                      rangeEndDay: _rangeEnd,
                      onFormatChanged: (format) {
                        if (_calendarFormat != format) {
                          setState(() {
                            _calendarFormat = format;
                          });
                        }
                      },
                      onRangeSelected: _onRangeSelected,
                    ),
                    const SizedBox(height: 20),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        vertical: 10,
                        horizontal: 20,
                      ),
                      decoration: BoxDecoration(
                        color: kPrimaryColor.withAlpha(25),
                        borderRadius: const BorderRadius.all(
                          Radius.circular(5),
                        ),
                      ),
                      child: buildText(
                        _rangeStart != null && _rangeEnd != null
                            ? 'Task starting at ${formatDate(dateTime: _rangeStart.toString())} - ${formatDate(dateTime: _rangeEnd.toString())}'
                            : 'Select a date range',
                        kPrimaryColor,
                        textSmall,
                        FontWeight.w400,
                        TextAlign.start,
                        TextOverflow.clip,
                      ),
                    ),
                    const SizedBox(height: 20),
                    buildText(
                      'Title',
                      kBlackColor,
                      textMedium,
                      FontWeight.bold,
                      TextAlign.start,
                      TextOverflow.clip,
                    ),
                    const SizedBox(height: 10),
                    BuildTextField(
                      hint: "Task Title",
                      controller: title,
                      inputType: TextInputType.text,
                      fillColor: kWhiteColor,
                      onChange: (value) {},
                    ),
                    const SizedBox(height: 20),
                    buildText(
                      'Description',
                      kBlackColor,
                      textMedium,
                      FontWeight.bold,
                      TextAlign.start,
                      TextOverflow.clip,
                    ),
                    const SizedBox(height: 10),
                    BuildTextField(
                      hint: "Task Description",
                      controller: description,
                      inputType: TextInputType.multiline,
                      fillColor: kWhiteColor,
                      onChange: (value) {},
                    ),
                    const SizedBox(height: 20),
                    buildText(
                      'Priority',
                      kBlackColor,
                      textMedium,
                      FontWeight.bold,
                      TextAlign.start,
                      TextOverflow.clip,
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<TaskPriority>(
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: kWhiteColor,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(color: kGrey2),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                      ),
                      items: TaskPriority.values.map((priority) {
                        return DropdownMenuItem<TaskPriority>(
                          value: priority,
                          child: Text(
                            priority.name.substring(0, 1).toUpperCase() +
                                priority.name.substring(1),
                          ),
                        );
                      }).toList(),
                      onChanged: (newValue) {
                        setState(() {
                          _selectedPriority = newValue!;
                        });
                      },
                    ),
                    const SizedBox(height: 20),
                    buildText(
                      'Sub-tasks',
                      kBlackColor,
                      textMedium,
                      FontWeight.bold,
                      TextAlign.start,
                      TextOverflow.clip,
                    ),
                    const SizedBox(height: 10),
                    ListView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: _subtaskControllers.length,
                      itemBuilder: (context, index) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8.0),
                          child: Row(
                            children: [
                              Expanded(
                                child: BuildTextField(
                                  hint: "Sub-task Title",
                                  controller: _subtaskControllers[index],
                                  inputType: TextInputType.text,
                                  fillColor: kWhiteColor,
                                  onChange: (value) {},
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.remove_circle_outline, color: kRed),
                                onPressed: () => _removeSubtask(index),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 10),
                    ElevatedButton.icon(
                      icon: const Icon(Icons.add, color: kPrimaryColor),
                      label: buildText('Add Sub-task', kPrimaryColor, textSmall, FontWeight.w500, TextAlign.center, TextOverflow.clip),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: kWhiteColor,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                          side: const BorderSide(color: kPrimaryColor),
                        ),
                      ),
                      onPressed: _addSubtask,
                    ),
                    const SizedBox(height: 8),
                    AiSubtaskButton(
                      titleGetter: () => title.text,
                      descriptionGetter: () => description.text,
                      onSuggestions: _addSuggestedSubtasks,
                    ),
                    const SizedBox(height: 20),
                    buildText(
                      'Categories',
                      kBlackColor,
                      textMedium,
                      FontWeight.bold,
                      TextAlign.start,
                      TextOverflow.clip,
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8.0,
                      runSpacing: 4.0,
                      children: _allCategories
                          .where((category) => _selectedCategoryIds.contains(category.id))
                          .map((category) => Chip(
                                label: Text(category.name),
                                onDeleted: () {
                                  setState(() {
                                    _selectedCategoryIds.remove(category.id);
                                  });
                                },
                              ))
                          .toList(),
                    ),
                    const SizedBox(height: 10),
                    ElevatedButton.icon(
                      icon: const Icon(Icons.add, color: kPrimaryColor),
                      label: buildText('Add Category', kPrimaryColor, textSmall, FontWeight.w500, TextAlign.center, TextOverflow.clip),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: kWhiteColor,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                          side: const BorderSide(color: kPrimaryColor),
                        ),
                      ),
                      onPressed: _showCategoryDialog,
                    ),
                    const SizedBox(height: 20),
                    TaskOptionsSection(
                      recurrence: _recurrence,
                      onRecurrenceChanged: (value) => setState(() => _recurrence = value),
                      reminderEnabled: _reminderEnabled,
                      onReminderChanged: (value) => setState(() => _reminderEnabled = value),
                      reminderTime: _reminderTime,
                      onReminderTimeChanged: (value) => setState(() => _reminderTime = value),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: size.width,
                      child: ElevatedButton(
                        style: ButtonStyle(
                          foregroundColor: WidgetStateProperty.all<Color>(
                            Colors.white,
                          ),
                          backgroundColor: WidgetStateProperty.all<Color>(
                            kPrimaryColor,
                          ),
                          shape:
                              WidgetStateProperty.all<RoundedRectangleBorder>(
                                RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(
                                    10,
                                  ), // Adjust the radius as needed
                                ),
                              ),
                        ),
                        onPressed: () {
                          for (int i = 0; i < _subtasks.length; i++) {
                            _subtasks[i].title = _subtaskControllers[i].text;
                          }

                          var taskModel = TaskModel(
                            id: widget.taskModel.id,
                            title: title.text,
                            description: description.text,
                            completed: widget.taskModel.completed,
                            startDateTime: _rangeStart,
                            stopDateTime: _rangeEnd,
                            priority: _selectedPriority,
                            subtasks: _subtasks.where((subtask) => subtask.title.isNotEmpty).toList(),
                            categoryIds: _selectedCategoryIds,
                            reminder: _reminderEnabled,
                            reminderAt: reminderMomentFor(
                              enabled: _reminderEnabled,
                              start: _rangeStart,
                              time: _reminderTime,
                            ),
                            recurrence: _recurrence,
                          );
                          context.read<TasksBloc>().add(
                            UpdateTaskEvent(taskModel: taskModel),
                          );
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(15),
                          child: buildText(
                            'Update',
                            kWhiteColor,
                            textMedium,
                            FontWeight.w600,
                            TextAlign.center,
                            TextOverflow.clip,
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
