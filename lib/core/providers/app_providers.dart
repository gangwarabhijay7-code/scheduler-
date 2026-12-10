import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:drift/drift.dart' hide Column;
import 'package:uuid/uuid.dart';

import '../../core/database/database.dart';

part 'app_providers.g.dart';

// ============================================================================
// DATABASE PROVIDER
// ============================================================================

@riverpod
AppDatabase database(Ref ref) {
  // This will be overridden in main.dart
  throw UnimplementedError('Database must be overridden in ProviderScope');
}

// Provider to track database initialization state
@riverpod
class DatabaseInitState extends _$DatabaseInitState {
  @override
  String build() {
    return 'initializing';
  }

  void markReady() {
    state = 'ready';
  }

  void markError(String error) {
    state = 'error: $error';
  }

  void reset() {
    state = 'initializing';
    ref.invalidate(databaseProvider);
  }
}

// ============================================================================
// DAO PROVIDERS
// ============================================================================

@riverpod
EventDao eventDao(Ref ref) {
  return ref.watch(databaseProvider).eventDao;
}

@riverpod
TimeBlockDao timeBlockDao(Ref ref) {
  return ref.watch(databaseProvider).timeBlockDao;
}

@riverpod
ReminderDao reminderDao(Ref ref) {
  return ref.watch(databaseProvider).reminderDao;
}

@riverpod
CalendarDao calendarDao(Ref ref) {
  return ref.watch(databaseProvider).calendarDao;
}

@riverpod
SettingsDao settingsDao(Ref ref) {
  return ref.watch(databaseProvider).settingsDao;
}

@riverpod
TimeBlockingPreferencesDao timeBlockingPreferencesDao(Ref ref) {
  return ref.watch(databaseProvider).timeBlockingPreferencesDao;
}

// ============================================================================
// EVENT PROVIDERS WITH ERROR HANDLING
// ============================================================================

@riverpod
Stream<List<Event>> eventsForDay(Ref ref, DateTime date) {
  final dao = ref.watch(eventDaoProvider);
  return dao.watchEventsForDay(date);
}

@riverpod
Future<List<Event>> eventsForWeekFuture(Ref ref, DateTime weekStart) {
  final dao = ref.watch(eventDaoProvider);
  return dao.getEventsForWeek(weekStart);
}

@riverpod
Future<List<Event>> eventsForMonthFuture(Ref ref, DateTime month) {
  final dao = ref.watch(eventDaoProvider);
  return dao.getEventsForMonth(month);
}

@riverpod
Future<List<Event>> eventsForRangeFuture(Ref ref, {required DateTime start, required DateTime end}) {
  final dao = ref.watch(eventDaoProvider);
  return dao.getEventsForRange(start, end);
}

// ============================================================================
// TIME BLOCK PROVIDERS
// ============================================================================

@riverpod
Stream<List<TimeBlock>> timeBlocksForDay(Ref ref, DateTime date) {
  final dao = ref.watch(timeBlockDaoProvider);
  return dao.watchTimeBlocksForDay(date);
}

@riverpod
Future<List<TimeBlock>> timeBlocksForRangeFuture(Ref ref, {required DateTime start, required DateTime end}) {
  final dao = ref.watch(timeBlockDaoProvider);
  return dao.getTimeBlocksForRange(start, end);
}

@riverpod
Future<List<TimeBlock>> completedBlocksForRangeFuture(Ref ref, {required DateTime start, required DateTime end}) {
  final dao = ref.watch(timeBlockDaoProvider);
  return dao.getCompletedBlocksForRange(start, end);
}

// ============================================================================
// CALENDAR PROVIDERS
// ============================================================================

@riverpod
Stream<List<Calendar>> visibleCalendars(Ref ref) {
  final dao = ref.watch(calendarDaoProvider);
  return dao.watchVisibleCalendars();
}

@riverpod
Future<List<Calendar>> allCalendarsFuture(Ref ref) {
  final dao = ref.watch(calendarDaoProvider);
  return dao.getAllCalendars();
}

@riverpod
Future<Calendar?> defaultCalendarFuture(Ref ref) {
  final dao = ref.watch(calendarDaoProvider);
  return dao.getDefaultCalendar();
}

// ============================================================================
// SETTINGS PROVIDERS
// ============================================================================

@riverpod
Stream<String?> themeModeSetting(Ref ref) {
  final dao = ref.watch(settingsDaoProvider);
  return dao.watchSetting('theme_mode');
}

@riverpod
Stream<String?> weekStartSetting(Ref ref) {
  final dao = ref.watch(settingsDaoProvider);
  return dao.watchSetting('week_start');
}

@riverpod
Stream<String?> timeFormatSetting(Ref ref) {
  final dao = ref.watch(settingsDaoProvider);
  return dao.watchSetting('time_format');
}

@riverpod
Stream<String?> defaultReminderSetting(Ref ref) {
  final dao = ref.watch(settingsDaoProvider);
  return dao.watchSetting('default_reminder');
}

@riverpod
Stream<String?> showWeekendsSetting(Ref ref) {
  final dao = ref.watch(settingsDaoProvider);
  return dao.watchSetting('show_weekends');
}

@riverpod
Stream<String?> compactViewSetting(Ref ref) {
  final dao = ref.watch(settingsDaoProvider);
  return dao.watchSetting('compact_view');
}

@riverpod
Stream<String?> notificationsEnabledSetting(Ref ref) {
  final dao = ref.watch(settingsDaoProvider);
  return dao.watchSetting('notifications_enabled');
}

@riverpod
Stream<String?> focusModeSoundSetting(Ref ref) {
  final dao = ref.watch(settingsDaoProvider);
  return dao.watchSetting('focus_mode_sound');
}

// ============================================================================
// TIME BLOCKING PREFERENCES
// ============================================================================

@riverpod
Stream<TimeBlockingPreference?> timeBlockingPreferences(Ref ref) {
  final dao = ref.watch(timeBlockingPreferencesDaoProvider);
  return dao.watchPreferences('default');
}

// ============================================================================
// UI STATE PROVIDERS
// ============================================================================

@riverpod
class SelectedDate extends _$SelectedDate {
  @override
  DateTime build() => DateTime.now();

  void setDate(DateTime date) {
    state = DateTime(date.year, date.month, date.day);
  }

  void nextDay() => state = state.add(const Duration(days: 1));
  void previousDay() => state = state.subtract(const Duration(days: 1));
  void today() => state = DateTime.now();
}

@riverpod
class CalendarViewMode extends _$CalendarViewMode {
  @override
  CalendarViewModeState build() => CalendarViewModeState.month;

  void setView(CalendarViewModeState mode) => state = mode;
}

enum CalendarViewModeState { day, week, month, schedule }

@riverpod
class TimeBlockingViewMode extends _$TimeBlockingViewMode {
  @override
  TimeBlockingViewModeState build() => TimeBlockingViewModeState.timeline;

  void setView(TimeBlockingViewModeState mode) => state = mode;
}

enum TimeBlockingViewModeState { timeline, analytics }

@riverpod
class TimeBlockingFilter extends _$TimeBlockingFilter {
  @override
  TimeBlockingFilterState build() => TimeBlockingFilterState.all;

  void setFilter(TimeBlockingFilterState filter) => state = filter;
}

enum TimeBlockingFilterState { all, work, personal, study, health, creative, completed }

// ============================================================================
// REMINDER PROVIDERS
// ============================================================================

@riverpod
Stream<List<Reminder>> pendingReminders(Ref ref) {
  final dao = ref.watch(reminderDaoProvider);
  return dao.watchPendingReminders();
}

// ============================================================================
// DATABASE RESET UTILITY
// ============================================================================

/// Utility to reset the database completely (useful for debugging)
Future<void> resetDatabase(Ref ref) async {
  final db = ref.read(databaseProvider);
  try {
    // Delete all data from all tables
    await db.customStatement('DELETE FROM events');
    await db.customStatement('DELETE FROM time_blocks');
    await db.customStatement('DELETE FROM reminders');
    await db.customStatement('DELETE FROM calendars');
    await db.customStatement('DELETE FROM settings');
    await db.customStatement('DELETE FROM time_blocking_preferences');
  } catch (e) {
    debugPrint('Database reset failed: $e');
  }
  // Invalidate providers to force recreation
  ref.invalidate(databaseProvider);
}