/// Width breakpoints (Material 3 window size classes).
abstract final class Breakpoints {
  /// From this width on, the bottom bar becomes a NavigationRail.
  static const double medium = 600;

  /// From this width on, the rail is extended (and list-detail is used).
  static const double expanded = 1200;
}

enum WindowSizeClass {
  compact,
  medium,
  expanded;

  static WindowSizeClass fromWidth(double width) {
    if (width >= Breakpoints.expanded) return WindowSizeClass.expanded;
    if (width >= Breakpoints.medium) return WindowSizeClass.medium;
    return WindowSizeClass.compact;
  }
}
