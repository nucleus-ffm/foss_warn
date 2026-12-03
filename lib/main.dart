import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:foss_warn/class/class_user_preferences.dart';
import 'package:foss_warn/routes.dart';
import 'package:foss_warn/l10n/app_localizations.dart';
import 'package:foss_warn/services/legacy_handler.dart';

import 'class/class_notification_service.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await SharedPreferencesState.initialize();
  await legacyHandler();

  var showWelcomeScreen =
      SharedPreferencesState.instance.getBool("showWelcomeScreen") ?? true;

  if (!showWelcomeScreen) {
    // do not ask for notification permission before the user finished the
    // welcome dialog
    await NotificationService().init();
  }

  runApp(const ProviderScope(child: FOSSWarn()));
}

class FOSSWarn extends ConsumerWidget {
  const FOSSWarn({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    var routes = ref.read(routesProvider);

    var themeMode = ref.watch(
      userPreferencesProvider.select(
        (preferences) => preferences.selectedThemeMode,
      ),
    );
    var selectedLightTheme = ref.watch(
      userPreferencesProvider.select(
        (preferences) => preferences.selectedLightTheme,
      ),
    );
    var selectedDarkTheme = ref.watch(
      userPreferencesProvider.select(
        (preferences) => preferences.selectedDarkTheme,
      ),
    );

    // add English as first entry to the supported locals to force English as
    // fallback if no other language is supported on the device
    List<Locale> supportedLocals = [const Locale("en")];
    supportedLocals.addAll(AppLocalizations.supportedLocales);

    return MaterialApp.router(
      title: 'FOSS Warn',
      theme: selectedLightTheme,
      darkTheme: selectedDarkTheme,
      themeMode: themeMode,
      debugShowCheckedModeBanner: false,
      routerConfig: routes,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: supportedLocals,
    );
  }
}
