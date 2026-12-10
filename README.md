# Scheduler - Cross-Platform Scheduling App

A modern, cross-platform scheduling app built with Flutter that works on iOS, Android, Windows, macOS, Linux, and Web. Features calendar views, time blocking, reminders, and a beautiful Material 3 design.

## Features

- 📅 **Calendar Views** - Day, Week, Month, and Schedule views
- ⏰ **Time Blocking** - Create focused work sessions with categories and priorities
- 🔔 **Smart Reminders** - Local notifications for events and time blocks
- 🎨 **Beautiful UI** - Material 3 design with light/dark themes
- 📊 **Analytics** - Track your time blocking progress
- 🔄 **Recurring Events** - Support for daily, weekly, monthly, yearly recurrence
- 🌙 **Dark Mode** - Automatic system theme detection
- 💾 **Offline First** - Local SQLite database with Drift
- 🔔 **Cross-Platform** - Single codebase for all platforms

## Tech Stack

- **Framework**: Flutter 3.19+
- **Language**: Dart 3.2+
- **State Management**: Riverpod 2.4+
- **Database**: Drift (SQLite) with drift_dev for code generation
- **Calendar**: table_calendar
- **Notifications**: flutter_local_notifications with timezone support
- **Animations**: flutter_animate
- **UI**: Material 3, Google Fonts (Inter), flutter_slidable
- **Code Generation**: build_runner, freezed, json_serializable, riverpod_generator

## Getting Started

### Prerequisites

1. **Flutter SDK** (3.19 or later)
   ```bash
   # Install Flutter
   # https://docs.flutter.dev/get-started/install
   
   # Verify installation
   flutter doctor
   ```

2. **Dart SDK** (included with Flutter)

3. **IDE**: VS Code with Flutter extension, or Android Studio

### Installation

```bash
# Clone or navigate to the project
cd scheduler

# Install dependencies
flutter pub get

# Generate code (Drift database, Riverpod providers, Freezed models)
flutter pub run build_runner build --delete-conflicting-outputs

# Run the app
flutter run
```

### Development Commands

```bash
# Watch for changes and regenerate code automatically
flutter pub run build_runner watch --delete-conflicting-outputs

# Run tests
flutter test

# Analyze code
flutter analyze

# Build for release
flutter build apk --release           # Android
flutter build ios --release           # iOS
flutter build windows --release       # Windows
flutter build macos --release         # macOS
flutter build linux --release         # Linux
flutter build web --release           # Web
```

## Project Structure

```
lib/
├── main.dart                          # App entry point
├── core/
│   ├── theme/
│   │   └── app_theme.dart            # Material 3 theme configuration
│   ├── database/
│   │   ├── database.dart             # Drift database schema & DAOs
│   │   └── database.g.dart           # Generated Drift code
│   ├── providers/
│   │   ├── app_providers.dart        # Riverpod providers
│   │   └── app_providers.g.dart      # Generated Riverpod code
│   └── services/
│       └── notification_service.dart # Local notifications
├── features/
│   ├── calendar/
│   │   ├── calendar_screen.dart      # Main calendar screen
│   │   └── widgets/
│   │       ├── calendar_header.dart  # TableCalendar with custom styling
│   │       ├── event_list_item.dart  # Event list item with swipe actions
│   │       ├── event_bottom_sheet.dart # Add/edit event bottom sheet
│   │       └── add_event_fab.dart    # Floating action button
│   ├── time_blocking/
│   │   ├── time_blocking_screen.dart # Time blocking screen with tabs
│   │   └── widgets/
│   │       ├── time_block_timeline.dart # Visual timeline of blocks
│   │       └── add_time_block_bottom_sheet.dart # Add/edit time block
│   └── settings/
│       └── settings_screen.dart      # Settings with all preferences
└── assets/
    ├── images/
    └── icons/
```

## Key Features Implementation

### Calendar
- Uses `table_calendar` for robust calendar rendering
- Custom styled with Material 3 colors
- Month/Week/Day/Schedule view modes
- Event indicators with category colors
- Swipe-to-delete events

### Time Blocking
- Visual timeline view for the day
- Categories: Work, Personal, Study, Health, Creative, Admin, Break
- Priority levels: Low, Medium, High
- Flexible blocks that can be moved
- Completion tracking with analytics
- Break scheduling

### Notifications
- Android notification channels for different types
- iOS time-sensitive notifications
- Exact scheduling with timezone support
- Multiple reminders per event/block
- Focus mode persistent notifications

### Database (Drift)
- Type-safe SQL with Dart
- Tables: Events, TimeBlocks, Reminders, Calendars, Settings, TimeBlockingPreferences
- DAOs for all queries with reactive streams
- Soft deletes for data safety
- Migration strategy for schema updates

### State Management (Riverpod)
- Provider-based architecture
- Code generation with riverpod_generator
- Reactive streams for real-time UI updates
- Form state management for bottom sheets

## Platform-Specific Setup

### Android
- Minimum SDK: 21 (Android 5.0)
- Target SDK: 34 (Android 14)
- Permissions: Notifications, Vibrate, Wake Lock

### iOS
- Minimum iOS: 12.0
- Permissions: Notifications, Background App Refresh

### Desktop (Windows/macOS/Linux)
- Native window support
- System tray integration (planned)
- Keyboard shortcuts (planned)

## Customization

### Themes
Edit `lib/core/theme/app_theme.dart` to customize:
- Color palette
- Typography (uses Google Fonts Inter)
- Component styles (buttons, cards, inputs, etc.)

### Categories
Add/modify time block categories in:
- `lib/features/time_blocking/widgets/add_time_block_bottom_sheet.dart`
- `lib/features/time_blocking/widgets/time_block_timeline.dart`

### Default Settings
Modify default values in `lib/core/database/database.dart` in the `_insertDefaultSettings` method.

## Code Generation

The project uses several code generators. Run after making changes to:
- Database schema (`database.dart`)
- Riverpod providers (`app_providers.dart`)
- Freezed models (if added)

```bash
flutter pub run build_runner build --delete-conflicting-outputs
```

## Troubleshooting

### Build Runner Issues
```bash
# Clean and rebuild
flutter clean
flutter pub get
flutter pub run build_runner build --delete-conflicting-outputs
```

### Drift Database Issues
- Check `database.g.dart` is generated
- Verify schema version in `AppDatabase` class
- Run migrations if upgrading

### Notification Issues
- Android: Check notification permissions in settings
- iOS: Ensure notification permissions granted
- Desktop: May need additional setup for system notifications

## License

MIT License - feel free to use for personal or commercial projects.

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Run tests and analysis
5. Submit a pull request

## Roadmap

- [ ] Google Calendar sync
- [ ] Team/shared calendars
- [ ] Widget support (iOS/Android)
- [ ] Apple Watch / Wear OS support
- [ ] Natural language event creation
- [ ] Smart scheduling suggestions
- [ ] Pomodoro timer integration
- [ ] Export to PDF/CSV
- [ ] Backup to cloud (Firebase/Supabase)
- [ ] Keyboard shortcuts for desktop