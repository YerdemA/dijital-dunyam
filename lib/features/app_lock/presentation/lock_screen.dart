import 'dart:async';

import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:dijital_dunyam/features/app_lock/domain/app_lock.dart';
import 'package:dijital_dunyam/features/app_lock/presentation/app_lock_controller.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Covers the app while it is locked: a PIN pad (also typed on a
/// keyboard) and, when turned on, fingerprint / Windows Hello, offered
/// right away.
class LockScreen extends ConsumerStatefulWidget {
  const new({super.key});

  static ValueKey<String> digitKey(int d) => ValueKey('lock.digit.$d');
  static const ValueKey<String> deleteKey = ValueKey('lock.delete');
  static const ValueKey<String> unlockKey = ValueKey('lock.unlock');
  static const ValueKey<String> biometricsKey = ValueKey('lock.biometrics');

  @override
  ConsumerState<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends ConsumerState<LockScreen> {
  String _pin = '';
  String? _error;
  bool _busy = false;
  Timer? _tick;
  final _focus = FocusNode(debugLabel: 'lockScreen');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // Takes the keyboard from whatever the app had focused.
      _focus.requestFocus();
      unawaited(_biometrics());
    });
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && ref.read(appLockControllerProvider).waitLeft != null) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _biometrics() async {
    final controller = ref.read(appLockControllerProvider.notifier);
    if (!ref.read(appLockControllerProvider).settings.biometrics || _busy) {
      return;
    }
    _busy = true;
    await controller.unlockWithBiometrics(context.l10n.appLockBiometricReason);
    _busy = false;
  }

  void _type(int digit) {
    if (_pin.length >= PinHasher.maxLength) return;
    setState(() {
      _pin += '$digit';
      _error = null;
    });
  }

  void _delete() {
    if (_pin.isEmpty) return;
    setState(() => _pin = _pin.substring(0, _pin.length - 1));
  }

  Future<void> _submit() async {
    if (_pin.isEmpty || _busy) return;
    final l10n = context.l10n;
    _busy = true;
    final result = await ref
        .read(appLockControllerProvider.notifier)
        .unlockWithPin(_pin);
    _busy = false;
    if (!mounted) return;
    setState(() {
      _pin = '';
      _error = switch (result) {
        PinResult.unlocked || PinResult.blocked => null,
        PinResult.wrong => l10n.appLockPinWrong,
      };
    });
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    // Number row and number pad ("Numpad 7" ends with the digit).
    final label = key.keyLabel;
    final digit = label.isEmpty ? null : int.tryParse(label[label.length - 1]);
    if (digit != null && (label.length == 1 || label.startsWith('Numpad'))) {
      _type(digit);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.backspace) {
      _delete();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      unawaited(_submit());
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = ref.watch(appLockControllerProvider);
    final wait = state.waitLeft;
    final scheme = context.colorScheme;
    final blocked = wait != null;

    Widget key(Widget child, VoidCallback? onTap, Key k, String? label) =>
        Padding(
          padding: const EdgeInsets.all(AppSpacing.xs),
          child: SizedBox.square(
            dimension: AppSizes.minTapTarget * 1.5,
            child: Semantics(
              label: label,
              button: true,
              excludeSemantics: label != null,
              child: TextButton(
                key: k,
                onPressed: blocked ? null : onTap,
                style: TextButton.styleFrom(shape: const CircleBorder()),
                child: child,
              ),
            ),
          ),
        );

    Widget digit(int d) => key(
      Text('$d', style: context.textTheme.headlineSmall),
      () => _type(d),
      LockScreen.digitKey(d),
      null,
    );

    return Focus(
      focusNode: _focus,
      autofocus: true,
      onKeyEvent: _onKey,
      child: Material(
        color: scheme.surface,
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.lock_outline,
                    size: AppSizes.emptyStateIcon,
                    color: scheme.primary,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    l10n.appLockLockedTitle,
                    style: context.textTheme.headlineSmall,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    blocked
                        ? l10n.appLockWait(wait.inSeconds + 1)
                        : _error ?? l10n.appLockEnterPin,
                    textAlign: TextAlign.center,
                    style: context.textTheme.bodyMedium?.copyWith(
                      color: _error != null || blocked
                          ? scheme.error
                          : scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Semantics(
                    label: l10n.appLockPinDots(_pin.length),
                    child: ExcludeSemantics(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (var i = 0; i < PinHasher.maxLength; i++)
                            if (i < _pin.length || i < PinHasher.minLength)
                              Container(
                                margin: const EdgeInsets.all(AppSpacing.xs),
                                width: AppSpacing.md,
                                height: AppSpacing.md,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: i < _pin.length
                                      ? scheme.primary
                                      : null,
                                  border: Border.all(color: scheme.outline),
                                ),
                              ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  for (final row in const [
                    [1, 2, 3],
                    [4, 5, 6],
                    [7, 8, 9],
                  ])
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [for (final d in row) digit(d)],
                    ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      key(
                        const Icon(Icons.backspace_outlined),
                        _delete,
                        LockScreen.deleteKey,
                        l10n.appLockDelete,
                      ),
                      digit(0),
                      key(
                        const Icon(Icons.check),
                        () => unawaited(_submit()),
                        LockScreen.unlockKey,
                        l10n.appLockUnlock,
                      ),
                    ],
                  ),
                  if (state.settings.biometrics) ...[
                    const SizedBox(height: AppSpacing.md),
                    TextButton.icon(
                      key: LockScreen.biometricsKey,
                      onPressed: () => unawaited(_biometrics()),
                      icon: const Icon(Icons.fingerprint),
                      label: Text(l10n.appLockUseBiometrics),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Puts the [LockScreen] over the app while it is locked and tells the
/// lock when the app goes to the background and comes back.
class AppLockGate extends ConsumerStatefulWidget {
  const new({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends ConsumerState<AppLockGate>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final lock = ref.read(appLockControllerProvider.notifier);
    switch (state) {
      // Not `inactive`: dialogs and the fingerprint prompt cause it.
      case AppLifecycleState.hidden || AppLifecycleState.paused:
        lock.appLeft();
      case AppLifecycleState.resumed:
        lock.appReturned();
      case _:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final locked = ref.watch(appLockControllerProvider.select((s) => s.locked));
    return Stack(
      fit: StackFit.expand,
      children: [
        // Hidden from screen readers and focus while locked.
        ExcludeSemantics(
          excluding: locked,
          child: ExcludeFocus(excluding: locked, child: widget.child),
        ),
        if (locked) const LockScreen(),
      ],
    );
  }
}
