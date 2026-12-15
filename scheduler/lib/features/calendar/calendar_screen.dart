import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:intl/intl.dart';
import 'package:drift/drift.dart' hide Column;

import '../../core/providers/app_providers.dart';
import '../../core/database/database.dart';
import '../../core/theme/app_theme.dart';
import '../../core/services/notification_service.dart';
import '../time_blocking/time_blocking_screen.dart';
import 'widgets/calendar_header.dart';
import 'widgets/event_list_item.dart';
import 'widgets/event_bottom_sheet.dart';
import 'widgets/add_event_fab.dart';

class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> with TickerProviderStateMixin {
  late TabController _tabController;
  CalendarFormat _calendarFormat = CalendarFormat.month;
  DateTime _focusedDay = DateTime.now();
  DateTime _selectedDay = DateTime.now();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _selectedDay = ref.read(selectedDateProvider);
    _focusedDay = _selectedDay;
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = context.text;
    final selectedDate = ref.watch(selectedDateProvider);
    ref.listen<DateTime>(selectedDateProvider, (previous, next) {
      if (!DateUtils.isSameDay(next, _selectedDay)) {
        setState(() {
          _selectedDay = next;
          _focusedDay = next;
        });
      }
    });
    final viewMode = ref.watch(calendarViewModeProvider);

    return Scaffold(
      backgroundColor: colors.surface,
      body: SafeArea(
        child: LayoutBuilder(
         builder: (context, constraints) => Column(
          children: [
            // Calendar Header with Month/Week/Day tabs
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: constraints.maxHeight * 0.65),
              child: SingleChildScrollView(child: CalendarHeader(
              focusedDay: _focusedDay,
              selectedDay: _selectedDay,
              calendarFormat: _calendarFormat,
              onFormatChanged: (format) {
                setState(() => _calendarFormat = format);
              },
              onDaySelected: (selectedDay, focusedDay) {
                setState(() {
                  _selectedDay = selectedDay;
                  _focusedDay = focusedDay;
                });
                ref.read(selectedDateProvider.notifier).setDate(selectedDay);
              },
              onPageChanged: (focusedDay) {
                setState(() => _focusedDay = focusedDay);
              },
            )),
            ),

            // Tab Bar: Events | Time Blocks
            Container(
              color: colors.surface,
              child: TabBar(
                controller: _tabController,
                tabs: const [
                  Tab(text: 'Events'),
                  Tab(text: 'Time Blocks'),
                ],
                indicatorColor: colors.primary,
                labelColor: colors.primary,
                unselectedLabelColor: colors.onSurfaceVariant,
              ),
            ),

            // Tab Content
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  // Events Tab
                  _buildEventsTab(),
                  // Time Blocks Tab
                  _buildTimeBlocksTab(),
                ],
              ),
            ),
          ],
         ),
        ),
      ),
      floatingActionButton: const AddEventFab(),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
    );
  }

  Widget _buildEventsTab() {
    final eventsAsync = ref.watch(eventsForDayProvider(_selectedDay));
    
    return eventsAsync.when(
      data: (events) {
        if (events.isEmpty) {
          return _buildEmptyState(
            icon: Icons.event_note_outlined,
            title: 'No events on this day',
            subtitle: 'Tap + to add your first event',
          );
        }
        
        return ListView.builder(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          itemCount: events.length,
          itemBuilder: (context, index) {
            final event = events[index];
            return EventListItem(
              event: event,
              onTap: () => _showEventBottomSheet(event),
              onDelete: () => _deleteEvent(event),
              onToggleComplete: (done) => _toggleEventCompletion(event, done),
            );
          },
        );
      },
      loading: () => _buildLoadingState(),
      error: (error, stack) => _buildErrorState(error.toString()),
    );
  }

  Widget _buildTimeBlocksTab() {
    final blocksAsync = ref.watch(timeBlocksForDayProvider(_selectedDay));
    
    return blocksAsync.when(
      data: (blocks) {
        if (blocks.isEmpty) {
          return _buildEmptyState(
            icon: Icons.schedule_outlined,
            title: 'No time blocks on this day',
            subtitle: 'Create focused work sessions',
            actionLabel: 'Add Time Block',
            onAction: () => _navigateToTimeBlocking(),
          );
        }
        
        return ListView.builder(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          itemCount: blocks.length,
          itemBuilder: (context, index) {
            final block = blocks[index];
            return _buildTimeBlockItem(block, index);
          },
        );
      },
      loading: () => _buildLoadingState(),
      error: (error, stack) => _buildErrorState(error.toString()),
    );
  }

  Widget _buildTimeBlockItem(TimeBlock block, int index) {
    final colors = context.colors;
    final text = context.text;
    final blockColor = block.color?.startsWith('#') == true ? Color(int.parse(block.color!.replaceFirst('#', '0xFF'))) : colors.primary;
    
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.outline),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => _showTimeBlockBottomSheet(block),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                // Time indicator
                Container(
                  width: 4,
                  height: 60,
                  decoration: BoxDecoration(
                    color: blockColor,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 16),
                // Content
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: blockColor.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              _formatTimeRange(block.startTime, block.endTime),
                              style: text.labelSmall?.copyWith(
                                color: blockColor,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          if (block.category != null) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: colors.surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                block.category!,
                                style: text.labelSmall?.copyWith(
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        block.title,
                        style: text.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          decoration: block.isCompleted ? TextDecoration.lineThrough : null,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (block.description != null && block.description!.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          block.description!,
                          style: text.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ],
                  ),
                ),
                // Completion checkbox
                Checkbox(
                  value: block.isCompleted,
                  onChanged: (value) => _toggleTimeBlockCompletion(block, value ?? false),
                  activeColor: blockColor,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState({
    required IconData icon,
    required String title,
    required String subtitle,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Icon(icon, size: 40, color: context.colors.onSurfaceVariant),
            const SizedBox(height: 12),
            Text(title, style: context.text.titleMedium, textAlign: TextAlign.center),
            const SizedBox(height: 4),
            Text(subtitle, style: context.text.bodyMedium, textAlign: TextAlign.center),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 16),
              FilledButton.tonal(onPressed: onAction, child: Text(actionLabel)),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildLoadingState() {
    final colors = context.colors;
    return Center(
      child: CircularProgressIndicator(color: colors.primary),
    );
  }

  Widget _buildErrorState(String error) {
    final colors = context.colors;
    final text = context.text;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline, size: 48, color: colors.error),
            const SizedBox(height: 16),
            Text('Error loading data', style: text.titleLarge),
            const SizedBox(height: 8),
            Text(error, style: text.bodyMedium?.copyWith(color: colors.onSurfaceVariant), textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => ref.invalidate(eventsForDayProvider(_selectedDay)),
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }

  void _showEventBottomSheet(Event? event) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => EventBottomSheet(event: event),
    );
  }

  void _showTimeBlockBottomSheet(TimeBlock block) {
    // Navigate to time blocking screen with the block selected
    _navigateToTimeBlocking(initialBlock: block);
  }

  void _navigateToTimeBlocking({TimeBlock? initialBlock}) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => TimeBlockingScreen(initialBlock: initialBlock),
      ),
    );
  }

  Future<void> _deleteEvent(Event event) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Event'),
        content: Text('Are you sure you want to delete "${event.title}"?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
        ],
      ),
    );

    if (confirmed == true) {
      await ref.read(eventDaoProvider).deleteEvent(event.id);
      // Cancel notifications
      await NotificationService.instance.cancelEventReminders(event.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Event deleted')),
        );
      }
    }
  }

  Future<void> _toggleTimeBlockCompletion(TimeBlock block, bool completed) async {
    await ref.read(timeBlockDaoProvider).updateTimeBlock(
      TimeBlocksCompanion(
        id: Value(block.id),
        isCompleted: Value(completed),
        updatedAt: Value(DateTime.now()),
      ),
    );
    if (completed) await NotificationService.instance.cancelTimeBlockReminders(block.id);
  }

  Future<void> _toggleEventCompletion(Event event, bool completed) async {
    await ref.read(eventDaoProvider).updateEvent(
      EventsCompanion(
        id: Value(event.id),
        isCompleted: Value(completed),
        updatedAt: Value(DateTime.now()),
      ),
    );
    if (completed) await NotificationService.instance.cancelEventReminders(event.id);
  }

  String _formatTimeRange(DateTime start, DateTime end) {
    final format = DateFormat.jm();
    return '${format.format(start)} - ${format.format(end)}';
  }
}