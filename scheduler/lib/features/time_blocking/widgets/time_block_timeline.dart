import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/database/database.dart';
import '../../../../core/theme/app_theme.dart';

class TimeBlockTimeline extends ConsumerWidget {
  final DateTime date;
  final List<TimeBlock> blocks;
  final Function(TimeBlock) onBlockTap;
  final Function(TimeBlock, bool) onBlockComplete;
  final Function(TimeBlock) onBlockDelete;

  const TimeBlockTimeline({
    super.key,
    required this.date,
    required this.blocks,
    required this.onBlockTap,
    required this.onBlockComplete,
    required this.onBlockDelete,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final text = context.text;

    // Sort blocks by start time
    final sortedBlocks = [...blocks]..sort((a, b) => a.startTime.compareTo(b.startTime));

    if (sortedBlocks.isEmpty) {
      return _buildEmptyState(colors, text);
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
      itemCount: sortedBlocks.length,
      itemBuilder: (context, index) {
        final block = sortedBlocks[index];
        return _buildTimeBlockCard(block, index, colors, text);
      },
    );
  }

  Widget _buildEmptyState(ColorScheme colors, TextTheme text) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.timeline_outlined, size: 40, color: colors.onSurfaceVariant),
            const SizedBox(height: 24),
            Text(
              'No time blocks on this day',
              style: text.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(
              'Plan a focused work session',
              style: text.bodyLarge?.copyWith(color: colors.onSurfaceVariant),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: () => onBlockTap(TimeBlock(
                id: '',
                title: '',
                startTime: date,
                endTime: date.add(const Duration(hours: 1)),
                durationMinutes: 60,
                isCompleted: false,
                isFlexible: false,
                priority: 0,
                createdAt: DateTime.now(),
                updatedAt: DateTime.now(),
                isDeleted: false,
                isRecurring: false,
              )),
              icon: const Icon(Icons.add),
              label: const Text('Add Time Block'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTimeBlockCard(TimeBlock block, int index, ColorScheme colors, TextTheme text) {
    final blockColor = block.color?.startsWith('#') == true
        ? Color(int.parse(block.color!.replaceFirst('#', '0xFF')))
        : _getCategoryColor(block.category ?? 'work');
    
    final startTime = DateFormat.jm().format(block.startTime);
    final endTime = DateFormat.jm().format(block.endTime);

    return Dismissible(
      key: Key(block.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        decoration: BoxDecoration(
          color: colors.error,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Icon(Icons.delete, color: colors.onError, size: 28),
      ),
      confirmDismiss: (_) async {
        onBlockDelete(block); // asks first; the stream removes the card
        return false;
      },
      child: Card(
        margin: const EdgeInsets.only(bottom: 12),
        child: InkWell(
          onTap: () => onBlockTap(block),
          borderRadius: BorderRadius.circular(16),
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
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: blockColor.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '$startTime - $endTime',
                              style: text.labelSmall?.copyWith(
                                color: blockColor,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          if (block.category != null) ...[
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
                  onChanged: (value) => onBlockComplete(block, value ?? false),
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

  Color _getCategoryColor(String category) {
    switch (category) {
      case 'work':
        return const Color(0xFF6366F1);
      case 'personal':
        return const Color(0xFF06B6D4);
      case 'study':
        return const Color(0xFF8B5CF6);
      case 'health':
        return const Color(0xFF10B981);
      case 'creative':
        return const Color(0xFFF59E0B);
      default:
        return const Color(0xFF6366F1);
    }
  }
}