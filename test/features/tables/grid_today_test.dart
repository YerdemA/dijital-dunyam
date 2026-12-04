import 'package:dijital_dunyam/core/l10n/generated/app_localizations_tr.dart';
import 'package:dijital_dunyam/features/tables/domain/grid.dart';
import 'package:dijital_dunyam/features/tables/presentation/grid_labels.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  final l10n = AppLocalizationsTr();
  // Wednesday.
  final wednesday = DateTime.utc(2026, 12, 2);

  setUpAll(() => initializeDateFormatting('tr'));

  Grid grid({required List<String> rows, required List<String> columns}) =>
      Grid(
        id: 'g',
        name: 'T',
        kind: GridKind.blank,
        rows: [
          for (final (i, l) in rows.indexed) GridLine(id: 'r$i', label: l),
        ],
        columns: [
          for (final (i, l) in columns.indexed) GridLine(id: 'c$i', label: l),
        ],
        createdAt: wednesday,
        updatedAt: wednesday,
      );

  group('todayLine', () {
    test('day columns: full names, any case', () {
      final g = grid(
        rows: ['1. ders'],
        columns: ['pazartesi', ' Salı ', 'Çarşamba', 'Perşembe'],
      );
      final hit = GridTemplates.todayLine(l10n, g, wednesday);
      expect(hit?.axis, GridAxis.column);
      expect(hit?.line.id, 'c2');
      final tuesday = DateTime.utc(2026, 12);
      expect(GridTemplates.todayLine(l10n, g, tuesday)?.line.id, 'c1');
    });

    test('short names and day rows', () {
      final hit = GridTemplates.todayLine(
        l10n,
        grid(rows: ['Pzt', 'Sal', 'Çar', 'Per'], columns: ['Sabah', 'Akşam']),
        wednesday,
      );
      expect(hit?.axis, GridAxis.row);
      expect(hit?.line.id, 'r2');
    });

    test('a week without today, a lone day name or none: no line', () {
      expect(
        GridTemplates.todayLine(
          l10n,
          grid(rows: ['1'], columns: ['Pazartesi', 'Salı']),
          wednesday,
        ),
        isNull,
      );
      expect(
        GridTemplates.todayLine(
          l10n,
          grid(rows: ['1'], columns: ['Çarşamba', 'Not']),
          wednesday,
        ),
        isNull,
      );
      expect(
        GridTemplates.todayLine(
          l10n,
          grid(rows: ['1'], columns: ['A', 'B']),
          wednesday,
        ),
        isNull,
      );
    });

    test('hidden columns are skipped', () {
      final g = grid(rows: ['1'], columns: ['Pazartesi', 'Salı', 'Çarşamba']);
      final hidden = g.copyWith(
        columns: [
          for (final c in g.columns)
            if (c.id == 'c2') c.copyWith(hidden: true) else c,
        ],
      );
      expect(GridTemplates.todayLine(l10n, hidden, wednesday), isNull);
    });
  });
}
