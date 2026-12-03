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
  static const ValueKey<String> choose = ValueKey('deviceCalendar.choose');
  static ValueKey<String> calendar(String id) =>
      ValueKey('deviceCalendar.calendar.$id');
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

/// Settings > Takvim: which phone calendars appear (shown while the phone
/// calendar is on).
class PhoneCalendarsTile extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final calendars = ref.watch(phoneCalendarsProvider).value ?? const [];
    if (calendars.isEmpty) return const SizedBox.shrink();
    final hidden =
        ref.watch(hiddenPhoneCalendarsProvider).value ?? const <String>{};
    final shown = calendars.where((c) => !hidden.contains(c.id)).length;
    final l10n = context.l10n;
    return ListTile(
      key: DeviceCalendarKeys.choose,
      leading: const Icon(Icons.checklist_outlined),
      title: Text(l10n.deviceCalendarChoose),
      subtitle: Text(
        l10n.deviceCalendarChooseSubtitle(shown, calendars.length),
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => showModalBottomSheet<void>(
        context: context,
        useRootNavigator: true,
        useSafeArea: true,
        isScrollControlled: true,
        builder: (_) => const PhoneCalendarsSheet(),
      ),
    );
  }
}

/// Check list of the phone's calendars, grouped by account.
class PhoneCalendarsSheet extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final calendars = ref.watch(phoneCalendarsProvider).value ?? const [];
    final hidden =
        ref.watch(hiddenPhoneCalendarsProvider).value ?? const <String>{};
    final groups = <String, List<PhoneCalendar>>{};
    for (final c in calendars) {
      groups.putIfAbsent(PhoneCalendarLabels.account(l10n, c), () => []).add(c);
    }
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      maxChildSize: 0.95,
      builder: (context, controller) => ListView(
        controller: controller,
        padding: const EdgeInsets.only(bottom: AppSpacing.lg),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.xl,
              AppSpacing.lg,
              AppSpacing.xl,
              AppSpacing.xs,
            ),
            child: Text(
              l10n.deviceCalendarChoose,
              style: context.textTheme.titleLarge,
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
            child: Text(
              l10n.deviceCalendarChooseIntro,
              style: context.textTheme.bodyMedium?.copyWith(
                color: context.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          for (final MapEntry(key: account, value: items)
              in groups.entries) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.xl,
                AppSpacing.lg,
                AppSpacing.xl,
                AppSpacing.xs,
              ),
              child: Text(
                account,
                style: context.textTheme.labelLarge?.copyWith(
                  color: context.colorScheme.primary,
                ),
              ),
            ),
            for (final c in items)
              CheckboxListTile(
                key: DeviceCalendarKeys.calendar(c.id),
                value: !hidden.contains(c.id),
                onChanged: (on) => unawaited(
                  ref
                      .read(hiddenPhoneCalendarsProvider.notifier)
                      .setShown(c.id, shown: on ?? false),
                ),
                secondary: Icon(
                  Icons.circle,
                  size: AppSizes.iconSm,
                  color: c.color == null
                      ? context.colorScheme.onSurfaceVariant
                      : Color(c.color!),
                ),
                title: Text(PhoneCalendarLabels.name(l10n, c)),
              ),
          ],
        ],
      ),
    );
  }
}

/// Readable names: some phones store resource keys for their own calendars
/// ("calendar_displayname_local").
abstract final class PhoneCalendarLabels {
  static const String _keyPrefix = 'calendar_displayname_';
  static const String _accountKeyPrefix = 'account_name_';

  static String name(AppLocalizations l10n, PhoneCalendar c) {
    if (!c.name.startsWith(_keyPrefix)) return c.name;
    return c.name.contains('birthday')
        ? l10n.deviceCalendarContactsBirthdays
        : l10n.deviceCalendarLocalName;
  }

  static String account(AppLocalizations l10n, PhoneCalendar c) {
    final account = c.account;
    if (c.isLocal || account == null || account.startsWith(_accountKeyPrefix)) {
      return l10n.deviceCalendarOnThisPhone;
    }
    return account;
  }
}
