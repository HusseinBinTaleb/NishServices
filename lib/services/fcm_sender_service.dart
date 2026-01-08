import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:googleapis_auth/auth_io.dart';
import 'package:flutter/foundation.dart';

class FcmSenderService {
  // Service Account Key (Added)
  static const String _serviceAccountJson = r'''
  {
  "type": "service_account",
  "project_id": "nishservices-1673d",
  "private_key_id": "REPLACE_WITH_YOUR_PRIVATE_KEY_ID",
  "private_key": "-----BEGIN PRIVATE KEY-----\nREPLACE_WITH_YOUR_PRIVATE_KEY\n-----END PRIVATE KEY-----\n",
  "client_email": "firebase-adminsdk-fbsvc@nishservices-1673d.iam.gserviceaccount.com",
  "client_id": "REPLACE_WITH_YOUR_CLIENT_ID",
  "auth_uri": "https://accounts.google.com/o/oauth2/auth",
  "token_uri": "https://oauth2.googleapis.com/token",
  "auth_provider_x509_cert_url": "https://www.googleapis.com/oauth2/v1/certs",
  "client_x509_cert_url": "https://www.googleapis.com/robot/v1/metadata/x509/firebase-adminsdk-fbsvc%40nishservices-1673d.iam.gserviceaccount.com",
  "universe_domain": "googleapis.com"
}
  ''';

  static const _scopes = ['https://www.googleapis.com/auth/firebase.messaging'];

  static Future<String?> _getAccessToken() async {
    try {
      final accountCredentials =
          ServiceAccountCredentials.fromJson(_serviceAccountJson);
      final client = await clientViaServiceAccount(accountCredentials, _scopes);
      // 'credentials' is a property, not a Future. Remove await.
      final credentials = client.credentials;
      client.close(); // Close client to prevent leaks
      return credentials.accessToken.data;
    } catch (e) {
      debugPrint("❌ Error getting access token: $e");
      debugPrint(
          "⚠️ DID YOU PASTE THE SERVICE ACCOUNT JSON? Check fcm_sender_service.dart");
      return null;
    }
  }

  static Future<bool> sendToTopic(
      {required String topic,
      required String title,
      required String body}) async {
    final token = await _getAccessToken();
    if (token == null) return false;

    // Project ID is usually inside the JSON
    final Map<String, dynamic> jsonMap = jsonDecode(_serviceAccountJson);
    final projectId = jsonMap['project_id'];

    final url =
        'https://fcm.googleapis.com/v1/projects/$projectId/messages:send';

    final payload = {
      "message": {
        "topic": topic,
        "notification": {"title": title, "body": body},
        "data": {
          "click_action": "FLUTTER_NOTIFICATION_CLICK",
          "sound": "default"
        }
      }
    };

    try {
      final response = await http.post(
        Uri.parse(url),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode(payload),
      );

      if (response.statusCode == 200) {
        debugPrint("✅ Broadcast sent to topic: $topic");
        return true;
      } else {
        debugPrint("❌ Failed to send broadcast: ${response.body}");
        return false;
      }
    } catch (e) {
      debugPrint("❌ Exception sending broadcast: $e");
      return false;
    }
  }

  static Future<bool> sendToToken(
      {required String token,
      required String title,
      required String body}) async {
    final accessToken = await _getAccessToken();
    if (accessToken == null) return false;

    final Map<String, dynamic> jsonMap = jsonDecode(_serviceAccountJson);
    final projectId = jsonMap['project_id'];

    final url =
        'https://fcm.googleapis.com/v1/projects/$projectId/messages:send';

    final payload = {
      "message": {
        "token": token,
        "notification": {"title": title, "body": body},
        "data": {
          "click_action": "FLUTTER_NOTIFICATION_CLICK",
          "sound": "default"
        }
      }
    };

    try {
      final response = await http.post(
        Uri.parse(url),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $accessToken',
        },
        body: jsonEncode(payload),
      );

      if (response.statusCode == 200) {
        debugPrint("✅ Notification sent to token: $token");
        return true;
      } else {
        debugPrint("❌ Failed to send to token: ${response.body}");
        return false;
      }
    } catch (e) {
      debugPrint("❌ Exception sending to token: $e");
      return false;
    }
  }
}
