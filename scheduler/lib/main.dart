import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'core/theme/app_theme.dart';
import 'core/services/notification_service.dart';
import 'core/database/database.dart';
import 'core/providers/app_providers.dart';
import 'features/calendar/calendar_screen.dart';
import 'features/home/home_screen.dart';
import 'features/calendar/widgets/event_bottom_sheet.dart';
import 'features/settings/settings_screen.dart';
import 'features/time_blocking/time_blocking_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Show errors on screen instead of a blank or grey page
  ErrorWidget.builder = (details) => _ErrorPage(details.exceptionAsString());
  WidgetsBinding.instance.platformDispatcher.onError = (error, stack) {
    debugPrint('Unhandled error: $error\n$stack');
    return true;
  };

  try {
    await initializeDateFormatting();
    final database = AppDatabase();

    runApp(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(database),
        ],
        child: const SchedulerApp(),
      ),
    );
  } catch (e, st) {
    runApp(_ErrorPage('$e\n\n$st'));
    return;
  }

  // Notifications start after the first screen is up, so they can never block opening the app
  WidgetsBinding.instance.addPostFrameCallback((_) {
    NotificationService.instance.initialize().catchError((Object e, StackTrace st) {
      debugPrint('Notifications unavailable: $e\n$st');
    });
  });
}

class _ErrorPage extends StatelessWidget {
  const _ErrorPage(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Material(
        color: Colors.white,
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: SelectableText(
              'Scheduler hit an error:\n\n$message',
              style: const TextStyle(color: Colors.red, fontSize: 12),
            ),
          ),
        ),
      ),
    );
  }
}

class SchedulerApp extends ConsumerWidget {
  const SchedulerApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    NotificationService.enabled = ref.watch(notificationsEnabledSettingProvider).valueOrNull != 'false';

    return MaterialApp(
      title: 'Scheduler',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: switch (ref.watch(themeModeSettingProvider).valueOrNull) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      },
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [
        Locale('en', 'US'),
        Locale('es', 'ES'),
        Locale('fr', 'FR'),
        Locale('de', 'DE'),
        Locale('ja', 'JP'),
        Locale('ko', 'KR'),
        Locale('zh', 'CN'),
      ],
      home: const MainNavigationScreen(),
      routes: {
        '/settings': (context) => const SettingsScreen(),
        '/time-blocking': (context) => const TimeBlockingScreen(),
      },
    );
  }
}

class MainNavigationScreen extends ConsumerStatefulWidget {
  const MainNavigationScreen({super.key});

  @override
  ConsumerState<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends ConsumerState<MainNavigationScreen> {
  int _selectedIndex = 0;

  static const _tabs = [
    (Icons.home_outlined, Icons.home, 'Home'),
    (Icons.calendar_month_outlined, Icons.calendar_month, 'Calendar'),
    (Icons.schedule_outlined, Icons.schedule, 'Time Blocks'),
    (Icons.settings_outlined, Icons.settings, 'Settings'),
  ];

  void _select(int index) => setState(() => _selectedIndex = index);

  void _openDay(DateTime day) {
    ref.read(selectedDateProvider.notifier).setDate(day);
    _select(1);
  }

  void _newEvent() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const EventBottomSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final body = IndexedStack(
      index: _selectedIndex,
      children: [
        HomeScreen(onOpenDay: _openDay),
        const CalendarScreen(),
        const TimeBlockingScreen(),
        const SettingsScreen(),
      ],
    );
    final date = ref.read(selectedDateProvider.notifier);

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.digit1, control: true): () => _select(0),
        const SingleActivator(LogicalKeyboardKey.digit2, control: true): () => _select(1),
        const SingleActivator(LogicalKeyboardKey.digit3, control: true): () => _select(2),
        const SingleActivator(LogicalKeyboardKey.digit4, control: true): () => _select(3),
        const SingleActivator(LogicalKeyboardKey.keyN, control: true): _newEvent,
        const SingleActivator(LogicalKeyboardKey.keyT, control: true): date.today,
        const SingleActivator(LogicalKeyboardKey.arrowLeft, alt: true): date.previousDay,
        const SingleActivator(LogicalKeyboardKey.arrowRight, alt: true): date.nextDay,
      },
      child: Focus(
        autofocus: true,
        child: LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth >= 800) {
              // Desktop / wide window: side rail and a centred, width-limited content area
              return Scaffold(
                body: Row(
                  children: [
                    NavigationRail(
                      selectedIndex: _selectedIndex,
                      onDestinationSelected: _select,
                      labelType: NavigationRailLabelType.all,
                      destinations: [
                        for (final t in _tabs)
                          NavigationRailDestination(
                            icon: Icon(t.$1),
                            selectedIcon: Icon(t.$2),
                            label: Text(t.$3),
                          ),
                      ],
                    ),
                    const VerticalDivider(width: 1),
                    Expanded(
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 900),
                          child: body,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }
            return Scaffold(
              body: body,
              bottomNavigationBar: NavigationBar(
                selectedIndex: _selectedIndex,
                onDestinationSelected: _select,
                destinations: [
                  for (final t in _tabs)
                    NavigationDestination(
                      icon: Icon(t.$1),
                      selectedIcon: Icon(t.$2),
                      label: t.$3,
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
