import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:dijital_dunyam/features/routines/presentation/routine_labels.dart';
import 'package:material_ui/material_ui.dart';

/// Round check of a routine with one slot today (routines tab, Today tab).
class RoutineCheckButton extends StatelessWidget {
  const new({
    required this.name,
    required this.done,
    required this.color,
    required this.onChanged,
    super.key,
  });

  /// Routine name (tooltip / screen reader).
  final String name;
  final bool done;
  final Color color;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return IconButton(
      tooltip: done ? l10n.routineMarkUndone(name) : l10n.routineMarkDone(name),
      isSelected: done,
      onPressed: () => onChanged(!done),
      iconSize: AppSizes.iconLg,
      icon: AnimatedSwitcher(
        duration: AppMotion.normal,
        transitionBuilder: (child, animation) =>
            ScaleTransition(scale: animation, child: child),
        child: done
            ? Icon(Icons.check_circle, key: const ValueKey(true), color: color)
            : Icon(
                Icons.radio_button_unchecked,
                key: const ValueKey(false),
                color: context.colorScheme.outline,
              ),
      ),
    );
  }
}

/// One chip per time of a routine with several slots today.
class RoutineSlotChips extends StatelessWidget {
  const new({
    required this.name,
    required this.slots,
    required this.color,
    required this.keyOf,
    required this.onToggle,
    super.key,
  });

  /// Routine name (tooltip / screen reader).
  final String name;
  final List<({int slot, bool done})> slots;
  final Color color;
  final Key Function(int slot) keyOf;
  final void Function(int slot, {required bool done}) onToggle;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: [
        for (final s in slots)
          FilterChip(
            key: keyOf(s.slot),
            label: Text(RoutineLabels.time(l10n, s.slot)),
            selected: s.done,
            selectedColor: color.withValues(alpha: 0.25),
            checkmarkColor: color,
            tooltip: s.done
                ? l10n.routineMarkUndone(name)
                : l10n.routineMarkDone(name),
            onSelected: (on) => onToggle(s.slot, done: on),
          ),
      ],
    );
  }
}
