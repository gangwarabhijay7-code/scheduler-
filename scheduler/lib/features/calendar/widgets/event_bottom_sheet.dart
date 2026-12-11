import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import 'package:drift/drift.dart' hide Column;

import '../../../../core/providers/app_providers.dart';
import '../../../../core/database/database.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/services/notification_service.dart';

class EventBottomSheet extends ConsumerStatefulWidget {
  final Event? event;

  const EventBottomSheet({super.key, this.event});

  @override
  ConsumerState<EventBottomSheet> createState() => _EventBottomSheetState();
}

class _EventBottomSheetState extends ConsumerState<EventBottomSheet> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _locationController = TextEditingController();
  
  late DateTime _startDate;
  late DateTime _endDate;
  late TimeOfDay _startTime;
  late TimeOfDay _endTime;
  bool _isAllDay = false;
  bool _isCompleted = false;
  String? _selectedColor;
  String? _selectedCalendarId;
  String? _recurrenceRule;
  
  final List<String> _colors = [
    '#6366F1', '#06B6D4', '#F59E0B', '#EF4444', '#8B5CF6', 
    '#EC4899', '#10B981', '#6366F1', '#F97316', '#14B8A6',
  ];

  Duration? _reminder = const Duration(minutes: 15);

  Future<void> _loadReminder() async {
    final id = widget.event?.id;
    final v = await ref.read(settingsDaoProvider).getSetting(id == null ? 'default_reminder' : 'reminder_$id');
    const names = {'none': -1, '5min': 5, '15min': 15, '30min': 30, '1hour': 60, '1day': 1440};
    final m = int.tryParse(v ?? '') ?? names[v] ?? 15;
    if (mounted) setState(() => _reminder = m < 0 ? null : Duration(minutes: m));
  }

  @override
  void initState() {
    super.initState();
    _loadReminder();
    final now = DateTime.now();
    final day = ref.read(selectedDateProvider);
    final nextHour = DateTime(day.year, day.month, day.day, now.hour + 1);
    
    _startDate = widget.event?.startTime ?? nextHour;
    _endDate = widget.event?.endTime ?? nextHour.add(const Duration(hours: 1));
    _startTime = TimeOfDay.fromDateTime(_startDate);
    _endTime = TimeOfDay.fromDateTime(_endDate);
    _isAllDay = widget.event?.isAllDay ?? false;
    _isCompleted = widget.event?.isCompleted ?? false;
    _selectedColor = widget.event?.color;
    _selectedCalendarId = widget.event?.calendarId;
    _recurrenceRule = widget.event?.recurrenceRule;
    
    _titleController.text = widget.event?.title ?? '';
    _descriptionController.text = widget.event?.description ?? '';
    _locationController.text = widget.event?.location ?? '';
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _locationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = context.text;
    final isEditing = widget.event != null;
    final calendarsAsync = ref.watch(visibleCalendarsProvider);

    return DraggableScrollableSheet(
      initialChildSize: 0.9,
      maxChildSize: 0.95,
      minChildSize: 0.5,
      expand: false,
      builder: (context, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              // Handle bar
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: colors.outline,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),

              // Header
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Row(
                  children: [
                    Text(
                      isEditing ? 'Edit Event' : 'New Event',
                      style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    const Spacer(),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: Icon(Icons.close, color: colors.onSurfaceVariant),
                    ),
                  ],
                ),
              ),

              const Divider(height: 1),

              // Form
              Expanded(
                child: Form(
                  key: _formKey,
                  child: ListView(
                    controller: scrollController,
                    padding: const EdgeInsets.all(24),
                    children: [
                      // Title
                      TextFormField(
                        controller: _titleController,
                        decoration: InputDecoration(
                          labelText: 'Title',
                          hintText: 'Event title',
                          prefixIcon: const Icon(Icons.title),
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Please enter a title';
                          }
                          return null;
                        },
                        textInputAction: TextInputAction.next,
                      ),

                      const SizedBox(height: 16),

                      // Description
                      TextFormField(
                        controller: _descriptionController,
                        decoration: InputDecoration(
                          labelText: 'Description',
                          hintText: 'Add details...',
                          prefixIcon: const Icon(Icons.description_outlined),
                          alignLabelWithHint: true,
                        ),
                        maxLines: 3,
                        textInputAction: TextInputAction.next,
                      ),

                      const SizedBox(height: 16),

                      // Location
                      TextFormField(
                        controller: _locationController,
                        decoration: InputDecoration(
                          labelText: 'Location',
                          hintText: 'Add location',
                          prefixIcon: const Icon(Icons.location_on_outlined),
                        ),
                        textInputAction: TextInputAction.next,
                      ),

                      const SizedBox(height: 24),

                      // Date & Time Section
                      _buildSectionHeader('Date & Time', Icons.schedule),
                      const SizedBox(height: 12),

                      // All day toggle
                      SwitchListTile(
                        title: Text('All day', style: text.titleMedium),
                        subtitle: Text('Event lasts all day', style: text.bodySmall),
                        value: _isAllDay,
                        onChanged: (value) => setState(() => _isAllDay = value),
                        activeColor: colors.primary,
                        contentPadding: EdgeInsets.zero,
                      ),
                      if (widget.event != null)
                        SwitchListTile(
                          title: Text('Completed', style: text.titleMedium),
                          subtitle: Text('Mark this event as done', style: text.bodySmall),
                          value: _isCompleted,
                          onChanged: (value) => setState(() => _isCompleted = value),
                          activeColor: colors.primary,
                          contentPadding: EdgeInsets.zero,
                        ),

                      const SizedBox(height: 12),

                      if (!_isAllDay) ...[
                        // Start date & time
                        Column(
                          children: [
                            SizedBox(
                              child: _buildDateTimePicker(
                                label: 'Starts',
                                date: _startDate,
                                time: _startTime,
                                onDateTap: () => _pickDate(true),
                                onTimeTap: () => _pickTime(true),
                              ),
                            ),
                            const SizedBox(height: 12),
                            SizedBox(
                              child: _buildDateTimePicker(
                                label: 'Ends',
                                date: _endDate,
                                time: _endTime,
                                onDateTap: () => _pickDate(false),
                                onTimeTap: () => _pickTime(false),
                              ),
                            ),
                          ],
                        ),
                      ] else ...[
                        // All day date pickers
                        Row(
                          children: [
                            Expanded(
                              child: _buildDatePicker(
                                label: 'Start date',
                                date: _startDate,
                                onTap: () => _pickDate(true),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _buildDatePicker(
                                label: 'End date',
                                date: _endDate,
                                onTap: () => _pickDate(false),
                              ),
                            ),
                          ],
                        ),
                      ],

                      const SizedBox(height: 24),

                      // Color selection
                      _buildSectionHeader('Color', Icons.palette_outlined),
                      const SizedBox(height: 12),
                      _buildColorPicker(),

                      const SizedBox(height: 24),

                      // Calendar selection
                      _buildSectionHeader('Calendar', Icons.calendar_month),
                      const SizedBox(height: 12),
                      calendarsAsync.when(
                        data: (calendars) => _buildCalendarPicker(calendars),
                        loading: () => const Center(child: CircularProgressIndicator()),
                        error: (_, __) => const Text('Error loading calendars'),
                      ),

                      const SizedBox(height: 24),

                      // Recurrence
                      _buildSectionHeader('Repeat', Icons.repeat),
                      const SizedBox(height: 12),
                      _buildRecurrencePicker(),

                      const SizedBox(height: 24),

                      // Reminders
                      _buildSectionHeader('Reminders', Icons.notifications_outlined),
                      const SizedBox(height: 12),
                      _buildReminderPicker(),

                      const SizedBox(height: 32),

                      // Action buttons
                      Row(
                        children: [
                          if (isEditing) ...[
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: _deleteEvent,
                                icon: const Icon(Icons.delete_outline),
                                label: const Text('Delete'),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: colors.error,
                                  side: BorderSide(color: colors.error),
                                  padding: const EdgeInsets.symmetric(vertical: 16),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                          ],
                          Expanded(
                            flex: isEditing ? 1 : 2,
                            child: FilledButton.icon(
                              onPressed: _saveEvent,
                              icon: const Icon(Icons.save),
                              label: Text(isEditing ? 'Save Changes' : 'Create Event'),
                              style: FilledButton.styleFrom(
                                padding: const EdgeInsets.symmetric(vertical: 16),
                              ),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSectionHeader(String title, IconData icon) {
    final colors = context.colors;
    final text = context.text;
    return Row(
      children: [
        Icon(icon, size: 20, color: colors.primary),
        const SizedBox(width: 8),
        Text(title, style: text.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
      ],
    );
  }

  Widget _buildDateTimePicker({
    required String label,
    required DateTime date,
    required TimeOfDay time,
    required VoidCallback onDateTap,
    required VoidCallback onTimeTap,
  }) {
    final colors = context.colors;
    final text = context.text;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: text.labelMedium?.copyWith(color: colors.onSurfaceVariant)),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: InkWell(
                onTap: onDateTap,
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  decoration: BoxDecoration(
                    color: colors.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: colors.outline),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.calendar_today, size: 18, color: colors.onSurfaceVariant),
                      const SizedBox(width: 8),
                      Text(DateFormat.MMMd().format(date), style: text.bodyMedium),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: InkWell(
                onTap: onTimeTap,
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  decoration: BoxDecoration(
                    color: colors.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: colors.outline),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.access_time, size: 18, color: colors.onSurfaceVariant),
                      const SizedBox(width: 8),
                      Text(time.format(context), style: text.bodyMedium),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildDatePicker({
    required String label,
    required DateTime date,
    required VoidCallback onTap,
  }) {
    final colors = context.colors;
    final text = context.text;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: text.labelMedium?.copyWith(color: colors.onSurfaceVariant)),
        const SizedBox(height: 8),
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: colors.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: colors.outline),
            ),
            child: Row(
              children: [
                Icon(Icons.calendar_today, size: 18, color: colors.onSurfaceVariant),
                const SizedBox(width: 8),
                Text(DateFormat.yMMMd().format(date), style: text.bodyMedium),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildColorPicker() {
    final colors = context.colors;
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: _colors.map((color) {
        final colorValue = Color(int.parse(color.replaceFirst('#', '0xFF')));
        final isSelected = _selectedColor == color;
        return GestureDetector(
          onTap: () => setState(() => _selectedColor = color),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: colorValue,
              shape: BoxShape.circle,
              border: Border.all(
                color: isSelected ? colors.onSurface : Colors.transparent,
                width: 3,
              ),
              boxShadow: isSelected
                  ? [BoxShadow(color: colorValue.withOpacity(0.4), blurRadius: 8, spreadRadius: 2)]
                  : null,
            ),
            child: isSelected
                ? const Icon(Icons.check, color: Colors.white, size: 24)
                : null,
          ),
        );
      }).toList(),
    );
  }

  Widget _buildCalendarPicker(List<Calendar> calendars) {
    final colors = context.colors;
    final text = context.text;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: calendars.map((calendar) {
        final color = Color(int.parse(calendar.color.replaceFirst('#', '0xFF')));
        final isSelected = _selectedCalendarId == calendar.id;
        return GestureDetector(
          onTap: () => setState(() => _selectedCalendarId = calendar.id),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: isSelected ? color.withOpacity(0.1) : colors.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: isSelected ? color : colors.outline,
                width: isSelected ? 2 : 1,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                ),
                const SizedBox(width: 8),
                Text(calendar.name, style: text.labelMedium?.copyWith(
                  color: isSelected ? color : colors.onSurface,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                )),
                if (isSelected) ...[
                  const SizedBox(width: 4),
                  Icon(Icons.check, size: 16, color: color),
                ],
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildRecurrencePicker() {
    final colors = context.colors;
    final text = context.text;
    final options = [
      ('None', null),
      ('Daily', 'FREQ=DAILY'),
      ('Weekly', 'FREQ=WEEKLY'),
      ('Monthly', 'FREQ=MONTHLY'),
      ('Yearly', 'FREQ=YEARLY'),
      ('Weekdays', 'FREQ=WEEKLY;BYDAY=MO,TU,WE,TH,FR'),
    ];

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: options.map((option) {
        final isSelected = _recurrenceRule == option.$2;
        final isCustom = option.$2 == 'custom';
        return ChoiceChip(
          label: Text(option.$1),
          selected: isSelected,
          onSelected: (selected) {
            if (isCustom) {
              _showCustomRecurrenceDialog();
            } else {
              setState(() => _recurrenceRule = option.$2);
            }
          },
          selectedColor: colors.primary.withOpacity(0.2),
          backgroundColor: colors.surfaceContainerHighest,
          labelStyle: text.labelMedium?.copyWith(
            color: isSelected ? colors.primary : colors.onSurface,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
          ),
          side: BorderSide(
            color: isSelected ? colors.primary : colors.outline,
          ),
        );
      }).toList(),
    );
  }

  Widget _buildReminderPicker() {
    if (kIsWeb) return const Text('Reminders work on Android only.');
    final colors = context.colors;
    final text = context.text;
    final options = [
      ('None', null),
      ('At time of event', Duration.zero),
      ('5 minutes before', const Duration(minutes: 5)),
      ('15 minutes before', const Duration(minutes: 15)),
      ('30 minutes before', const Duration(minutes: 30)),
      ('1 hour before', const Duration(hours: 1)),
      ('1 day before', const Duration(days: 1)),
      ('1 week before', const Duration(days: 7)),
    ];

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: options.map((option) {
        // For simplicity, we'll just show chips - in reality you'd want multiple reminders
        return ChoiceChip(
          label: Text(option.$1),
          selected: _reminder == option.$2,
          onSelected: (_) => setState(() => _reminder = option.$2),
          backgroundColor: colors.surfaceContainerHighest,
          labelStyle: text.labelMedium?.copyWith(color: colors.onSurface),
          side: BorderSide(color: colors.outline),
        );
      }).toList(),
    );
  }

  Future<void> _pickDate(bool isStart) async {
    final date = await showDatePicker(
      context: context,
      initialDate: isStart ? _startDate : _endDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (date != null) {
      setState(() {
        if (isStart) {
          _startDate = DateTime(date.year, date.month, date.day, _startTime.hour, _startTime.minute);
          if (_startDate.isAfter(_endDate)) {
            _endDate = _startDate.add(const Duration(hours: 1));
            _endTime = TimeOfDay.fromDateTime(_endDate);
          }
        } else {
          _endDate = DateTime(date.year, date.month, date.day, _endTime.hour, _endTime.minute);
          if (_endDate.isBefore(_startDate)) {
            _startDate = _endDate.subtract(const Duration(hours: 1));
            _startTime = TimeOfDay.fromDateTime(_startDate);
          }
        }
      });
    }
  }

  Future<void> _pickTime(bool isStart) async {
    final time = await showTimePicker(
      context: context,
      initialTime: isStart ? _startTime : _endTime,
    );
    if (time != null) {
      setState(() {
        if (isStart) {
          _startTime = time;
          _startDate = DateTime(_startDate.year, _startDate.month, _startDate.day, time.hour, time.minute);
          if (_startDate.isAfter(_endDate)) {
            _endDate = _startDate.add(const Duration(hours: 1));
            _endTime = TimeOfDay.fromDateTime(_endDate);
          }
        } else {
          _endTime = time;
          _endDate = DateTime(_endDate.year, _endDate.month, _endDate.day, time.hour, time.minute);
          if (_endDate.isBefore(_startDate)) {
            _startDate = _endDate.subtract(const Duration(hours: 1));
            _startTime = TimeOfDay.fromDateTime(_startDate);
          }
        }
      });
    }
  }

  void _showCustomRecurrenceDialog() {
    // TODO: Implement custom recurrence dialog
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Custom recurrence coming soon')),
    );
  }

  Future<void> _saveEvent() async {
    if (!_formKey.currentState!.validate()) return;

    final eventDao = ref.read(eventDaoProvider);
    final notificationService = NotificationService.instance;

    final startDateTime = _isAllDay
        ? DateTime(_startDate.year, _startDate.month, _startDate.day)
        : DateTime(_startDate.year, _startDate.month, _startDate.day, _startTime.hour, _startTime.minute);
    
    final endDateTime = _isAllDay
        ? DateTime(_endDate.year, _endDate.month, _endDate.day, 23, 59, 59)
        : DateTime(_endDate.year, _endDate.month, _endDate.day, _endTime.hour, _endTime.minute);

    final eventCompanion = EventsCompanion(
      id: widget.event != null ? Value(widget.event!.id) : Value(const Uuid().v4()),
      title: Value(_titleController.text.trim()),
      description: Value(_descriptionController.text.trim().isEmpty ? null : _descriptionController.text.trim()),
      startTime: Value(startDateTime),
      endTime: Value(endDateTime),
      isAllDay: Value(_isAllDay),
      isCompleted: Value(_isCompleted),
      color: Value(_selectedColor),
      calendarId: Value(_selectedCalendarId),
      location: Value(_locationController.text.trim().isEmpty ? null : _locationController.text.trim()),
      recurrenceRule: Value(_recurrenceRule),
      isRecurring: Value(_recurrenceRule != null && _recurrenceRule!.isNotEmpty),
      updatedAt: Value(DateTime.now()),
    );

    try {
      debugPrint('Saving event: ${eventCompanion.title.value}');
      debugPrint('Start: $startDateTime, End: $endDateTime');
      
      if (widget.event != null) {
        await eventDao.updateEvent(eventCompanion);
        await notificationService.cancelEventReminders(widget.event!.id);
        debugPrint('Event updated');
      } else {
        await eventDao.createEvent(eventCompanion);
        debugPrint('Event created with ID: ${eventCompanion.id.value}');
      }

      await ref.read(settingsDaoProvider).setSetting('reminder_${eventCompanion.id.value}', '${_reminder?.inMinutes ?? -1}');
      if (!_isAllDay) {
        await notificationService.scheduleEventReminders(
          eventId: eventCompanion.id.value,
          title: _titleController.text.trim(),
          eventStartTime: startDateTime,
          remindersBefore: [if (_reminder != null) _reminder!],
        );
      }

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(widget.event != null ? 'Event updated' : 'Event created'),
          ),
        );
      }
    } catch (e, stack) {
      debugPrint('ERROR saving event: $e');
      debugPrint('Stack: $stack');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _deleteEvent() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Event'),
        content: Text('Are you sure you want to delete "${_titleController.text}"?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
        ],
      ),
    );

    if (confirmed == true && widget.event != null) {
      await ref.read(eventDaoProvider).deleteEvent(widget.event!.id);
      await NotificationService.instance.cancelEventReminders(widget.event!.id);
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Event deleted')),
        );
      }
    }
  }
}