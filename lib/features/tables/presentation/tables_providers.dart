import 'package:dijital_dunyam/features/tables/data/tables_providers.dart';
import 'package:dijital_dunyam/features/tables/domain/grid.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'tables_providers.g.dart';

/// Every table, most recently changed first.
@riverpod
Stream<List<Grid>> grids(Ref ref) =>
    ref.watch(gridRepositoryProvider).watchGrids();

/// Saved templates, by name.
@riverpod
Stream<List<Grid>> gridTemplates(Ref ref) =>
    ref.watch(gridRepositoryProvider).watchTemplates();

/// One table (`null` once deleted).
@riverpod
Stream<Grid?> grid(Ref ref, String id) =>
    ref.watch(gridRepositoryProvider).watchGrid(id);

/// Non-empty cells of a table by (row id, column id).
@riverpod
Stream<Map<(String, String), GridCell>> gridCells(Ref ref, String gridId) => ref
    .watch(gridRepositoryProvider)
    .watchCells(gridId)
    .map((cells) => {for (final c in cells) (c.rowId, c.columnId): c});
