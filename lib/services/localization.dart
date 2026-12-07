import 'dart:ui';

import 'package:foss_warn/l10n/app_localizations.dart';

/// Returns the [AppLocalizations] for [locale], falling back to English for
/// locales the app does not support.
AppLocalizations appLocalizationsFor(Locale locale) {
  return lookupAppLocalizations(
    AppLocalizations.delegate.isSupported(locale) ? locale : const Locale('en'),
  );
}

/// Localizations for the current platform locale.
///
/// Unlike `context.localizations` this does not depend on a [BuildContext] and
/// is therefore safe to use from push callbacks and background isolates.
AppLocalizations get platformAppLocalizations =>
    appLocalizationsFor(PlatformDispatcher.instance.locale);
