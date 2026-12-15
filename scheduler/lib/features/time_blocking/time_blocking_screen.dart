import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:intl/intl.dart';
import 'package:drift/drift.dart' hide Column;

import '../../core/providers/app_providers.dart';
import '../../core/database/database.dart';
import '../../core/theme/app_theme.dart';
import '../../core/services/notification_service.dart';
import 'widgets/time_chart.dart';
import 'widgets/add_time_block_bottom_sheet.dart';

class TimeBlockingScreen extends ConsumerStatefulWidget {
  final TimeBlock? initialBlock;

  const TimeBlockingScreen({super.key, this.initialBlock});

  @override
  ConsumerState<TimeBlockingScreen> createState() => _TimeBlockingScreenState();
}

class _TimeBlockingScreenState extends ConsumerState<TimeBlockingScreen> with TickerProviderStateMixin {
  late TabController _tabController;
  DateTime _selectedDate = DateTime.now();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    final initial = widget.initialBlock;
    _selectedDate = initial?.startTime ?? ref.read(selectedDateProvider);
    if (initial != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _showEditTimeBlockSheet(initial));
    }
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

    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        title: Text('Time Blocking'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Timeline'),
            Tab(text: 'Analytics'),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.calendar_today),
            onPressed: _pickDate,
            tooltip: 'Select Date',
          ),
        ],
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildTimelineTab(),
          _buildAnalyticsTab(),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _showAddTimeBlockSheet,
        child: const Icon(Icons.add),
      ),
    );
  }

  Widget _buildTimelineTab() {
    final blocksAsync = ref.watch(timeBlocksForDayProvider(_selectedDate));
    final prefsAsync = ref.watch(timeBlockingPreferencesProvider);

    return Column(
      children: [
        // Date header
        Container(
          padding: const EdgeInsets.all(16),
          color: context.colors.surface,
          child: Row(
            children: [
              Expanded(
                child: Text(
                  DateFormat.MMMEd().format(_selectedDate),
                  style: context.text.titleLarge?.copyWith(fontWeight: FontWeight.w600),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.chevron_left),
                    onPressed: () => setState(() => _selectedDate = _selectedDate.subtract(const Duration(days: 1))),
                  ),
                  IconButton(
                    icon: const Icon(Icons.chevron_right),
                    onPressed: () => setState(() => _selectedDate = _selectedDate.add(const Duration(days: 1))),
                  ),
                  TextButton(
                    onPressed: () => setState(() => _selectedDate = DateTime.now()),
                    child: const Text('Today'),
                  ),
                ],
              ),
            ],
          ),
        ),

        // Timeline
        Expanded(
          child: blocksAsync.when(
            data: (blocks) => TimeChart(
              date: _selectedDate,
              blocks: blocks,
              onBlockTap: _showEditTimeBlockSheet,
              onBlockComplete: _toggleBlockCompletion,
              onBlockMove: _moveBlock,
              onAddAt: (hour) => _showAddTimeBlockSheet(
                start: DateTime(_selectedDate.year, _selectedDate.month, _selectedDate.day, hour),
              ),
            ),
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, stack) => Center(child: Text('Error: $error')),
          ),
        ),
      ],
    );
  }

  Widget _buildAnalyticsTab() {
    final completedBlocksAsync = ref.watch(completedBlocksForRangeFutureProvider(
      start: DateTime(_selectedDate.year, _selectedDate.month, _selectedDate.day - 6),
      end: DateTime(_selectedDate.year, _selectedDate.month, _selectedDate.day + 1),
    ));

    return completedBlocksAsync.when(
      data: (blocks) => _buildAnalyticsContent(blocks),
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, stack) => Center(child: Text('Error: $error')),
    );
  }

  Widget _buildAnalyticsContent(List<TimeBlock> completedBlocks) {
    final colors = context.colors;
    final text = context.text;
    
    // Calculate stats
    final totalBlocks = completedBlocks.length;
    final totalMinutes = completedBlocks.fold<int>(0, (sum, b) => sum + b.durationMinutes);
    final totalHours = (totalMinutes / 60).toStringAsFixed(1);
    
    // Category breakdown
    final categoryMap = <String, int>{};
    for (final block in completedBlocks) {
      final cat = block.category ?? 'Uncategorized';
      categoryMap[cat] = (categoryMap[cat] ?? 0) + block.durationMinutes;
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Summary cards
          Row(
            children: [
              Expanded(child: _buildStatCard('Total Blocks', '$totalBlocks', Icons.schedule, colors.primary)),
              const SizedBox(width: 12),
              Expanded(child: _buildStatCard('Total Hours', totalHours, Icons.timer, colors.primary)),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: _buildStatCard('Avg/Block', '${totalBlocks > 0 ? (totalMinutes / totalBlocks).round() : 0} min', Icons.analytics, colors.primary)),
              const SizedBox(width: 12),
              Expanded(child: _buildStatCard('This Week', '${completedBlocks.where((b) => b.startTime.isAfter(_selectedDate.subtract(const Duration(days: 7)))).length}', Icons.date_range, colors.primary)),
            ],
          ),

          const SizedBox(height: 24),

          // Category breakdown
          Text('By Category', style: text.titleLarge?.copyWith(fontWeight: FontWeight.w600)),
          const SizedBox(height: 12),
          ...categoryMap.entries.map((entry) {
            final percentage = totalMinutes > 0 ? (entry.value / totalMinutes) : 0.0;
            return _buildCategoryRow(entry.key, entry.value, percentage, colors).animate().fadeIn(delay: (300 + categoryMap.keys.toList().indexOf(entry.key) * 50).ms);
          }).toList(),

          const SizedBox(height: 24),

          // Weekly chart placeholder
          Text('Weekly Progress', style: text.titleLarge?.copyWith(fontWeight: FontWeight.w600)),
          const SizedBox(height: 12),
          Container(
            height: 200,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: colors.outline),
            ),
            child: Center(
              child: Text(
                'Chart coming soon',
                style: text.bodyLarge?.copyWith(color: colors.onSurfaceVariant),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard(String title, String value, IconData icon, Color color) {
    final colors = context.colors;
    final text = context.text;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: color, size: 20),
              ),
              const Spacer(),
            ],
          ),
          const SizedBox(height: 12),
          Text(value, style: text.headlineMedium?.copyWith(fontWeight: FontWeight.w700)),
          Text(title, style: text.bodyMedium?.copyWith(color: colors.onSurfaceVariant)),
        ],
      ),
    );
  }

  Widget _buildCategoryRow(String category, int minutes, double percentage, ColorScheme colors) {
    final text = context.text;
    final color = _getCategoryColor(category);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(width: 12, height: 12, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
                  const SizedBox(width: 8),
                  Text(category, style: text.titleMedium?.copyWith(fontWeight: FontWeight.w500)),
                ],
              ),
              Text('${(minutes / 60).toStringAsFixed(1)}h', style: text.bodyMedium?.copyWith(color: colors.onSurfaceVariant)),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: percentage,
              backgroundColor: colors.surfaceContainerHighest,
              valueColor: AlwaysStoppedAnimation<Color>(color),
              minHeight: 8,
            ),
          ),
        ],
      ),
    );
  }

  Color _getCategoryColor(String category) {
    switch (category.toLowerCase()) {
      case 'work': return const Color(0xFF6366F1);
      case 'personal': return const Color(0xFF06B6D4);
      case 'study': return const Color(0xFFF59E0B);
      case 'health': return const Color(0xFF10B981);
      case 'creative': return const Color(0xFF8B5CF6);
      default: return const Color(0xFF64748B);
    }
  }

  void _showAddTimeBlockSheet({DateTime? start}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => AddTimeBlockBottomSheet(selectedDate: _selectedDate, initialStart: start),
    );
  }

  void _showEditTimeBlockSheet(TimeBlock block) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => AddTimeBlockBottomSheet(
        selectedDate: _selectedDate,
        block: block.id.isEmpty ? null : block,
      ),
    );
  }

  Future<void> _moveBlock(TimeBlock block, DateTime start, DateTime end) async {
    await ref.read(timeBlockDaoProvider).updateTimeBlock(
          TimeBlocksCompanion(
            id: Value(block.id),
            startTime: Value(start),
            endTime: Value(end),
            durationMinutes: Value(end.difference(start).inMinutes),
            updatedAt: Value(DateTime.now()),
          ),
        );
    if (!remindersSupported || block.isCompleted) return;
    try {
      // Reminders were set for the old time, so set them again for the new one
      final saved = await ref.read(settingsDaoProvider).getSetting('reminder_${block.id}');
      final minutes = int.tryParse(saved ?? '') ?? 15;
      await NotificationService.instance.cancelTimeBlockReminders(block.id);
      if (minutes >= 0) {
        await NotificationService.instance.scheduleTimeBlockReminders(
          blockId: block.id,
          title: block.title,
          blockStartTime: start,
          remindersBefore: [Duration(minutes: minutes)],
        );
      }
    } catch (e) {
      debugPrint('Could not update reminders: $e');
    }
  }

  Future<void> _toggleBlockCompletion(TimeBlock block, bool completed) async {
    await ref.read(timeBlockDaoProvider).updateTimeBlock(
      TimeBlocksCompanion(
        id: Value(block.id),
        isCompleted: Value(completed),
        updatedAt: Value(DateTime.now()),
      ),
    );
    if (completed) await NotificationService.instance.cancelTimeBlockReminders(block.id);
    ref.invalidate(completedBlocksForRangeFutureProvider);
  }

  Future<void> _deleteTimeBlock(TimeBlock block) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Time Block'),
        content: Text('Are you sure you want to delete "${block.title}"?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
        ],
      ),
    );

    if (confirmed == true) {
      await ref.read(timeBlockDaoProvider).deleteTimeBlock(block.id);
      await NotificationService.instance.cancelTimeBlockReminders(block.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Time block deleted')),
        );
      }
    }
  }

  Future<void> _pickDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (date != null) {
      setState(() => _selectedDate = date);
    }
  }
}