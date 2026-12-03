import 'dart:async';

import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:dijital_dunyam/features/calendar/domain/device_calendar.dart';
import 'package:dijital_dunyam/features/calendar/presentation/device_calendar_providers.dart';
import 'package:dijital_dunyam/features/calendar/presentation/event_labels.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:timezone/timezone.dart' as tz;

abstract final class DeviceCalendarKeys {
  static const ValueKey<String> prompt = ValueKey('deviceCalendar.prompt');
  static const ValueKey<String> show = ValueKey('deviceCalendar.show');
  static const ValueKey<String> dismiss = ValueKey('deviceCalendar.dismiss');
  static const ValueKey<String> toggle = ValueKey('deviceCalendar.toggle');
  static ValueKey<String> event(String id) => ValueKey('deviceEvent.$id');
}

/// Turns the phone calendar on (asks for the permission); a permanent
/// denial offers the app settings.
Future<void> showDeviceCalendar(BuildContext context, WidgetRef ref) async {
  final l10n = context.l10n;
  final messenger = ScaffoldMessenger.of(context);
  final access = await ref
      .read(deviceCalendarControllerProvider.notifier)
      .show();
  if (access != DeviceCalendarAccess.denied) return;
  messenger.showSnackBar(
    SnackBar(
      content: Text(l10n.deviceCalendarDenied),
      action: SnackBarAction(
        label: l10n.deviceCalendarOpenSettings,
        onPressed: () =>
            unawaited(ref.read(deviceCalendarSourceProvider).openSettings()),
      ),
    ),
  );
}

/// One-time invitation on the calendar: show the phone's events too?
class DeviceCalendarPrompt extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(deviceCalendarControllerProvider).value;
    if (settings == null || !settings.shouldAsk) return const SizedBox.shrink();
    final l10n = context.l10n;
    return Card(
      key: DeviceCalendarKeys.prompt,
      margin: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.sm,
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.event_note_outlined, color: context.colors.calendar),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    l10n.deviceCalendarPromptTitle,
                    style: context.textTheme.titleSmall,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              l10n.deviceCalendarPromptBody,
              style: context.textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: AppSpacing.sm,
              children: [
                TextButton(
                  key: DeviceCalendarKeys.dismiss,
                  onPressed: () => ref
                      .read(deviceCalendarControllerProvider.notifier)
                      .hide(),
                  child: Text(l10n.deviceCalendarPromptDismiss),
                ),
                FilledButton.tonal(
                  key: DeviceCalendarKeys.show,
                  onPressed: () => showDeviceCalendar(context, ref),
                  child: Text(l10n.deviceCalendarPromptShow),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// A phone calendar event in the agenda (opens the phone's calendar app).
class DeviceEventTile extends ConsumerWidget {
  const new({required this.event, required this.day, super.key});

  final DeviceEvent event;
  final DateTime day;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final color = event.color;
    return ListTile(
      key: DeviceCalendarKeys.event(event.id),
      leading: Icon(
        Icons.event_outlined,
        color: color == null
            ? context.colorScheme.onSurfaceVariant
            : Color(color),
      ),
      minLeadingWidth: AppSizes.iconMd,
      title: Text(event.title, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        EventLabels.deviceEventTime(context.l10n, event, day, tz.local),
      ),
      onTap: () =>
          unawaited(ref.read(deviceCalendarSourceProvider).open(event.id)),
    );
  }
}

/// Settings > Takvim (phones with a calendar only).
class DeviceCalendarSwitch extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(deviceCalendarControllerProvider).value;
    if (settings == null || !settings.available) return const SizedBox.shrink();
    final l10n = context.l10n;
    return SwitchListTile(
      key: DeviceCalendarKeys.toggle,
      secondary: const Icon(Icons.event_note_outlined),
      title: Text(l10n.deviceCalendarSwitch),
      subtitle: Text(l10n.deviceCalendarSwitchSubtitle),
      value: settings.shown,
      onChanged: (on) => on
          ? showDeviceCalendar(context, ref)
          : ref.read(deviceCalendarControllerProvider.notifier).hide(),
    );
  }
}
