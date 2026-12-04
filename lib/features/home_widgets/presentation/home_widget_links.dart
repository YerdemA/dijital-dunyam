import 'dart:async';

import 'package:dijital_dunyam/core/router/app_router.dart';
import 'package:dijital_dunyam/core/router/routes.dart';
import 'package:dijital_dunyam/features/home_widgets/data/home_widget_bridge.dart';
import 'package:dijital_dunyam/features/home_widgets/domain/home_widget_snapshot.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Opens the page a home screen widget asks for (on start and while
/// running). The app lock, if on, still covers it.
class HomeWidgetLinkListener extends ConsumerStatefulWidget {
  const new({required this.child, super.key});

  final Widget child;

  /// The route of a widget link, or `null` for an unknown one.
  static String? routeOf(Uri? uri) => switch (HomeWidgetLinks.pageOf(uri)) {
    HomeWidgetLinks.today => AppRoutes.today,
    HomeWidgetLinks.routines => AppRoutes.routines,
    HomeWidgetLinks.newNote => AppRoutes.newNote,
    _ => null,
  };

  @override
  ConsumerState<HomeWidgetLinkListener> createState() =>
      _HomeWidgetLinkListenerState();
}

class _HomeWidgetLinkListenerState
    extends ConsumerState<HomeWidgetLinkListener> {
  StreamSubscription<Uri?>? _links;

  @override
  void initState() {
    super.initState();
    final bridge = ref.read(homeWidgetBridgeProvider);
    _links = bridge.links.listen(_open);
    unawaited(bridge.initialLink().then(_open));
  }

  @override
  void dispose() {
    unawaited(_links?.cancel());
    super.dispose();
  }

  void _open(Uri? uri) {
    final route = HomeWidgetLinkListener.routeOf(uri);
    if (route == null || !mounted) return;
    final router = ref.read(appRouterProvider);
    // A new note opens over the Library; the rest are tabs.
    if (route == AppRoutes.newNote) {
      router.go(AppRoutes.notes);
      unawaited(router.push(route));
    } else {
      router.go(route);
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
