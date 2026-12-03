import 'dart:async';

import 'package:clock/clock.dart';
import 'package:dijital_dunyam/features/notes/domain/note.dart';
import 'package:dijital_dunyam/features/notes/domain/note_repository.dart';
import 'package:flutter/foundation.dart';

/// What happened to the note when the editor closed.
sealed class NoteCloseResult {
  const new();
}

/// Saved (or nothing to save).
final class NoteKept extends NoteCloseResult {
  const new();
}

/// A new note was closed without content: nothing was stored.
final class NoteDiscarded extends NoteCloseResult {
  const new();
}

/// An existing note was emptied and has been soft-deleted (undoable).
final class NoteEmptiedAndDeleted extends NoteCloseResult {
  const new(this.noteId);

  final String noteId;
}

/// Auto-saving draft behind the note editor.
///
/// * Text edits are saved [debounce] after the last change; pin, color, tag
///   and kind changes are saved immediately.
/// * A new note is only created once it has content, so opening the editor
///   and leaving does not leave blank notes behind.
/// * Saves run one after another (never two `createNote` calls).
class NoteEditorSession extends ChangeNotifier {
  /// Editor for an existing [note].
  new existing(this._repository, Note note, {this.debounce = defaultDebounce})
    : _draft = note,
      _persisted = true;

  /// Editor for a new, not yet stored note.
  factory create(
    NoteRepository repository, {
    NoteKind kind = NoteKind.text,
    Set<String> tagIds = const {},
    Duration debounce = defaultDebounce,
  }) {
    final now = clock.now().toUtc();
    return NoteEditorSession._(
      repository,
      Note(id: '', createdAt: now, updatedAt: now, kind: kind, tagIds: tagIds),
      debounce: debounce,
    );
  }

  new _(this._repository, this._draft, {required this.debounce})
    : _persisted = false;

  static const Duration defaultDebounce = Duration(milliseconds: 600);

  final NoteRepository _repository;
  final Duration debounce;

  Note _draft;
  bool _persisted;
  bool _dirty = false;
  bool _closed = false;
  Timer? _timer;
  Future<void> _queue = Future.value();

  /// Current content (its `id` is empty until the note is first stored).
  Note get note => _draft;

  /// Whether the note exists in the repository.
  bool get isPersisted => _persisted;

  /// Applies [change]. Text edits are debounced; pass [immediate] for
  /// discrete actions (pin, color, tags, kind).
  void update(Note Function(Note) change, {bool immediate = false}) {
    if (_closed) return;
    final next = change(_draft);
    if (next == _draft) return;
    _draft = next;
    _dirty = true;
    notifyListeners();
    _timer?.cancel();
    if (immediate) {
      unawaited(flush());
    } else {
      _timer = Timer(debounce, () => unawaited(flush()));
    }
  }

  /// Saves pending changes now.
  Future<void> flush() {
    _timer?.cancel();
    _timer = null;
    return _queue = _queue.then((_) => _save());
  }

  Future<void> _save() async {
    if (!_dirty) return;
    final draft = _draft;
    if (!_persisted) {
      if (draft.isBlank) return;
      _dirty = false;
      final created = await _repository.createNote(
        title: draft.title,
        body: draft.body,
        kind: draft.kind,
        checklist: draft.checklist,
        color: draft.color,
        isPinned: draft.isPinned,
        tagIds: draft.tagIds,
      );
      _persisted = true;
      // Edits made while the insert was running are kept (and saved).
      _draft = _draft.copyWith(id: created.id, createdAt: created.createdAt);
      if (_dirty) await _save();
      return;
    }
    // An emptied note is not stored: closing deletes it with its last
    // content, so "Geri al" brings that back (typing again saves as usual).
    if (draft.isBlank) return;
    _dirty = false;
    await _repository.updateNote(draft);
  }

  /// Soft-deletes the note (the editor is closing). Returns its id, or
  /// `null` when it was never stored.
  Future<String?> delete() async {
    _closed = true;
    _timer?.cancel();
    await _queue;
    if (!_persisted) return null;
    await _repository.deleteNote(_draft.id);
    return _draft.id;
  }

  /// Saves and finishes the session.
  Future<NoteCloseResult> close() async {
    if (_closed) return const NoteKept();
    _closed = true;
    _timer?.cancel();
    await _queue;
    if (_draft.isBlank) {
      if (!_persisted) return const NoteDiscarded();
      await _repository.deleteNote(_draft.id);
      return NoteEmptiedAndDeleted(_draft.id);
    }
    await _save();
    return const NoteKept();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
