import 'package:drift/drift.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import 'database_connection.dart' as db_conn;

part 'database.g.dart';

const _uuid = Uuid();

// ============================================================================
// TABLES
// ============================================================================

/// Calendar events (appointments, meetings, etc.)
class Events extends Table {
  TextColumn get id => text().withLength(min: 1, max: 36)();
  TextColumn get title => text().withLength(min: 1, max: 200)();
  TextColumn get description => text().nullable()();
  DateTimeColumn get startTime => dateTime()();
  DateTimeColumn get endTime => dateTime()();
  BoolColumn get isAllDay => boolean().withDefault(const Constant(false))();
  BoolColumn get isCompleted => boolean().withDefault(const Constant(false))();
  TextColumn get color => text().nullable()(); // Hex color string
  TextColumn get calendarId => text().nullable()(); // For multiple calendars
  TextColumn get location => text().nullable()();
  TextColumn get recurrenceRule => text().nullable()(); // RRULE string
  TextColumn get recurrenceId => text().nullable()(); // For exceptions
  BoolColumn get isRecurring => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  BoolColumn get isDeleted => boolean().withDefault(const Constant(false))();
  TextColumn get googleEventId => text().nullable()(); // For Google Calendar sync
  TextColumn get googleCalendarId => text().nullable()();
  IntColumn get reminders => integer().withDefault(const Constant(0))(); // Bitmask for reminders
  
  @override
  Set<Column> get primaryKey => {id};
}

/// Time blocks for focus work
class TimeBlocks extends Table {
  TextColumn get id => text().withLength(min: 1, max: 36)();
  TextColumn get title => text().withLength(min: 1, max: 200)();
  TextColumn get description => text().nullable()();
  DateTimeColumn get startTime => dateTime()();
  DateTimeColumn get endTime => dateTime()();
  TextColumn get color => text().nullable()();
  TextColumn get category => text().nullable()(); // work, personal, study, etc.
  IntColumn get durationMinutes => integer()(); // Computed but stored for queries
  BoolColumn get isCompleted => boolean().withDefault(const Constant(false))();
  BoolColumn get isFlexible => boolean().withDefault(const Constant(false))(); // Can be moved
  IntColumn get priority => integer().withDefault(const Constant(0))(); // 0=low, 1=medium, 2=high
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  BoolColumn get isDeleted => boolean().withDefault(const Constant(false))();
  TextColumn get parentBlockId => text().nullable()(); // For splitting blocks
  
  // Recurrence fields
  BoolColumn get isRecurring => boolean().withDefault(const Constant(false))();
  TextColumn get recurrenceRule => text().nullable()(); // RRULE format (e.g., FREQ=DAILY;INTERVAL=1)
  DateTimeColumn get recurrenceEndDate => dateTime().nullable()(); // When recurrence ends
  TextColumn get originalBlockId => text().nullable()(); // Links recurring instances to original
  
  @override
  Set<Column> get primaryKey => {id};
}

/// Reminders for events and time blocks
class Reminders extends Table {
  TextColumn get id => text().withLength(min: 1, max: 36)();
  TextColumn get eventId => text().nullable()(); // Nullable for time block reminders
  TextColumn get timeBlockId => text().nullable()();
  DateTimeColumn get triggerAt => dateTime()();
  TextColumn get title => text().withLength(min: 1, max: 200)();
  TextColumn get body => text().nullable()();
  BoolColumn get isSent => boolean().withDefault(const Constant(false))();
  BoolColumn get isRecurring => boolean().withDefault(const Constant(false))();
  TextColumn get recurrenceRule => text().nullable()();
  IntColumn get notificationId => integer().nullable()(); // System notification ID
  
  @override
  Set<Column> get primaryKey => {id};
}

/// Calendars (for multiple calendar support)
class Calendars extends Table {
  TextColumn get id => text().withLength(min: 1, max: 36)();
  TextColumn get name => text().withLength(min: 1, max: 100)();
  TextColumn get color => text().withLength(min: 1, max: 7)(); // Hex color
  TextColumn get icon => text().nullable()();
  BoolColumn get isVisible => boolean().withDefault(const Constant(true))();
  BoolColumn get isDefault => boolean().withDefault(const Constant(false))();
  TextColumn get googleCalendarId => text().nullable()();
  TextColumn get googleAccountId => text().nullable()();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  
  @override
  Set<Column> get primaryKey => {id};
}

/// Settings/preferences
class Settings extends Table {
  TextColumn get key => text().withLength(min: 1, max: 100)();
  TextColumn get value => text()();
  
  @override
  Set<Column> get primaryKey => {key};
}

/// User preferences for time blocking
class TimeBlockingPreferences extends Table {
  TextColumn get id => text().withLength(min: 1, max: 36)();
  TextColumn get userId => text().withLength(min: 1, max: 36)(); // For future multi-user
  // TimeOfDay stored as minutes since midnight (e.g., 9:00 = 540)
  IntColumn get workDayStart => integer().withDefault(const Constant(540))(); // 9:00 AM
  IntColumn get workDayEnd => integer().withDefault(const Constant(1020))(); // 5:00 PM
  IntColumn get defaultBlockDuration => integer().withDefault(const Constant(60))(); // minutes
  IntColumn get breakDuration => integer().withDefault(const Constant(15))(); // minutes
  IntColumn get maxBlocksPerDay => integer().withDefault(const Constant(8))();
  BoolColumn get autoScheduleBreaks => boolean().withDefault(const Constant(true))();
  BoolColumn get focusModeEnabled => boolean().withDefault(const Constant(false))();
  TextColumn get preferredCategories => text().nullable()(); // JSON array
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  
  @override
  Set<Column> get primaryKey => {id};
}

// ============================================================================
// DATABASE CLASS
// ============================================================================

@DriftDatabase(
  tables: [
    Events,
    TimeBlocks,
    Reminders,
    Calendars,
    Settings,
    TimeBlockingPreferences,
  ],
  daos: [
    EventDao,
    TimeBlockDao,
    ReminderDao,
    CalendarDao,
    SettingsDao,
    TimeBlockingPreferencesDao,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(db_conn.DatabaseConnection.openConnection());

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (Migrator m) async {
      await m.createAll();
      // Insert default calendars
      await _insertDefaultCalendars();
      // Insert default settings
      await _insertDefaultSettings();
      // Insert default time blocking preferences
      await _insertDefaultTimeBlockingPreferences();
    },
    onUpgrade: (Migrator m, int from, int to) async {
      if (from < 2) {
        await m.addColumn(events, events.isCompleted);
      }
    },
  );

  Future<void> _insertDefaultCalendars() async {
    final now = DateTime.now();
    await into(calendars).insert(
      CalendarsCompanion.insert(
        id: _uuid.v4(),
        name: 'Personal',
        color: '#6366F1',
        icon: Value('person'),
        isDefault: Value(true),
        sortOrder: Value(0),
        createdAt: Value(now),
        updatedAt: Value(now),
      ),
    );
    await into(calendars).insert(
      CalendarsCompanion.insert(
        id: _uuid.v4(),
        name: 'Work',
        color: '#06B6D4',
        icon: Value('work'),
        sortOrder: Value(1),
        createdAt: Value(now),
        updatedAt: Value(now),
      ),
    );
    await into(calendars).insert(
      CalendarsCompanion.insert(
        id: _uuid.v4(),
        name: 'Family',
        color: '#F59E0B',
        icon: Value('family_restroom'),
        sortOrder: Value(2),
        createdAt: Value(now),
        updatedAt: Value(now),
      ),
    );
  }

  Future<void> _insertDefaultSettings() async {
    await into(settings).insert(
      SettingsCompanion.insert(key: 'theme_mode', value: 'system'),
    );
    await into(settings).insert(
      SettingsCompanion.insert(key: 'week_start', value: 'monday'),
    );
    await into(settings).insert(
      SettingsCompanion.insert(key: 'time_format', value: '24h'),
    );
    await into(settings).insert(
      SettingsCompanion.insert(key: 'default_reminder', value: '15min'),
    );
    await into(settings).insert(
      SettingsCompanion.insert(key: 'show_weekends', value: 'true'),
    );
    await into(settings).insert(
      SettingsCompanion.insert(key: 'compact_view', value: 'false'),
    );
    await into(settings).insert(
      SettingsCompanion.insert(key: 'notifications_enabled', value: 'true'),
    );
    await into(settings).insert(
      SettingsCompanion.insert(key: 'focus_mode_sound', value: 'true'),
    );
  }

  Future<void> _insertDefaultTimeBlockingPreferences() async {
    final now = DateTime.now();
    await into(timeBlockingPreferences).insert(
      TimeBlockingPreferencesCompanion.insert(
        id: _uuid.v4(),
        userId: 'default',
        createdAt: Value(now),
        updatedAt: Value(now),
      ),
    );
  }
}

// ============================================================================
// DAOs
// ============================================================================

@DriftAccessor(tables: [Events])
class EventDao extends DatabaseAccessor<AppDatabase> with _$EventDaoMixin {
  EventDao(super.db);

  // Get events for a specific date range
  Future<List<Event>> getEventsForRange(DateTime start, DateTime end) {
    return (select(events)
          ..where((e) => 
            e.startTime.isSmallerThanValue(end) & 
            e.endTime.isBiggerThanValue(start) &
            e.isDeleted.equals(false))
          ..orderBy([(e) => OrderingTerm.asc(e.startTime)]))
        .get();
  }

  // Get events for a specific day
  Future<List<Event>> getEventsForDay(DateTime day) {
    final startOfDay = DateTime(day.year, day.month, day.day);
    final endOfDay = startOfDay.add(const Duration(days: 1));
    return getEventsForRange(startOfDay, endOfDay);
  }

  // Get events for a week
  Future<List<Event>> getEventsForWeek(DateTime weekStart) {
    final weekEnd = weekStart.add(const Duration(days: 7));
    return getEventsForRange(weekStart, weekEnd);
  }

  // Get events for a month
  Future<List<Event>> getEventsForMonth(DateTime month) {
    final startOfMonth = DateTime(month.year, month.month, 1);
    final endOfMonth = DateTime(month.year, month.month + 1, 1);
    return getEventsForRange(startOfMonth, endOfMonth);
  }

  // Create event
  Future<void> createEvent(EventsCompanion event) {
    return into(events).insert(event);
  }

  // Update event
  Future<void> updateEvent(EventsCompanion event) {
    return (update(events)..where((e) => e.id.equals(event.id.value))).write(event);
  }

  // Delete event (soft delete)
  Future<void> deleteEvent(String id) {
    return (update(events)..where((e) => e.id.equals(id)))
        .write(EventsCompanion(
          isDeleted: Value(true),
          updatedAt: Value(DateTime.now()),
        ));
  }

  // Get single event
  Future<Event?> getEvent(String id) {
    return (select(events)..where((e) => e.id.equals(id))).getSingleOrNull();
  }

  // Watch events for real-time updates
  Stream<List<Event>> watchEventsForDay(DateTime day) {
    final startOfDay = DateTime(day.year, day.month, day.day);
    final endOfDay = startOfDay.add(const Duration(days: 1));
    return (select(events)
          ..where((e) => 
            e.startTime.isSmallerThanValue(endOfDay) & 
            e.endTime.isBiggerThanValue(startOfDay) &
            e.isDeleted.equals(false))
          ..orderBy([(e) => OrderingTerm.asc(e.startTime)]))
        .watch();
  }

  // Search events
  Future<List<Event>> searchEvents(String query) {
    return (select(events)
          ..where((e) => 
            e.title.like('%$query%') | 
            e.description.like('%$query%') |
            e.location.like('%$query%') &
            e.isDeleted.equals(false))
          ..orderBy([(e) => OrderingTerm.desc(e.startTime)]))
        .get();
  }
}

@DriftAccessor(tables: [TimeBlocks])
class TimeBlockDao extends DatabaseAccessor<AppDatabase> with _$TimeBlockDaoMixin {
  TimeBlockDao(super.db);

  Future<List<TimeBlock>> getTimeBlocksForDay(DateTime day) {
    final startOfDay = DateTime(day.year, day.month, day.day);
    final endOfDay = startOfDay.add(const Duration(days: 1));
    return (select(timeBlocks)
          ..where((t) => 
            t.startTime.isSmallerThanValue(endOfDay) & 
            t.endTime.isBiggerThanValue(startOfDay) &
            t.isDeleted.equals(false))
          ..orderBy([(t) => OrderingTerm.asc(t.startTime)]))
        .get();
  }

  Future<List<TimeBlock>> getTimeBlocksForRange(DateTime start, DateTime end) {
    return (select(timeBlocks)
          ..where((t) => 
            t.startTime.isSmallerThanValue(end) & 
            t.endTime.isBiggerThanValue(start) &
            t.isDeleted.equals(false))
          ..orderBy([(t) => OrderingTerm.asc(t.startTime)]))
        .get();
  }

  Future<void> createTimeBlock(TimeBlocksCompanion block) {
    return into(timeBlocks).insert(block);
  }

  Future<void> updateTimeBlock(TimeBlocksCompanion block) {
    return (update(timeBlocks)..where((t) => t.id.equals(block.id.value))).write(block);
  }

  Future<void> deleteTimeBlock(String id) {
    return (update(timeBlocks)..where((t) => t.id.equals(id)))
        .write(TimeBlocksCompanion(
          isDeleted: Value(true),
          updatedAt: Value(DateTime.now()),
        ));
  }

  Future<TimeBlock?> getTimeBlock(String id) {
    return (select(timeBlocks)..where((t) => t.id.equals(id))).getSingleOrNull();
  }

  Stream<List<TimeBlock>> watchTimeBlocksForDay(DateTime day) {
    final startOfDay = DateTime(day.year, day.month, day.day);
    final endOfDay = startOfDay.add(const Duration(days: 1));
    return (select(timeBlocks)
          ..where((t) => 
            t.startTime.isSmallerThanValue(endOfDay) & 
            t.endTime.isBiggerThanValue(startOfDay) &
            t.isDeleted.equals(false))
          ..orderBy([(t) => OrderingTerm.asc(t.startTime)]))
        .watch();
  }

  // Get time blocks by category
  Future<List<TimeBlock>> getTimeBlocksByCategory(String category, DateTime start, DateTime end) {
    return (select(timeBlocks)
          ..where((t) => 
            t.category.equals(category) &
            t.startTime.isSmallerThanValue(end) & 
            t.endTime.isBiggerThanValue(start) &
            t.isDeleted.equals(false))
          ..orderBy([(t) => OrderingTerm.asc(t.startTime)]))
        .get();
  }

  // Get completed time blocks for stats
  Future<List<TimeBlock>> getCompletedBlocksForRange(DateTime start, DateTime end) {
    return (select(timeBlocks)
          ..where((t) => 
            t.isCompleted.equals(true) &
            t.startTime.isSmallerThanValue(end) & 
            t.endTime.isBiggerThanValue(start) &
            t.isDeleted.equals(false))
          ..orderBy([(t) => OrderingTerm.desc(t.startTime)]))
        .get();
  }
}

@DriftAccessor(tables: [Reminders])
class ReminderDao extends DatabaseAccessor<AppDatabase> with _$ReminderDaoMixin {
  ReminderDao(super.db);

  Future<List<Reminder>> getPendingReminders() {
    final now = DateTime.now();
    return (select(reminders)
          ..where((r) => 
            r.triggerAt.isSmallerThanValue(now) & 
            r.isSent.equals(false))
          ..orderBy([(r) => OrderingTerm.asc(r.triggerAt)]))
        .get();
  }

  Future<void> createReminder(RemindersCompanion reminder) {
    return into(reminders).insert(reminder);
  }

  Future<void> markAsSent(String id) {
    return (update(reminders)..where((r) => r.id.equals(id)))
        .write(RemindersCompanion(isSent: Value(true)));
  }

  Future<void> deleteReminder(String id) {
    return (delete(reminders)..where((r) => r.id.equals(id))).go();
  }

  Stream<List<Reminder>> watchPendingReminders() {
    final now = DateTime.now();
    return (select(reminders)
          ..where((r) => 
            r.triggerAt.isSmallerThanValue(now) & 
            r.isSent.equals(false))
          ..orderBy([(r) => OrderingTerm.asc(r.triggerAt)]))
        .watch();
  }
}

@DriftAccessor(tables: [Calendars])
class CalendarDao extends DatabaseAccessor<AppDatabase> with _$CalendarDaoMixin {
  CalendarDao(super.db);

  Future<List<Calendar>> getVisibleCalendars() {
    return (select(calendars)
          ..where((c) => c.isVisible.equals(true))
          ..orderBy([(c) => OrderingTerm.asc(c.sortOrder)]))
        .get();
  }

  Future<List<Calendar>> getAllCalendars() {
    return (select(calendars)
          ..orderBy([(c) => OrderingTerm.asc(c.sortOrder)]))
        .get();
  }

  Future<void> createCalendar(CalendarsCompanion calendar) {
    return into(calendars).insert(calendar);
  }

  Future<void> updateCalendar(CalendarsCompanion calendar) {
    return (update(calendars)..where((c) => c.id.equals(calendar.id.value))).write(calendar);
  }

  Future<void> deleteCalendar(String id) {
    return (delete(calendars)..where((c) => c.id.equals(id))).go();
  }

  Future<Calendar?> getDefaultCalendar() {
    return (select(calendars)..where((c) => c.isDefault.equals(true))).getSingleOrNull();
  }

  Stream<List<Calendar>> watchVisibleCalendars() {
    return (select(calendars)
          ..where((c) => c.isVisible.equals(true))
          ..orderBy([(c) => OrderingTerm.asc(c.sortOrder)]))
        .watch();
  }
}

@DriftAccessor(tables: [Settings])
class SettingsDao extends DatabaseAccessor<AppDatabase> with _$SettingsDaoMixin {
  SettingsDao(super.db);

  Future<String?> getSetting(String key) {
    return (select(settings)..where((s) => s.key.equals(key)))
        .getSingleOrNull()
        .then((s) => s?.value);
  }

  Future<void> setSetting(String key, String value) {
    return into(settings).insertOnConflictUpdate(
      SettingsCompanion(key: Value(key), value: Value(value)),
    );
  }

  Future<void> deleteSetting(String key) {
    return (delete(settings)..where((s) => s.key.equals(key))).go();
  }

  Stream<String?> watchSetting(String key) {
    return (select(settings)..where((s) => s.key.equals(key)))
        .watchSingleOrNull()
        .map((s) => s?.value);
  }
}

@DriftAccessor(tables: [TimeBlockingPreferences])
class TimeBlockingPreferencesDao extends DatabaseAccessor<AppDatabase> with _$TimeBlockingPreferencesDaoMixin {
  TimeBlockingPreferencesDao(super.db);

  Future<TimeBlockingPreference?> getPreferences(String userId) {
    return (select(timeBlockingPreferences)
          ..where((p) => p.userId.equals(userId)))
        .getSingleOrNull();
  }

  Future<void> upsertPreferences(TimeBlockingPreferencesCompanion prefs) {
    return into(timeBlockingPreferences).insertOnConflictUpdate(prefs);
  }

  Stream<TimeBlockingPreference?> watchPreferences(String userId) {
    return (select(timeBlockingPreferences)
          ..where((p) => p.userId.equals(userId)))
        .watchSingleOrNull();
  }
}