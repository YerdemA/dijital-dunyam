import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:dijital_dunyam/features/lists/domain/collection.dart';
import 'package:dijital_dunyam/features/lists/presentation/list_labels.dart';
import 'package:dijital_dunyam/features/lists/presentation/widgets/item_cover.dart';
import 'package:dijital_dunyam/features/lists/presentation/widgets/rating_stars.dart';
import 'package:material_ui/material_ui.dart';

/// Cover, status, title, subtitle and rating of one list item.
class ItemCard extends StatelessWidget {
  const new({
    required this.item,
    required this.template,
    required this.onTap,
    required this.onMenu,
    super.key,
  });

  final CollectionItem item;
  final CollectionTemplate template;
  final VoidCallback onTap;
  final void Function(Offset? globalPosition) onMenu;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = context.textTheme;
    final scheme = context.colorScheme;
    final subtitle = item.subtitle?.trim() ?? '';
    final rating = item.rating;

    return InkWell(
      onTap: onTap,
      onLongPress: () => onMenu(null),
      onSecondaryTapUp: (d) => onMenu(d.globalPosition),
      borderRadius: context.shapes.mdAll,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: context.shapes.mdAll,
            child: Stack(
              children: [
                ItemCover(title: item.title, coverFile: item.coverFile),
                PositionedDirectional(
                  top: AppSpacing.xs,
                  start: AppSpacing.xs,
                  end: AppSpacing.xs,
                  child: Align(
                    alignment: AlignmentDirectional.topStart,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                        vertical: AppSpacing.xs / 2,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.surface.withValues(alpha: 0.85),
                        borderRadius: context.shapes.smAll,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        spacing: AppSpacing.xs,
                        children: [
                          Icon(
                            item.status.icon,
                            size: AppSizes.iconXs,
                            color: scheme.onSurface,
                          ),
                          Flexible(
                            child: Text(
                              template.statusLabel(l10n, item.status),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: text.labelSmall,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            item.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: text.titleSmall,
          ),
          if (subtitle.isNotEmpty)
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
          if (rating != null) ...[
            const SizedBox(height: AppSpacing.xs),
            RatingStars(rating: rating, size: AppSizes.iconXs),
          ],
        ],
      ),
    );
  }
}
