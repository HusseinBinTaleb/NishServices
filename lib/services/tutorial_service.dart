import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/foundation.dart';

class TutorialService {
  static final TutorialService _instance = TutorialService._internal();
  factory TutorialService() => _instance;
  TutorialService._internal();

  /// Checks if the tutorial should be shown for the given [key].
  /// Returns locally cached value first for speed, then updates from Firestore if needed.
  Future<bool> shouldShow(String key) async {
    final user = FirebaseAuth.instance.currentUser;
    final prefs = await SharedPreferences.getInstance();

    // 1. Check local cache first (fastest)
    bool shownLocally = prefs.getBool('${key}_shown') ?? false;
    if (shownLocally) return false; // Already shown locally

    // 2. If logged in, check Firestore (source of truth)
    if (user != null) {
      try {
        final doc = await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .get();

        if (doc.exists) {
          final data = doc.data();
          final tutorials = data?['tutorials'] as Map<String, dynamic>?;
          if (tutorials != null && tutorials[key] == true) {
            // It was shown on another device, update local cache and return false
            await prefs.setBool('${key}_shown', true);
            return false;
          }
        }
      } catch (e) {
        debugPrint("Error checking tutorial status: $e");
      }
    }

    // 3. Not shown
    return true;
  }

  /// Marks the tutorial as shown locally and in Firestore.
  Future<void> markShown(String key) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('${key}_shown', true);

    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      try {
        await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
          'tutorials': {key: true}
        }, SetOptions(merge: true));
      } catch (e) {
        debugPrint("Error syncing tutorial status: $e");
      }
    }
  }

  /// Resets all tutorials for the current user (local + remote).
  Future<void> resetAll() async {
    final prefs = await SharedPreferences.getInstance();

    // Clear all known tutorial keys
    final keys = [
      'home_tutorial',
      'events_tutorial',
      'notes_tutorial',
      'shuttle_tutorial',
      'mentors_tutorial',
      'queue_tutorial',
      'dining_tutorial',
    ];

    for (var k in keys) {
      await prefs.remove('${k}_shown');
      // Also clear usage of legacy keys if any
      await prefs.remove('${k}_shown_v1');
    }

    // Clear Firestore
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      try {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .update({'tutorials': FieldValue.delete()});
      } catch (e) {
        debugPrint("Error resetting tutorials remotely: $e");
      }
    }
  }
}
