import 'package:clock/clock.dart';
import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:dijital_dunyam/core/widgets/empty_state.dart';
import 'package:dijital_dunyam/features/calendar/domain/holidays.dart';
import 'package:dijital_dunyam/features/calendar/presentation/calendar_view.dart';
import 'package:dijital_dunyam/features/calendar/presentation/event_labels.dart';
import 'package:dijital_dunyam/features/calendar/presentation/holiday_labels.dart';
import 'package:dijital_dunyam/features/calendar/presentation/holiday_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:timezone/timezone.dart' as tz;

/// The coming year's holidays and religious days, with the long breaks
/// (and bridge days) they make.
class HolidaysPage extends ConsumerWidget {
  const new({super.key});

  static ValueKey<String> breakKey(LongBreak b) =>
      ValueKey('holidays.break.${b.start.toIso8601String().substring(0, 10)}');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final today = CalendarView.dayOf(clock.now(), tz.local);
    final async = ref.watch(upcomingHolidaysProvider(today));
    final data = async.value;

    final Widget body;
    if (data == null) {
      body = const SizedBox.shrink();
    } else if (data.holidays.isEmpty) {
      body = EmptyState(
        icon: Icons.celebration_outlined,
        message: l10n.holidaysNone,
        accentColor: context.colors.calendar,
      );
    } else {
      // Each long break is shown above the holiday it starts with.
      final breaks = {
        for (final b in data.breaks)
          data.holidays
                      .where((h) => !h.date.isBefore(b.start))
                      .firstOrNull
                      ?.date ??
                  b.start:
              b,
      };
      final shownBreaks = <LongBreak>{};
      body = Scrollbar(
        child: ListView(
          padding: const EdgeInsets.only(bottom: AppSpacing.xxxl),
          children: [
            for (final h in data.holidays) ...[
              if (breaks[h.date] case final b? when shownBreaks.add(b))
                _BreakTile(key: breakKey(b), longBreak: b),
              HolidayTile(
                holiday: h,
                subtitle:
                    '${EventLabels.dayTitle(l10n, h.date)} · '
                    '${HolidayLabels.detail(l10n, h)}',
              ),
            ],
            Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Text(
                l10n.holidaysSource,
                style: context.textTheme.bodySmall?.copyWith(
                  color: context.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text(l10n.holidaysTitle)),
      body: body,
    );
  }
}

class _BreakTile extends StatelessWidget {
  const new({required this.longBreak, super.key});

  final LongBreak longBreak;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final b = longBreak;
    final scheme = context.colorScheme;
    final text = b.bridgeDays.isEmpty
        ? l10n.holidaysLongBreak(b.length)
        : l10n.holidaysBridge(b.bridgeDays.length, b.joinedLength);
    final days = b.bridgeDays.isEmpty
        ? '${EventLabels.dayTitle(l10n, b.start)} – '
              '${EventLabels.dayTitle(l10n, b.end)}'
        : b.bridgeDays.map((d) => EventLabels.dayTitle(l10n, d)).join(', ');
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.xs,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: scheme.secondaryContainer,
          borderRadius: context.shapes.mdAll,
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            spacing: AppSpacing.md,
            children: [
              Icon(Icons.beach_access_outlined, color: scheme.secondary),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      text,
                      style: context.textTheme.titleSmall?.copyWith(
                        color: scheme.onSecondaryContainer,
                      ),
                    ),
                    Text(
                      days,
                      style: context.textTheme.bodySmall?.copyWith(
                        color: scheme.onSecondaryContainer,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Settings > Takvim: which holidays are shown.
class HolidaySwitches extends ConsumerWidget {
  const new({super.key});

  static const ValueKey<String> officialKey = ValueKey('holidays.official');
  static const ValueKey<String> religiousKey = ValueKey('holidays.religious');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(holidaySettingsProvider).value;
    if (filter == null) return const SizedBox.shrink();
    final l10n = context.l10n;
    final notifier = ref.read(holidaySettingsProvider.notifier);
    return Column(
      children: [
        SwitchListTile(
          key: officialKey,
          secondary: const Icon(Icons.flag_outlined),
          title: Text(l10n.holidaysOfficialSwitch),
          subtitle: Text(l10n.holidaysOfficialSwitchSubtitle),
          value: filter.official,
          onChanged: (on) => notifier.setOfficial(shown: on),
        ),
        SwitchListTile(
          key: religiousKey,
          secondary: const Icon(Icons.nights_stay_outlined),
          title: Text(l10n.holidaysReligiousSwitch),
          subtitle: Text(l10n.holidaysReligiousSwitchSubtitle),
          value: filter.religious,
          onChanged: (on) => notifier.setReligious(shown: on),
        ),
      ],
    );
  }
}
