import 'package:dijital_dunyam/core/theme/app_typography.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Bundled font families and their license files (SIL OFL 1.1).
const Map<String, String> _fontLicenseAssets = {
  AppTypography.inter: 'assets/fonts/inter/OFL.txt',
  AppTypography.nunito: 'assets/fonts/nunito/OFL.txt',
  AppTypography.manrope: 'assets/fonts/manrope/OFL.txt',
};

/// Adds the bundled fonts' licenses to the app's license page.
void registerFontLicenses() {
  LicenseRegistry.addLicense(() async* {
    for (final MapEntry(key: family, value: asset)
        in _fontLicenseAssets.entries) {
      yield LicenseEntryWithLineBreaks([
        family,
      ], await rootBundle.loadString(asset));
    }
  });
}
