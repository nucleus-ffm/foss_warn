import 'dart:convert';

import 'package:flutter/foundation.dart' as foundation;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/legacy.dart'
    show StateNotifier, StateNotifierProvider;
import 'package:foss_warn/class/class_warn_message.dart';
import 'package:foss_warn/enums/alert_service.dart';
import 'package:foss_warn/enums/sorting_categories.dart';
import 'package:foss_warn/themes/themes.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:foss_warn/constants.dart' as constants;

import '../enums/severity.dart';
import 'class_notification_preferences.dart';

/// How long archived alerts are kept by default, in months.
///
/// A value of `0` means "keep everything" (unbounded). This matches the
/// retention the app ships with until the user changes it in the settings.
const int defaultAlertArchiveRetentionMonths = 6;

final List<ThemeData> availableLightThemes = [
  greenLightTheme,
  orangeLightTheme,
  purpleLightTheme,
  blueLightTheme,
  yellowLightTheme,
  indigoLightTheme,
];
final List<ThemeData> availableDarkThemes = [
  greenDarkTheme,
  orangeDarkTheme,
  purpleDarkTheme,
  yellowDarkTheme,
  blueDarkTheme,
  greyDarkTheme,
];

class SharedPreferencesState {
  static late final SharedPreferencesWithCache _preferences;
  static bool _initialized = false;

  SharedPreferencesState._();

  static SharedPreferencesWithCache get instance {
    return _preferences;
  }

  /// Initialized the sharedPreferences
  ///
  /// if called multiple times, nothing changes
  static Future<void> initialize() async {
    if (_initialized) return;
    _preferences = await SharedPreferencesWithCache.create(
      cacheOptions: const SharedPreferencesWithCacheOptions(),
    );
    _initialized = true;
  }
}

final userPreferencesProvider =
    StateNotifierProvider<UserPreferencesService, UserPreferences>((ref) {
      final preferences = SharedPreferencesState.instance;

      // Migrate from previous full enum name stored to only the name of the property
      // "ThemeMode.system" vs "system"
      var selectedThemeMode =
          preferences.getString("selectedThemeMode") ?? "system";
      if (!ThemeMode.values.any(
        (element) => element.name == selectedThemeMode,
      )) {
        selectedThemeMode = "system";
      }

      var selectedLightTheme = preferences.getInt("selectedLightTheme") ?? 0;
      if (selectedLightTheme > availableLightThemes.length - 1 ||
          selectedLightTheme < 0) {
        selectedLightTheme = 0;
      }

      var selectedDarkTheme = preferences.getInt("selectedDarkTheme") ?? 0;
      if (selectedDarkTheme > availableDarkThemes.length - 1 ||
          selectedDarkTheme < 0) {
        selectedDarkTheme = 0;
      }

      var selectedSorting = preferences.getInt("sortWarningsBy");
      if (selectedSorting == null ||
          selectedSorting >= SortingCategories.values.length ||
          selectedSorting < 0) {
        selectedSorting = 0;
      }

      var alertService = preferences.getInt("alertService");
      if (alertService == null ||
          alertService >= AlertService.values.length ||
          alertService < 0) {
        alertService = 0;
      }

      String? fossPublicAlertServerUrl = preferences.getString(
        "fossPublicAlertServerUrl",
      );
      if (foundation.kReleaseMode) {
        fossPublicAlertServerUrl ??= constants.defaultFPASServerUrl;
      } else {
        // in DEBUG mode set to local server but also
        // allow to change the default server
        fossPublicAlertServerUrl ??=
            "10.0.2.2:8000"; //@TODO handle debug https vs http
      }

      var notificationSourceSettingString = preferences.getString(
        "notificationSourceSetting",
      );
      var notificationPreferences = NotificationPreferences(
        globalNotificationLevel: Severity.moderate,
        categoryNotificationLevel: {},
      );
      if (notificationSourceSettingString != null) {
        var notificationSourceSettingMap =
            jsonDecode(notificationSourceSettingString) as Map<String, dynamic>;
        notificationPreferences = NotificationPreferences.fromJson(
          notificationSourceSettingMap,
        );
      }

      /// load the alerts from disk and deserialize it
      List<WarnMessage> loadAlertsFromDisk() {
        String? alerts = preferences.getString("cachedAlerts");
        List<WarnMessage> result = [];
        if (alerts != null) {
          List<dynamic> alertsAsJson = jsonDecode(alerts);
          for (Map<String, dynamic> alert in alertsAsJson) {
            result.add(WarnMessage.fromJsonFromStorage(alert));
          }
        }
        return result;
      }

      return UserPreferencesService(
        UserPreferences(
          shouldNotifyGeneral:
              preferences.getBool("shouldNotifyGeneral") ?? true,
          showStatusNotification:
              preferences.getBool("showStatusNotification") ?? true,
          showExtendedMetadata:
              preferences.getBool("showExtendedMetaData") ?? false,
          notificationSourceSetting: notificationPreferences,
          selectedThemeMode: ThemeMode.values.byName(selectedThemeMode),
          selectedLightTheme: availableLightThemes[selectedLightTheme],
          selectedDarkTheme: availableDarkThemes[selectedDarkTheme],
          startScreen: preferences.getInt("startScreen") ?? 0,
          warningFontSize: preferences.getDouble("warningFontSize") ?? 14.0,
          showWelcomeScreen: preferences.getBool("showWelcomeScreen") ?? true,
          sortWarningsBy: SortingCategories.values[selectedSorting],
          isFirstStart: preferences.getBool("isFirstStart") ?? true,
          maxSizeOfSubscriptionBoundingBox:
              preferences.getInt("maxSizeOfSubscriptionBoundingBox") ?? 20,
          fossPublicAlertServerUrl: fossPublicAlertServerUrl,
          fossPublicAlertServerOperator:
              preferences.getString("fossPublicAlertServerOperator") ?? "KDE",
          fossPublicAlertServerPrivacyNotice:
              preferences.getString("fossPublicAlertServerPrivacyNotice") ??
              "https://invent.kde.org/webapps/foss-public-alert-server/-/wikis/Privacy",
          fossPublicAlertServerTermsOfService:
              preferences.getString("fossPublicAlertServerTermsOfService") ??
              "https://invent.kde.org/webapps/foss-public-alert-server/-/wikis/Terms-of-Service",
          unifiedPushEndpoint:
              preferences.getString("unifiedPushEndpoint") ?? "",
          unifiedPushRegistered:
              preferences.getBool("unifiedPushRegistered") ?? false,
          fossPublicAlertSubscriptionIdsToSubscribe:
              preferences.getStringList(
                "fossPublicAlertSubscriptionIdsToSubscribe",
              ) ??
              [],
          webPushVapidKey: preferences.getString("webPushVapidKey") ?? "",
          webPushAuthKey: preferences.getString("webPushAuthKey") ?? "",
          webPushPublicKey: preferences.getString("webPushPublicKey") ?? "",
          previousInstalledVersionCode:
              preferences.getInt("previousInstalledVersionCode") ?? -1,
          subscribeForTestAlerts:
              preferences.getBool("subscribeForTestAlerts") ?? false,
          cachedAlerts: loadAlertsFromDisk(),
          showDebugNotification:
              preferences.getBool("showDebugNotification") ?? false,
          showUpdateDialog: preferences.getBool("showUpdateDialog") ?? false,
          locationTracking: preferences.getBool("locationTracking") ?? false,
          alertService: AlertService.values[alertService],
          alertArchive: preferences.getBool("alertArchive") ?? false,
          alertArchiveRetentionMonths:
              preferences.getInt("alertArchiveRetentionMonths") ??
              defaultAlertArchiveRetentionMonths,
          restrictSearchToCities:
              preferences.getBool("restrictSearchToCities") ?? true,
        ),
        sharedPreferences: preferences,
      );
    });

class UserPreferencesService extends StateNotifier<UserPreferences> {
  final SharedPreferencesWithCache _sharedPreferences;

  UserPreferencesService(
    super.state, {
    required SharedPreferencesWithCache sharedPreferences,
  }) : _sharedPreferences = sharedPreferences;

  Future<void> setShouldNotifyGeneral(bool value) async {
    state = state.copyWith(shouldNotifyGeneral: value);
    await _sharedPreferences.setBool("shouldNotifyGeneral", value);
  }

  Future<void> setShowStatusNotification(bool value) async {
    state = state.copyWith(showStatusNotification: value);
    await _sharedPreferences.setBool("showStatusNotification", value);
  }

  Future<void> setShowExtendedMetadata(bool value) async {
    state = state.copyWith(showExtendedMetadata: value);
    await _sharedPreferences.setBool("showExtendedMetaData", value);
  }

  Future<void> setNotificationSourceSetting(
    NotificationPreferences value,
  ) async {
    state = state.copyWith(notificationSourceSetting: value);
    await _sharedPreferences.setString(
      "notificationSourceSetting",
      jsonEncode(value),
    );
  }

  Future<void> setSelectedThemeMode(ThemeMode themeMode) async {
    state = state.copyWith(selectedThemeMode: themeMode);
    await _sharedPreferences.setString("selectedThemeMode", themeMode.name);
  }

  Future<void> setLightTheme(ThemeData theme) async {
    state = state.copyWith(selectedLightTheme: theme);
    var indexSelectedTheme = availableLightThemes.indexOf(theme);
    await _sharedPreferences.setInt("selectedLightTheme", indexSelectedTheme);
  }

  Future<void> setDarkTheme(ThemeData theme) async {
    state = state.copyWith(selectedDarkTheme: theme);
    var indexSelectedTheme = availableDarkThemes.indexOf(theme);
    await _sharedPreferences.setInt("selectedDarkTheme", indexSelectedTheme);
  }

  Future<void> setStartScreen(int value) async {
    state = state.copyWith(startScreen: value);
    await _sharedPreferences.setInt("startScreen", value);
  }

  Future<void> setWarningFontSize(double value) async {
    state = state.copyWith(warningFontSize: value);
    await _sharedPreferences.setDouble("warningFontSize", value);
  }

  Future<void> setShowWelcomeScreen(bool value) async {
    state = state.copyWith(showWelcomeScreen: value);
    await _sharedPreferences.setBool("showWelcomeScreen", value);
  }

  Future<void> setSortWarningsBy(SortingCategories category) async {
    state = state.copyWith(sortWarningsBy: category);
    var indexSorting = SortingCategories.values.indexOf(category);
    await _sharedPreferences.setInt("sortWarningsBy", indexSorting);
  }

  Future<void> setIsFirstStart(bool value) async {
    state = state.copyWith(isFirstStart: value);
    await _sharedPreferences.setBool("isFirstStart", value);
  }

  Future<void> setMaxSizeOfSubscriptionBoundingBox(int value) async {
    state = state.copyWith(maxSizeOfSubscriptionBoundingBox: value);
    await _sharedPreferences.setInt("maxSizeOfSubscriptionBoundingBox", value);
  }

  Future<void> setFossPublicAlertServerUrl(String value) async {
    state = state.copyWith(fossPublicAlertServerUrl: value);
    await _sharedPreferences.setString("fossPublicAlertServerUrl", value);
  }

  Future<void> setFossPublicAlertServerOperator(String value) async {
    state = state.copyWith(fossPublicAlertServerOperator: value);
    await _sharedPreferences.setString("fossPublicAlertServerOperator", value);
  }

  Future<void> setFossPublicAlertServerPrivacyNotice(String value) async {
    state = state.copyWith(fossPublicAlertServerPrivacyNotice: value);
    await _sharedPreferences.setString(
      "fossPublicAlertServerPrivacyNotice",
      value,
    );
  }

  Future<void> setFossPublicAlertServerTermsOfService(String value) async {
    state = state.copyWith(fossPublicAlertServerTermsOfService: value);
    await _sharedPreferences.setString(
      "fossPublicAlertServerTermsOfService",
      value,
    );
  }

  Future<void> setUnifiedpushEndpoint(String value) async {
    state = state.copyWith(unifiedPushEndpoint: value);
    if (value != "") {
      await _sharedPreferences.setString("unifiedPushEndpoint", value);
    } else {
      await _sharedPreferences.remove("unifiedPushEndpoint");
    }
  }

  Future<void> setUnifiedPushRegistered(bool value) async {
    state = state.copyWith(unifiedPushRegistered: value);
    await _sharedPreferences.setBool("unifiedPushRegistered", value);
  }

  Future<void> setFossPublicAlertSubscriptionIdsToSubscribe(
    List<String> value,
  ) async {
    state = state.copyWith(fossPublicAlertSubscriptionIdsToSubscribe: value);
    await _sharedPreferences.setStringList(
      "fossPublicAlertSubscriptionIdsToSubscribe",
      value,
    );
  }

  Future<void> setWebPushVapidKey(String value) async {
    state = state.copyWith(webPushVapidKey: value);
    if (value != "") {
      await _sharedPreferences.setString("webPushVapidKey", value);
    } else {
      await _sharedPreferences.remove("webPushVapidKey");
    }
  }

  Future<void> setWebPushPublicKey(String value) async {
    state = state.copyWith(webPushPublicKey: value);
    if (value != "") {
      await _sharedPreferences.setString("webPushPublicKey", value);
    } else {
      await _sharedPreferences.remove("webPushPublicKey");
    }
  }

  Future<void> setWebPushAuthKey(String value) async {
    state = state.copyWith(webPushAuthKey: value);
    if (value != "") {
      await _sharedPreferences.setString("webPushAuthKey", value);
    } else {
      await _sharedPreferences.remove("webPushAuthKey");
    }
  }

  Future<void> setPreviouslyInstalledVersionCode(int value) async {
    state = state.copyWith(previousInstalledVersionCode: value);
    await _sharedPreferences.setInt("previousInstalledVersionCode", value);
  }

  Future<void> setSubscribeForTestAlerts(bool value) async {
    state = state.copyWith(subscribeForTestAlerts: value);
    await _sharedPreferences.setBool("subscribeForTestAlerts", value);
  }

  Future<void> setCachedAlerts(List<WarnMessage> alerts) async {
    state = state.copyWith(cachedAlerts: alerts);
    var alertsJson = jsonEncode(alerts);
    await _sharedPreferences.setString("cachedAlerts", alertsJson);
  }

  Future<void> setShowDebugNotification(bool value) async {
    state = state.copyWith(showDebugNotification: value);
    await _sharedPreferences.setBool("showDebugNotification", value);
  }

  Future<void> setShowUpdateDialog(bool value) async {
    state = state.copyWith(showUpdateDialog: value);
    await _sharedPreferences.setBool("showUpdateDialog", value);
  }

  Future<void> setLocationTracking(bool value) async {
    state = state.copyWith(locationTracking: value);
    await _sharedPreferences.setBool("locationTracking", value);
  }

  Future<void> setAlertService(AlertService service) async {
    state = state.copyWith(alertService: service);
    var indexService = AlertService.values.indexOf(service);
    await _sharedPreferences.setInt("alertService", indexService);
  }

  Future<void> setAlertArchive(bool value) async {
    state = state.copyWith(alertArchive: value);
    await _sharedPreferences.setBool("alertArchive", value);
  }

  Future<void> setAlertArchiveRetentionMonths(int months) async {
    state = state.copyWith(alertArchiveRetentionMonths: months);
    await _sharedPreferences.setInt("alertArchiveRetentionMonths", months);
  }

  Future<void> setRestrictSearchToCities(bool value) async {
    state = state.copyWith(restrictSearchToCities: value);
    await _sharedPreferences.setBool("restrictSearchToCities", value);
  }
}

/// handle user preferences. The values written here are default values
/// the correct values are loaded in loadSettings() from sharedPreferences
class UserPreferences {
  UserPreferences({
    required this.shouldNotifyGeneral,
    required this.showStatusNotification,
    required this.showExtendedMetadata,
    required this.notificationSourceSetting,
    required this.selectedThemeMode,
    required this.selectedLightTheme,
    required this.selectedDarkTheme,
    required this.startScreen,
    required this.warningFontSize,
    required this.showWelcomeScreen,
    required this.sortWarningsBy,
    required this.isFirstStart,
    required this.maxSizeOfSubscriptionBoundingBox,
    required this.fossPublicAlertServerUrl,
    required this.fossPublicAlertServerOperator,
    required this.fossPublicAlertServerPrivacyNotice,
    required this.fossPublicAlertServerTermsOfService,
    required this.unifiedPushEndpoint,
    required this.unifiedPushRegistered,
    required this.fossPublicAlertSubscriptionIdsToSubscribe,
    required this.webPushVapidKey,
    required this.webPushAuthKey,
    required this.webPushPublicKey,
    required this.previousInstalledVersionCode,
    required this.subscribeForTestAlerts,
    required this.cachedAlerts,
    required this.showDebugNotification,
    required this.showUpdateDialog,
    required this.locationTracking,
    required this.alertService,
    required this.alertArchive,
    required this.alertArchiveRetentionMonths,
    required this.restrictSearchToCities,
  });

  final bool shouldNotifyGeneral;
  final bool showStatusNotification;
  final bool showExtendedMetadata;
  // to save the user settings for which source
  // the user would like to be notified
  final NotificationPreferences notificationSourceSetting;
  final ThemeMode selectedThemeMode;
  final ThemeData selectedLightTheme;
  final ThemeData selectedDarkTheme;
  final int startScreen;
  final double warningFontSize;
  final bool showWelcomeScreen;
  final SortingCategories sortWarningsBy;
  final bool isFirstStart;
  final int maxSizeOfSubscriptionBoundingBox;

  final String fossPublicAlertServerUrl;
  final String fossPublicAlertServerOperator;
  final String fossPublicAlertServerPrivacyNotice;
  final String fossPublicAlertServerTermsOfService;
  final String unifiedPushEndpoint;
  final bool unifiedPushRegistered;
  final List<String> fossPublicAlertSubscriptionIdsToSubscribe;
  final String webPushVapidKey;
  final String webPushAuthKey;
  final String webPushPublicKey;
  final bool subscribeForTestAlerts;
  final List<WarnMessage> cachedAlerts;
  final bool showDebugNotification;
  final bool showUpdateDialog;
  final bool locationTracking;
  final AlertService alertService;
  final bool alertArchive;
  final int alertArchiveRetentionMonths;
  final bool restrictSearchToCities;

  // used to compare against currently installed version
  final int previousInstalledVersionCode;

  static const String osmTileServerURL =
      "https://tile.openstreetmap.org/{z}/{x}/{y}.png";

  UserPreferences copyWith({
    bool? shouldNotifyGeneral,
    bool? showStatusNotification,
    bool? showExtendedMetadata,
    NotificationPreferences? notificationSourceSetting,
    ThemeMode? selectedThemeMode,
    ThemeData? selectedLightTheme,
    ThemeData? selectedDarkTheme,
    int? startScreen,
    double? warningFontSize,
    bool? showWelcomeScreen,
    SortingCategories? sortWarningsBy,
    bool? isFirstStart,
    int? maxSizeOfSubscriptionBoundingBox,
    String? fossPublicAlertServerUrl,
    String? fossPublicAlertServerOperator,
    String? fossPublicAlertServerPrivacyNotice,
    String? fossPublicAlertServerTermsOfService,
    String? unifiedPushEndpoint,
    bool? unifiedPushRegistered,
    List<String>? fossPublicAlertSubscriptionIdsToSubscribe,
    String? webPushVapidKey,
    String? webPushAuthKey,
    String? webPushPublicKey,
    int? previousInstalledVersionCode,
    bool? subscribeForTestAlerts,
    List<WarnMessage>? cachedAlerts,
    bool? showDebugNotification,
    bool? showUpdateDialog,
    bool? locationTracking,
    AlertService? alertService,
    bool? alertArchive,
    bool? restrictSearchToCities,
    int? alertArchiveRetentionMonths,
  }) => UserPreferences(
    shouldNotifyGeneral: shouldNotifyGeneral ?? this.shouldNotifyGeneral,
    showStatusNotification:
        showStatusNotification ?? this.showStatusNotification,
    showExtendedMetadata: showExtendedMetadata ?? this.showExtendedMetadata,
    notificationSourceSetting:
        notificationSourceSetting ?? this.notificationSourceSetting,
    selectedThemeMode: selectedThemeMode ?? this.selectedThemeMode,
    selectedLightTheme: selectedLightTheme ?? this.selectedLightTheme,
    selectedDarkTheme: selectedDarkTheme ?? this.selectedDarkTheme,
    startScreen: startScreen ?? this.startScreen,
    warningFontSize: warningFontSize ?? this.warningFontSize,
    showWelcomeScreen: showWelcomeScreen ?? this.showWelcomeScreen,
    sortWarningsBy: sortWarningsBy ?? this.sortWarningsBy,
    isFirstStart: isFirstStart ?? this.isFirstStart,
    maxSizeOfSubscriptionBoundingBox:
        maxSizeOfSubscriptionBoundingBox ??
        this.maxSizeOfSubscriptionBoundingBox,
    fossPublicAlertServerUrl:
        fossPublicAlertServerUrl ?? this.fossPublicAlertServerUrl,
    fossPublicAlertServerOperator:
        fossPublicAlertServerOperator ?? this.fossPublicAlertServerOperator,
    fossPublicAlertServerPrivacyNotice:
        fossPublicAlertServerPrivacyNotice ??
        this.fossPublicAlertServerPrivacyNotice,
    fossPublicAlertServerTermsOfService:
        fossPublicAlertServerTermsOfService ??
        this.fossPublicAlertServerTermsOfService,
    unifiedPushEndpoint: unifiedPushEndpoint ?? this.unifiedPushEndpoint,
    unifiedPushRegistered: unifiedPushRegistered ?? this.unifiedPushRegistered,
    fossPublicAlertSubscriptionIdsToSubscribe:
        fossPublicAlertSubscriptionIdsToSubscribe ??
        this.fossPublicAlertSubscriptionIdsToSubscribe,
    webPushVapidKey: webPushVapidKey ?? this.webPushVapidKey,
    webPushAuthKey: webPushAuthKey ?? this.webPushAuthKey,
    webPushPublicKey: webPushPublicKey ?? this.webPushPublicKey,
    previousInstalledVersionCode:
        previousInstalledVersionCode ?? this.previousInstalledVersionCode,
    subscribeForTestAlerts:
        subscribeForTestAlerts ?? this.subscribeForTestAlerts,
    cachedAlerts: cachedAlerts ?? this.cachedAlerts,
    showDebugNotification: showDebugNotification ?? this.showDebugNotification,
    showUpdateDialog: showUpdateDialog ?? this.showUpdateDialog,
    locationTracking: locationTracking ?? this.locationTracking,
    alertService: alertService ?? this.alertService,
    alertArchive: alertArchive ?? this.alertArchive,
    restrictSearchToCities:
        restrictSearchToCities ?? this.restrictSearchToCities,
    alertArchiveRetentionMonths:
        alertArchiveRetentionMonths ?? this.alertArchiveRetentionMonths,
  );

  /// the path and filename where the error log is saved
  static const String errorLogPath = "errorLog.txt";
  static const String alertArchivePath = "alertArchive.txt";

  /// Dark mode colors for the map.
  /// invert(100%), hue-rotate(180deg), brightness(95%), contrast(90%)
  static const ColorFilter mapDarkMode = ColorFilter.matrix(<double>[
    -0.574,
    -1.43,
    -0.144,
    0,
    255,
    -0.426,
    -0.43,
    -0.144,
    0,
    255,
    -0.426,
    -1.43,
    0.856,
    0,
    255,
    0,
    0,
    0,
    1,
    0,
  ]);

  /// Light mode for the map
  /// original colors from OSM
  static const ColorFilter mapLightMode = ColorFilter.matrix(<double>[
    1,
    0,
    0,
    0,
    0,
    0,
    1,
    0,
    0,
    0,
    0,
    0,
    1,
    0,
    0,
    0,
    0,
    0,
    1,
    0,
  ]);

  final frequencyOfAPICall = 15;
}
