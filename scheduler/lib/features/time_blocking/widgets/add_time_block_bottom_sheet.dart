import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:intl/intl.dart';
import 'package:drift/drift.dart' hide Column;
import 'package:uuid/uuid.dart';

import '../../../../core/providers/app_providers.dart';
import '../../../../core/database/database.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/services/notification_service.dart';

class AddTimeBlockBottomSheet extends ConsumerStatefulWidget {
  final DateTime selectedDate;
  final TimeBlock? block;
  final DateTime? initialStart;

  const AddTimeBlockBottomSheet({
    super.key,
    required this.selectedDate,
    this.block,
    this.initialStart,
  });

  @override
  ConsumerState<AddTimeBlockBottomSheet> createState() => _AddTimeBlockBottomSheetState();
}

class _AddTimeBlockBottomSheetState extends ConsumerState<AddTimeBlockBottomSheet> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  
  late DateTime _startDateTime;
  late DateTime _endDateTime;
  String? _selectedColor;
  String? _selectedCategory;
  int _priority = 0;
  bool _isFlexible = false;
  bool _isCompleted = false;
  
  // Recurrence
  bool _isRecurring = false;
  String _recurrenceFrequency = 'DAILY'; // DAILY, WEEKLY, MONTHLY
  int _recurrenceInterval = 1;
  DateTime? _recurrenceEndDate;
  bool _recurrenceNeverEnds = true;
  
  final List<String> _colors = [
    '#6366F1', '#06B6D4', '#F59E0B', '#EF4444', '#8B5CF6', 
    '#EC4899', '#10B981', '#F97316', '#14B8A6', '#64748B',
  ];
  
  final List<String> _categories = [
    'Work',
    'Personal',
    'Study',
    'Health',
    'Creative',
    'Admin',
    'Break',
  ];

  Duration? _reminder = const Duration(minutes: 15);

  Future<void> _loadReminder() async {
    final id = widget.block?.id;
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
    final roundedHour = DateTime(now.year, now.month, now.day, now.hour + 1);
    final selectedDay = DateTime(widget.selectedDate.year, widget.selectedDate.month, widget.selectedDate.day);
    
    if (widget.block != null) {
      _startDateTime = widget.block!.startTime;
      _endDateTime = widget.block!.endTime;
      _selectedColor = widget.block!.color;
      _selectedCategory = widget.block!.category;
      _priority = widget.block!.priority;
      _isFlexible = widget.block!.isFlexible;
      _isCompleted = widget.block!.isCompleted;
      _titleController.text = widget.block!.title;
      _descriptionController.text = widget.block!.description ?? '';
    } else {
      _startDateTime = widget.initialStart ?? DateTime(selectedDay.year, selectedDay.month, selectedDay.day, 9, 0);
      _endDateTime = _startDateTime.add(const Duration(hours: 1));
      ref.read(settingsDaoProvider).getSetting('default_block_duration').then((v) {
        if (mounted) setState(() => _endDateTime = _startDateTime.add(Duration(minutes: int.tryParse(v ?? '') ?? 60)));
      });
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = context.text;
    final isEditing = widget.block != null;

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
                      isEditing ? 'Edit Time Block' : 'New Time Block',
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
                          hintText: 'What will you work on?',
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

                      const SizedBox(height: 24),

                      // Date & Time Section
                      _buildSectionHeader('Date & Time', Icons.schedule),
                      const SizedBox(height: 12),

                      // Start & End time
                      Row(
                        children: [
                          Expanded(
                            child: _buildDateTimePicker(
                              label: 'Starts',
                              dateTime: _startDateTime,
                              onTap: () => _pickDateTime(true),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _buildDateTimePicker(
                              label: 'Ends',
                              dateTime: _endDateTime,
                              onTap: () => _pickDateTime(false),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 12),

                      // Duration display
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: colors.primary.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.timer, color: colors.primary, size: 20),
                            const SizedBox(width: 12),
                            Text(
                              'Duration: ${_calculateDuration()}',
                              style: text.titleMedium?.copyWith(
                                color: colors.primary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 24),

                      // Color selection
                      _buildSectionHeader('Color', Icons.palette_outlined),
                      const SizedBox(height: 12),
                      _buildColorPicker(),

                      const SizedBox(height: 24),

                      // Category selection
                      _buildSectionHeader('Category', Icons.category_outlined),
                      const SizedBox(height: 12),
                      _buildCategoryPicker(),

                      const SizedBox(height: 24),

                      // Priority
                      _buildSectionHeader('Priority', Icons.flag_outlined),
                      const SizedBox(height: 12),
                      _buildPriorityPicker(),

                      const SizedBox(height: 24),

                      // Flexible toggle
                      _buildSectionHeader('Options', Icons.tune),
                      const SizedBox(height: 12),
                      SwitchListTile(
                        title: Text('Flexible timing', style: text.titleMedium),
                        subtitle: Text('Can be moved if conflicts arise', style: text.bodySmall),
                        value: _isFlexible,
                        onChanged: (value) => setState(() => _isFlexible = value),
                        activeColor: colors.primary,
                        contentPadding: EdgeInsets.zero,
                      ),
                      if (widget.block != null)
                        SwitchListTile(
                          title: Text('Completed', style: text.titleMedium),
                          subtitle: Text('Mark this time block as done', style: text.bodySmall),
                          value: _isCompleted,
                          onChanged: (value) => setState(() => _isCompleted = value),
                          activeColor: colors.primary,
                          contentPadding: EdgeInsets.zero,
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
                                onPressed: _deleteBlock,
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
                              onPressed: _saveBlock,
                              icon: const Icon(Icons.save),
                              label: Text(isEditing ? 'Save Changes' : 'Create Time Block'),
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
    required DateTime dateTime,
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
                Icon(Icons.access_time, size: 18, color: colors.onSurfaceVariant),
                const SizedBox(width: 8),
                Text(
                  DateFormat('MMM d, h:mm a').format(dateTime),
                  style: text.bodyMedium,
                ),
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

  Widget _buildCategoryPicker() {
    final colors = context.colors;
    final text = context.text;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: _categories.map((category) {
        final isSelected = _selectedCategory == category;
        final color = _getCategoryColor(category);
        return ChoiceChip(
          label: Text(category),
          selected: isSelected,
          onSelected: (selected) => setState(() => _selectedCategory = selected ? category : null),
          selectedColor: color.withOpacity(0.2),
          backgroundColor: colors.surfaceContainerHighest,
          labelStyle: text.labelMedium?.copyWith(
            color: isSelected ? color : colors.onSurface,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
          ),
          side: BorderSide(
            color: isSelected ? color : colors.outline,
          ),
        );
      }).toList(),
    );
  }

  Widget _buildPriorityPicker() {
    final colors = context.colors;
    final text = context.text;
    final options = [
      (0, 'Low', colors.onSurfaceVariant),
      (1, 'Medium', const Color(0xFFF59E0B)),
      (2, 'High', colors.error),
    ];

    return Row(
      children: options.map((option) {
        final isSelected = _priority == option.$1;
        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(right: option.$1 == 2 ? 0 : 8),
            child: ChoiceChip(
              label: Text(option.$2),
              selected: isSelected,
              onSelected: (selected) => setState(() => _priority = option.$1),
              selectedColor: option.$3.withOpacity(0.2),
              backgroundColor: colors.surfaceContainerHighest,
              labelStyle: text.labelMedium?.copyWith(
                color: isSelected ? option.$3 : colors.onSurface,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
              ),
              side: BorderSide(
                color: isSelected ? option.$3 : colors.outline,
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildReminderPicker() {
    if (!remindersSupported) return const Text('Reminders are available on phones only.');
    final colors = context.colors;
    final text = context.text;
    final options = [
      ('None', null),
      ('5 min before', const Duration(minutes: 5)),
      ('15 min before', const Duration(minutes: 15)),
      ('30 min before', const Duration(minutes: 30)),
      ('1 hour before', const Duration(hours: 1)),
    ];

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: options.map((option) {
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

  Widget _buildRecurrencePicker() {
    final colors = context.colors;
    final text = context.text;
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Enable recurrence toggle
        SwitchListTile(
          title: Text('Repeat this time block', style: text.titleMedium),
          subtitle: Text('Create recurring instances on a schedule', style: text.bodySmall),
          value: _isRecurring,
          onChanged: (value) => setState(() => _isRecurring = value),
          activeColor: colors.primary,
          contentPadding: EdgeInsets.zero,
        ),
        
        if (_isRecurring) ...[
          const SizedBox(height: 16),
          
          // Frequency picker
          Text('Frequency', style: text.labelMedium?.copyWith(color: colors.onSurfaceVariant)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ('Daily', 'DAILY'),
              ('Weekly', 'WEEKLY'),
              ('Monthly', 'MONTHLY'),
            ].map((option) {
              final isSelected = _recurrenceFrequency == option.$2;
              return ChoiceChip(
                label: Text(option.$1),
                selected: isSelected,
                onSelected: (_) => setState(() => _recurrenceFrequency = option.$2),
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
          ),
          
          const SizedBox(height: 16),
          
          // Interval picker
          Row(
            children: [
              Text('Every', style: text.labelMedium?.copyWith(color: colors.onSurfaceVariant)),
              const SizedBox(width: 12),
              Expanded(
                child: DropdownButtonFormField<int>(
                  value: _recurrenceInterval,
                  decoration: InputDecoration(
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: colors.outline),
                    ),
                  ),
                  items: List.generate(12, (i) => i + 1)
                      .map((i) => DropdownMenuItem(value: i, child: Text('$i')))
                      .toList(),
                  onChanged: (value) => setState(() => _recurrenceInterval = value ?? 1),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                _recurrenceFrequency == 'DAILY' ? 'days' : 
                _recurrenceFrequency == 'WEEKLY' ? 'weeks' : 'months',
                style: text.labelMedium?.copyWith(color: colors.onSurfaceVariant),
              ),
            ],
          ),
          
          const SizedBox(height: 16),
          
          // End date / never ends
          Row(
            children: [
              Expanded(
                child: SwitchListTile(
                  title: Text('Never ends', style: text.titleMedium),
                  subtitle: Text('Repeat indefinitely', style: text.bodySmall),
                  value: _recurrenceNeverEnds,
                  onChanged: (value) => setState(() {
                    _recurrenceNeverEnds = value;
                    if (value) _recurrenceEndDate = null;
                  }),
                  activeColor: colors.primary,
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                ),
              ),
            ],
          ),
          
          if (!_recurrenceNeverEnds) ...[
            const SizedBox(height: 12),
            InkWell(
              onTap: () async {
                final date = await showDatePicker(
                  context: context,
                  initialDate: _recurrenceEndDate ?? _startDateTime.add(const Duration(days: 30)),
                  firstDate: _startDateTime,
                  lastDate: DateTime(2100),
                );
                if (date != null && mounted) {
                  setState(() => _recurrenceEndDate = date);
                }
              },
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
                    Icon(Icons.event, size: 18, color: colors.onSurfaceVariant),
                    const SizedBox(width: 8),
                    Text(
                      'Ends on: ${_recurrenceEndDate != null 
                          ? DateFormat('MMM d, yyyy').format(_recurrenceEndDate!) 
                          : 'Select date'}',
                      style: text.bodyMedium?.copyWith(
                        color: _recurrenceEndDate != null ? colors.onSurface : colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ],
    );
  }

  String _calculateDuration() {
    final diff = _endDateTime.difference(_startDateTime);
    final hours = diff.inHours;
    final minutes = diff.inMinutes % 60;
    if (hours > 0 && minutes > 0) {
      return '${hours}h ${minutes}m';
    } else if (hours > 0) {
      return '${hours}h';
    } else {
      return '${minutes}m';
    }
  }

  Color _getCategoryColor(String category) {
    switch (category.toLowerCase()) {
      case 'work': return const Color(0xFF6366F1);
      case 'personal': return const Color(0xFF06B6D4);
      case 'study': return const Color(0xFFF59E0B);
      case 'health': return const Color(0xFF10B981);
      case 'creative': return const Color(0xFF8B5CF6);
      case 'admin': return const Color(0xFFEC4899);
      case 'break': return const Color(0xFF64748B);
      default: return const Color(0xFF64748B);
    }
  }

  Future<void> _pickDateTime(bool isStart) async {
    final date = await showDatePicker(
      context: context,
      initialDate: isStart ? _startDateTime : _endDateTime,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (date != null && mounted) {
      final time = await showTimePicker(
        context: context,
        initialTime: TimeOfDay.fromDateTime(isStart ? _startDateTime : _endDateTime),
      );
      if (time != null && mounted) {
        setState(() {
          final newDateTime = DateTime(date.year, date.month, date.day, time.hour, time.minute);
          if (isStart) {
            _startDateTime = newDateTime;
            if (_startDateTime.isAfter(_endDateTime)) {
              _endDateTime = _startDateTime.add(const Duration(hours: 1));
      ref.read(settingsDaoProvider).getSetting('default_block_duration').then((v) {
        if (mounted) setState(() => _endDateTime = _startDateTime.add(Duration(minutes: int.tryParse(v ?? '') ?? 60)));
      });
            }
          } else {
            _endDateTime = newDateTime;
            if (_endDateTime.isBefore(_startDateTime)) {
              _startDateTime = _endDateTime.subtract(const Duration(hours: 1));
            }
          }
        });
      }
    }
  }

  Future<void> _saveBlock() async {
    if (!_formKey.currentState!.validate()) return;

    if (_endDateTime.isBefore(_startDateTime) || _endDateTime.isAtSameMomentAs(_startDateTime)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('End time must be after start time')),
      );
      return;
    }

    final blockDao = ref.read(timeBlockDaoProvider);
    final notificationService = NotificationService.instance;

    final durationMinutes = _endDateTime.difference(_startDateTime).inMinutes;
    final blockColor = _selectedColor ?? '#${(_getCategoryColor(_selectedCategory ?? 'default').value & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
    final blockId = widget.block != null ? widget.block!.id : const Uuid().v4();
    
    // Build recurrence rule if recurring
    String? recurrenceRule;
    if (_isRecurring) {
      final buffer = StringBuffer();
      buffer.write('FREQ=$_recurrenceFrequency');
      if (_recurrenceInterval > 1) {
        buffer.write(';INTERVAL=$_recurrenceInterval');
      }
      if (!_recurrenceNeverEnds && _recurrenceEndDate != null) {
        buffer.write(';UNTIL=${_formatRruleDate(_recurrenceEndDate!)}');
      }
      recurrenceRule = buffer.toString();
    }

    final blockCompanion = TimeBlocksCompanion(
      id: Value(blockId),
      title: Value(_titleController.text.trim()),
      description: Value(_descriptionController.text.trim().isEmpty ? null : _descriptionController.text.trim()),
      startTime: Value(_startDateTime),
      endTime: Value(_endDateTime),
      color: Value(blockColor),
      category: Value(_selectedCategory),
      durationMinutes: Value(durationMinutes),
      priority: Value(_priority),
      isFlexible: Value(_isFlexible),
      isCompleted: Value(_isCompleted),
      updatedAt: Value(DateTime.now()),
      isRecurring: Value(_isRecurring),
      recurrenceRule: Value(recurrenceRule),
      recurrenceEndDate: _recurrenceNeverEnds || _recurrenceEndDate == null 
          ? const Value.absent() : Value(_recurrenceEndDate!),
      originalBlockId: widget.block?.originalBlockId != null 
          ? Value(widget.block!.originalBlockId!) 
          : (_isRecurring ? const Value.absent() : const Value.absent()),
    );

    try {
      debugPrint('Saving time block: ${blockCompanion.title.value}');
      debugPrint('Start: ${_startDateTime}, End: ${_endDateTime}, Duration: ${durationMinutes}min');
      debugPrint('Recurrence: $_isRecurring, Rule: $recurrenceRule');
      
      if (widget.block != null) {
        await blockDao.updateTimeBlock(blockCompanion);
        await notificationService.cancelTimeBlockReminders(widget.block!.id);
        debugPrint('Time block updated');
      } else {
        await blockDao.createTimeBlock(blockCompanion);
        debugPrint('Time block created with ID: $blockId');
        
        // Generate recurring instances if this is a recurring block
        if (_isRecurring && recurrenceRule != null) {
          await _generateRecurringInstances(blockDao, blockId, recurrenceRule);
        }
      }

      await ref.read(settingsDaoProvider).setSetting('reminder_$blockId', '${_reminder?.inMinutes ?? -1}');
      // Schedule reminders
      await notificationService.scheduleTimeBlockReminders(
        blockId: blockId,
        title: _titleController.text.trim(),
        blockStartTime: _startDateTime,
        remindersBefore: [if (_reminder != null) _reminder!],
      );

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(widget.block != null ? 'Time block updated' : 'Time block created'),
          ),
        );
      }
    } catch (e, stack) {
      debugPrint('ERROR saving time block: $e');
      debugPrint('Stack: $stack');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  String _formatRruleDate(DateTime date) {
    // Format as YYYYMMDDTHHMMSSZ (UTC)
    final utc = date.toUtc();
    return '${utc.year}${utc.month.toString().padLeft(2, '0')}${utc.day.toString().padLeft(2, '0')}T${utc.hour.toString().padLeft(2, '0')}${utc.minute.toString().padLeft(2, '0')}${utc.second.toString().padLeft(2, '0')}Z';
  }

  Future<void> _generateRecurringInstances(
    TimeBlockDao blockDao, 
    String originalBlockId, 
    String recurrenceRule,
  ) async {
    // Parse the recurrence rule to generate instances
    // For simplicity, we'll generate instances up to 1 year or until end date
    final now = DateTime.now();
    final endDate = _recurrenceNeverEnds 
        ? now.add(const Duration(days: 365)) 
        : _recurrenceEndDate!;
    
    // Calculate color and duration (same as in _saveBlock)
    final durationMinutes = _endDateTime.difference(_startDateTime).inMinutes;
    final blockColor = _selectedColor ?? '#${(_getCategoryColor(_selectedCategory ?? 'default').value & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
    
    // Start from the day after the original block
    DateTime currentDate = _startDateTime.add(_getRecurrenceStep());
    
    while (currentDate.isBefore(endDate) || currentDate.isAtSameMomentAs(endDate)) {
      final instanceId = const Uuid().v4();
      final instanceStart = DateTime(
        currentDate.year, currentDate.month, currentDate.day,
        _startDateTime.hour, _startDateTime.minute,
      );
      final instanceEnd = instanceStart.add(_endDateTime.difference(_startDateTime));
      
      final instanceCompanion = TimeBlocksCompanion(
        id: Value(instanceId),
        title: Value(_titleController.text.trim()),
        description: Value(_descriptionController.text.trim().isEmpty ? null : _descriptionController.text.trim()),
        startTime: Value(instanceStart),
        endTime: Value(instanceEnd),
        color: Value(blockColor),
        category: Value(_selectedCategory),
        durationMinutes: Value(durationMinutes),
        priority: Value(_priority),
        isFlexible: Value(_isFlexible),
        createdAt: Value(DateTime.now()),
        updatedAt: Value(DateTime.now()),
        isRecurring: const Value(false),
        originalBlockId: Value(originalBlockId),
      );
      
      await blockDao.createTimeBlock(instanceCompanion);
      debugPrint('Created recurring instance: $instanceId at $instanceStart');
      
      // Move to next occurrence
      currentDate = _getNextOccurrence(currentDate);
      
      // Safety limit
      if (currentDate.isAfter(now.add(const Duration(days: 365)))) break;
    }
  }

  Duration _getRecurrenceStep() {
    switch (_recurrenceFrequency) {
      case 'DAILY':
        return Duration(days: _recurrenceInterval);
      case 'WEEKLY':
        return Duration(days: 7 * _recurrenceInterval);
      case 'MONTHLY':
        // Approximate - add months by creating new DateTime
        return const Duration(days: 30); // Will be handled in _getNextOccurrence
      default:
        return Duration(days: _recurrenceInterval);
    }
  }

  DateTime _getNextOccurrence(DateTime current) {
    switch (_recurrenceFrequency) {
      case 'DAILY':
        return current.add(Duration(days: _recurrenceInterval));
      case 'WEEKLY':
        return current.add(Duration(days: 7 * _recurrenceInterval));
      case 'MONTHLY':
        return DateTime(current.year, current.month + _recurrenceInterval, current.day);
      default:
        return current.add(Duration(days: _recurrenceInterval));
    }
  }

  Future<void> _deleteBlock() async {
    if (widget.block == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Time Block'),
        content: Text('Are you sure you want to delete "${_titleController.text}"?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
        ],
      ),
    );

    if (confirmed == true) {
      await ref.read(timeBlockDaoProvider).deleteTimeBlock(widget.block!.id);
      await NotificationService.instance.cancelTimeBlockReminders(widget.block!.id);
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Time block deleted')),
        );
      }
    }
  }
}