import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/database/database.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/services/notification_service.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = context.text;

    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        title: const Text('Settings'),
        centerTitle: true,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Appearance Section
          _buildSectionHeader('Appearance', colors, text),
          const SizedBox(height: 8),
          _buildSettingsCard([
            _buildSettingTile(
              icon: Icons.brightness_6_outlined,
              title: 'Theme',
              subtitle: 'Choose light, dark, or system theme',
              trailing: _buildThemeSelector(),
              onTap: _showThemeDialog,
            ),
            _buildSettingTile(
              icon: Icons.format_list_numbered,
              title: 'Week starts on',
              subtitle: 'Choose first day of the week',
              trailing: _buildWeekStartSelector(),
              onTap: _showWeekStartDialog,
            ),
            _buildSettingTile(
              icon: Icons.view_compact,
              title: 'Compact view',
              subtitle: 'Show more events in less space',
              trailing: _buildCompactViewSwitch(),
            ),
          ]),

          const SizedBox(height: 24),

          if (!kIsWeb) ...[
          // Notifications Section
          _buildSectionHeader('Notifications', colors, text),
          const SizedBox(height: 8),
          _buildSettingsCard([
            _buildSettingTile(
              icon: Icons.notifications_outlined,
              title: 'Enable notifications',
              subtitle: 'Receive reminders for events and time blocks',
              trailing: _buildNotificationsSwitch(),
            ),
            _buildSettingTile(
              icon: Icons.schedule,
              title: 'Default reminder',
              subtitle: 'When to remind before events',
              trailing: _buildDefaultReminderSelector(),
              onTap: _showDefaultReminderDialog,
            ),
            _buildSettingTile(
              icon: Icons.notifications,
              title: 'Notification settings',
              subtitle: 'Open system notification settings',
              trailing: Icon(Icons.chevron_right, color: colors.onSurfaceVariant),
              onTap: () => NotificationService.instance.openNotificationSettings(),
            ),
          ]),

          const SizedBox(height: 24),

          ],
          // Time Blocking Section
          _buildSectionHeader('Time Blocking', colors, text),
          const SizedBox(height: 8),
          _buildSettingsCard([
            _buildSettingTile(
              icon: Icons.timer_outlined,
              title: 'Default block duration',
              subtitle: 'Default length for new time blocks',
              trailing: _buildDefaultDurationSelector(),
              onTap: _showDefaultDurationDialog,
            ),
          ]),

          const SizedBox(height: 24),

          // Data & Privacy Section
          _buildSectionHeader('Data & Privacy', colors, text),
          const SizedBox(height: 8),
          _buildSettingsCard([
            _buildSettingTile(
              icon: Icons.backup_outlined,
              title: 'Export data',
              subtitle: 'Copy your schedule as JSON',
              trailing: Icon(Icons.chevron_right, color: colors.onSurfaceVariant),
              onTap: _exportData,
            ),
            _buildSettingTile(
              icon: Icons.restore_outlined,
              title: 'Import data',
              subtitle: 'Restore from copied JSON',
              trailing: Icon(Icons.chevron_right, color: colors.onSurfaceVariant),
              onTap: _importData,
            ),
            _buildSettingTile(
              icon: Icons.delete_forever,
              title: 'Clear all data',
              subtitle: 'Permanently delete all events and blocks',
              trailing: Icon(Icons.chevron_right, color: colors.error),
              onTap: _showClearDataDialog,
            ),
          ]),

          const SizedBox(height: 24),

          // About Section
          _buildSectionHeader('About', colors, text),
          const SizedBox(height: 8),
          _buildSettingsCard([
            _buildSettingTile(
              icon: Icons.info_outline,
              title: 'Version',
              subtitle: '1.0.0',
              trailing: Text('1.0.0', style: text.bodyMedium?.copyWith(color: colors.onSurfaceVariant)),
            ),
          ]),

          const SizedBox(height: 32),

          const SizedBox(height: 32),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title, ColorScheme colors, TextTheme text) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        title.toUpperCase(),
        style: text.labelLarge?.copyWith(
          color: colors.primary,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  Widget _buildSettingsCard(List<Widget> children, {ColorScheme? colors}) {
    colors ??= context.colors;
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.outline),
      ),
      child: Column(
        children: children.map((child) => child).toList(),
      ),
    );
  }

  Widget _buildSettingTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required Widget trailing,
    VoidCallback? onTap,
    Color? titleColor,
  }) {
    final colors = context.colors;
    final text = context.text;
    return ListTile(
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: colors.primary.withOpacity(0.1),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(icon, color: colors.primary, size: 22),
      ),
      title: Text(title, style: text.titleMedium?.copyWith(
        fontWeight: FontWeight.w500,
        color: titleColor ?? colors.onSurface,
      )),
      subtitle: Text(subtitle, style: text.bodySmall?.copyWith(color: colors.onSurfaceVariant)),
      trailing: trailing,
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
    );
  }

  // Theme Selector
  Widget _buildThemeSelector() {
    final themeAsync = ref.watch(themeModeSettingProvider);
    return themeAsync.when(
      data: (value) => _buildThemeChip(value ?? 'system'),
      loading: () => const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2)),
      error: (_, __) => _buildThemeChip('system'),
    );
  }

  Widget _buildThemeChip(String theme) {
    final colors = context.colors;
    final text = context.text;
    final labels = {'light': 'Light', 'dark': 'Dark', 'system': 'System'};
    final icons = {'light': Icons.light_mode, 'dark': Icons.dark_mode, 'system': Icons.settings_brightness};
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: colors.primary.withOpacity(0.1),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icons[theme] ?? Icons.settings_brightness, size: 16, color: colors.primary),
          const SizedBox(width: 4),
          Text(labels[theme] ?? 'System', style: text.labelMedium?.copyWith(color: colors.primary, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  void _showThemeDialog() {
    final colors = context.colors;
    final text = context.text;
    final currentTheme = ref.read(themeModeSettingProvider).valueOrNull ?? 'system';
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Choose Theme'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildThemeOption('Light', 'light', Icons.light_mode, currentTheme == 'light'),
            _buildThemeOption('Dark', 'dark', Icons.dark_mode, currentTheme == 'dark'),
            _buildThemeOption('System', 'system', Icons.settings_brightness, currentTheme == 'system'),
          ],
        ),
      ),
    );
  }

  Widget _buildThemeOption(String label, String value, IconData icon, bool selected) {
    final colors = context.colors;
    final text = context.text;
    return ListTile(
      leading: Icon(icon, color: selected ? colors.primary : colors.onSurfaceVariant),
      title: Text(label, style: text.titleMedium?.copyWith(
        color: selected ? colors.primary : colors.onSurface,
        fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
      )),
      trailing: selected ? Icon(Icons.check, color: colors.primary) : null,
      onTap: () {
        ref.read(settingsDaoProvider).setSetting('theme_mode', value);
        Navigator.pop(context);
      },
    );
  }

  // Week Start Selector
  Widget _buildWeekStartSelector() {
    final weekStartAsync = ref.watch(weekStartSettingProvider);
    return weekStartAsync.when(
      data: (value) => _buildWeekStartChip(value ?? 'monday'),
      loading: () => const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2)),
      error: (_, __) => _buildWeekStartChip('monday'),
    );
  }

  Widget _buildWeekStartChip(String value) {
    final colors = context.colors;
    final text = context.text;
    final label = value == 'sunday' ? 'Sunday' : 'Monday';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: colors.primary.withOpacity(0.1),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(label, style: text.labelMedium?.copyWith(color: colors.primary, fontWeight: FontWeight.w600)),
    );
  }

  void _showWeekStartDialog() {
    final colors = context.colors;
    final text = context.text;
    final current = ref.read(weekStartSettingProvider).valueOrNull ?? 'monday';
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Week Starts On'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildWeekStartOption('Monday', 'monday', current == 'monday'),
            _buildWeekStartOption('Sunday', 'sunday', current == 'sunday'),
          ],
        ),
      ),
    );
  }

  Widget _buildWeekStartOption(String label, String value, bool selected) {
    final colors = context.colors;
    final text = context.text;
    return ListTile(
      title: Text(label, style: text.titleMedium?.copyWith(
        color: selected ? colors.primary : colors.onSurface,
        fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
      )),
      trailing: selected ? Icon(Icons.check, color: colors.primary) : null,
      onTap: () {
        ref.read(settingsDaoProvider).setSetting('week_start', value);
        Navigator.pop(context);
      },
    );
  }

  // Time Format Selector
  Widget _buildTimeFormatSelector() {
    final timeFormatAsync = ref.watch(timeFormatSettingProvider);
    return timeFormatAsync.when(
      data: (value) => _buildTimeFormatChip(value ?? '24h'),
      loading: () => const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2)),
      error: (_, __) => _buildTimeFormatChip('24h'),
    );
  }

  Widget _buildTimeFormatChip(String value) {
    final colors = context.colors;
    final text = context.text;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: colors.primary.withOpacity(0.1),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(value, style: text.labelMedium?.copyWith(color: colors.primary, fontWeight: FontWeight.w600)),
    );
  }

  void _showTimeFormatDialog() {
    final colors = context.colors;
    final text = context.text;
    final current = ref.read(timeFormatSettingProvider).valueOrNull ?? '24h';
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Time Format'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildTimeFormatOption('24-hour (14:30)', '24h', current == '24h'),
            _buildTimeFormatOption('12-hour (2:30 PM)', '12h', current == '12h'),
          ],
        ),
      ),
    );
  }

  Widget _buildTimeFormatOption(String label, String value, bool selected) {
    final colors = context.colors;
    final text = context.text;
    return ListTile(
      title: Text(label, style: text.titleMedium?.copyWith(
        color: selected ? colors.primary : colors.onSurface,
        fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
      )),
      trailing: selected ? Icon(Icons.check, color: colors.primary) : null,
      onTap: () {
        ref.read(settingsDaoProvider).setSetting('time_format', value);
        Navigator.pop(context);
      },
    );
  }

  // Switches
  Widget _buildCompactViewSwitch() {
    final compactAsync = ref.watch(compactViewSettingProvider);
    return compactAsync.when(
      data: (value) => Switch(
        value: value == 'true',
        onChanged: (v) => ref.read(settingsDaoProvider).setSetting('compact_view', v.toString()),
        activeColor: context.colors.primary,
      ),
      loading: () => const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2)),
      error: (_, __) => Switch(value: false, onChanged: (_) {}),
    );
  }

  Widget _buildShowWeekendsSwitch() {
    final weekendsAsync = ref.watch(showWeekendsSettingProvider);
    return weekendsAsync.when(
      data: (value) => Switch(
        value: value == 'true',
        onChanged: (v) => ref.read(settingsDaoProvider).setSetting('show_weekends', v.toString()),
        activeColor: context.colors.primary,
      ),
      loading: () => const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2)),
      error: (_, __) => Switch(value: true, onChanged: (_) {}),
    );
  }

  Widget _buildNotificationsSwitch() {
    final notifAsync = ref.watch(notificationsEnabledSettingProvider);
    return notifAsync.when(
      data: (value) => Switch(
        value: value != 'false',
        onChanged: (v) {
          ref.read(settingsDaoProvider).setSetting('notifications_enabled', v.toString());
          if (!v) NotificationService.instance.cancelAllNotifications();
        },
        activeColor: context.colors.primary,
      ),
      loading: () => const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2)),
      error: (_, __) => Switch(value: true, onChanged: (_) {}),
    );
  }

  Widget _buildFocusSoundsSwitch() {
    return Switch(
      value: false,
      onChanged: (_) {},
      activeColor: context.colors.primary,
    );
  }

  Widget _buildAutoBreaksSwitch() {
    return Switch(
      value: true,
      onChanged: (_) {},
      activeColor: context.colors.primary,
    );
  }

  Widget _buildFocusModeSwitch() {
    return Switch(
      value: false,
      onChanged: (_) {},
      activeColor: context.colors.primary,
    );
  }

  // Default Reminder
  Widget _buildDefaultReminderSelector() {
    final reminderAsync = ref.watch(defaultReminderSettingProvider);
    return reminderAsync.when(
      data: (value) => _buildReminderChip(value ?? '15min'),
      loading: () => const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2)),
      error: (_, __) => _buildReminderChip('15min'),
    );
  }

  Widget _buildReminderChip(String value) {
    final colors = context.colors;
    final text = context.text;
    final labels = {
      'none': 'None',
      '5min': '5 min',
      '15min': '15 min',
      '30min': '30 min',
      '1hour': '1 hour',
      '1day': '1 day',
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: colors.primary.withOpacity(0.1),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(labels[value] ?? value, style: text.labelMedium?.copyWith(color: colors.primary, fontWeight: FontWeight.w600)),
    );
  }

  void _showDefaultReminderDialog() {
    final colors = context.colors;
    final text = context.text;
    final current = ref.read(defaultReminderSettingProvider).valueOrNull ?? '15min';
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Default Reminder'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildReminderOption('None', 'none', current == 'none'),
            _buildReminderOption('5 minutes before', '5min', current == '5min'),
            _buildReminderOption('15 minutes before', '15min', current == '15min'),
            _buildReminderOption('30 minutes before', '30min', current == '30min'),
            _buildReminderOption('1 hour before', '1hour', current == '1hour'),
            _buildReminderOption('1 day before', '1day', current == '1day'),
          ],
        ),
      ),
    );
  }

  Widget _buildReminderOption(String label, String value, bool selected) {
    final colors = context.colors;
    final text = context.text;
    return ListTile(
      title: Text(label, style: text.titleMedium?.copyWith(
        color: selected ? colors.primary : colors.onSurface,
        fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
      )),
      trailing: selected ? Icon(Icons.check, color: colors.primary) : null,
      onTap: () {
        ref.read(settingsDaoProvider).setSetting('default_reminder', value);
        Navigator.pop(context);
      },
    );
  }

  // Default Duration
  Widget _buildDefaultDurationSelector() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: context.colors.primary.withOpacity(0.1),
        borderRadius: BorderRadius.circular(16),
      ),
      child: FutureBuilder<String?>(
        future: ref.read(settingsDaoProvider).getSetting('default_block_duration'),
        builder: (context, snap) => Text('${snap.data ?? '60'} min'),
      ),
    );
  }

  Future<void> _showDefaultDurationDialog() async {
    final minutes = await showDialog<int>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Default block duration'),
        children: [
          for (final m in [30, 45, 60, 90, 120])
            SimpleDialogOption(onPressed: () => Navigator.pop(context, m), child: Text('$m minutes')),
        ],
      ),
    );
    if (minutes == null) return;
    await ref.read(settingsDaoProvider).setSetting('default_block_duration', '$minutes');
    if (mounted) setState(() {});
  }

  void _say(String message) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _exportData() async {
    final db = ref.read(databaseProvider);
    final events = await db.select(db.events).get();
    final blocks = await db.select(db.timeBlocks).get();
    await Clipboard.setData(ClipboardData(text: jsonEncode({
      'events': [for (final e in events) e.toJson()],
      'timeBlocks': [for (final b in blocks) b.toJson()],
    })));
    _say('Backup copied. Paste it somewhere safe.');
  }

  Future<void> _importData() async {
    try {
      final clip = await Clipboard.getData(Clipboard.kTextPlain);
      final data = jsonDecode(clip?.text ?? '') as Map<String, dynamic>;
      final events = [for (final e in data['events'] as List) Event.fromJson(e as Map<String, dynamic>)];
      final blocks = [for (final b in data['timeBlocks'] as List) TimeBlock.fromJson(b as Map<String, dynamic>)];
      final db = ref.read(databaseProvider);
      await db.batch((batch) {
        batch.insertAllOnConflictUpdate(db.events, events);
        batch.insertAllOnConflictUpdate(db.timeBlocks, blocks);
      });
      _say('Imported ${events.length} events and ${blocks.length} time blocks');
    } catch (e) {
      _say('Import failed. Copy a backup first. ($e)');
    }
  }

  Future<void> _showClearDataDialog() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear all data?'),
        content: const Text('All events and time blocks will be permanently deleted.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete all')),
        ],
      ),
    );
    if (ok != true) return;
    final db = ref.read(databaseProvider);
    await db.delete(db.events).go();
    await db.delete(db.timeBlocks).go();
    if (!kIsWeb) await NotificationService.instance.cancelAllNotifications();
    _say('All data cleared');
  }

  Future<void> _launchUrl(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }
}