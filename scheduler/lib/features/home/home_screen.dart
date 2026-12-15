import 'dart:async';

import 'package:drift/drift.dart' hide Column;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/database/database.dart';
import '../../core/providers/app_providers.dart';
import '../../core/services/notification_service.dart';
import '../../core/theme/app_theme.dart';
import '../calendar/widgets/event_bottom_sheet.dart';
import '../time_blocking/widgets/add_time_block_bottom_sheet.dart';

/// One row on the home page: either an event or a time block.
class _Item {
  _Item.event(Event e)
      : event = e,
        block = null,
        id = e.id,
        title = e.title,
        start = e.startTime,
        end = e.endTime,
        done = e.isCompleted,
        hex = e.color;

  _Item.block(TimeBlock b)
      : event = null,
        block = b,
        id = b.id,
        title = b.title,
        start = b.startTime,
        end = b.endTime,
        done = b.isCompleted,
        hex = b.color;

  final Event? event;
  final TimeBlock? block;
  final String id;
  final String title;
  final DateTime start;
  final DateTime end;
  final bool done;
  final String? hex;

  bool get isBlock => block != null;
}

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key, required this.onOpenDay});

  /// Called when a day in the week strip is tapped (opens it in the Calendar).
  final void Function(DateTime day) onOpenDay;

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  Timer? _clock;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

  List<_Item> _itemsFor(DateTime day) {
    final events = ref.watch(eventsForDayProvider(day)).valueOrNull ?? const <Event>[];
    final blocks = ref.watch(timeBlocksForDayProvider(day)).valueOrNull ?? const <TimeBlock>[];
    return [
      for (final e in events) _Item.event(e),
      for (final b in blocks) _Item.block(b),
    ]..sort((a, b) => a.start.compareTo(b.start));
  }

  Color _color(_Item item, ColorScheme scheme) {
    final hex = item.hex;
    if (hex != null && hex.startsWith('#') && hex.length == 7) {
      final value = int.tryParse(hex.substring(1), radix: 16);
      if (value != null) return Color(0xFF000000 | value);
    }
    return item.isBlock ? scheme.tertiary : scheme.primary;
  }

  Future<void> _toggle(_Item item, bool done) async {
    if (item.isBlock) {
      await ref.read(timeBlockDaoProvider).updateTimeBlock(
            TimeBlocksCompanion(id: Value(item.id), isCompleted: Value(done), updatedAt: Value(DateTime.now())),
          );
      if (done) await NotificationService.instance.cancelTimeBlockReminders(item.id);
    } else {
      await ref.read(eventDaoProvider).updateEvent(
            EventsCompanion(id: Value(item.id), isCompleted: Value(done), updatedAt: Value(DateTime.now())),
          );
      if (done) await NotificationService.instance.cancelEventReminders(item.id);
    }
  }

  void _sheet(Widget sheet) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => sheet,
    );
  }

  void _edit(_Item item) => _sheet(
        item.isBlock
            ? AddTimeBlockBottomSheet(selectedDate: item.start, block: item.block)
            : EventBottomSheet(event: item.event),
      );

  void _addEvent() {
    ref.read(selectedDateProvider.notifier).today();
    _sheet(const EventBottomSheet());
  }

  void _addBlock() {
    final now = DateTime.now();
    _sheet(AddTimeBlockBottomSheet(
      selectedDate: now,
      initialStart: DateTime(now.year, now.month, now.day, now.hour < 23 ? now.hour + 1 : 23),
    ));
  }

  String _until(Duration d) {
    final m = d.inMinutes;
    if (m < 60) return '$m min';
    final h = m ~/ 60;
    return m % 60 == 0 ? '$h h' : '$h h ${m % 60} min';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = context.text;

    final today = _day(_now);
    final yesterday = DateTime(today.year, today.month, today.day - 1);
    final weekStart = DateTime(today.year, today.month, today.day - (today.weekday - 1));
    final week = [for (var i = 0; i < 7; i++) DateTime(weekStart.year, weekStart.month, weekStart.day + i)];

    final byDay = <DateTime, List<_Item>>{
      for (final d in {...week, yesterday}) d: _itemsFor(d),
    };
    final todayItems = byDay[today] ?? const <_Item>[];
    final doneToday = todayItems.where((i) => i.done).length;

    final upcoming = todayItems.where((i) => !i.done && i.end.isAfter(_now)).toList();
    final next = upcoming.isEmpty ? null : upcoming.first;

    final overdue = [...?byDay[yesterday], ...todayItems].where((i) => !i.done && i.end.isBefore(_now)).toList();

    final weekItems = [for (final d in week) ...?byDay[d]];
    final blockedMinutes = weekItems.where((i) => i.isBlock).fold<int>(0, (sum, i) => sum + i.end.difference(i.start).inMinutes);
    final weekDone = weekItems.where((i) => i.done).length;

    final hour = _now.hour;
    final greeting = hour < 12 ? 'Good morning' : (hour < 17 ? 'Good afternoon' : 'Good evening');

    Widget card(Widget child, {Color? color}) => Card(
          margin: EdgeInsets.zero,
          color: color,
          child: Padding(padding: const EdgeInsets.all(16), child: child),
        );

    Widget row(_Item item, {bool showDay = false}) {
      final range = '${DateFormat.jm().format(item.start)} - ${DateFormat.jm().format(item.end)}';
      return InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => _edit(item),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(
            children: [
              Checkbox(value: item.done, onChanged: (v) => _toggle(item, v ?? false)),
              Container(
                width: 4,
                height: 32,
                decoration: BoxDecoration(color: _color(item, colors), borderRadius: BorderRadius.circular(2)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.titleSmall?.copyWith(decoration: item.done ? TextDecoration.lineThrough : null),
                    ),
                    Text(
                      showDay ? '${DateFormat.MMMd().format(item.start)}, $range' : range,
                      style: text.bodySmall?.copyWith(color: colors.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              Icon(item.isBlock ? Icons.schedule : Icons.event, size: 18, color: colors.onSurfaceVariant),
              const SizedBox(width: 8),
            ],
          ),
        ),
      );
    }

    final header = Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(greeting, style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
              Text(DateFormat.MMMMEEEEd().format(_now), style: text.bodyMedium?.copyWith(color: colors.onSurfaceVariant)),
            ],
          ),
        ),
        SizedBox(
          width: 56,
          height: 56,
          child: Stack(
            alignment: Alignment.center,
            children: [
              SizedBox.expand(
                child: CircularProgressIndicator(
                  value: todayItems.isEmpty ? 0 : doneToday / todayItems.length,
                  strokeWidth: 6,
                  backgroundColor: colors.surfaceContainerHighest,
                ),
              ),
              Text('$doneToday/${todayItems.length}', style: text.labelMedium),
            ],
          ),
        ),
      ],
    );

    final nextCard = next == null
        ? card(Row(children: [
            Icon(Icons.check_circle_outline, color: colors.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                todayItems.isEmpty ? 'Nothing planned for today' : "You're all caught up",
                style: text.titleMedium,
              ),
            ),
          ]))
        : card(
            color: colors.primaryContainer,
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  next.start.isBefore(_now) ? 'Happening now' : 'Up next in ${_until(next.start.difference(_now))}',
                  style: text.labelLarge?.copyWith(color: colors.onPrimaryContainer),
                ),
                const SizedBox(height: 4),
                Text(next.title, style: text.titleLarge?.copyWith(color: colors.onPrimaryContainer, fontWeight: FontWeight.w700)),
                Text(
                  '${DateFormat.jm().format(next.start)} - ${DateFormat.jm().format(next.end)}',
                  style: text.bodyMedium?.copyWith(color: colors.onPrimaryContainer),
                ),
                const SizedBox(height: 12),
                Row(children: [
                  FilledButton(onPressed: () => _toggle(next, true), child: const Text('Mark done')),
                  const SizedBox(width: 8),
                  TextButton(onPressed: () => _edit(next), child: const Text('Open')),
                ]),
              ],
            ),
          );

    final quickAdd = Row(
      children: [
        Expanded(child: FilledButton.tonalIcon(onPressed: _addEvent, icon: const Icon(Icons.add), label: const Text('Event'))),
        const SizedBox(width: 12),
        Expanded(child: FilledButton.tonalIcon(onPressed: _addBlock, icon: const Icon(Icons.add), label: const Text('Time block'))),
      ],
    );

    final todayCard = card(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text("Today's schedule", style: text.titleMedium),
          const SizedBox(height: 8),
          if (todayItems.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text('Nothing yet. Add an event or time block above.', style: text.bodyMedium?.copyWith(color: colors.onSurfaceVariant)),
            )
          else
            for (final item in todayItems) row(item),
        ],
      ),
    );

    final overdueCard = overdue.isEmpty
        ? null
        : card(
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Overdue', style: text.titleMedium?.copyWith(color: colors.error)),
                const SizedBox(height: 8),
                for (final item in overdue.take(5)) row(item, showDay: !DateUtils.isSameDay(item.start, today)),
                if (overdue.length > 5)
                  Padding(
                    padding: const EdgeInsets.only(left: 12, top: 4),
                    child: Text('+${overdue.length - 5} more', style: text.bodySmall),
                  ),
              ],
            ),
          );

    final weekCard = card(
      Row(
        children: [
          for (final d in week)
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => widget.onOpenDay(d),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    color: d == today ? colors.primaryContainer : null,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    children: [
                      Text(DateFormat.E().format(d).substring(0, 1), style: text.labelSmall?.copyWith(color: colors.onSurfaceVariant)),
                      const SizedBox(height: 4),
                      Text('${d.day}', style: text.titleSmall?.copyWith(fontWeight: d == today ? FontWeight.w700 : null)),
                      const SizedBox(height: 6),
                      SizedBox(
                        height: 6,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            for (var i = 0; i < (byDay[d]?.length ?? 0).clamp(0, 3); i++)
                              Container(
                                width: 5,
                                height: 5,
                                margin: const EdgeInsets.symmetric(horizontal: 1),
                                decoration: BoxDecoration(color: colors.primary, shape: BoxShape.circle),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );

    Widget stat(String value, String label) => Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(value, style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
              Text(label, style: text.bodySmall?.copyWith(color: colors.onSurfaceVariant)),
            ],
          ),
        );

    final statsCard = card(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('This week', style: text.titleMedium),
          const SizedBox(height: 12),
          Row(children: [
            stat('${(blockedMinutes / 60).toStringAsFixed(1)} h', 'Time blocked'),
            stat(weekItems.isEmpty ? '-' : '${(weekDone * 100 / weekItems.length).round()}%', 'Completed ($weekDone of ${weekItems.length})'),
          ]),
        ],
      ),
    );

    List<Widget> spaced(List<Widget?> children) => [
          for (final w in children.whereType<Widget>()) ...[w, const SizedBox(height: 16)],
        ];

    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 700;
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              child: wide
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 3, child: Column(children: spaced([header, todayCard, overdueCard]))),
                        const SizedBox(width: 16),
                        Expanded(flex: 2, child: Column(children: spaced([nextCard, quickAdd, weekCard, statsCard]))),
                      ],
                    )
                  : Column(children: spaced([header, nextCard, quickAdd, overdueCard, todayCard, weekCard, statsCard])),
            );
          },
        ),
      ),
    );
  }
}
