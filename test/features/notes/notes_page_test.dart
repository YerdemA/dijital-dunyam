import 'dart:convert';

import 'package:dijital_dunyam/core/l10n/generated/app_localizations_tr.dart';
import 'package:dijital_dunyam/core/sharing/file_exporter.dart';
import 'package:dijital_dunyam/core/theme/app_theme_style.dart';
import 'package:dijital_dunyam/features/library/presentation/library_page.dart';
import 'package:dijital_dunyam/features/notes/data/drift_note_repository.dart';
import 'package:dijital_dunyam/features/notes/domain/note.dart';
import 'package:dijital_dunyam/features/notes/presentation/note_editor_page.dart';
import 'package:dijital_dunyam/features/notes/presentation/notes_page.dart';
import 'package:dijital_dunyam/features/notes/presentation/widgets/markdown_toolbar.dart';
import 'package:dijital_dunyam/features/notes/presentation/widgets/note_card.dart';
import 'package:dijital_dunyam/features/notes/presentation/widgets/note_markdown_view.dart';
import 'package:dijital_dunyam/features/settings/domain/appearance_settings.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fakes.dart';
import '../../helpers/pump_app.dart';

void main() {
  final l10n = AppLocalizationsTr();
  const phone = Size(400, 800);

  Future<(TestDeps, DriftNoteRepository)> openNotes(
    WidgetTester tester, {
    Size size = phone,
    Future<void> Function(DriftNoteRepository repo)? seed,
    AppearanceSettings? appearance,
  }) async {
    final deps = TestDeps(
      settings: InMemorySettingsRepository(appearance: appearance),
    );
    final repo = DriftNoteRepository(deps.db);
    if (seed != null) await tester.runAsync(() => seed(repo));
    await tester.pumpAppAt(size, deps: deps);
    await tester.tap(find.text(l10n.navLibrary));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(LibraryPage.cardKey('notes')));
    await tester.pumpAndSettle();
    return (deps, repo);
  }

  Future<void> back(WidgetTester tester) async {
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
  }

  testWidgets('library hub shows the live note count', (tester) async {
    final deps = TestDeps();
    final repo = DriftNoteRepository(deps.db);
    await tester.runAsync(() async {
      await repo.createNote(title: 'a');
      await repo.createNote(title: 'b');
    });
    await tester.pumpAppAt(phone, deps: deps);
    await tester.tap(find.text(l10n.navLibrary));
    await tester.pumpAndSettle();
    expect(find.text(l10n.libraryNotesCount(2)), findsOneWidget);
    expect(find.text(l10n.libraryTablesCount(0)), findsOneWidget);
  });

  testWidgets('empty state → write a note → it appears in the grid', (
    tester,
  ) async {
    await openNotes(tester);
    expect(find.text(l10n.notesEmptyMessage), findsOneWidget);

    await tester.tap(find.text(l10n.emptyAddFirst));
    await tester.pumpAndSettle();
    expect(find.byType(NoteEditorPage), findsOneWidget);
    await tester.enterText(find.byKey(NoteEditorPage.titleKey), 'Alışveriş');
    await tester.enterText(find.byKey(NoteEditorPage.bodyKey), 'süt, ekmek');
    await back(tester);

    expect(find.byType(NoteCard), findsOneWidget);
    expect(find.text('Alışveriş'), findsOneWidget);
    expect(find.text('süt, ekmek'), findsOneWidget);
  });

  testWidgets('a new note left blank is not kept', (tester) async {
    await openNotes(tester);
    await tester.tap(find.byKey(NotesPage.newNoteKey));
    await tester.pumpAndSettle();
    await back(tester);
    expect(find.byType(NoteCard), findsNothing);
    expect(find.text(l10n.notesEmptyMessage), findsOneWidget);
  });

  testWidgets('pinned notes come first under their own header', (tester) async {
    await openNotes(
      tester,
      seed: (repo) async {
        await repo.createNote(title: 'Sabit', isPinned: true);
        await repo.createNote(title: 'Normal');
      },
    );
    expect(find.text(l10n.notesPinnedHeader), findsOneWidget);
    expect(find.text(l10n.notesOthersHeader), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Sabit')).dy,
      lessThan(tester.getTopLeft(find.text('Normal')).dy),
    );
  });

  testWidgets('search is Turkish-aware and shows a no-results state', (
    tester,
  ) async {
    await openNotes(
      tester,
      seed: (repo) async {
        await repo.createNote(title: 'İstanbul gezisi');
        await repo.createNote(title: 'Market');
      },
    );
    await tester.enterText(find.byKey(NotesPage.searchKey), 'ISTANBUL');
    await tester.pumpAndSettle();
    expect(find.text('İstanbul gezisi'), findsOneWidget);
    expect(find.text('Market'), findsNothing);

    await tester.enterText(find.byKey(NotesPage.searchKey), 'yok böyle');
    await tester.pumpAndSettle();
    expect(find.text(l10n.notesNoResults), findsOneWidget);
  });

  testWidgets('tag chips filter the grid', (tester) async {
    late String okul;
    await openNotes(
      tester,
      seed: (repo) async {
        okul = (await repo.createTag('Okul')).id;
        await repo.createNote(title: 'Ödev', tagIds: {okul});
        await repo.createNote(title: 'Market');
      },
    );
    await tester.tap(find.byKey(NotesPage.tagChipKey(okul)));
    await tester.pumpAndSettle();
    expect(find.text('Ödev'), findsOneWidget);
    expect(find.text('Market'), findsNothing);

    await tester.tap(find.byKey(NotesPage.tagChipKey(null)));
    await tester.pumpAndSettle();
    expect(find.text('Market'), findsOneWidget);
  });

  testWidgets('long press → delete → undo brings the note back', (
    tester,
  ) async {
    await openNotes(
      tester,
      seed: (repo) => repo.createNote(title: 'Silinecek'),
    );
    await tester.longPress(find.text('Silinecek'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.noteDelete));
    await tester.pumpAndSettle();
    expect(find.text('Silinecek'), findsNothing);
    expect(find.text(l10n.noteDeleted), findsOneWidget);

    await tester.tap(find.text(l10n.undo));
    await tester.pumpAndSettle();
    expect(find.text('Silinecek'), findsOneWidget);
  });

  testWidgets('right click opens the same menu (desktop)', (tester) async {
    await openNotes(
      tester,
      size: const Size(1280, 800),
      seed: (repo) => repo.createNote(title: 'Masaüstü'),
    );
    await tester.tap(find.text('Masaüstü'), buttons: kSecondaryButton);
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.notePin));
    await tester.pumpAndSettle();
    expect(find.text(l10n.notesPinnedHeader), findsOneWidget);
  });

  testWidgets('editor: pin, color, checklist conversion are saved', (
    tester,
  ) async {
    final (_, repo) = await openNotes(
      tester,
      seed: (repo) => repo.createNote(title: 'Liste', body: 'süt\nekmek'),
    );
    await tester.tap(find.text('Liste'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(NoteEditorPage.pinKey));
    await tester.tap(find.byKey(NoteEditorPage.colorKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(l10n.noteColorGreen));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(NoteEditorPage.menuKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.noteToChecklist));
    await tester.pumpAndSettle();
    expect(find.byKey(NoteEditorPage.itemKey(1)), findsOneWidget);
    await tester.tap(find.byKey(NoteEditorPage.itemCheckKey(0)));
    await tester.pumpAndSettle();
    await back(tester);

    final note = (await tester.runAsync(() => repo.watchNotes().first))!.single;
    expect(note.isPinned, isTrue);
    expect(note.color, NoteColor.green);
    expect(note.kind, NoteKind.checklist);
    expect(note.checklist.map((i) => (i.text, i.done)), [
      ('süt', true),
      ('ekmek', false),
    ]);
  });

  testWidgets('editor: notes open formatted; to-dos tick, links open', (
    tester,
  ) async {
    final (deps, repo) = await openNotes(
      tester,
      seed: (repo) => repo.createNote(
        title: 'Plan',
        body: '# Hafta\n- [ ] süt\n**kalın** ve [site](https://ornek.com)',
      ),
    );
    await tester.tap(find.text('Plan'));
    await tester.pumpAndSettle();

    expect(find.byKey(NoteEditorPage.readViewKey), findsOneWidget);
    expect(find.byKey(NoteEditorPage.bodyKey), findsNothing);
    expect(find.byKey(MarkdownToolbar.buttonKey('bold')), findsNothing);
    expect(find.text('Hafta', findRichText: true), findsOneWidget);
    expect(find.text('kalın ve site', findRichText: true), findsOneWidget);

    await tester.tap(find.byKey(NoteMarkdownView.taskKey(1)));
    await tester.pumpAndSettle();
    await tester.tapOnText(find.textRange.ofSubstring('site'));
    await tester.pump();
    expect(deps.openedLinks, [Uri.parse('https://ornek.com')]);
    await back(tester);

    final note = (await tester.runAsync(() => repo.watchNotes().first))!.single;
    expect(
      note.body,
      '# Hafta\n- [x] süt\n**kalın** ve [site](https://ornek.com)',
    );
  });

  testWidgets('editor: "Düzenle" shows the text and the format buttons', (
    tester,
  ) async {
    final (_, repo) = await openNotes(
      tester,
      seed: (repo) => repo.createNote(title: 'Liste', body: 'süt'),
    );
    await tester.tap(find.text('Liste'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(NoteEditorPage.editKey));
    await tester.pumpAndSettle();
    expect(find.byKey(NoteEditorPage.readViewKey), findsNothing);
    await tester.enterText(find.byKey(NoteEditorPage.bodyKey), 'süt\nekmek');
    // Select both lines, then make them to-dos.
    final field = tester.widget<TextField>(find.byKey(NoteEditorPage.bodyKey));
    field.controller!.selection = const TextSelection(
      baseOffset: 0,
      extentOffset: 9,
    );
    await tester.tap(find.byKey(MarkdownToolbar.buttonKey('task')));
    await tester.pumpAndSettle();
    expect(field.controller!.text, '- [ ] süt\n- [ ] ekmek');

    await tester.tap(find.byKey(NoteEditorPage.editKey));
    await tester.pumpAndSettle();
    expect(find.byKey(NoteMarkdownView.taskKey(0)), findsOneWidget);
    expect(find.byKey(NoteMarkdownView.taskKey(1)), findsOneWidget);
    await back(tester);

    final note = (await tester.runAsync(() => repo.watchNotes().first))!.single;
    expect(note.body, '- [ ] süt\n- [ ] ekmek');
  });

  testWidgets('editor: Ctrl+Z and Ctrl+Shift+Z undo and redo note edits', (
    tester,
  ) async {
    final (_, repo) = await openNotes(
      tester,
      seed: (repo) => repo.createNote(title: 'Plan', body: 'İlk metin'),
    );
    await tester.tap(find.text('Plan'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(NoteEditorPage.editKey));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(NoteEditorPage.bodyKey), 'Yeni metin');
    await tester.pumpAndSettle();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextField>(find.byKey(NoteEditorPage.bodyKey))
          .controller!
          .text,
      'İlk metin',
    );

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextField>(find.byKey(NoteEditorPage.bodyKey))
          .controller!
          .text,
      'Yeni metin',
    );

    await back(tester);
    final note = (await tester.runAsync(() => repo.watchNotes().first))!.single;
    expect(note.body, 'Yeni metin');
  });

  testWidgets('editor: a picture is added below the line and shown', (
    tester,
  ) async {
    final (deps, repo) = await openNotes(
      tester,
      seed: (repo) => repo.createNote(title: 'Gezi', body: 'Deniz\nKum'),
    );
    deps.covers.nextPick = 'resim.jpg';
    await tester.tap(find.text('Gezi'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(NoteEditorPage.editKey));
    await tester.pumpAndSettle();
    final field = tester.widget<TextField>(find.byKey(NoteEditorPage.bodyKey));
    field.controller!.selection = const TextSelection.collapsed(offset: 2);

    await tester.tap(find.byKey(MarkdownToolbar.buttonKey('image')));
    await tester.pumpAndSettle();
    expect(field.controller!.text, 'Deniz\n![](image:resim.jpg)\n\nKum');

    await tester.tap(find.byKey(NoteEditorPage.editKey));
    await tester.pumpAndSettle();
    // Not on this device (the fake store has no files): a placeholder.
    expect(find.bySemanticsLabel(l10n.noteImageMissing), findsOneWidget);
    await back(tester);
    final note = (await tester.runAsync(() => repo.watchNotes().first))!.single;
    expect(note.body, contains('![](image:resim.jpg)'));
  });

  testWidgets('editor: a note is exported as a Markdown file', (tester) async {
    final (deps, _) = await openNotes(
      tester,
      seed: (repo) => repo.createNote(title: 'Plan: Pazar', body: '- [ ] süt'),
    );
    await tester.tap(find.text('Plan: Pazar'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(NoteEditorPage.menuKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(NoteEditorPage.exportKey));
    await tester.pumpAndSettle();

    final export = deps.exporter.exports.single;
    expect(export.type, ExportFileType.markdown);
    expect(export.fileName, 'Plan- Pazar.md');
    expect(utf8.decode(export.bytes), '# Plan: Pazar\n\n- [ ] süt');
  });

  testWidgets('editor: tags can be created and attached', (tester) async {
    final (_, repo) = await openNotes(
      tester,
      seed: (repo) => repo.createNote(title: 'Ödev'),
    );
    await tester.tap(find.text('Ödev'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(NoteEditorPage.tagsKey));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Okul');
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.tagCreate('Okul')));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(10, 10)); // close the sheet
    await tester.pumpAndSettle();
    expect(find.widgetWithText(InputChip, 'Okul'), findsOneWidget);
    await back(tester);

    final note = (await tester.runAsync(() => repo.watchNotes().first))!.single;
    expect(note.tagIds, hasLength(1));
  });

  testWidgets('emptying a note deletes it on close, with undo', (tester) async {
    await openNotes(tester, seed: (repo) => repo.createNote(title: 'Geçici'));
    await tester.tap(find.text('Geçici'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(NoteEditorPage.titleKey), '');
    await back(tester);
    expect(find.text(l10n.noteEmptyDeleted), findsOneWidget);
    expect(find.byType(NoteCard), findsNothing);

    await tester.tap(find.text(l10n.undo));
    await tester.pumpAndSettle();
    expect(find.text('Geçici'), findsOneWidget);
  });

  for (final size in [const Size(320, 640), const Size(1280, 800)]) {
    testWidgets('grid renders without overflow at ${size.width}px', (
      tester,
    ) async {
      await openNotes(
        tester,
        size: size,
        seed: (repo) async {
          final tag = await repo.createTag('Çok uzun bir etiket adı');
          for (var i = 0; i < 6; i++) {
            await repo.createNote(
              title: 'Not $i — oldukça uzun bir başlık satırı',
              body: 'Gövde metni ' * 20,
              isPinned: i.isEven,
              color: NoteColor.values[i],
              tagIds: {tag.id},
            );
          }
          await repo.createNote(
            kind: NoteKind.checklist,
            checklist: [
              for (var i = 0; i < 8; i++)
                ChecklistItem(id: '$i', text: 'Madde $i', done: i.isOdd),
            ],
          );
        },
      );
      expect(tester.takeException(), isNull);
      expect(find.byType(NoteCard), findsWidgets);
      // The list is built lazily: the last card appears when scrolled to.
      await tester.scrollUntilVisible(
        find.text(l10n.noteChecklistMore(3)),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      expect(tester.takeException(), isNull);
      expect(find.text(l10n.noteChecklistMore(3)), findsOneWidget);
    });
  }

  for (final style in AppThemeStyle.values) {
    for (final mode in [AppThemeMode.light, AppThemeMode.dark]) {
      testWidgets('notes and editor render in ${style.name}/${mode.name}', (
        tester,
      ) async {
        await openNotes(
          tester,
          appearance: AppearanceSettings(style: style, mode: mode),
          seed: (repo) async {
            for (final color in <NoteColor?>[null, ...NoteColor.values]) {
              await repo.createNote(title: 'Not ${color?.name}', color: color);
            }
          },
        );
        expect(tester.takeException(), isNull);
        await tester.tap(find.text('Not blue'));
        await tester.pumpAndSettle();
        expect(find.byType(NoteEditorPage), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
