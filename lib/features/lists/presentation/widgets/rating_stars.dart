import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:dijital_dunyam/features/lists/domain/collection.dart';
import 'package:material_ui/material_ui.dart';

/// Read-only 1–5 stars.
class RatingStars extends StatelessWidget {
  const new({required this.rating, this.size = AppSizes.iconSm, super.key});

  final int rating;
  final double size;

  @override
  Widget build(BuildContext context) {
    final color = context.colors.lists;
    return Semantics(
      label: context.l10n.itemRatingStars(rating),
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = ItemRating.min; i <= ItemRating.max; i++)
              Icon(
                i <= rating ? Icons.star_rounded : Icons.star_outline_rounded,
                size: size,
                color: color,
              ),
          ],
        ),
      ),
    );
  }
}

/// Tappable 1–5 stars; tapping the current rating clears it.
class RatingInput extends StatelessWidget {
  const new({required this.rating, required this.onChanged, super.key});

  final int? rating;
  final ValueChanged<int?> onChanged;

  static ValueKey<String> starKey(int value) => ValueKey('rating.star.$value');

  @override
  Widget build(BuildContext context) {
    final color = context.colors.lists;
    final current = rating ?? 0;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = ItemRating.min; i <= ItemRating.max; i++)
          IconButton(
            key: starKey(i),
            tooltip: context.l10n.itemRatingStars(i),
            isSelected: i <= current,
            icon: Icon(Icons.star_outline_rounded, color: color),
            selectedIcon: Icon(Icons.star_rounded, color: color),
            onPressed: () => onChanged(i == rating ? null : i),
          ),
      ],
    );
  }
}
