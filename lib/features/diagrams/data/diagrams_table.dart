import 'package:dijital_dunyam/core/database/sync_columns.dart';
import 'package:drift/drift.dart';

/// Diagrams (Faz 11, schema v12). See `Diagram` for the meaning.
@DataClassName('DiagramRow')
class Diagrams extends Table with SyncColumns {
  TextColumn get name => text()();

  /// `DiagramKind` name; plain text so an unknown kind from a newer app
  /// falls back instead of failing.
  TextColumn get kind => text().withDefault(const Constant('blank'))();

  /// The boxes and arrows, see `DiagramCodec`.
  TextColumn get document => text().withDefault(const Constant('{}'))();

  /// `SearchText.of(name, box texts, arrow labels)`.
  TextColumn get searchText => text().withDefault(const Constant(''))();
}
