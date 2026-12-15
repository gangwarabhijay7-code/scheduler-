import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_local_notifications_linux/flutter_local_notifications_linux.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest.dart' as tz;
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'dart:io' show Platform;

/// Must be top-level (not an instance method) so Android can call it when the app is closed.
/// Reminders are only wired up for phones (Android and iOS)
bool get remindersSupported =>
    !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

@pragma('vm:entry-point')
void notificationTapBackground(NotificationResponse response) {
  debugPrint('Notification tapped in background: ${response.payload}');
}

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  static NotificationService get instance => _instance;

  final FlutterLocalNotificationsPlugin _notifications = FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<void> initialize() async {
    if (_initialized) return;

    // Initialize timezone
    tz.initializeTimeZones();
    String timeZoneName;
    try {
      timeZoneName = await FlutterTimezone.getLocalTimezone();
    } catch (_) {
      timeZoneName = 'UTC';
    }
    try {
      tz.setLocalLocation(tz.getLocation(timeZoneName));
    } catch (_) {
      tz.setLocalLocation(tz.getLocation('UTC'));
    }

    // Android initialization settings
    const AndroidInitializationSettings androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );

    // iOS initialization settings
    const DarwinInitializationSettings iosSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
      defaultPresentAlert: true,
      defaultPresentBadge: true,
      defaultPresentSound: true,
    );

    // Linux initialization settings
    const LinuxInitializationSettings linuxSettings = LinuxInitializationSettings(
      defaultActionName: 'Open Scheduler',
    );

    // Platform-specific initialization settings
    final InitializationSettings initSettings;
    if (kIsWeb) {
      // Web doesn't support Windows/Linux specific settings
      initSettings = InitializationSettings(
        android: androidSettings,
        iOS: iosSettings,
      );
    } else if (Platform.isWindows) {
      // Windows initialization
      initSettings = InitializationSettings(
        android: androidSettings,
        iOS: iosSettings,
        linux: linuxSettings,
      );
    } else {
      initSettings = InitializationSettings(
        android: androidSettings,
        iOS: iosSettings,
        linux: linuxSettings,
      );
    }

    await _notifications.initialize(
      initSettings,
      onDidReceiveNotificationResponse: _onNotificationTapped,
      onDidReceiveBackgroundNotificationResponse: notificationTapBackground,
    );

    // Request permissions
    await _requestPermissions();

    // Create notification channels (Android)
    await _createNotificationChannels();

    _initialized = true;
  }

  Future<void> _requestPermissions() async {
    // Android 13+ permissions
    await _notifications
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();

    // iOS permissions
    await _notifications
        .resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()
        ?.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        );

    // macOS permissions
    await _notifications
        .resolvePlatformSpecificImplementation<MacOSFlutterLocalNotificationsPlugin>()
        ?.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        );
  }

  Future<void> _createNotificationChannels() async {
    final AndroidFlutterLocalNotificationsPlugin? androidPlugin =
        _notifications.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

    if (androidPlugin != null) {
      // Event reminders channel
      await androidPlugin.createNotificationChannel(
        const AndroidNotificationChannel(
          'event_reminders',
          'Event Reminders',
          description: 'Notifications for upcoming calendar events',
          importance: Importance.high,
          playSound: true,
          enableVibration: true,
        ),
      );

      // Time block reminders channel
      await androidPlugin.createNotificationChannel(
        const AndroidNotificationChannel(
          'time_block_reminders',
          'Time Block Reminders',
          description: 'Notifications for time blocking sessions',
          importance: Importance.high,
          playSound: true,
          enableVibration: true,
        ),
      );

      // Focus mode channel
      await androidPlugin.createNotificationChannel(
        const AndroidNotificationChannel(
          'focus_mode',
          'Focus Mode',
          description: 'Notifications during focus sessions',
          importance: Importance.low,
          playSound: false,
          enableVibration: false,
        ),
      );

      // Daily summary channel
      await androidPlugin.createNotificationChannel(
        const AndroidNotificationChannel(
          'daily_summary',
          'Daily Summary',
          description: 'Daily schedule overview',
          importance: Importance.defaultImportance,
          playSound: true,
          enableVibration: false,
        ),
      );
    }
  }

  void _onNotificationTapped(NotificationResponse response) {
    // Handle notification tap - navigate to relevant screen
    final payload = response.payload;
    if (payload != null) {
      // Parse payload and navigate
      debugPrint('Notification tapped with payload: $payload');
    }
  }

  // ============================================================================
  // EVENT REMINDERS
  // ============================================================================

  Future<void> scheduleEventReminder({
    required String id,
    required String title,
    required String body,
    required DateTime triggerAt,
    String? payload,
    int? notificationId,
  }) async {
    final androidDetails = AndroidNotificationDetails(
      'event_reminders',
      'Event Reminders',
      channelDescription: 'Notifications for upcoming calendar events',
      importance: Importance.high,
      priority: Priority.high,
      playSound: true,
      enableVibration: true,
      icon: '@mipmap/ic_launcher',
      largeIcon: const DrawableResourceAndroidBitmap('@mipmap/ic_launcher'),
      color: const Color(0xFF6366F1),
      colorized: true,
      category: AndroidNotificationCategory.reminder,
      visibility: NotificationVisibility.public,
      fullScreenIntent: true,
    );

    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
      sound: 'default',
      interruptionLevel: InterruptionLevel.timeSensitive,
      categoryIdentifier: 'event_reminder',
    );

    // Platform-specific details
    NotificationDetails details;
    if (!kIsWeb && Platform.isWindows) {
      // Windows - use basic details
      details = NotificationDetails(
        android: androidDetails,
        iOS: iosDetails,
      );
    } else {
      details = NotificationDetails(
        android: androidDetails,
        iOS: iosDetails,
      );
    }

    await _notifications.zonedSchedule(
      notificationId ?? id.hashCode,
      title,
      body,
      tz.TZDateTime.from(triggerAt, tz.local),
      details,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
      payload: payload ?? 'event:$id',
      matchDateTimeComponents: null,
    );
  }

  // ============================================================================
  // TIME BLOCK REMINDERS
  // ============================================================================

  Future<void> scheduleTimeBlockReminder({
    required String id,
    required String title,
    required String body,
    required DateTime triggerAt,
    String? payload,
    int? notificationId,
  }) async {
    final androidDetails = AndroidNotificationDetails(
      'time_block_reminders',
      'Time Block Reminders',
      channelDescription: 'Notifications for time blocking sessions',
      importance: Importance.high,
      priority: Priority.high,
      playSound: true,
      enableVibration: true,
      icon: '@mipmap/ic_launcher',
      color: const Color(0xFF06B6D4),
      colorized: true,
      category: AndroidNotificationCategory.reminder,
      visibility: NotificationVisibility.public,
    );

    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
      sound: 'default',
      interruptionLevel: InterruptionLevel.timeSensitive,
      categoryIdentifier: 'time_block_reminder',
    );

    final details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    await _notifications.zonedSchedule(
      notificationId ?? id.hashCode,
      title,
      body,
      tz.TZDateTime.from(triggerAt, tz.local),
      details,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
      payload: payload ?? 'timeblock:$id',
    );
  }

  // ============================================================================
  // FOCUS MODE NOTIFICATIONS
  // ============================================================================

  Future<void> showFocusModeNotification({
    required String title,
    required String body,
    String? payload,
  }) async {
    final androidDetails = AndroidNotificationDetails(
      'focus_mode',
      'Focus Mode',
      channelDescription: 'Notifications during focus sessions',
      importance: Importance.low,
      priority: Priority.low,
      playSound: false,
      enableVibration: false,
      ongoing: true,
      autoCancel: false,
      icon: '@mipmap/ic_launcher',
      color: const Color(0xFFF59E0B),
      colorized: true,
      category: AndroidNotificationCategory.progress,
      visibility: NotificationVisibility.public,
    );

    const iosDetails = DarwinNotificationDetails(
      presentAlert: false,
      presentBadge: false,
      presentSound: false,
      interruptionLevel: InterruptionLevel.passive,
    );

    final details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    await _notifications.show(
      999999, // Fixed ID for focus mode
      title,
      body,
      details,
      payload: payload,
    );
  }

  Future<void> cancelFocusModeNotification() async {
    await _notifications.cancel(999999);
  }

  // ============================================================================
  // DAILY SUMMARY
  // ============================================================================

  Future<void> scheduleDailySummary({
    required String title,
    required String body,
    required DateTime triggerAt,
    String? payload,
  }) async {
    final androidDetails = AndroidNotificationDetails(
      'daily_summary',
      'Daily Summary',
      channelDescription: 'Daily schedule overview',
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
      playSound: true,
      enableVibration: false,
      icon: '@mipmap/ic_launcher',
      color: const Color(0xFF8B5CF6),
      colorized: true,
      styleInformation: BigTextStyleInformation(
        body,
        htmlFormatBigText: true,
        contentTitle: title,
        htmlFormatContentTitle: true,
      ),
    );

    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
      sound: 'default',
      interruptionLevel: InterruptionLevel.active,
    );

    final details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    await _notifications.zonedSchedule(
      888888, // Fixed ID for daily summary
      title,
      body,
      tz.TZDateTime.from(triggerAt, tz.local),
      details,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
      payload: payload ?? 'daily_summary',
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  // ============================================================================
  // UTILITY METHODS
  // ============================================================================

  Future<void> cancelNotification(int id) async {
    await _notifications.cancel(id);
  }

  static bool enabled = true;

  Future<void> cancelAllNotifications() async {
    await _notifications.cancelAll();
  }

  Future<List<PendingNotificationRequest>> getPendingNotifications() async {
    return await _notifications.pendingNotificationRequests();
  }

  Future<void> cancelEventReminders(String eventId) async {
    if (kIsWeb) return;
    for (final m in const [0, 5, 15, 30, 60, 1440, 10080]) {
      await cancelNotification('${eventId}_$m'.hashCode);
    }
  }

  Future<void> cancelTimeBlockReminders(String blockId) async {
    if (kIsWeb) return;
    for (final m in const [5, 10, 15, 30, 60]) {
      await cancelNotification('${blockId}_$m'.hashCode);
    }
  }

  // Schedule multiple reminders for an event (e.g., 15min before, 1hr before, 1 day before)
  Future<void> scheduleEventReminders({
    required String eventId,
    required String title,
    required DateTime eventStartTime,
    List<Duration>? remindersBefore,
  }) async {
    final defaultReminders = [
      const Duration(minutes: 15),
      const Duration(hours: 1),
      const Duration(days: 1),
    ];

    final reminders = remindersBefore ?? defaultReminders;

    for (final reminder in reminders) {
     try {
      final triggerAt = eventStartTime.subtract(reminder);
      if (triggerAt.isAfter(DateTime.now())) {
        if (kIsWeb || !enabled) return;
        await scheduleEventReminder(
          id: '${eventId}_${reminder.inMinutes}',
          title: 'Upcoming Event',
          body: '$title starts in ${_formatDuration(reminder)}',
          triggerAt: triggerAt,
          payload: 'event:$eventId',
        );
      }
     } catch (e) {
       debugPrint('Reminder not scheduled: $e');
     }
    }
  }

  // Schedule reminders for time block
  Future<void> scheduleTimeBlockReminders({
    required String blockId,
    required String title,
    required DateTime blockStartTime,
    List<Duration>? remindersBefore,
  }) async {
    final defaultReminders = [
      const Duration(minutes: 10),
      const Duration(minutes: 30),
    ];

    final reminders = remindersBefore ?? defaultReminders;

    for (final reminder in reminders) {
     try {
      final triggerAt = blockStartTime.subtract(reminder);
      if (triggerAt.isAfter(DateTime.now())) {
        if (kIsWeb || !enabled) return;
        await scheduleTimeBlockReminder(
          id: '${blockId}_${reminder.inMinutes}',
          title: 'Time Block Starting Soon',
          body: '$title starts in ${_formatDuration(reminder)}',
          triggerAt: triggerAt,
          payload: 'timeblock:$blockId',
        );
      }
     } catch (e) {
       debugPrint('Reminder not scheduled: $e');
     }
    }
  }

  String _formatDuration(Duration duration) {
    if (duration.inDays > 0) {
      return '${duration.inDays} day${duration.inDays > 1 ? 's' : ''}';
    } else if (duration.inHours > 0) {
      return '${duration.inHours} hour${duration.inHours > 1 ? 's' : ''}';
    } else {
      return '${duration.inMinutes} minute${duration.inMinutes > 1 ? 's' : ''}';
    }
  }

  // Check if notifications are enabled
  Future<bool> areNotificationsEnabled() async {
    final androidPlugin = _notifications.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    if (androidPlugin != null) {
      return await androidPlugin.areNotificationsEnabled() ?? false;
    }
    return true; // Assume enabled on other platforms
  }

  // Open notification settings
  Future<void> openNotificationSettings() async {
    final androidPlugin = _notifications.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    try {
      await androidPlugin?.requestNotificationsPermission();
    } catch (_) {
      // Ignore errors
    }
  }
}