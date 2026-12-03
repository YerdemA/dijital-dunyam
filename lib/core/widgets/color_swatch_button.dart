import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:material_ui/material_ui.dart';

/// A round color choice (48 dp tap target) with a check when [selected].
class ColorSwatchButton extends StatelessWidget {
  const new({
    required this.color,
    required this.label,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final Color color;

  /// Tooltip and screen-reader name of the color.
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    return Tooltip(
      message: label,
      child: Semantics(
        selected: selected,
        button: true,
        label: label,
        excludeSemantics: true,
        child: InkResponse(
          onTap: onTap,
          radius: AppSizes.minTapTarget / 2,
          child: SizedBox.square(
            dimension: AppSizes.minTapTarget,
            child: Center(
              child: AnimatedContainer(
                duration: AppMotion.fast,
                width: AppSizes.colorSwatch,
                height: AppSizes.colorSwatch,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: color,
                  border: Border.all(
                    color: selected ? scheme.onSurface : scheme.outlineVariant,
                    width: selected
                        ? AppSizes.selectedBorder
                        : AppSizes.hairline,
                  ),
                ),
                child: selected
                    ? Icon(
                        Icons.check,
                        size: AppSizes.iconSm,
                        color: scheme.surface,
                      )
                    : null,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
