import 'package:dijital_dunyam/core/theme/app_surfaces.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:material_ui/material_ui.dart';

/// Standard empty state: icon, one-sentence message, optional primary action
/// (and a second one, e.g. "Rutin ekle" + "Etkinlik ekle" on Today).
class EmptyState extends StatelessWidget {
  const new({
    required this.icon,
    required this.message,
    this.accentColor,
    this.actionLabel,
    this.onAction,
    this.secondaryActionLabel,
    this.onSecondaryAction,
    this.actionKey,
    this.secondaryActionKey,
    super.key,
  });

  final IconData icon;
  final String message;
  final Color? accentColor;
  final String? actionLabel;
  final VoidCallback? onAction;
  final String? secondaryActionLabel;
  final VoidCallback? onSecondaryAction;
  final Key? actionKey;
  final Key? secondaryActionKey;

  @override
  Widget build(BuildContext context) {
    final accent = accentColor ?? context.colorScheme.primary;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: AppSizes.readableMaxWidth,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _Backdrop(
                accent: accent,
                child: Icon(icon, size: AppSizes.emptyStateIcon, color: accent),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(
                message,
                textAlign: TextAlign.center,
                style: context.textTheme.bodyLarge?.copyWith(
                  color: context.colorScheme.onSurfaceVariant,
                ),
              ),
              if (actionLabel != null && onAction != null) ...[
                const SizedBox(height: AppSpacing.xl),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    FilledButton.tonalIcon(
                      key: actionKey,
                      onPressed: onAction,
                      icon: const Icon(Icons.add),
                      label: Text(actionLabel!),
                    ),
                    if (secondaryActionLabel != null &&
                        onSecondaryAction != null)
                      FilledButton.tonalIcon(
                        key: secondaryActionKey,
                        onPressed: onSecondaryAction,
                        icon: const Icon(Icons.add),
                        label: Text(secondaryActionLabel!),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// The style's decoration behind the empty-state icon (`AppSurfaces`).
class _Backdrop extends StatelessWidget {
  const new({required this.accent, required this.child});

  final Color accent;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final surfaces = context.surfaces;
    final tint = accent.withValues(alpha: surfaces.emptyAlpha);
    final ring = Border.all(color: tint);
    final decoration = switch (surfaces.empty) {
      EmptyBackdrop.ring => BoxDecoration(shape: BoxShape.circle, border: ring),
      EmptyBackdrop.blob => BoxDecoration(shape: BoxShape.circle, color: tint),
      EmptyBackdrop.doubleRing => BoxDecoration(
        shape: BoxShape.circle,
        border: ring,
      ),
    };
    final inner = surfaces.empty == EmptyBackdrop.doubleRing
        ? Container(
            margin: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(shape: BoxShape.circle, border: ring),
            child: child,
          )
        : Center(child: child);
    return ExcludeSemantics(
      child: Container(
        width: AppSizes.emptyStateBackdrop,
        height: AppSizes.emptyStateBackdrop,
        decoration: decoration,
        child: inner,
      ),
    );
  }
}
