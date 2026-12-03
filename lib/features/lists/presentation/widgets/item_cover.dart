import 'package:dijital_dunyam/core/theme/app_palette.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:dijital_dunyam/features/lists/data/lists_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// 2:3 cover: the stored image, or initials on a color derived from the
/// title (stable for the same title).
class ItemCover extends ConsumerWidget {
  const new({required this.title, this.coverFile, super.key});

  static const double aspectRatio = 2 / 3;

  final String title;
  final String? coverFile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final file = coverFile;
    final image = file == null
        ? null
        : ref.watch(coverStoreProvider).image(file);
    final fallback = InitialsCover(title: title);
    return AspectRatio(
      aspectRatio: aspectRatio,
      child: image == null
          ? fallback
          : Image(
              image: image,
              fit: BoxFit.cover,
              gaplessPlayback: true,
              errorBuilder: (_, _, _) => fallback,
            ),
    );
  }
}

class InitialsCover extends StatelessWidget {
  const new({required this.title, super.key});

  final String title;

  /// Share of the hue in the cover background.
  static const double _tint = 0.45;

  @visibleForTesting
  static String initials(String title) {
    final words = title.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
    final letters = words.take(2).map((w) => w.characters.first).join();
    // Turkish casing: i → İ, ı → I.
    return letters.isEmpty
        ? '?'
        : letters.replaceAll('i', 'İ').replaceAll('ı', 'I').toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final hues = AppPalette.noteHues.values.toList();
    final hue = hues[title.trim().runes.fold(0, (a, r) => a + r) % hues.length];
    final scheme = context.colorScheme;
    return ColoredBox(
      color: Color.lerp(scheme.surfaceContainerHigh, hue, _tint)!,
      child: Center(
        child: FittedBox(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.sm),
            child: Text(
              initials(title),
              style: context.textTheme.headlineMedium?.copyWith(
                color: scheme.onSurface,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
