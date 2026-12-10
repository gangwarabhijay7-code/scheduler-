import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../../../core/theme/app_theme.dart';
import 'event_bottom_sheet.dart';

class AddEventFab extends StatelessWidget {
  const AddEventFab({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return FloatingActionButton.extended(
      onPressed: () => _showAddEventSheet(context),
      icon: const Icon(Icons.add),
      label: const Text('New Event'),
      backgroundColor: colors.primary,
      foregroundColor: Colors.white,
      elevation: 4,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
    ).animate()
      .scale(duration: 500.ms, delay: 300.ms, curve: Curves.elasticOut)
      .fadeIn(duration: 300.ms, delay: 300.ms);
  }

  void _showAddEventSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const EventBottomSheet(),
    );
  }
}