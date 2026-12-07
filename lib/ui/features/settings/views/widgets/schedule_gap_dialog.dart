import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:oreamnos/config/theme/app_spacing.dart';
import 'package:oreamnos/ui/features/settings/view_models/settings_view_model.dart';

/// Picker for the default gap between posts, used by the schedule sheet's
/// one-tap "next slot" suggestion (default 1 hour).
class ScheduleGapDialog extends ConsumerWidget {
  const ScheduleGapDialog({super.key});

  static const List<int> optionsMinutes = [30, 60, 120, 180];

  static String labelFor(int minutes) {
    if (minutes < 60) return '$minutes minutes';
    final hours = minutes / 60;
    final whole = hours == hours.truncateToDouble();
    return whole
        ? '${hours.toInt()} hour${hours == 1 ? '' : 's'}'
        : '${hours.toStringAsFixed(1)} hours';
  }

  static Future<void> show(BuildContext context) {
    return showDialog(
      context: context,
      builder: (context) => const ScheduleGapDialog(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final notifier = ref.read(settingsViewModelProvider.notifier);
    final selected = ref.watch(settingsViewModelProvider).scheduleGapMinutes;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: AppSpacing.borderRadiusLg),
      backgroundColor: theme.colorScheme.surface,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Default post gap',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'The schedule sheet suggests the next slot this long '
                'after your last published or scheduled post.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              RadioGroup<int>(
                groupValue: selected,
                onChanged: (value) {
                  if (value != null) notifier.setScheduleGapMinutes(value);
                },
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final minutes in optionsMinutes)
                      RadioListTile<int>(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        title: Text(labelFor(minutes)),
                        value: minutes,
                      ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Done'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
