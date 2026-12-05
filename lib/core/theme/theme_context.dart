import 'package:dijital_dunyam/core/theme/app_colors.dart';
import 'package:dijital_dunyam/core/theme/app_shapes.dart';
import 'package:dijital_dunyam/core/theme/app_surfaces.dart';
import 'package:material_ui/material_ui.dart';

/// Convenience accessors so screens can write `context.colors.notes`.
extension ThemeContext on BuildContext {
  ThemeData get theme => Theme.of(this);
  ColorScheme get colorScheme => Theme.of(this).colorScheme;
  TextTheme get textTheme => Theme.of(this).textTheme;
  AppColors get colors => Theme.of(this).extension<AppColors>()!;
  AppShapes get shapes => Theme.of(this).extension<AppShapes>()!;
  AppSurfaces get surfaces => Theme.of(this).extension<AppSurfaces>()!;
}
