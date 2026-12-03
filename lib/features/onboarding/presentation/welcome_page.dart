import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/router/routes.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:dijital_dunyam/features/auth/data/auth_providers.dart';
import 'package:dijital_dunyam/features/onboarding/presentation/onboarding_controller.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// First-launch introduction: three short pages, "Atla" anywhere, "Başla" at
/// the end. Keyboard: → / Enter next, ← back, Esc skips.
/// With accounts (cloud build) the last page also offers "sign in".
class WelcomePage extends ConsumerStatefulWidget {
  const new({super.key});

  static const ValueKey<String> skipKey = ValueKey('welcome.skip');
  static const ValueKey<String> nextKey = ValueKey('welcome.next');
  static const ValueKey<String> signInKey = ValueKey('welcome.signIn');
  static ValueKey<String> pageKey(int index) => ValueKey('welcome.page.$index');

  static const int pageCount = 3;

  @override
  ConsumerState<WelcomePage> createState() => _WelcomePageState();
}

class _WelcomePageState extends ConsumerState<WelcomePage> {
  final PageController _pages = PageController();
  int _page = 0;
  bool _finishing = false;

  bool get _last => _page == WelcomePage.pageCount - 1;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    if (_finishing) return;
    _finishing = true;
    final router = GoRouter.of(context);
    await ref.read(onboardingControllerProvider.notifier).finish();
    router.go(AppRoutes.today);
  }

  /// Sign in over the introduction; once closed (signed in or not) the app
  /// opens as after "Başla".
  Future<void> _signIn() async {
    if (_finishing) return;
    await GoRouter.of(context).push<void>(AppRoutes.signIn);
    if (mounted) await _finish();
  }

  void _goTo(int page) {
    if (page < 0 || page >= WelcomePage.pageCount) return;
    _pages
        .animateToPage(
          page,
          duration: AppMotion.slow,
          curve: AppMotion.standard,
        )
        .ignore();
  }

  void _next() => _last ? _finish().ignore() : _goTo(_page + 1);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final hasAccounts = ref.watch(authRepositoryProvider) != null;
    final pages = [
      _WelcomeContent(
        // Three per row: 3 × 2 on every width.
        illustration: SizedBox(
          width: AppSizes.welcomeModuleBadge * 3 + AppSpacing.md * 2,
          child: Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.md,
            children: [
              for (final (icon, color) in [
                (Icons.sticky_note_2_outlined, colors.notes),
                (Icons.collections_bookmark_outlined, colors.lists),
                (Icons.calendar_month_outlined, colors.calendar),
                (Icons.cake_outlined, colors.birthdays),
                (Icons.check_circle_outline, colors.routines),
                (Icons.table_chart_outlined, colors.tables),
              ])
                _Badge(
                  icon: icon,
                  color: color,
                  size: AppSizes.welcomeModuleBadge,
                  iconSize: AppSizes.iconMd,
                ),
            ],
          ),
        ),
        title: l10n.welcomeTitle1,
        body: l10n.welcomeBody1,
      ),
      _WelcomeContent(
        illustration: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: AppSpacing.lg,
          children: [
            _Badge(
              icon: Icons.notifications_active_outlined,
              color: colors.calendar,
              size: AppSizes.welcomeBadge,
              iconSize: AppSizes.emptyStateIcon,
            ),
            _Badge(
              icon: Icons.check_circle,
              color: colors.routines,
              size: AppSizes.welcomeBadge,
              iconSize: AppSizes.emptyStateIcon,
            ),
          ],
        ),
        title: l10n.welcomeTitle2,
        body: l10n.welcomeBody2,
      ),
      _WelcomeContent(
        illustration: _Badge(
          icon: Icons.phonelink_lock_outlined,
          color: colors.routines,
          size: AppSizes.welcomeBadge,
          iconSize: AppSizes.emptyStateIcon,
        ),
        title: l10n.welcomeTitle3,
        body: l10n.welcomeBody3,
      ),
    ];

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.arrowRight): _next,
        const SingleActivator(LogicalKeyboardKey.enter): _next,
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
            _goTo(_page - 1),
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            _finish().ignore(),
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          body: SafeArea(
            child: Column(
              children: [
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    child: AnimatedSwitcher(
                      duration: AppMotion.normal,
                      child: _last
                          ? (hasAccounts
                                ? TextButton(
                                    key: WelcomePage.signInKey,
                                    onPressed: () => _signIn().ignore(),
                                    child: Text(l10n.welcomeSignIn),
                                  )
                                // Keeps the row height when nothing shows.
                                : Visibility.maintain(
                                    visible: false,
                                    child: TextButton(
                                      onPressed: null,
                                      child: Text(l10n.welcomeSkip),
                                    ),
                                  ))
                          : TextButton(
                              key: WelcomePage.skipKey,
                              onPressed: () => _finish().ignore(),
                              child: Text(l10n.welcomeSkip),
                            ),
                    ),
                  ),
                ),
                Expanded(
                  child: PageView(
                    controller: _pages,
                    onPageChanged: (page) => setState(() => _page = page),
                    children: [
                      for (final (i, page) in pages.indexed)
                        KeyedSubtree(key: WelcomePage.pageKey(i), child: page),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.xl,
                    AppSpacing.lg,
                    AppSpacing.xl,
                    AppSpacing.xl,
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: AppSizes.readableMaxWidth,
                    ),
                    child: Row(
                      children: [
                        Expanded(child: _Dots(page: _page)),
                        FilledButton(
                          key: WelcomePage.nextKey,
                          onPressed: _next,
                          child: Text(
                            _last ? l10n.welcomeStart : l10n.welcomeNext,
                          ),
                        ),
                      ],
                    ),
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

class _WelcomeContent extends StatelessWidget {
  const new({
    required this.illustration,
    required this.title,
    required this.body,
  });

  final Widget illustration;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Center(
      // Scrolls with very large system text instead of overflowing.
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: AppSizes.readableMaxWidth,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ExcludeSemantics(child: illustration),
              const SizedBox(height: AppSpacing.xxl),
              Semantics(
                header: true,
                child: Text(
                  title,
                  textAlign: TextAlign.center,
                  style: context.textTheme.headlineSmall,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                body,
                textAlign: TextAlign.center,
                style: context.textTheme.bodyLarge?.copyWith(
                  color: context.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const new({
    required this.icon,
    required this.color,
    required this.size,
    required this.iconSize,
  });

  final IconData icon;
  final Color color;
  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color.withValues(alpha: 0.15),
      ),
      child: Icon(icon, size: iconSize, color: color),
    );
  }
}

class _Dots extends StatelessWidget {
  const new({required this.page});

  final int page;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    return Semantics(
      label: context.l10n.welcomePage(page + 1, WelcomePage.pageCount),
      excludeSemantics: true,
      child: Row(
        spacing: AppSpacing.sm,
        children: [
          for (var i = 0; i < WelcomePage.pageCount; i++)
            AnimatedContainer(
              duration: AppMotion.normal,
              curve: AppMotion.standard,
              width: i == page ? AppSpacing.xl : AppSizes.previewDot,
              height: AppSizes.previewDot,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadius.full),
                color: i == page ? scheme.primary : scheme.outlineVariant,
              ),
            ),
        ],
      ),
    );
  }
}
