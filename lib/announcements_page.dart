import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart'; // Added for link
import 'main.dart'; // For AppColors
import 'notification_sender.dart';
import 'app_strings.dart';

class AnnouncementsPage extends StatefulWidget {
  const AnnouncementsPage({super.key});

  @override
  State<AnnouncementsPage> createState() => _AnnouncementsPageState();
}

class _AnnouncementsPageState extends State<AnnouncementsPage> {
  bool _canEdit = false;

  @override
  void initState() {
    super.initState();
    _checkRole();
  }

  Future<void> _checkRole() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();
      if (doc.exists && mounted) {
        final role = doc.data()?['role'];
        setState(() {
          _canEdit =
              role == 'admin' || role == 'employee' || role == 'professor';
        });
      }
    }
  }

  void _showAddDialog() {
    final titleCtrl = TextEditingController();
    final contentCtrl = TextEditingController();
    bool isUrgent = false;

    showDialog(
        context: context,
        builder: (ctx) => StatefulBuilder(builder: (context, setDialogState) {
              return AlertDialog(
                title: const Text("New Announcement"),
                content: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextField(
                        controller: titleCtrl,
                        decoration: const InputDecoration(
                            labelText: "Title", border: OutlineInputBorder()),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: contentCtrl,
                        maxLines: 4,
                        decoration: const InputDecoration(
                            labelText: "Content", border: OutlineInputBorder()),
                      ),
                      const SizedBox(height: 12),
                      CheckboxListTile(
                        title: const Text("Mark as Urgent"),
                        value: isUrgent,
                        onChanged: (v) =>
                            setDialogState(() => isUrgent = v ?? false),
                        activeColor: Colors.red,
                      )
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text("Cancel")),
                  ElevatedButton(
                    onPressed: () async {
                      if (titleCtrl.text.isEmpty || contentCtrl.text.isEmpty) {
                        return;
                      }

                      await FirebaseFirestore.instance
                          .collection('announcements')
                          .add({
                        'title': titleCtrl.text.trim(),
                        'content': contentCtrl.text.trim(),
                        'is_urgent': isUrgent,
                        'timestamp': FieldValue.serverTimestamp(),
                        'author':
                            FirebaseAuth.instance.currentUser?.email ?? 'Admin'
                      });

                      // Notify
                      if (isUrgent) {
                        await NotificationSender.sendTopicNotification(
                            'announcements',
                            "URGENT: ${titleCtrl.text}",
                            contentCtrl.text);
                      } else {
                        await NotificationSender.sendTopicNotification(
                            'announcements',
                            "New Announcement: ${titleCtrl.text}",
                            contentCtrl.text);
                      }

                      if (context.mounted) Navigator.pop(ctx);
                    },
                    child: const Text("Post"),
                  )
                ],
              );
            }));
  }

  void _deleteAnnouncement(String id) {
    showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
              title: const Text("Delete?"),
              content: const Text("This action cannot be undone."),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text("Cancel")),
                TextButton(
                    onPressed: () {
                      FirebaseFirestore.instance
                          .collection('announcements')
                          .doc(id)
                          .delete();
                      Navigator.pop(ctx);
                    },
                    child: const Text("Delete",
                        style: TextStyle(color: Colors.red)))
              ],
            ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(AppStrings.tr('announcements'))),
      floatingActionButton: _canEdit
          ? FloatingActionButton(
              onPressed: _showAddDialog,
              backgroundColor: AppColors.navy,
              child: const Icon(Icons.add, color: Colors.white),
            )
          : null,
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('announcements')
            .orderBy('timestamp', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(child: Text("Error loading data"));
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final docs = snapshot.data!.docs;
          if (docs.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.campaign_outlined,
                      size: 64, color: Colors.grey),
                  const SizedBox(height: 16),
                  Text(AppStrings.tr('no_announcements_yet'),
                      style: const TextStyle(color: Colors.grey)),
                ],
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: docs.length,
            itemBuilder: (context, index) {
              final data = docs[index].data() as Map<String, dynamic>;
              final date = data['timestamp'] as Timestamp?;
              final dateStr = date != null
                  ? DateFormat('dd MMM yyyy, HH:mm').format(date.toDate())
                  : 'Just now';
              final isUrgent = data['is_urgent'] ?? false;

              return Card(
                margin: const EdgeInsets.only(bottom: 16),
                elevation: 2,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: isUrgent
                        ? Colors.red.withValues(alpha: 0.1)
                        : AppColors.navy.withValues(alpha: 0.1),
                    child: Icon(isUrgent ? Icons.priority_high : Icons.campaign,
                        color: isUrgent ? Colors.red : AppColors.navy),
                  ),
                  title: Text(
                    data['title'] ?? 'No Title',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 4),
                      Text(data['content'] ?? ''),
                      const SizedBox(height: 8),
                      Text(dateStr,
                          style: const TextStyle(
                              fontSize: 10, color: Colors.grey)),
                    ],
                  ),
                  trailing: _canEdit
                      ? IconButton(
                          icon: const Icon(Icons.delete, color: Colors.grey),
                          onPressed: () => _deleteAnnouncement(docs[index].id),
                        )
                      : null,
                  onTap: () async {
                    final Uri url =
                        Uri.parse("https://www.nisantasi.edu.tr/duyurular");
                    if (!await launchUrl(url,
                        mode: LaunchMode.externalApplication)) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                                content: Text("Could not open link")));
                      }
                    }
                  },
                ),
              );
            },
          );
        },
      ),
    );
  }
}
