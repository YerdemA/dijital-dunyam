import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/features/update/domain/update.dart';

/// What a version brought: short lines from the ARB file.
typedef ReleaseNote = ({AppVersion version, List<String> items});

/// The "Yenilikler" (what's new) notes, newest first. Add an entry (and its
/// ARB text, parts separated by `|`) for every release.
abstract final class ReleaseNotes {
  /// Versions before the notes existed: an existing user who never saw
  /// any notes is treated as coming from this one.
  static const AppVersion firstWithoutNotes = AppVersion(0, 1, 1);

  static List<ReleaseNote> all(AppLocalizations l10n) => [
    (version: const AppVersion(0, 3, 0), items: l10n.whatsNew030.split('|')),
    (version: const AppVersion(0, 2, 1), items: l10n.whatsNew021.split('|')),
    (version: const AppVersion(0, 2, 0), items: l10n.whatsNew020.split('|')),
  ];

  /// Notes of versions up to [current] (newer entries wait for their
  /// release).
  static List<ReleaseNote> upTo(AppLocalizations l10n, AppVersion current) => [
    for (final n in all(l10n))
      if (!(n.version > current)) n,
  ];

  /// Notes the user has not seen: after [seen], up to [current].
  static List<ReleaseNote> unseen(
    AppLocalizations l10n, {
    required AppVersion seen,
    required AppVersion current,
  }) => [
    for (final n in upTo(l10n, current))
      if (n.version > seen) n,
  ];
}
