import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:url_launcher/url_launcher.dart'; // For Email Reply

import 'main.dart'; // For AppColors
import 'notification_sender.dart'; // For Announcements
import 'shuttle_page.dart';
import 'events_page.dart';
import 'settings_page.dart';
import 'queue_page.dart';
import 'notes_page.dart';
import 'dining_menu_page.dart';

class AdminDashboardPage extends StatefulWidget {
  const AdminDashboardPage({super.key});

  @override
  State<AdminDashboardPage> createState() => _AdminDashboardPageState();
}

class _AdminDashboardPageState extends State<AdminDashboardPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: Navigator.canPop(context)
            ? IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: () => Navigator.of(context).pop(),
              )
            : null,
        title: const Text("Admin Dashboard"),
        backgroundColor: AppColors.navy,
        foregroundColor: Colors.white,
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.orange,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          tabs: const [
            Tab(icon: Icon(Icons.people), text: "User Management"),
            Tab(icon: Icon(Icons.grid_view), text: "System Tools"),
            Tab(icon: Icon(Icons.support_agent), text: "Support Inbox"),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _UserManagementTab(),
          _SystemToolsTab(),
          _SupportInboxTab(),
        ],
      ),
    );
  }
}

class _UserManagementTab extends StatefulWidget {
  @override
  State<_UserManagementTab> createState() => _UserManagementTabState();
}

class _UserManagementTabState extends State<_UserManagementTab> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = "";
  String _roleFilter = "All"; // All, Student, Staff, Admin

  @override
  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('users').snapshots(),
      builder: (ctx, snap) {
        // Handle Error Explicitly
        if (snap.hasError) {
          return Center(
              child: SelectableText("Error: ${snap.error}",
                  style: const TextStyle(color: Colors.red)));
        }

        final bool isLoading = snap.connectionState == ConnectionState.waiting;
        final docs = snap.hasData ? snap.data!.docs : [];

        // 1. Calculate Stats
        int total = docs.length;
        int students = 0;
        int staff = 0; // Profs + Employees
        int admins = 0;

        if (!isLoading) {
          for (var doc in docs) {
            final data = doc.data() as Map<String, dynamic>;
            final r = (data['role'] ?? 'student').toString().toLowerCase();
            if (r == 'student') students++;
            if (r == 'professor' || r == 'employee') staff++;
            if (r == 'admin') admins++;
          }
        }

        // 2. Filter Lists
        final filteredDocs = docs.where((doc) {
          final data = doc.data() as Map<String, dynamic>;
          final name = (data['name'] ?? '').toString().toLowerCase();
          final email = (data['email'] ?? '').toString().toLowerCase();
          final role = (data['role'] ?? 'student').toString().toLowerCase();

          // Search Filter (trimmed)
          final matchesSearch =
              name.contains(_searchQuery) || email.contains(_searchQuery);

          // Role Filter
          bool matchesRole = true;
          if (_roleFilter == "Student") matchesRole = role == 'student';
          if (_roleFilter == "Staff") {
            matchesRole = role == 'professor' || role == 'employee';
          }
          if (_roleFilter == "Admin") matchesRole = role == 'admin';

          return matchesSearch && matchesRole;
        }).toList();

        return Column(
          children: [
            // --- HEADER STATS ---
            Container(
              padding: const EdgeInsets.all(16),
              color: AppColors.background,
              child: Row(
                children: [
                  _buildStatCard("Total Users",
                      isLoading ? "..." : total.toString(), Colors.blue),
                  const SizedBox(width: 10),
                  _buildStatCard("Students",
                      isLoading ? "..." : students.toString(), Colors.green),
                  const SizedBox(width: 10),
                  _buildStatCard("Staff", isLoading ? "..." : staff.toString(),
                      Colors.purple),
                ],
              ),
            ),

            // --- FILTERS & SEARCH ---
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                children: [
                  TextField(
                    controller: _searchCtrl,
                    decoration: InputDecoration(
                        hintText: "Search users...",
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: IconButton(
                          icon: const Icon(Icons.clear, color: Colors.grey),
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() => _searchQuery = "");
                          },
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                            vertical: 0, horizontal: 16),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                        filled: true,
                        fillColor: Colors.grey.withValues(alpha: 0.1)),
                    onChanged: (val) =>
                        setState(() => _searchQuery = val.trim().toLowerCase()),
                  ),
                  const SizedBox(height: 10),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _filterChip("All", total),
                        _filterChip("Student", students),
                        _filterChip("Staff", staff),
                        _filterChip("Admin", admins),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const Divider(),

            // --- LIST ---
            Expanded(
              child: isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : filteredDocs.isEmpty
                      ? Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.search_off,
                                size: 60, color: Colors.grey),
                            const SizedBox(height: 10),
                            Text("No users found matching '$_searchQuery'",
                                style: const TextStyle(color: Colors.grey)),
                          ],
                        )
                      : ListView.builder(
                          itemCount: filteredDocs.length,
                          itemBuilder: (ctx, i) {
                            final data =
                                filteredDocs[i].data() as Map<String, dynamic>;
                            final uid = filteredDocs[i].id;
                            final name = data['name'] ?? 'Unknown';
                            final email = data['email'] ?? 'No Email';
                            final role = data['role'] ?? 'student';

                            return Card(
                              elevation: 1,
                              margin: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 4),
                              child: ListTile(
                                leading: CircleAvatar(
                                  backgroundColor: _getRoleColor(role)
                                      .withValues(alpha: 0.2), // Lighter bg
                                  child: Icon(
                                    _getRoleIcon(role),
                                    color: _getRoleColor(role),
                                    size: 20,
                                  ),
                                ),
                                title: Text(name,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold)),
                                subtitle:
                                    Text("$email • ${role.toUpperCase()}"),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      tooltip: "Send Message",
                                      icon: const Icon(Icons.message,
                                          color: AppColors.navy),
                                      onPressed: () =>
                                          _showMessageDialog(uid, name),
                                    ),
                                    IconButton(
                                      tooltip: "Edit Role",
                                      icon: const Icon(Icons.edit,
                                          color: Colors.blueGrey),
                                      onPressed: () =>
                                          _editUserRole(ctx, uid, name, role),
                                    ),
                                    IconButton(
                                      tooltip: "Delete User",
                                      icon: const Icon(Icons.delete,
                                          color: Colors.red),
                                      onPressed: () =>
                                          _deleteUser(ctx, uid, name),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _showMessageDialog(String uid, String name) async {
    final titleC = TextEditingController();
    final bodyC = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text("Message $name"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleC,
              decoration: const InputDecoration(labelText: "Title"),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: bodyC,
              decoration: const InputDecoration(labelText: "Body"),
              maxLines: 3,
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text("Cancel")),
          ElevatedButton(
            onPressed: () async {
              if (titleC.text.isEmpty || bodyC.text.isEmpty) return;

              // 1. Get Token
              final doc = await FirebaseFirestore.instance
                  .collection('users')
                  .doc(uid)
                  .get();
              final token = doc.data()?['fcm_token'] as String?;

              // 2. Send Push (if token exists)
              if (token != null) {
                await NotificationSender.sendNotification(
                    token, titleC.text, bodyC.text);
              }

              // 3. Save History
              await NotificationSender.saveNotificationHistory(
                  uid, titleC.text, bodyC.text);

              if (ctx.mounted) Navigator.pop(ctx);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text("Message sent to $name! 📨")));
              }
            },
            child: const Text("Send"),
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard(String label, String count, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.3)),
          boxShadow: [
            BoxShadow(
                color: color.withValues(alpha: 0.1),
                blurRadius: 5,
                offset: const Offset(0, 2))
          ],
        ),
        child: Column(
          children: [
            Text(count,
                style: TextStyle(
                    fontSize: 20, fontWeight: FontWeight.bold, color: color)),
            Text(label,
                style: const TextStyle(fontSize: 10, color: Colors.grey)),
          ],
        ),
      ),
    );
  }

  Widget _filterChip(String label, int count) {
    final isSelected = _roleFilter == label;
    return Padding(
      padding: const EdgeInsets.only(right: 8.0),
      child: ChoiceChip(
        label: Text("$label ($count)"),
        selected: isSelected,
        onSelected: (val) => setState(() => _roleFilter = label),
        selectedColor: AppColors.navy,
        labelStyle: TextStyle(color: isSelected ? Colors.white : Colors.black),
      ),
    );
  }

  Color _getRoleColor(String role) {
    switch (role) {
      case 'admin':
        return Colors.red;
      case 'professor':
        return Colors.purple;
      case 'employee':
        return Colors.blue;
      case 'worker':
        return Colors.orange;
      default:
        return Colors.green;
    }
  }

  IconData _getRoleIcon(String role) {
    switch (role) {
      case 'admin':
        return Icons.security;
      case 'professor':
        return Icons.school;
      case 'employee':
        return Icons.badge;
      case 'worker':
        return Icons.cleaning_services;
      default:
        return Icons.person;
    }
  }

  void _editUserRole(
      BuildContext context, String uid, String name, String currentRole) {
    String selectedRole = currentRole;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text("Edit Role: $name"),
        content: StatefulBuilder(
          builder: (ctx, setDialogState) => DropdownButton<String>(
            value: selectedRole,
            isExpanded: true,
            items: const [
              DropdownMenuItem(value: 'student', child: Text("Student")),
              DropdownMenuItem(value: 'professor', child: Text("Professor")),
              DropdownMenuItem(value: 'employee', child: Text("Employee")),
              DropdownMenuItem(value: 'worker', child: Text("Worker")),
              DropdownMenuItem(value: 'admin', child: Text("Admin")),
            ],
            onChanged: (val) {
              if (val != null) setDialogState(() => selectedRole = val);
            },
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text("Cancel")),
          ElevatedButton(
            onPressed: () async {
              await FirebaseFirestore.instance
                  .collection('users')
                  .doc(uid)
                  .update({'role': selectedRole});
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text("Save"),
          )
        ],
      ),
    );
  }

  Future<void> _deleteUser(
      BuildContext context, String uid, String name) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text("Delete User: $name?"),
        content: const Text(
            "This will delete the user's data record from the database.\n(Note: This does not delete the Authentication account due to client restrictions)."),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text("Cancel")),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text("Delete", style: TextStyle(color: Colors.red))),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      await FirebaseFirestore.instance.collection('users').doc(uid).delete();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("User record deleted.")));
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text("Error: $e")));
      }
    }
  }
}

class _SystemToolsTab extends StatefulWidget {
  @override
  State<_SystemToolsTab> createState() => _SystemToolsTabState();
}

class _SystemToolsTabState extends State<_SystemToolsTab> {
  @override
  Widget build(BuildContext context) {
    return GridView.count(
      crossAxisCount: 2,
      padding: const EdgeInsets.all(16),
      mainAxisSpacing: 16,
      crossAxisSpacing: 16,
      childAspectRatio: 1.1,
      children: [
        _buildGridCard(
          icon: Icons.notifications_active,
          title: "Send Notification",
          subtitle: "To All Users",
          color: Colors.redAccent,
          onTap: _showSendBroadcastDialog,
        ),

        _buildGridCard(
          icon: Icons.directions_bus,
          title: "Shuttle",
          subtitle: "Manage Times",
          color: Colors.blue,
          onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) => const ShuttlePage(fromAdminPanel: true))),
        ),
        _buildGridCard(
          icon: Icons.event,
          title: "Events",
          subtitle: "Manage Events",
          color: Colors.purple,
          onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) => const EventsPage(role: 'admin'))),
        ),
        _buildGridCard(
          icon: Icons.hourglass_top,
          title: "Smart Queue",
          subtitle: "Manage Queues",
          color: Colors.teal,
          onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) => const QueueListPage(isAdmin: true))),
        ),
        _buildGridCard(
          icon: Icons.note_alt,
          title: "NoteHub",
          subtitle: "Manage Content",
          color: Colors.indigo,
          onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) => const NotesPage(fromAdminPanel: true))),
        ),

        _buildGridCard(
          icon: Icons.store,
          title: "Cafeteria",
          subtitle: "Manage Venues",
          color: Colors.pink,
          onTap: () => Navigator.push(context,
              MaterialPageRoute(builder: (_) => const CafeteriasPage())),
        ),
        _buildGridCard(
          icon: Icons.settings,
          title: "App Settings",
          subtitle: "General Config",
          color: Colors.grey,
          onTap: () => Navigator.push(
              context, MaterialPageRoute(builder: (_) => const SettingsPage())),
        ),
        // SEED TOOL
        _buildGridCard(
          icon: Icons.cloud_upload,
          title: "Seed Data",
          subtitle: "Populate DB",
          color: Colors.green,
          onTap: _seedData,
        ),
      ],
    );
  }

  Future<void> _seedData() async {
    bool confirm = await showDialog(
            context: context,
            builder: (ctx) => AlertDialog(
                    title: const Text("Seed Database?"),
                    content: const Text(
                        "This will add dummy data to Shuttles, Users, and Events if they are empty."),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(ctx, false),
                          child: const Text("Cancel")),
                      ElevatedButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          child: const Text("Seed")),
                    ])) ??
        false;

    if (!confirm) return;

    final batch = FirebaseFirestore.instance.batch();

    // 1. Shuttles
    final shuttles = [
      'shuttle_to_uni',
      'shuttle_to_metro',
      '41n_to_uni',
      '41n_to_metro'
    ];
    for (var id in shuttles) {
      final ref = FirebaseFirestore.instance.collection('shuttles').doc(id);
      final doc = await ref.get();
      if (!doc.exists) {
        batch.set(ref, {
          'times': [
            '08:00',
            '08:30',
            '09:00',
            '10:00',
            '12:00',
            '14:00',
            '16:00',
            '17:30'
          ],
          'is_public': id.contains('41n'),
          'destination': id.contains('to_uni')
              ? 'Nişantaşı Üniversitesi'
              : 'ITÜ Ayazağa Metro'
        });
      }
    }

    await batch.commit();
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text("Seeding Complete!")));
    }
  }

  Widget _buildGridCard(
      {required IconData icon,
      required String title,
      required String subtitle,
      required Color color,
      required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.grey.withValues(alpha: 0.1)),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 10,
                offset: const Offset(0, 4))
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircleAvatar(
              radius: 24,
              backgroundColor: color.withValues(alpha: 0.1),
              child: Icon(icon, color: color, size: 28),
            ),
            const SizedBox(height: 12),
            Text(title,
                style:
                    const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 4),
            Text(subtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, color: Colors.grey)),
          ],
        ),
      ),
    );
  }

  void _showSendBroadcastDialog() {
    final titleCtrl = TextEditingController();
    final contentCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Send Broadcast"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
                "This will send a push notification to ALL users and add it to the Announcements/Notifications list.",
                style: TextStyle(fontSize: 12, color: Colors.grey)),
            const SizedBox(height: 10),
            TextField(
              controller: titleCtrl,
              decoration: const InputDecoration(
                  labelText: "Title", border: OutlineInputBorder()),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: contentCtrl,
              maxLines: 3,
              decoration: const InputDecoration(
                  labelText: "Message", border: OutlineInputBorder()),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text("Cancel")),
          ElevatedButton(
            onPressed: () async {
              if (titleCtrl.text.trim().isEmpty ||
                  contentCtrl.text.trim().isEmpty) {
                return;
              }

              // 1. Add to Announcements (so it appears in Notifications Page for history)
              await FirebaseFirestore.instance.collection('announcements').add({
                'title': titleCtrl.text.trim(),
                'content': contentCtrl.text.trim(),
                'is_urgent': true, // Mark as urgent/high priority
                'timestamp': FieldValue.serverTimestamp(),
                'author': 'Admin Broadcast'
              });

              // 2. Queue Push Notification (Topic: announcements)
              await NotificationSender.sendTopicNotification('announcements',
                  titleCtrl.text.trim(), contentCtrl.text.trim());

              if (ctx.mounted) Navigator.pop(ctx);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                    content: Text("Broadcast Sent & Queued! 🚀")));
              }
            },
            child: const Text("Send"),
          )
        ],
      ),
    );
  }
}

class _SupportInboxTab extends StatefulWidget {
  @override
  State<_SupportInboxTab> createState() => _SupportInboxTabState();
}

class _SupportInboxTabState extends State<_SupportInboxTab> {
  String _filter = "All"; // All, Pending, Resolved
  String _searchQuery = "";
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // --- FILTERS & SEARCH ---
        Container(
          padding: const EdgeInsets.all(16),
          color: Colors.white,
          child: Column(
            children: [
              TextField(
                controller: _searchCtrl,
                decoration: InputDecoration(
                    hintText: "Search tickets...",
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.clear, color: Colors.grey),
                      onPressed: () {
                        _searchCtrl.clear();
                        setState(() => _searchQuery = "");
                      },
                    ),
                    contentPadding:
                        const EdgeInsets.symmetric(vertical: 0, horizontal: 16),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                    filled: true,
                    fillColor: Colors.grey.withValues(alpha: 0.1)),
                onChanged: (val) =>
                    setState(() => _searchQuery = val.trim().toLowerCase()),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  _filterChip("All"),
                  const SizedBox(width: 8),
                  _filterChip("Pending"),
                  const SizedBox(width: 8),
                  _filterChip("Resolved"),
                ],
              ),
            ],
          ),
        ),
        const Divider(height: 1),

        // --- LIST ---
        Expanded(
          child: StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('support_tickets')
                .orderBy('timestamp', descending: true)
                .snapshots(),
            builder: (ctx, snap) {
              if (snap.hasError) {
                return Center(child: Text("Error: ${snap.error}"));
              }
              if (snap.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }

              final docs = snap.data!.docs;

              // FILTERING LOGIC
              final filtered = docs.where((d) {
                final data = d.data() as Map<String, dynamic>;
                final subject =
                    (data['subject'] ?? "").toString().toLowerCase();
                final msg = (data['message'] ?? "").toString().toLowerCase();
                final status = (data['status'] ?? "Pending").toString();

                final matchesSearch = subject.contains(_searchQuery) ||
                    msg.contains(_searchQuery);

                bool matchesFilter = true;
                if (_filter == "Pending") matchesFilter = status != "Resolved";
                if (_filter == "Resolved") matchesFilter = status == "Resolved";

                return matchesSearch && matchesFilter;
              }).toList();

              if (filtered.isEmpty) {
                return Center(
                    child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.inbox_outlined,
                        size: 60, color: Colors.grey.shade300),
                    const SizedBox(height: 10),
                    Text("No tickets found",
                        style: TextStyle(color: Colors.grey.shade400)),
                  ],
                ));
              }

              return ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: filtered.length,
                itemBuilder: (ctx, i) {
                  final data = filtered[i].data() as Map<String, dynamic>;
                  final id = filtered[i].id;
                  final status = data['status'] ?? 'Pending';
                  final isResolved = status == 'Resolved';
                  final timestamp = (data['timestamp'] as Timestamp?)?.toDate();

                  return Card(
                    elevation: 2,
                    margin: const EdgeInsets.only(bottom: 12),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(
                            color: isResolved
                                ? Colors.green.withValues(alpha: 0.2)
                                : Colors.orange.withValues(alpha: 0.2))),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => _openTicketDialog(id, data),
                      child: Padding(
                        padding: const EdgeInsets.all(12.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                CircleAvatar(
                                  radius: 16,
                                  backgroundColor: isResolved
                                      ? Colors.green.shade100
                                      : Colors.orange.shade100,
                                  child: Icon(
                                      isResolved
                                          ? Icons.check
                                          : Icons.priority_high,
                                      size: 16,
                                      color: isResolved
                                          ? Colors.green
                                          : Colors.orange),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(data['subject'] ?? "No Subject",
                                      style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 16)),
                                ),
                                if (timestamp != null)
                                  Text(
                                    "${timestamp.month}/${timestamp.day} ${timestamp.hour}:${timestamp.minute.toString().padLeft(2, '0')}",
                                    style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.grey.shade500),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(data['message'] ?? "",
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: Colors.grey.shade700)),
                            if (data['reply'] != null) ...[
                              const SizedBox(height: 8),
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: AppColors.navy.withValues(alpha: 0.05),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(Icons.reply,
                                        size: 14, color: AppColors.navy),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text("You: ${data['reply']}",
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                              color: AppColors.navy,
                                              fontSize: 12,
                                              fontWeight: FontWeight.w500)),
                                    ),
                                  ],
                                ),
                              )
                            ]
                          ],
                        ),
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _filterChip(String label) {
    final isSelected = _filter == label;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (val) => setState(() => _filter = label),
      selectedColor: AppColors.navy,
      labelStyle: TextStyle(color: isSelected ? Colors.white : Colors.black),
      backgroundColor: Colors.grey.shade100,
    );
  }

  void _openTicketDialog(String docId, Map<String, dynamic> ticketData) {
    final replyC = TextEditingController(
        text: ticketData['reply'] ?? ""); // Pre-fill if exists
    final uid = ticketData['uid'];

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.support_agent, color: AppColors.navy),
            const SizedBox(width: 10),
            Expanded(child: Text(ticketData['subject'] ?? "Ticket")),
          ],
        ),
        content: SizedBox(
          width: double.maxFinite,
          child: FutureBuilder<DocumentSnapshot>(
            future:
                FirebaseFirestore.instance.collection('users').doc(uid).get(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const SizedBox(
                    height: 100,
                    child: Center(child: CircularProgressIndicator()));
              }

              final userData = snapshot.data?.data() as Map<String, dynamic>?;
              final userName = userData?['name'] ?? "Unknown User";
              final userEmail = userData?['email'] ?? "No Email";
              final userRole = userData?['role'] ?? "N/A";

              return SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // --- SENDER INFO ---
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.grey.shade200),
                          boxShadow: [
                            BoxShadow(
                                color: Colors.grey.withValues(alpha: 0.1),
                                blurRadius: 4,
                                offset: const Offset(0, 2))
                          ]),
                      child: Row(
                        children: [
                          CircleAvatar(
                            backgroundColor:
                                AppColors.navy.withValues(alpha: 0.1),
                            child: Text(userName[0].toUpperCase(),
                                style: const TextStyle(color: AppColors.navy)),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(userName,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold)),
                                Text(userEmail,
                                    style: TextStyle(
                                        color: Colors.grey.shade600,
                                        fontSize: 12)),
                                const SizedBox(height: 2),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                      color: Colors.grey.shade100,
                                      borderRadius: BorderRadius.circular(4)),
                                  child: Text(userRole.toUpperCase(),
                                      style: const TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold)),
                                )
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.email_outlined,
                                color: Colors.blue),
                            onPressed: () async {
                              final Uri emailLaunchUri = Uri(
                                scheme: 'mailto',
                                path: userEmail,
                                query:
                                    'subject=Re: ${ticketData['subject']}&body=\n\n--- Original Message ---\n${ticketData['message']}',
                              );
                              if (await canLaunchUrl(emailLaunchUri)) {
                                await launchUrl(emailLaunchUri);
                              }
                            },
                          )
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    // --- MESSAGE CONTENT ---
                    const Text("User Message",
                        style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                            color: Colors.grey)),
                    const SizedBox(height: 5),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                          color: Colors.grey.shade50,
                          borderRadius: const BorderRadius.only(
                              topRight: Radius.circular(16),
                              bottomLeft: Radius.circular(16),
                              bottomRight: Radius.circular(16)),
                          border: Border.all(color: Colors.grey.shade200)),
                      child: Text(ticketData['message'] ?? "",
                          style: const TextStyle(fontSize: 15, height: 1.4)),
                    ),

                    const SizedBox(height: 20),

                    // --- REPLY FIELD ---
                    const Text("Reply & Action",
                        style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                            color: Colors.grey)),
                    const SizedBox(height: 5),
                    TextField(
                      controller: replyC,
                      maxLines: 4,
                      decoration: const InputDecoration(
                          hintText: "Type a response here...",
                          border: OutlineInputBorder(),
                          filled: true,
                          fillColor: Colors.white),
                    )
                  ],
                ),
              );
            },
          ),
        ),
        actions: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              TextButton.icon(
                onPressed: () async {
                  final confirm = await showDialog<bool>(
                      context: context,
                      builder: (c) => AlertDialog(
                              title: const Text("Delete Ticket"),
                              content: const Text(
                                  "Are you sure? This cannot be undone."),
                              actions: [
                                TextButton(
                                    onPressed: () => Navigator.pop(c, false),
                                    child: const Text("Cancel")),
                                TextButton(
                                    onPressed: () => Navigator.pop(c, true),
                                    child: const Text("Delete",
                                        style: TextStyle(color: Colors.red))),
                              ]));

                  if (confirm == true) {
                    await FirebaseFirestore.instance
                        .collection('support_tickets')
                        .doc(docId)
                        .delete();
                    if (ctx.mounted) Navigator.pop(ctx);
                  }
                },
                icon: const Icon(Icons.delete_outline,
                    color: Colors.red, size: 20),
                label:
                    const Text("Delete", style: TextStyle(color: Colors.red)),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextButton(
                    onPressed: () async {
                      // Mark as Resolved without reply
                      await FirebaseFirestore.instance
                          .collection('support_tickets')
                          .doc(docId)
                          .update({'status': 'Resolved'});
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                    child: const Text("Resolve Only"),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: () async {
                      if (replyC.text.isEmpty) return;

                      // 1. Update Firestore
                      await FirebaseFirestore.instance
                          .collection('support_tickets')
                          .doc(docId)
                          .update({
                        'reply': replyC.text,
                        'status': 'Resolved', // Auto-resolve on reply
                        'replyTimestamp': FieldValue.serverTimestamp()
                      });

                      // 2. Notify User
                      try {
                        final userDoc = await FirebaseFirestore.instance
                            .collection('users')
                            .doc(uid)
                            .get();
                        final token = userDoc.data()?['fcm_token'];
                        if (token != null) {
                          await NotificationSender.sendNotification(
                              token,
                              "Support Reply: ${ticketData['subject']}",
                              replyC.text);
                        }
                      } catch (e) {
                        debugPrint("Failed to notify user: $e");
                      }

                      if (ctx.mounted) Navigator.pop(ctx);
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                                content:
                                    Text("Reply sent & Ticket Resolved! ✅")));
                      }
                    },
                    style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.navy,
                        foregroundColor: Colors.white),
                    child: const Text("Reply & Resolve"),
                  ),
                ],
              )
            ],
          )
        ],
      ),
    );
  }
}
