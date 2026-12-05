import 'package:clock/clock.dart';
import 'package:dijital_dunyam/core/l10n/generated/app_localizations_tr.dart';
import 'package:dijital_dunyam/core/theme/app_theme_style.dart';
import 'package:dijital_dunyam/features/birthdays/data/drift_person_repository.dart';
import 'package:dijital_dunyam/features/notes/data/drift_note_repository.dart';
import 'package:dijital_dunyam/features/routines/data/drift_routine_repository.dart';
import 'package:dijital_dunyam/features/settings/domain/appearance_settings.dart';
import 'package:dijital_dunyam/features/tasks/data/drift_task_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fakes.dart';
import '../helpers/pump_app.dart';

/// Accessibility tour (Faz 12.6): every tab in every style and mode meets
/// Flutter's tap target, label and contrast guidelines, and survives a
/// doubled system text size without overflowing.
void main() {
  final l10n = AppLocalizationsTr();
  const phone = Size(400, 860);
  final now = DateTime.utc(2026, 12, 2, 10);
  final today = DateTime.utc(2026, 12, 2);

  Future<TestDeps> seeded(WidgetTester tester, AppearanceSettings look) async {
    final deps = TestDeps(
      settings: InMemorySettingsRepository(appearance: look),
    );
    await tester.runAsync(() async {
      await DriftRoutineRepository(deps.db)
          .createRoutine(name: 'Su iç', startDate: today, remind: false);
      await DriftNoteRepository(deps.db)
          .createNote(title: 'Alışveriş', body: 'Süt', isPinned: true);
      await DriftPersonRepository(deps.db)
          .createPerson(name: 'Ayşe', month: 12, day: 5);
      await DriftTaskRepository(deps.db).createTask(title: 'Fatura');
    });
    return deps;
  }

  final tabs = [
    l10n.navToday,
    l10n.navCalendar,
    l10n.navRoutines,
    l10n.navLibrary,
  ];

  for (final style in AppThemeStyle.values) {
    for (final mode in [AppThemeMode.light, AppThemeMode.dark]) {
      testWidgets('guidelines: ${style.name} ${mode.name}', (tester) async {
        await withClock(Clock.fixed(now), () async {
          final handle = tester.ensureSemantics();
          final deps = await seeded(
            tester,
            AppearanceSettings(style: style, mode: mode),
          );
          await tester.pumpAppAt(phone, deps: deps);
          for (final tab in tabs) {
            await tester.tap(find.text(tab).last);
            await tester.pumpAndSettle();
            await expectLater(
              tester,
              meetsGuideline(androidTapTargetGuideline),
              reason: '$tab tap targets',
            );
            await expectLater(
              tester,
              meetsGuideline(labeledTapTargetGuideline),
              reason: '$tab labels',
            );
            await expectLater(
              tester,
              meetsGuideline(textContrastGuideline),
              reason: '$tab contrast',
            );
          }
          handle.dispose();
        });
      });
    }
  }

  testWidgets('doubled text size: no overflow on any tab', (tester) async {
    await withClock(Clock.fixed(now), () async {
      final deps = await seeded(tester, AppearanceSettings.defaults);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpAppAt(phone, deps: deps);
      for (final tab in tabs) {
        await tester.tap(find.text(tab).last);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: tab);
      }
    });
  });
}
