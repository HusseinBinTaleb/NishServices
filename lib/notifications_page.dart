import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'main.dart'; // For AppColors

class NotificationsPage extends StatelessWidget {
  const NotificationsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return const Scaffold(
          body: Center(child: Text("Please login to view notifications")));
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
      ),
      // 1. Outer Stream: Global Announcements
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('announcements')
            .orderBy('timestamp', descending: true)
            .limit(20) // Limit global announcements
            .snapshots(),
        builder: (context, globalSnap) {
          // 2. Inner Stream: Personal Notifications
          return StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('users')
                .doc(user.uid)
                .collection('notifications')
                .orderBy('timestamp', descending: true)
                .limit(20)
                .snapshots(),
            builder: (context, personalSnap) {
              // Loading State
              if (globalSnap.connectionState == ConnectionState.waiting &&
                  personalSnap.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }

              // Error State (Optional: handle silently or show)
              if (globalSnap.hasError) {
                debugPrint("Global Error: ${globalSnap.error}");
              }
              if (personalSnap.hasError) {
                debugPrint("Personal Error: ${personalSnap.error}");
              }

              // 3. Merge Data
              final globalDocs = globalSnap.data?.docs ?? [];
              final personalDocs = personalSnap.data?.docs ?? [];

              // Annotate docs to distinguish type if needed (or just merge)
              // We'll just merge mostly.
              // Note: We might want to tag them to show "Global" badge maybe?

              final allDocs = [...globalDocs, ...personalDocs];

              // 4. Sort Combined List by Timestamp Descending
              allDocs.sort((a, b) {
                final tA = (a.data() as Map<String, dynamic>)['timestamp']
                    as Timestamp?;
                final tB = (b.data() as Map<String, dynamic>)['timestamp']
                    as Timestamp?;

                // Handle nulls (treat as older/newer? usually null = now or very old)
                // Let's treat null as "now" for safety or epoch 0.
                final timeA = tA?.toDate() ?? DateTime(1970);
                final timeB = tB?.toDate() ?? DateTime(1970);

                return timeB.compareTo(timeA); // Descending
              });

              if (allDocs.isEmpty) {
                return Center(
                    child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.notifications_off_outlined,
                        size: 64,
                        color: isDark
                            ? Colors.grey.shade700
                            : Colors.grey.shade300),
                    const SizedBox(height: 16),
                    Text("No new notifications",
                        style: TextStyle(
                            color:
                                isDark ? Colors.grey : Colors.grey.shade600)),
                  ],
                ));
              }

              return ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: allDocs.length,
                itemBuilder: (context, index) {
                  final doc = allDocs[index];
                  final data = doc.data() as Map<String, dynamic>;
                  final title = data['title'] ?? 'Notification';
                  final body = data['body'] ?? '';
                  final timestamp = data['timestamp'] as Timestamp?;
                  final timeStr = timestamp != null
                      ? DateFormat('MMM d, h:mm a').format(timestamp.toDate())
                      : 'Just now';

                  // Check if it's a personal notification (to allow delete)
                  // Global announcements usually reside in 'announcements' collection
                  final isPersonal = doc.reference.parent.id == 'notifications';

                  final card = Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    elevation: 1,
                    color: isDark ? AppColors.darkSurface : Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(
                            color: AppColors.border.withValues(alpha: 0.5))),
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                                color: isPersonal
                                    ? AppColors.navy.withValues(alpha: 0.1)
                                    : Colors.orange.withValues(alpha: 0.1),
                                shape: BoxShape.circle),
                            child: Icon(
                                isPersonal
                                    ? Icons.notifications
                                    : Icons.campaign,
                                color:
                                    isPersonal ? AppColors.navy : Colors.orange,
                                size: 24),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        title,
                                        style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 16,
                                            color: isDark
                                                ? Colors.white
                                                : AppColors.textDark),
                                      ),
                                    ),
                                    Text(
                                      timeStr,
                                      style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey.shade500),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  body,
                                  style: TextStyle(
                                      fontSize: 14,
                                      color: isDark
                                          ? Colors.grey.shade300
                                          : Colors.grey.shade700,
                                      height: 1.4),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );

                  if (isPersonal) {
                    return Dismissible(
                      key: Key(doc.id),
                      direction: DismissDirection.endToStart,
                      onDismissed: (direction) {
                        doc.reference.delete();
                        ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                                content: Text("Notification deleted"),
                                duration: Duration(seconds: 1)));
                      },
                      background: Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color: Colors.red.shade400,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: 20),
                        child: const Icon(Icons.delete, color: Colors.white),
                      ),
                      child: card,
                    );
                  } else {
                    return card; // Announcements are not dismissible by user (read-only)
                  }
                },
              );
            },
          );
        },
      ),
    );
  }
}
