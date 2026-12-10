import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:intl/intl.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/database/database.dart' as db;

class CalendarHeader extends ConsumerWidget {
  final DateTime focusedDay;
  final DateTime selectedDay;
  final CalendarFormat calendarFormat;
  final ValueChanged<CalendarFormat> onFormatChanged;
  final Function(DateTime, DateTime) onDaySelected;
  final ValueChanged<DateTime> onPageChanged;

  const CalendarHeader({
    super.key,
    required this.focusedDay,
    required this.selectedDay,
    required this.calendarFormat,
    required this.onFormatChanged,
    required this.onDaySelected,
    required this.onPageChanged,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final text = context.text;
    final showWeekends = ref.watch(showWeekendsSettingProvider).valueOrNull ?? true;
    final weekStart = ref.watch(weekStartSettingProvider).valueOrNull ?? 'monday';
    final compactView = ref.watch(compactViewSettingProvider).valueOrNull == 'true';

    return Container(
      color: colors.surface,
      child: Column(
        children: [
          // Month title and navigation
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 8, 8),
            child: Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: () => _showMonthYearPicker(context),
                    child: Text(DateFormat.yMMMM().format(focusedDay), style: text.titleLarge),
                  ),
                ),
                TextButton(
                  onPressed: () {
                    final now = DateTime.now();
                    onDaySelected(now, now);
                  },
                  child: const Text('Today'),
                ),
                IconButton(icon: const Icon(Icons.chevron_left), onPressed: () => _step(-1), tooltip: 'Previous'),
                IconButton(icon: const Icon(Icons.chevron_right), onPressed: () => _step(1), tooltip: 'Next'),
              ],
            ),
          ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SegmentedButton<CalendarFormat>(
              showSelectedIcon: false,
              style: SegmentedButton.styleFrom(visualDensity: VisualDensity.compact),
              segments: const [
                ButtonSegment(value: CalendarFormat.week, label: Text('Week')),
                ButtonSegment(value: CalendarFormat.twoWeeks, label: Text('2 Wk')),
                ButtonSegment(value: CalendarFormat.month, label: Text('Month')),
              ],
              selected: {calendarFormat},
              onSelectionChanged: (s) => onFormatChanged(s.first),
            ),
          ),
          const SizedBox(height: 8),

          // TableCalendar widget
          TableCalendar<db.Event>(
            firstDay: DateTime.utc(2000, 1, 1),
            lastDay: DateTime.utc(2100, 12, 31),
            focusedDay: focusedDay,
            calendarFormat: calendarFormat,
            selectedDayPredicate: (day) => isSameDay(selectedDay, day),
            onDaySelected: onDaySelected,
            onFormatChanged: onFormatChanged,
            onPageChanged: onPageChanged,
            headerVisible: false,
            rowHeight: compactView ? 40 : 52,
            availableGestures: AvailableGestures.horizontalSwipe,
            eventLoader: (day) => [], // Events loaded separately
            startingDayOfWeek: weekStart == 'sunday' ? StartingDayOfWeek.sunday : StartingDayOfWeek.monday,
            availableCalendarFormats: const {
              CalendarFormat.month: 'Month',
              CalendarFormat.twoWeeks: '2 Weeks',
              CalendarFormat.week: 'Week',
            },
            calendarStyle: CalendarStyle(
              outsideDaysVisible: true,
              weekendTextStyle: text.bodyMedium?.copyWith(
                color: colors.onSurfaceVariant,
              ) ?? const TextStyle(),
              holidayTextStyle: text.bodyMedium?.copyWith(
                color: colors.onSurfaceVariant,
              ) ?? const TextStyle(),
              todayDecoration: BoxDecoration(
                color: colors.primary.withOpacity(0.2),
                shape: BoxShape.circle,
              ),
              selectedDecoration: BoxDecoration(
                color: colors.primary,
                shape: BoxShape.circle,
              ),
              selectedTextStyle: text.bodyMedium?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ) ?? const TextStyle(),
              todayTextStyle: text.bodyMedium?.copyWith(
                color: colors.primary,
                fontWeight: FontWeight.w600,
              ) ?? const TextStyle(),
              defaultTextStyle: text.bodyMedium?.copyWith(
                color: colors.onSurface,
              ) ?? const TextStyle(),
              outsideTextStyle: text.bodyMedium?.copyWith(
                color: colors.onSurfaceVariant.withOpacity(0.5),
              ) ?? const TextStyle(),
              cellMargin: const EdgeInsets.all(4),
              cellPadding: const EdgeInsets.all(4),
              markersMaxCount: 3,
              markerDecoration: BoxDecoration(
                color: colors.primary,
                shape: BoxShape.circle,
              ),
              markerSize: 6,
              markerMargin: const EdgeInsets.symmetric(horizontal: 1.5),
            ),
            headerStyle: HeaderStyle(
              formatButtonVisible: false,
              titleCentered: true,
              titleTextStyle: text.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ) ?? const TextStyle(),
              leftChevronIcon: Icon(Icons.chevron_left, color: colors.onSurface),
              rightChevronIcon: Icon(Icons.chevron_right, color: colors.onSurface),
              headerPadding: EdgeInsets.zero,
              headerMargin: EdgeInsets.zero,
            ),
            daysOfWeekStyle: DaysOfWeekStyle(
              weekdayStyle: text.labelSmall?.copyWith(
                color: colors.onSurfaceVariant,
                fontWeight: FontWeight.w500,
              ) ?? const TextStyle(),
              weekendStyle: text.labelSmall?.copyWith(
                color: colors.onSurfaceVariant,
                fontWeight: FontWeight.w500,
              ) ?? const TextStyle(),
            ),
          ),

          const SizedBox(height: 8),
        ],
      ),
    );
  }

  void _step(int direction) {
    final d = focusedDay;
    onPageChanged(calendarFormat == CalendarFormat.month
        ? DateTime(d.year, d.month + direction, 1)
        : DateTime(d.year, d.month, d.day + direction * (calendarFormat == CalendarFormat.week ? 7 : 14)));
  }

  void _showMonthYearPicker(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: context.colors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => _MonthYearPicker(
        initialDate: focusedDay,
        onDateSelected: (date) {
          onPageChanged(date);
        },
      ),
    );
  }
}

class _MonthYearPicker extends StatefulWidget {
  final DateTime initialDate;
  final ValueChanged<DateTime> onDateSelected;

  const _MonthYearPicker({
    required this.initialDate,
    required this.onDateSelected,
  });

  @override
  State<_MonthYearPicker> createState() => _MonthYearPickerState();
}

class _MonthYearPickerState extends State<_MonthYearPicker> {
  late DateTime _selectedDate;

  @override
  void initState() {
    super.initState();
    _selectedDate = widget.initialDate;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = context.text;

    return Container(
      height: 300,
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Text(
            'Select Month & Year',
            style: text.titleLarge?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: Row(
              children: [
                // Year selector
                Expanded(
                  child: Column(
                    children: [
                      Text('Year', style: text.labelLarge),
                      Expanded(
                        child: ListWheelScrollView.useDelegate(
                          controller: FixedExtentScrollController(initialItem: widget.initialDate.year - 2000),
                          itemExtent: 50,
                          onSelectedItemChanged: (index) {
                            setState(() {
                              _selectedDate = DateTime(
                                2000 + index,
                                _selectedDate.month,
                              );
                            });
                          },
                          childDelegate: ListWheelChildBuilderDelegate(
                            builder: (context, index) {
                              final year = 2000 + index;
                              final isSelected = year == _selectedDate.year;
                              return Center(
                                child: Text(
                                  '$year',
                                  style: text.titleMedium?.copyWith(
                                    color: isSelected ? colors.primary : colors.onSurfaceVariant,
                                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                                  ),
                                ),
                              );
                            },
                            childCount: 101, // 2000-2100
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                // Month selector
                Expanded(
                  child: Column(
                    children: [
                      Text('Month', style: text.labelLarge),
                      Expanded(
                        child: ListWheelScrollView.useDelegate(
                          controller: FixedExtentScrollController(initialItem: widget.initialDate.month - 1),
                          itemExtent: 50,
                          onSelectedItemChanged: (index) {
                            setState(() {
                              _selectedDate = DateTime(
                                _selectedDate.year,
                                index + 1,
                              );
                            });
                          },
                          childDelegate: ListWheelChildBuilderDelegate(
                            builder: (context, index) {
                              final month = index + 1;
                              final isSelected = month == _selectedDate.month;
                              return Center(
                                child: Text(
                                  DateFormat.MMMM().format(DateTime(2024, month, 1)),
                                  style: text.titleMedium?.copyWith(
                                    color: isSelected ? colors.primary : colors.onSurfaceVariant,
                                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                                  ),
                                ),
                              );
                            },
                            childCount: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          FilledButton(
            onPressed: () {
              widget.onDateSelected(_selectedDate);
              Navigator.pop(context);
            },
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }
}