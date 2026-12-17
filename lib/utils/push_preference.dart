import 'dart:convert';

import 'package:beepgo_customer/utils/config.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// The customer's push-notification switch (More → Notifications).
/// Off: the account's push token is cleared on the server (no more pushes) and
/// in-app banners are suppressed. On: the current device token is registered again.
class PushPreference {
  static const _key = 'push_notifications_enabled';

  static Future<bool> isEnabled() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_key) ?? true;
    } catch (_) {
      return true;
    }
  }

  /// Saves the choice and tells the server. Returns false when the server call failed
  /// (the choice is still saved and applied on this device).
  static Future<bool> setEnabled(bool enabled, String? apiToken) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_key, enabled);
    if (apiToken == null || apiToken.isEmpty) return true;
    try {
      String? fcm;
      if (enabled) {
        fcm = await FirebaseMessaging.instance.getToken().timeout(const Duration(seconds: 6));
      }
      final resp = await http
          .post(
            Uri.parse('${Config.serverUrl}/api/users/fcm-token'),
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
              'Authorization': 'Bearer $apiToken',
            },
            body: jsonEncode({'fcm_token': fcm}),
          )
          .timeout(const Duration(seconds: 15));
      return resp.statusCode == 200;
    } catch (_) {
      return false;
    }
  }
}
