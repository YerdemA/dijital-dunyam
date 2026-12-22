import 'package:dijital_dunyam/core/layout/adaptive_scaffold.dart';
import 'package:dijital_dunyam/core/router/routes.dart';
import 'package:dijital_dunyam/core/widgets/quick_add_sheet.dart';
import 'package:dijital_dunyam/features/notes/data/drift_note_repository.dart';
import 'package:dijital_dunyam/features/projects/data/projects_repository.dart';
import 'package:dijital_dunyam/features/projects/domain/project_cloud.dart';
import 'package:dijital_dunyam/features/projects/presentation/active_project_bar.dart';
import 'package:dijital_dunyam/features/projects/presentation/project_detail_page.dart';
import 'package:dijital_dunyam/features/projects/presentation/project_dialog.dart';
import 'package:dijital_dunyam/features/projects/presentation/projects_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fakes.dart';
import '../../helpers/pump_app.dart';

void main() {
  const phone = Size(400, 900);

  Future<TestDeps> openProjects(
    WidgetTester tester,
    FakeProjectCloud cloud, {
    Size size = phone,
  }) async {
    final deps = await tester.pumpAppAt(size, deps: TestDeps(projects: cloud));
    GoRouter.of(tester.element(find.byType(AdaptiveScaffold)))
        .go(AppRoutes.projects);
    await tester.pumpAndSettle();
    return deps;
  }

  for (final size in const [phone, Size(1300, 900)]) {
    testWidgets('create, open, add, leave (${size.width})', (tester) async {
      final cloud = FakeProjectCloud();
      final deps = await openProjects(tester, cloud, size: size);
      final notes = DriftNoteRepository(deps.db);
      await tester.runAsync(() => notes.createNote(title: 'Kişisel not'));
      Future<int> noteCount() async =>
          (await tester.runAsync(() => notes.watchNotes().first))!.length;

      await tester.tap(find.byKey(ProjectsPage.createKey));
      await tester.pumpAndSettle();
      final submit = find.byKey(ProjectDialog.submitKey);
      expect(tester.widget<FilledButton>(submit).onPressed, isNull);
      await tester.enterText(find.byKey(ProjectDialog.valueKey), ' Tatil ');
      await tester.pump();
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // On the project's page, still in the personal space.
      expect(find.byType(ProjectDetailPage), findsOneWidget);
      expect(find.byKey(ActiveProjectFrame.leaveKey), findsNothing);
      expect(cloud.projects.values.single.name, 'Tatil');

      await tester.tap(find.byKey(ProjectDetailPage.openKey));
      await tester.pumpAndSettle();
      expect(find.byKey(ActiveProjectFrame.leaveKey), findsOneWidget);
      expect(await noteCount(), 0);

      await tester.tap(find.byKey(ActiveProjectFrame.leaveKey));
      await tester.pumpAndSettle();
      expect(find.byKey(ActiveProjectFrame.leaveKey), findsNothing);
      expect(await noteCount(), 1);
    });
  }

  testWidgets('a wrong code is explained and can be corrected', (tester) async {
    final cloud = FakeProjectCloud()
      ..add('p1', 'Tatil', 'READCODE', 'EDITCODE');
    await openProjects(tester, cloud);
    await tester.tap(find.byKey(ProjectsPage.joinKey));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(ProjectDialog.valueKey), 'yanlış');
    await tester.pump();
    await tester.tap(find.byKey(ProjectDialog.submitKey));
    await tester.pumpAndSettle();
    expect(
      find.text('Bu koda ait bir proje yok. Kodu kontrol et.'),
      findsOneWidget,
    );

    await tester.enterText(find.byKey(ProjectDialog.valueKey), 'readcode');
    await tester.pump();
    await tester.tap(find.byKey(ProjectDialog.submitKey));
    await tester.pumpAndSettle();
    expect(find.byType(ProjectDetailPage), findsOneWidget);
    expect(find.text('Salt okuma'), findsOneWidget);

    // A reader cannot add records.
    await tester.tap(find.byKey(ProjectDetailPage.openKey));
    await tester.pumpAndSettle();
    expect(find.text('Tatil · salt okuma'), findsOneWidget);
    await tester.tap(find.byKey(AdaptiveScaffold.fabKey));
    await tester.pumpAndSettle();
    expect(find.byType(QuickAddSheet), findsNothing);
    expect(
      find.text('Bu projede yalnızca görüntüleme iznin var.'),
      findsOneWidget,
    );
  });

  testWidgets('an opened project syncs, then follows live changes', (
    tester,
  ) async {
    final remote = FakeSyncRemote();
    final cloud = FakeProjectCloud()
      ..add('p1', 'Ev', 'R', 'E', joined: ProjectRole.editor);
    Map<String, Object?> note(String id, String title) => {
      'id': id,
      'title': title,
      'body': '',
      'kind': 'text',
      'user_id': 'someone',
      'project_id': 'p1',
      'created_at': '2026-12-20T09:00:00Z',
      'updated_at': '2026-12-20T09:00:00Z',
      'deleted_at': null,
      'is_pinned': false,
      'color': null,
      'checklist': '[]',
    };
    remote.put('notes', note('n1', 'Koli al'));
    final deps = await tester.pumpAppAt(
      phone,
      deps: TestDeps(projects: cloud, remote: remote),
    );
    final projects = ProjectsRepository(deps.db, cloud);
    await tester.runAsync(projects.refresh);
    await tester.runAsync(() => projects.setActiveProject('p1'));
    final notes = DriftNoteRepository(deps.db);
    Future<List<String>> titles() async {
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump(const Duration(seconds: 1));
      }
      return [
        for (final n in (await tester.runAsync(
          () => notes.watchNotes().first,
        ))!)
          n.title,
      ];
    }

    expect(await titles(), ['Koli al']);
    remote
      ..put('notes', note('n2', 'Bant al'))
      ..announceChange();
    expect(await titles(), unorderedEquals(['Koli al', 'Bant al']));
  });

  testWidgets('projects of the account and the change log appear', (
    tester,
  ) async {
    final cloud = FakeProjectCloud()
      ..add('p1', 'Ev', 'R', 'E', joined: ProjectRole.owner)
      ..changes.add(
        ProjectChange(
          actor: 'Ayşe',
          action: ProjectAction.updated,
          component: 'grid_cells',
          label: '',
          fields: const ['content', 'some_technical_column'],
          at: DateTime.utc(2026, 12, 20, 9),
        ),
      );
    await openProjects(tester, cloud, size: const Size(700, 2400));
    await tester.tap(find.text('Ev'));
    await tester.pumpAndSettle();
    expect(find.text('Ayşe düzenledi: tablo hücresi'), findsOneWidget);
    expect(find.textContaining('Değişen alanlar: içerik'), findsOneWidget);

    // The codes were made on another device: new ones can be.
    await tester.tap(find.text('Yeni kodlar oluştur'));
    await tester.pumpAndSettle();
    expect(find.text('Salt okuma kodu'), findsOneWidget);
    expect(find.text('Düzenleme kodu'), findsOneWidget);
  });

  test('codes: 20 characters without look-alikes', () {
    final code = ProjectsRepository.generateCode();
    expect(code, matches(RegExp(r'^[A-HJ-NP-Z2-9]{20}$')));
  });
}
