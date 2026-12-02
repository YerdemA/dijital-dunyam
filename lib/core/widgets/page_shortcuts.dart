import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Desktop keyboard shortcuts of one page: Ctrl+N new item, Ctrl+F search,
/// Esc close/back. Only the given callbacks are bound.
///
/// The bindings apply while the focus is inside [child]; [autofocus] puts the
/// focus there when the page opens (so the keys work without a click first).
/// Deeper pages win: a page's Ctrl+N overrides the shell's quick add.
// TODO(macos): use Cmd instead of Ctrl (AppPlatform) when macOS is added.
class PageShortcuts extends StatelessWidget {
  const new({
    required this.child,
    this.onNew,
    this.onSearch,
    this.onEscape,
    this.autofocus = true,
    super.key,
  });

  final Widget child;
  final VoidCallback? onNew;
  final VoidCallback? onSearch;
  final VoidCallback? onEscape;
  final bool autofocus;

  static const SingleActivator newKey = SingleActivator(
    LogicalKeyboardKey.keyN,
    control: true,
  );
  static const SingleActivator searchKey = SingleActivator(
    LogicalKeyboardKey.keyF,
    control: true,
  );
  static const SingleActivator escapeKey = SingleActivator(
    LogicalKeyboardKey.escape,
  );

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: {newKey: ?onNew, searchKey: ?onSearch, escapeKey: ?onEscape},
      child: Focus(autofocus: autofocus, child: child),
    );
  }
}
