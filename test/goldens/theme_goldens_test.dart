@Tags(['golden'])
library;

import 'dart:io';

import 'package:clock/clock.dart';
import 'package:dijital_dunyam/core/l10n/generated/app_localizations_tr.dart';
import 'package:dijital_dunyam/core/theme/app_theme_style.dart';
import 'package:dijital_dunyam/features/birthdays/data/drift_person_repository.dart';
import 'package:dijital_dunyam/features/notes/data/drift_note_repository.dart';
import 'package:dijital_dunyam/features/routines/data/drift_routine_repository.dart';
import 'package:dijital_dunyam/features/settings/domain/appearance_settings.dart';
import 'package:dijital_dunyam/features/tasks/data/drift_task_repository.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fakes.dart';
import '../helpers/pump_app.dart';

/// Screenshots of every style × mode (Faz 12.6 / 12.7). Update after an
/// intended visual change: `flutter test test/goldens --update-goldens`.
void main() {
  final l10n = AppLocalizationsTr();
  const phone = Size(400, 860);
  final now = DateTime.utc(2026, 12, 2, 10);
  final today = DateTime.utc(2026, 12, 2);

  setUpAll(() async {
    Future<void> load(String family, List<String> files) async {
      final loader = FontLoader(family);
      for (final f in files) {
        final bytes = File(f).readAsBytesSync();
        loader.addFont(Future.syncValue(ByteData.sublistView(bytes)));
      }
      await loader.load();
    }

    final sdk = Platform.environment['FLUTTER_ROOT']!;
    await load('Inter', ['assets/fonts/inter/Inter.ttf']);
    await load('Nunito', ['assets/fonts/nunito/Nunito.ttf']);
    await load('Manrope', ['assets/fonts/manrope/Manrope.ttf']);
    await load('MaterialIcons', [
      '$sdk/bin/cache/artifacts/material_fonts/materialicons-regular.otf',
    ]);
  });

  Future<TestDeps> deps(
    WidgetTester tester,
    AppearanceSettings look, {
    bool seed = true,
  }) async {
    final d = TestDeps(settings: InMemorySettingsRepository(appearance: look));
    if (!seed) return d;
    await tester.runAsync(() async {
      await DriftRoutineRepository(d.db)
          .createRoutine(name: 'Su iç', startDate: today, remind: false);
      await DriftRoutineRepository(d.db)
          .createRoutine(name: 'Kitap oku', startDate: today, remind: false);
      await DriftNoteRepository(d.db).createNote(
        title: 'Alışveriş',
        body: 'Süt, ekmek, zeytin',
        isPinned: true,
      );
      await DriftPersonRepository(d.db)
          .createPerson(name: 'Ayşe', month: 12, day: 2);
      await DriftTaskRepository(d.db).createTask(title: 'Faturayı öde');
    });
    return d;
  }

  // flutter_test draws shadows as hard outlines; the screenshots show the
  // real ones (warm cards are raised). Reset before the test ends.
  Future<void> shadows(Future<void> Function() body) async {
    debugDisableShadows = false;
    try {
      await body();
    } finally {
      debugDisableShadows = true;
    }
  }

  for (final style in AppThemeStyle.values) {
    for (final mode in [AppThemeMode.light, AppThemeMode.dark]) {
      final name = '${style.name}_${mode.name}';
      final look = AppearanceSettings(style: style, mode: mode);

      testWidgets('today $name', (tester) async {
        await shadows(
          () => withClock(Clock.fixed(now), () async {
            await tester.pumpAppAt(phone, deps: await deps(tester, look));
            await expectLater(
              find.byType(MaterialApp),
              matchesGoldenFile('images/today_$name.png'),
            );
          }),
        );
      });

      testWidgets('empty notes $name', (tester) async {
        await shadows(
          () => withClock(Clock.fixed(now), () async {
            await tester.pumpAppAt(
              phone,
              deps: await deps(tester, look, seed: false),
            );
            await tester.tap(find.text(l10n.navLibrary).last);
            await tester.pumpAndSettle();
            await tester.tap(find.text(l10n.libraryNotesTitle).first);
            await tester.pumpAndSettle();
            await expectLater(
              find.byType(MaterialApp),
              matchesGoldenFile('images/notes_empty_$name.png'),
            );
          }),
        );
      });
    }
  }
}
