import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/theme/app_theme.dart';
import 'package:dijital_dunyam/core/theme/app_theme_style.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:dijital_dunyam/features/settings/domain/appearance_settings.dart';
import 'package:dijital_dunyam/features/settings/presentation/appearance_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Settings → Görünüm: theme style cards and the light/dark selector.
class AppearanceSection extends ConsumerWidget {
  const new({super.key});

  static ValueKey<String> styleCardKey(AppThemeStyle style) =>
      ValueKey('themeStyleCard_${style.name}');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final appearance = ref.watch(appearanceControllerProvider);
    final controller = ref.read(appearanceControllerProvider.notifier);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Label(l10n.themeStyleLabel),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSpacing.md,
            children: [
              for (final style in AppThemeStyle.values)
                Expanded(
                  child: _StyleCard(
                    key: styleCardKey(style),
                    style: style,
                    selected: appearance.style == style,
                    onTap: () => controller.setStyle(style),
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          _Label(l10n.themeModeLabel),
          SegmentedButton<AppThemeMode>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(
                value: AppThemeMode.system,
                icon: const Icon(Icons.brightness_auto_outlined),
                label: Text(l10n.themeModeSystem),
              ),
              ButtonSegment(
                value: AppThemeMode.light,
                icon: const Icon(Icons.light_mode_outlined),
                label: Text(l10n.themeModeLight),
              ),
              ButtonSegment(
                value: AppThemeMode.dark,
                icon: const Icon(Icons.dark_mode_outlined),
                label: Text(l10n.themeModeDark),
              ),
            ],
            selected: {appearance.mode},
            onSelectionChanged: (s) => controller.setMode(s.single),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const new(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Text(text, style: context.textTheme.labelLarge),
    );
  }
}

/// A miniature of the style: its canvas, typeface and accents.
class _StyleCard extends StatelessWidget {
  const new({
    required this.style,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final AppThemeStyle style;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final (name, description) = switch (style) {
      AppThemeStyle.calm => (
        l10n.themeStyleCalm,
        l10n.themeStyleCalmDescription,
      ),
      AppThemeStyle.warm => (
        l10n.themeStyleWarm,
        l10n.themeStyleWarmDescription,
      ),
      AppThemeStyle.luxe => (
        l10n.themeStyleLuxe,
        l10n.themeStyleLuxeDescription,
      ),
    };
    // Show the style as it will look when picked: luxe starts dark.
    final previewBrightness =
        AppearanceSettings.preferredModeFor(style) == AppThemeMode.dark
        ? Brightness.dark
        : context.theme.brightness;
    final preview = AppTheme.of(style, previewBrightness);
    final outerShapes = context.shapes;
    final borderColor = selected
        ? context.colorScheme.primary
        : context.colorScheme.outlineVariant;

    return Semantics(
      selected: selected,
      button: true,
      label: '$name, $description',
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: outerShapes.mdAll,
          child: AnimatedContainer(
            duration: AppMotion.normal,
            curve: AppMotion.standard,
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              borderRadius: outerShapes.mdAll,
              border: Border.all(
                color: borderColor,
                width: selected ? AppSizes.selectedBorder : AppSizes.hairline,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Theme(data: preview, child: const _Miniature()),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        name,
                        style: context.textTheme.titleSmall,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (selected)
                      Icon(
                        Icons.check_circle,
                        size: AppSizes.iconSm,
                        color: context.colorScheme.primary,
                      ),
                  ],
                ),
                Text(
                  description,
                  style: context.textTheme.bodySmall?.copyWith(
                    color: context.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Miniature extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final scheme = context.colorScheme;
    // Height follows the content so large system text never overflows.
    return SizedBox(
      width: double.infinity,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.background,
          borderRadius: context.shapes.smAll,
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.sm),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSpacing.md,
            children: [
              Text(
                context.l10n.themeStylePreviewSample,
                style: context.textTheme.titleLarge?.copyWith(
                  color: scheme.onSurface,
                ),
              ),
              // A card as the style draws it (outlined, raised or framed).
              Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  // Wraps instead of overflowing on very narrow screens.
                  child: Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xs,
                    children: [
                      for (final c in [
                        colors.notes,
                        colors.calendar,
                        colors.routines,
                      ])
                        _Dot(color: c),
                      _Dot(color: scheme.primary, wide: true),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const new({required this.color, this.wide = false});

  final Color color;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: wide ? AppSizes.previewDot * 2 : AppSizes.previewDot,
      height: AppSizes.previewDot,
      decoration: BoxDecoration(
        color: color,
        borderRadius: const BorderRadius.all(Radius.circular(AppRadius.full)),
      ),
    );
  }
}
