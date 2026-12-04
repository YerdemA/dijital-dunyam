import 'dart:async';

import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/platform/app_platform.dart';
import 'package:dijital_dunyam/features/app_lock/domain/app_lock.dart';
import 'package:dijital_dunyam/features/app_lock/presentation/app_lock_controller.dart';
import 'package:dijital_dunyam/features/app_lock/presentation/pin_dialog.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Settings: turn the app lock on / off, change the PIN, biometrics and
/// how soon it locks again.
class AppLockSection extends ConsumerStatefulWidget {
  const new({super.key});

  static const ValueKey<String> toggleKey = ValueKey('appLock.toggle');
  static const ValueKey<String> changePinKey = ValueKey('appLock.changePin');
  static const ValueKey<String> biometricsKey = ValueKey('appLock.biometrics');
  static const ValueKey<String> timeoutKey = ValueKey('appLock.timeout');
  static ValueKey<String> timeoutOptionKey(AppLockTimeout t) =>
      ValueKey('appLock.timeout.${t.name}');

  @override
  ConsumerState<AppLockSection> createState() => _AppLockSectionState();
}

class _AppLockSectionState extends ConsumerState<AppLockSection> {
  bool _biometricsAvailable = false;

  @override
  void initState() {
    super.initState();
    unawaited(
      ref.read(appLockControllerProvider.notifier).biometricsAvailable().then((
        ok,
      ) {
        if (mounted) setState(() => _biometricsAvailable = ok);
      }),
    );
  }

  void _snack(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  Future<String?> _currentPin() {
    final lock = ref.read(appLockControllerProvider.notifier);
    return showPinDialog(
      context,
      title: context.l10n.appLockCurrentPinTitle,
      check: lock.checkPin,
    );
  }

  Future<void> _toggle({required bool on}) async {
    final l10n = context.l10n;
    final lock = ref.read(appLockControllerProvider.notifier);
    if (on) {
      final pin = await showPinDialog(
        context,
        title: l10n.appLockNewPinTitle,
        confirm: true,
      );
      if (pin == null || !mounted) return;
      await lock.enable(pin, biometrics: _biometricsAvailable);
      if (mounted) _snack(l10n.appLockOn);
      return;
    }
    if (await _currentPin() == null || !mounted) return;
    await lock.disable();
    if (mounted) _snack(l10n.appLockOff);
  }

  Future<void> _changePin() async {
    final l10n = context.l10n;
    if (await _currentPin() == null || !mounted) return;
    final pin = await showPinDialog(
      context,
      title: l10n.appLockNewPinTitle,
      confirm: true,
    );
    if (pin == null || !mounted) return;
    await ref.read(appLockControllerProvider.notifier).changePin(pin);
    if (mounted) _snack(l10n.appLockPinChanged);
  }

  String _timeoutLabel(AppLockTimeout t) {
    final l10n = context.l10n;
    return switch (t) {
      AppLockTimeout.immediately => l10n.appLockTimeoutImmediately,
      AppLockTimeout.oneMinute => l10n.appLockTimeoutOneMinute,
      AppLockTimeout.fiveMinutes => l10n.appLockTimeoutFiveMinutes,
      AppLockTimeout.fifteenMinutes => l10n.appLockTimeoutFifteenMinutes,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final settings = ref.watch(
      appLockControllerProvider.select((s) => s.settings),
    );
    final lock = ref.read(appLockControllerProvider.notifier);
    return Column(
      children: [
        SwitchListTile(
          key: AppLockSection.toggleKey,
          secondary: const Icon(Icons.lock_outline),
          title: Text(l10n.appLockToggle),
          subtitle: Text(l10n.appLockToggleHint),
          value: settings.enabled,
          onChanged: (on) => unawaited(_toggle(on: on)),
        ),
        if (settings.enabled) ...[
          ListTile(
            key: AppLockSection.changePinKey,
            leading: const Icon(Icons.pin_outlined),
            title: Text(l10n.appLockChangePin),
            onTap: () => unawaited(_changePin()),
          ),
          if (_biometricsAvailable)
            SwitchListTile(
              key: AppLockSection.biometricsKey,
              secondary: const Icon(Icons.fingerprint),
              title: Text(
                AppPlatform.isDesktop
                    ? l10n.appLockBiometricsDesktop
                    : l10n.appLockBiometricsPhone,
              ),
              value: settings.biometrics,
              onChanged: (on) => unawaited(lock.setBiometrics(on: on)),
            ),
          PopupMenuButton<AppLockTimeout>(
            key: AppLockSection.timeoutKey,
            onSelected: (t) => unawaited(lock.setTimeout(t)),
            itemBuilder: (context) => [
              for (final t in AppLockTimeout.values)
                CheckedPopupMenuItem(
                  key: AppLockSection.timeoutOptionKey(t),
                  value: t,
                  checked: settings.timeout == t,
                  child: Text(_timeoutLabel(t)),
                ),
            ],
            child: ListTile(
              leading: const Icon(Icons.timer_outlined),
              title: Text(l10n.appLockTimeout),
              subtitle: Text(_timeoutLabel(settings.timeout)),
            ),
          ),
        ],
      ],
    );
  }
}
