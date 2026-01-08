import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'main.dart'; // Access global plugin instance

class NotificationService {
  static FirebaseMessaging get _firebaseMessaging => FirebaseMessaging.instance;

  static Future<void> initialize() async {
    // 1. Request Permissions
    NotificationSettings settings = await _firebaseMessaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    if (settings.authorizationStatus == AuthorizationStatus.authorized) {
      debugPrint('User granted permission');
    } else {
      debugPrint('User declined or has not accepted permission');
      return;
    }

    // 2. Foreground Notification Options (iOS)
    await _firebaseMessaging.setForegroundNotificationPresentationOptions(
      alert: true,
      badge: true,
      sound: true,
    );

    // 3. Get & Save Token
    // 3. Get & Save Token
    // VAPID Key for Web Push
    String? token = await _firebaseMessaging.getToken(
        vapidKey:
            "BI1z0HoHBFurkLwfB1TlTaHhLa771dTp67Bi4JlvNtcH21l5TpzEQqxF6jVoNP_ntyqm-FbBl0Sn3AAHbiRHYGE");

    if (token != null) {
      await _saveToken(token);
    }

    // 4. Handle Token Refresh
    _firebaseMessaging.onTokenRefresh.listen(_saveToken);

    // 5. Foreground Messages Stream
    // See lib/notification_manager.dart for listener implementation

    // Default Subscription
    await subscribeToAllTopics();
  }

  static Future<void> _saveToken(String token) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      try {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .update({'fcm_token': token});
        debugPrint("FCM Token saved: $token");
      } catch (e) {
        // If doc doesn't exist, set it
        await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .set({'fcm_token': token}, SetOptions(merge: true));
      }
    }
  }

  static Future<void> showNotification(
      int id, String title, String body) async {
    const AndroidNotificationDetails androidDetails =
        AndroidNotificationDetails(
      'high_importance_channel', // MUST MATCH channel in main.dart
      'High Importance Notifications',
      channelDescription: 'Main channel for app notifications',
      importance: Importance.max,
      priority: Priority.high,
      ticker: 'ticker',
      playSound: true,
      enableVibration: true,
    );
    const DarwinNotificationDetails darwinDetails = DarwinNotificationDetails(
      presentSound: true,
      presentAlert: true,
      presentBadge: true,
    );
    const NotificationDetails platformDetails =
        NotificationDetails(android: androidDetails, iOS: darwinDetails);

    await flutterLocalNotificationsPlugin.show(
        id, title, body, platformDetails);
  }

  static Future<void> subscribeToAllTopics() async {
    if (kIsWeb) return; // Topics not supported on Web
    await _firebaseMessaging.subscribeToTopic('events');
    await _firebaseMessaging.subscribeToTopic('shuttle');
    await _firebaseMessaging.subscribeToTopic('announcements');
    debugPrint("Subscribed to all topics");
  }

  static Future<void> unsubscribeFromAllTopics() async {
    if (kIsWeb) return; // Topics not supported on Web
    await _firebaseMessaging.unsubscribeFromTopic('events');
    await _firebaseMessaging.unsubscribeFromTopic('shuttle');
    await _firebaseMessaging.unsubscribeFromTopic('announcements');
    debugPrint("Unsubscribed from all topics");
  }
}
