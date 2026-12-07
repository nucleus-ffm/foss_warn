import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_map_vector_tiles/flutter_map_vector_tiles.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:foss_warn/class/class_app_state.dart';
import 'package:foss_warn/class/class_bounding_box.dart';
import 'package:foss_warn/class/class_error_logger.dart';
import 'package:foss_warn/class/class_user_preferences.dart';
import 'package:foss_warn/class/class_warn_message.dart';
import 'package:foss_warn/constants.dart' as constants;
import 'package:foss_warn/services/api_handler.dart';
import 'package:http/http.dart' as http;
import 'package:xml2json/xml2json.dart';

import '../../class/class_fpas_place.dart';

final alertApiProvider = Provider(
  (ref) => FPASApi(userPreferences: ref.watch(userPreferencesProvider)),
);

class FPASApi implements AlertAPI {
  final UserPreferences _userPreferences;

  const FPASApi({required this._userPreferences});

  @override
  Future<ServerSettings> fetchServerSettings({String? overrideUrl}) async {
    var url = Uri.https(
      overrideUrl ?? _userPreferences.fossPublicAlertServerUrl,
      "/config/server_status",
    );
    var response = await http.get(
      url,
      headers: {
        "Content-Type": "application/json",
        'user-agent': constants.httpUserAgent,
      },
    );

    if (response.statusCode != 200) {
      throw UnreachableServerError();
    }

    Map<String, dynamic> data = jsonDecode(utf8.decode(response.bodyBytes));

    return ServerSettings(
      url: overrideUrl ?? _userPreferences.fossPublicAlertServerUrl,
      version: data["server_version"],
      operator: data["server_operator"],
      privacyNotice: data["privacy_notice"],
      termsOfService: data["terms_of_service"],
      congestionState: data["congestion_state"],
      supportedPushServices: data["supported_push_services"],
    );
  }

  @override
  Future<List<AlertApiResult>> getAlertsForSubscription({
    required String placeId,
    required String subscriptionId,
    required AppState appState,
  }) async {
    // do not try to get new alerts if we currently resubscribe for places
    if (appState.reSubscriptionInProgress) {
      return [];
    }

    var url = Uri.https(
      _userPreferences.fossPublicAlertServerUrl,
      "/alert/all",
      {"subscription_id": subscriptionId},
    );

    var response = await http.get(
      url,
      headers: {
        "Content-Type": "application/json",
        'User-Agent': constants.httpUserAgent,
      },
    );

    switch (response.statusCode) {
      case 200: //nothing to do
        break;
      case 400:
        throw InvalidSubscriptionError();
      default:
        throw UndefinedServerError(
          statusCode: response.statusCode,
          message: response.body,
        );
    }

    var alerts = List<String>.from(jsonDecode(utf8.decode(response.bodyBytes)));
    return alerts.map((e) => (placeId: placeId, alertId: e)).toList();
  }

  @override
  Future<List<AlertApiResult>> getAlertsForArea({
    required String placeId,
    required BoundingBox boundingBox,
  }) async {
    var url =
        Uri.https(_userPreferences.fossPublicAlertServerUrl, "/alert/area", {
          "min_lat": boundingBox.minLatLng.latitude.toString(),
          "max_lat": boundingBox.maxLatLng.latitude.toString(),
          "min_lon": boundingBox.minLatLng.longitude.toString(),
          "max_lon": boundingBox.maxLatLng.longitude.toString(),
        });
    var response = await http.get(
      url,
      headers: {
        "Content-Type": "application/json",
        'User-Agent': constants.httpUserAgent,
      },
    );

    switch (response.statusCode) {
      case 200: // nothing to do
        break;
      default:
        throw UndefinedServerError(
          statusCode: response.statusCode,
          message: response.body,
        );
    }

    var alerts = List<String>.from(jsonDecode(utf8.decode(response.bodyBytes)));
    return alerts.map((e) => (placeId: placeId, alertId: e)).toList();
  }

  @override
  Future<List<AlertApiResult>> getAlerts({
    required Place place,
    required AppState appState,
  }) async {
    if (place.subscriptionId == null) {
      return getAlertsForArea(
        placeId: place.id,
        boundingBox: place.boundingBox,
      );
    } else {
      return getAlertsForSubscription(
        placeId: place.id,
        subscriptionId: place.subscriptionId!,
        appState: appState,
      );
    }
  }

  @override
  Future<WarnMessage> getAlertDetail({
    required String alertId,
    required String placeId,
  }) async {
    var url = Uri.https(
      _userPreferences.fossPublicAlertServerUrl,
      "/alert/$alertId",
    );

    var response = await http.get(
      url,
      headers: {
        "Content-Type": "application/json",
        'User-Agent': constants.httpUserAgent,
      },
    );

    switch (response.statusCode) {
      case 200: // nothing to do
        break;
      case 404:
        throw AlertUnavailableError();
      default:
        throw UndefinedServerError(
          message: response.body,
          statusCode: response.statusCode,
        );
    }

    var xml2jsonTransformer = Xml2Json();
    xml2jsonTransformer.parse(utf8.decode(response.bodyBytes));

    var json = xml2jsonTransformer.toParker();
    var alert = jsonDecode(json) as Map<String, dynamic>;

    return WarnMessage.fromJson(
      alert["alert"],
      fpasId: alertId,
      placeId: placeId,
    );
  }

  /// Returns true if the server response indicates that the VAPID key used for
  /// this subscription is unknown or expired.
  bool _isVapidKeyError(int statusCode, String body) {
    if (statusCode != 400 && statusCode != 401) {
      return false;
    }
    return body.toLowerCase().contains("vapid");
  }

  @override
  Future<void> updateSubscription({required String subscriptionId}) async {
    debugPrint("Update subscription");
    var url = Uri.https(
      _userPreferences.fossPublicAlertServerUrl,
      "/subscription/",
      {"subscription_id": subscriptionId},
    );

    // Encrypted subscriptions need the current push configuration on every
    // update. Sending it here also lets the server reject outdated VAPID keys,
    // which is how the client notices a key rotation.
    Map<String, dynamic>? body;
    if (_userPreferences.unifiedPushEndpoint != "" &&
        _userPreferences.webPushPublicKey != "" &&
        _userPreferences.webPushAuthKey != "") {
      body = {
        'token': _userPreferences.unifiedPushEndpoint,
        'p256dh_key': _userPreferences.webPushPublicKey,
        'auth_key': _userPreferences.webPushAuthKey,
      };
      if (_userPreferences.webPushVapidKey != "") {
        body['vapid_public_key'] = _userPreferences.webPushVapidKey;
      }
    }

    try {
      var response = await http.put(
        url,
        headers: {
          "Content-Type": "application/json",
          'User-Agent': constants.httpUserAgent,
        },
        body: body == null ? null : jsonEncode(body),
      );
      if (response.statusCode == 404) {
        // subscription has expired, we have to register again
        throw InvalidSubscriptionError();
      }

      if (_isVapidKeyError(response.statusCode, response.body)) {
        throw UnknownVapidKeyError(
          statusCode: response.statusCode,
          message: response.body,
        );
      }

      if (response.statusCode != 200) {
        throw PlaceSubscriptionError();
      }
    } on SocketException {
      ErrorLogger.writeLog(
        "fpas.dart",
        "updateSubscription",
        "Failed to update subscription due to a socketException",
      );
      throw PlaceSubscriptionError();
    }
  }

  @override
  Future<void> updateSubscriptionPushNotificationConfig({
    required String subscriptionId,
    required String token,
    required String webPushPublicKey,
    required String webPushAuthKey,
    String? vapidPublicKey,
  }) async {
    debugPrint("Update subscription push notification config");

    var url = Uri.https(
      _userPreferences.fossPublicAlertServerUrl,
      "/subscription/",
      {'subscription_id': subscriptionId},
    );

    // The server expects the push configuration in the request body. The VAPID
    // key is only included if we have one, so that older setups that use
    // unencrypted UnifiedPush keep working.
    var vapidKey = vapidPublicKey ?? _userPreferences.webPushVapidKey;
    var body = <String, dynamic>{
      'token': token,
      'p256dh_key': webPushPublicKey,
      'auth_key': webPushAuthKey,
    };
    if (vapidKey != "") {
      body['vapid_public_key'] = vapidKey;
    }

    try {
      var response = await http.put(
        url,
        headers: {
          "Content-Type": "application/json",
          'User-Agent': constants.httpUserAgent,
        },
        body: jsonEncode(body),
      );

      if (_isVapidKeyError(response.statusCode, response.body)) {
        throw UnknownVapidKeyError(
          statusCode: response.statusCode,
          message: response.body,
        );
      }

      if (response.statusCode != 200) {
        throw RegisterAreaError(
          //@TODO maybe add a custom error type here
          statusCode: response.statusCode,
          message: response.body,
        );
      }
    } on SocketException {
      ErrorLogger.writeLog(
        "fpas.dart",
        "UpdateSubscriptionPushNotificationConfig",
        "Can not update subscription due to a SocketException",
      );
      throw RegisterAreaError(
        //@TODO maybe add a custom error type here
        statusCode: 400, // not correct, but a placeholder for now
        message: "Socket exception",
      );
    }
  }

  @override
  Future<SubscriptionApiResult> registerArea({
    required BoundingBox boundingBox,
    required String unifiedPushEndpoint,
  }) async {
    var url = Uri.https(
      _userPreferences.fossPublicAlertServerUrl,
      "/subscription/",
    );

    ServerSettings serverSettings = await fetchServerSettings();
    // check if webpush / encrypted UP is supported
    bool isEncryptedUnifiedPushSupported =
        serverSettings.supportedPushServices["UNIFIED_PUSH_ENCRYPTED"] ?? false;

    // use new webpush (aka encrypted unifiedPush) if possible and use
    // unencrypted unifiedPush as fallback
    String pushService = "";
    if (_userPreferences.webPushVapidKey != "" &&
        _userPreferences.webPushAuthKey != "" &&
        _userPreferences.webPushPublicKey != "" &&
        isEncryptedUnifiedPushSupported) {
      pushService = "UNIFIED_PUSH_ENCRYPTED";
    } else {
      pushService = "UNIFIED_PUSH";
    }

    var body = <String, dynamic>{
      'token': unifiedPushEndpoint,
      'push_service': pushService,
      'min_lat': boundingBox.minLatLng.latitude.toString(),
      'max_lat': boundingBox.maxLatLng.latitude.toString(),
      'min_lon': boundingBox.minLatLng.longitude.toString(),
      'max_lon': boundingBox.maxLatLng.longitude.toString(),
      'p256dh_key': _userPreferences.webPushPublicKey,
      'auth_key': _userPreferences.webPushAuthKey,
    };
    if (_userPreferences.webPushVapidKey != "") {
      body['vapid_public_key'] = _userPreferences.webPushVapidKey;
    }

    var response = await http.post(
      url,
      headers: {
        "Content-Type": "application/json",
        'User-Agent': constants.httpUserAgent,
      },
      body: jsonEncode(body),
    );

    if (_isVapidKeyError(response.statusCode, response.body)) {
      throw UnknownVapidKeyError(
        statusCode: response.statusCode,
        message: response.body,
      );
    }

    if (response.statusCode != 200) {
      throw RegisterAreaError(
        statusCode: response.statusCode,
        message: response.body,
      );
    }

    Map<String, dynamic> data = jsonDecode(utf8.decode(response.bodyBytes));
    return (
      subscriptionId: data["subscription_id"].toString(),
      confirmationId: data["confirmation_id"].toString(),
    );
  }

  @override
  Future<void> unregisterArea({required String subscriptionId}) async {
    var url = Uri.https(
      _userPreferences.fossPublicAlertServerUrl,
      "/subscription/",
      {"subscription_id": subscriptionId},
    );

    try {
      var response = await http.delete(
        url,
        headers: {
          "Content-Type": "application/json",
          'User-Agent': constants.httpUserAgent,
        },
      );
      switch (response.statusCode) {
        case 200: // successfully unsubscribed
          break;
        case 404: // invalid subscription id. Subscriptions was already deleted
          break;
        case 400:
          break; // Invalid subscriptions id. On the client side has something gone wrong
        default:
          throw UnregisterAreaError();
      }
    } on SocketException {
      throw UnregisterAreaError();
    }
  }

  @override
  Future<String> fetchVapidKeyForWebPush() async {
    var url = Uri.https(
      _userPreferences.fossPublicAlertServerUrl,
      "/subscription/",
      {"type": "webpush"},
    );

    var response = await http.get(
      url,
      headers: {
        "Content-Type": "application/json",
        'User-Agent': constants.httpUserAgent,
      },
    );

    if (response.statusCode != 200) {
      throw VapidKeyException();
    }

    try {
      var decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! Map<String, dynamic>) {
        throw VapidKeyException();
      }
      var key = decoded['vapid-key'];
      if (key is! String || key.trim().isEmpty) {
        throw VapidKeyException();
      }
      return key.trim();
    } on FormatException {
      throw VapidKeyException();
    }
  }

  @override
  Future<Style> getMapStyle() {
    var url = Uri.https(
      _userPreferences.fossPublicAlertServerUrl,
      "/static/map_style_alerts_only.json",
    );
    return StyleReader(
      uri: url.toString(),
      logger: const Logger.console(),
    ).read();
  }
}
