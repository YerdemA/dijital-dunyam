import 'package:dijital_dunyam/core/l10n/generated/app_localizations.dart';
import 'package:flutter/widgets.dart';

export 'package:dijital_dunyam/core/l10n/generated/app_localizations.dart';

extension L10nContext on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
}
