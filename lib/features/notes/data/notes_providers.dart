import 'package:dijital_dunyam/core/database/database_providers.dart';
import 'package:dijital_dunyam/features/notes/data/drift_note_repository.dart';
import 'package:dijital_dunyam/features/notes/domain/note_repository.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'notes_providers.g.dart';

@Riverpod(keepAlive: true)
NoteRepository noteRepository(Ref ref) =>
    DriftNoteRepository(ref.watch(appDatabaseProvider));
