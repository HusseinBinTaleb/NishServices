import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'dart:async'; // For StreamSubscription
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart'; // for kIsWeb
import 'notification_service.dart';

class NotificationManager extends StatefulWidget {
  final Widget child;
  const NotificationManager({super.key, required this.child});

  @override
  State<NotificationManager> createState() => _NotificationManagerState();
}

class _NotificationManagerState extends State<NotificationManager> {
  // Store the last processed state to avoid repeated notifications
  int? _lastServingNumber;
  StreamSubscription<RemoteMessage>? _fcmSubscription;

  @override
  void initState() {
    super.initState();
    // Delay listening to ensure UI is rendered and Auth is stable
    Future.delayed(const Duration(seconds: 3), _startListening);
  }

  @override
  void dispose() {
    _fcmSubscription?.cancel();
    super.dispose();
  }

  void _startListening() {
    if (!mounted) return;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    // 1. LISTEN FOR QUEUE UPDATES (If user has an active ticket)
    // We assume the user can only be in one queue at a time for simplicity,
    // or we listen to all queues and check tickets.
    // Efficient way: Listen to 'queues' where user might have a ticket?
    // Actually, we can listen to the specific ticket in 'tickets' subcollection of each queue
    // But we don't know which queue.
    // BETTER: Query collectionGroup 'tickets' where uid == user.uid
    FirebaseFirestore.instance
        .collectionGroup('tickets')
        .where('uid', isEqualTo: user.uid)
        .snapshots()
        .listen((ticketSnap) {
      for (var doc in ticketSnap.docs) {
        final ticketData = doc.data();
        final myNumber = ticketData['number'] as int;
        // doc.reference.parent.parent is the QUEUE document
        final queueDocRef = doc.reference.parent.parent;

        if (queueDocRef != null) {
          queueDocRef.snapshots().listen((queueSnap) {
            if (!queueSnap.exists) return; // Queue deleted?

            final queueData = queueSnap.data() as Map<String, dynamic>;
            final serving = queueData['current_ticket'] as int;
            final queueName = queueData['name'] ?? "Queue";

            // Avoid re-notifying for the same number
            if (_lastServingNumber == serving) return;

            // LOGIC:
            if (myNumber - serving == 2) {
              _sendNotification(user.uid, 101, "Get Ready! 🚶",
                  "Your turn for $queueName is coming up. You are #$myNumber and we are serving #$serving.");
              _lastServingNumber = serving;
            } else if (serving == myNumber) {
              _sendNotification(user.uid, 102, "It's Your Turn! 🎉",
                  "Please proceed to the counter for $queueName. Ticket #$myNumber.");
              _lastServingNumber = serving;

              // SHOW IN-APP DIALOG
              if (mounted) {
                showDialog(
                  context: context,
                  barrierDismissible: false, // User must acknowledge
                  builder: (ctx) => AlertDialog(
                    title: const Text("It's Your Turn! 🎉",
                        textAlign: TextAlign.center),
                    content: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.campaign,
                            size: 60, color: Colors.green),
                        const SizedBox(height: 16),
                        Text(
                          "Ticket #$myNumber",
                          style: const TextStyle(
                              fontSize: 32, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          "Please proceed to the counter for $queueName.",
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                    actions: [
                      ElevatedButton(
                        onPressed: () => Navigator.pop(ctx),
                        style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.green,
                            foregroundColor: Colors.white),
                        child: const Text("I'm Coming!"),
                      )
                    ],
                  ),
                );
              }
            }
          });
        }
      }
    }, onError: (e) {
      debugPrint("Notification queue listener error: $e");
      // If it's a permission/index error, we just ignore it for now
      // rather than crashing or spamming.
    });

    // 2. LISTEN FOR NEW EVENTS
    FirebaseFirestore.instance
        .collection('events')
        .orderBy('timestamp', descending: true)
        .limit(1)
        .snapshots()
        .listen((snap) async {
      if (snap.docs.isEmpty) return;

      final eventDoc = snap.docs.first;
      final eventId = eventDoc.id;
      final eventData = eventDoc.data();

      final prefs = await SharedPreferences.getInstance();
      final lastKnownEvent = prefs.getString('last_event_id_notified');

      if (lastKnownEvent != eventId) {
        // New event detected!
        await prefs.setString('last_event_id_notified', eventId);

        // Notify if it's a new event we haven't seen before
        _sendNotification(user.uid, 201, "New Event: ${eventData['title']} 📅",
            "Check out ${eventData['title']} at ${eventData['location']}!");
      }
    }, onError: (e) {
      debugPrint("Notification event listener error: $e");
      debugPrint("Notification event listener error: $e");
    });

    // 3. LISTEN FOR FOREGROUND MESSAGES (FCM)
    // We handle this here to use 'context' for SnackBars on Web
    _fcmSubscription =
        FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      RemoteNotification? notification = message.notification;
      AndroidNotification? android = message.notification?.android;

      if (notification != null) {
        // A. WEB: Show SnackBar
        if (kIsWeb) {
          if (mounted) {
            // Trigger vibration for Web
            HapticFeedback.vibrate();
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text("${notification.title}: ${notification.body}"),
              behavior: SnackBarBehavior.floating,
              backgroundColor: Theme.of(context).primaryColor,
              duration: const Duration(seconds: 4),
              action: SnackBarAction(
                  label: 'DISMISS',
                  textColor: Colors.white,
                  onPressed: () {
                    if (mounted) {
                      ScaffoldMessenger.of(context).hideCurrentSnackBar();
                    }
                  }),
            ));
          }
        }
        // B. ANDROID/IOS: Show Local Notification (Simulated Heads-up)
        else if (android != null) {
          NotificationService.showNotification(
            notification.hashCode,
            notification.title ?? '',
            notification.body ?? '',
          );
        }
      }
    });
  }

  // Helper to show local notification AND save to history
  Future<void> _sendNotification(
      String uid, int id, String title, String body) async {
    // 1. Show Local Notification
    NotificationService.showNotification(id, title, body);

    // 2. Save to Firestore History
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
      debugPrint("Failed to save notification: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    return widget.child;
  }
}
