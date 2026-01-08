import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'services/fcm_sender_service.dart';

class NotificationSender {
  /// ⚠️ SECURITY WARNING:
  /// The previous implementation used a Hardcoded Service Account Key.
  /// This is highly insecure and has been removed to protect your project.
  ///
  /// To send notifications in production:
  /// 1. Use Firebase Cloud Functions (recommended).
  /// 2. Or use a secure backend server (Node.js/Python).
  ///
  /// For now, this function will simulate sending a notification by logging it.

  static Future<void> sendNotification(
      String token, String title, String body) async {
    // 1. Try Direct Send (Client-Side Service Account)
    bool directSent = await FcmSenderService.sendToToken(
        token: token, title: title, body: body);

    if (directSent) {
      debugPrint("✅ Direct Notification Sent!");
    } else {
      debugPrint("⚠️ Direct Send Failed (Check Key). falling back to Queue.");
    }

    // 2. Write request to Firestore Queue specific for Cloud Functions (Fallback/Log)
    try {
      await FirebaseFirestore.instance.collection('notifications_queue').add({
        'token': token,
        'title': title,
        'body': body,
        'timestamp': FieldValue.serverTimestamp(), // Optional: for ordering
        'status': directSent ? 'sent_directly' : 'queued'
      });
      debugPrint(
          "✅ Notification queued successfully! Cloud Function will handle it.");
    } catch (e) {
      debugPrint("❌ Failed to queue notification: $e");
    }
  }

  static Future<void> saveNotificationHistory(
      String uid, String title, String body) async {
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('notifications')
          .add({
        'title': title,
        'body': body,
        'timestamp': FieldValue.serverTimestamp(),
        'read': false
      });
    } catch (e) {
      debugPrint("❌ Failed to save notification history: $e");
    }
  }

  static Future<void> sendTopicNotification(
      String topic, String title, String body) async {
    // 1. Try Direct Send
    bool directSent = await FcmSenderService.sendToTopic(
        topic: topic, title: title, body: body);

    if (directSent) {
      debugPrint("✅ Direct Topic Notification Sent!");
    }

    // 2. Queue
    try {
      await FirebaseFirestore.instance.collection('notifications_queue').add({
        'topic': topic,
        'title': title,
        'body': body,
        'timestamp': FieldValue.serverTimestamp(),
        'status': directSent ? 'sent_directly' : 'queued'
      });
      debugPrint("✅ Topic '$topic' notification queued successfully!");
    } catch (e) {
      debugPrint("❌ Failed to queue topic notification: $e");
    }
  }
}
