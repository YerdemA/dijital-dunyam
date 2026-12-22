import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:dijital_dunyam/core/l10n/app_language.dart';
import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/notifications/notification_providers.dart';
import 'package:dijital_dunyam/core/router/app_router.dart';
import 'package:dijital_dunyam/core/theme/app_theme.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/features/app_lock/presentation/lock_screen.dart';
import 'package:dijital_dunyam/features/home_widgets/presentation/home_widget_links.dart';
import 'package:dijital_dunyam/features/home_widgets/presentation/home_widget_sync.dart';
import 'package:dijital_dunyam/features/projects/data/projects_providers.dart';
import 'package:dijital_dunyam/features/settings/domain/appearance_settings.dart';
import 'package:dijital_dunyam/features/settings/presentation/appearance_controller.dart';
import 'package:dijital_dunyam/features/settings/presentation/language_controller.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class DijitalDunyamApp extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    final appearance = ref.watch(appearanceControllerProvider);
    final language = ref.watch(languageControllerProvider);
    // Starts notification syncing (app start, data changes, resume) without
    // rebuilding the app when its state changes.
    ref
      ..listen(notificationSyncControllerProvider, (_, _) {})
      // The open shared project syncs while the app is open.
      ..listen(projectSyncControllerProvider, (_, _) {})
      // Home screen widgets follow the data (Android).
      ..listen(homeWidgetSyncProvider, (_, _) {});

    return MaterialApp.router(
      onGenerateTitle: (context) => context.l10n.appTitle,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.of(appearance.style, Brightness.light),
      darkTheme: AppTheme.of(appearance.style, Brightness.dark),
      themeMode: switch (appearance.mode) {
        AppThemeMode.system => ThemeMode.system,
        AppThemeMode.light => ThemeMode.light,
        AppThemeMode.dark => ThemeMode.dark,
      },
      themeAnimationDuration: AppMotion.slow,
      themeAnimationCurve: AppMotion.standard,
      // Not AppLocalizations.localizationsDelegates: gen-l10n still names
      // the SDK's Material delegate, the app uses material_ui's.
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      // `null` follows the device: English devices get English, others
      // Turkish (the app's first language).
      locale: language.locale,
      localeResolutionCallback: (device, _) => AppLocales.resolve(device),
      routerConfig: router,
      // The app lock covers every page (and dialogs) while locked.
      builder: (context, child) =>
          AppLockGate(child: HomeWidgetLinkListener(child: child!)),
    );
  }
}
