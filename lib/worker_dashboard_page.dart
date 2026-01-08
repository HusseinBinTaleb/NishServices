import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';

import 'main.dart'; // AppColors
import 'queue_page.dart';
import 'notes_page.dart';
import 'shuttle_page.dart';
import 'events_page.dart';
import 'ai_chat_page.dart';
import 'app_strings.dart'; // AppStrings

class WorkerDashboard extends StatefulWidget {
  const WorkerDashboard({super.key});

  @override
  State<WorkerDashboard> createState() => _WorkerDashboardState();
}

class _WorkerDashboardState extends State<WorkerDashboard> {
  late Stream<DocumentSnapshot> _userStream;

  @override
  void initState() {
    super.initState();
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      _userStream = FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .snapshots();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: StreamBuilder<DocumentSnapshot>(
        stream: _userStream,
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final userData = snapshot.data!.data() as Map<String, dynamic>?;
          final name = userData?['name'] ?? 'Staff Member';
          final photo = userData?['photoUrl'] ?? '';
          final department = userData?['department'] ?? 'General Staff';

          return SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader(context, name, photo, department, isDark),
                const SizedBox(height: 20),

                // Management Tools
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Text(AppStrings.tr('management_tools'),
                      style: GoogleFonts.poppins(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.grey)),
                ),
                const SizedBox(height: 10),
                _buildManagementTools(context, isDark),

                const SizedBox(height: 30),

                // General Services
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Text(AppStrings.tr('campus_services'),
                      style: GoogleFonts.poppins(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.grey)),
                ),
                const SizedBox(height: 15),
                _buildServicesGrid(context, isDark),

                const SizedBox(height: 100), // Bottom padding
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildHeader(BuildContext context, String name, String photoUrl,
      String department, bool isDark) {
    return Container(
      padding: const EdgeInsets.fromLTRB(25, 60, 25, 30),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? [AppColors.darkSurface, Colors.black]
              : [AppColors.navy, AppColors.blueAccent],
        ),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(30)),
        boxShadow: [
          BoxShadow(
            color:
                isDark ? Colors.black54 : AppColors.navy.withValues(alpha: 0.3),
            blurRadius: 15,
            offset: const Offset(0, 10),
          )
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2)),
            child: CircleAvatar(
              radius: 35,
              backgroundColor: Colors.white24,
              backgroundImage:
                  photoUrl.isNotEmpty ? NetworkImage(photoUrl) : null,
              child: photoUrl.isEmpty
                  ? Text(name.isNotEmpty ? name[0] : "S",
                      style: const TextStyle(
                          fontSize: 28,
                          color: Colors.white,
                          fontWeight: FontWeight.bold))
                  : null,
            ),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(AppStrings.tr('welcome_staff'),
                    style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.8),
                        fontSize: 14)),
                Text(name,
                    style: GoogleFonts.poppins(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(8)),
                  child: Text(department,
                      style:
                          const TextStyle(color: Colors.white, fontSize: 12)),
                )
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildManagementTools(BuildContext context, bool isDark) {
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      children: [
        // 1. Manage Queues
        _buildToolCard(
          context,
          isDark,
          title: AppStrings.tr('manage_queues'),
          subtitle: AppStrings.tr('call_tickets'),
          icon: Icons.campaign,
          color: AppColors.purple,
          onTap: () => Navigator.push(context,
              MaterialPageRoute(builder: (_) => const QueueControlPage())),
        ),
        const SizedBox(height: 15),

        // 2. Events (Replaces Post Announcement)
        _buildToolCard(
          context,
          isDark,
          title: AppStrings.tr('events'),
          subtitle: AppStrings.tr('manage_events'),
          icon: Icons.event,
          color: Colors.orange,
          onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) => const EventsPage(role: 'worker'))),
        ),
      ],
    );
  }

  Widget _buildServicesGrid(BuildContext context, bool isDark) {
    final services = [
      _GridItem(
          AppStrings.tr('shuttle'),
          Icons.directions_bus,
          AppColors.navy,
          () => Navigator.push(
              context, MaterialPageRoute(builder: (_) => const ShuttlePage()))),
      _GridItem(
          AppStrings.tr('notehub'),
          Icons.library_books,
          AppColors.navy,
          () => Navigator.push(
              context, MaterialPageRoute(builder: (_) => const NotesPage()))),
      _GridItem(
          AppStrings.tr('ai_help'),
          Icons.smart_toy,
          AppColors.navy,
          () => Navigator.push(
              context, MaterialPageRoute(builder: (_) => const AiChatPage()))),
    ];

    return GridView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: services.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 15,
        crossAxisSpacing: 15,
        childAspectRatio: 2.5,
      ),
      itemBuilder: (ctx, i) {
        final item = services[i];
        return InkWell(
          onTap: item.onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkSurface : Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                  color: isDark
                      ? Colors.white10
                      : AppColors.border.withValues(alpha: 0.5)),
            ),
            child: Row(
              children: [
                Icon(item.icon, color: item.color, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(item.title,
                      style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                          color: isDark ? Colors.white : AppColors.textDark)),
                )
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildToolCard(BuildContext context, bool isDark,
      {required String title,
      required String subtitle,
      required IconData icon,
      required Color color,
      required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkSurface : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
              color: isDark
                  ? Colors.white10
                  : AppColors.border.withValues(alpha: 0.6)),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 10,
                offset: const Offset(0, 4))
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12)),
              child: Icon(icon, color: color, size: 24),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: isDark ? Colors.white : AppColors.textDark)),
                  const SizedBox(height: 4),
                  Text(subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 12,
                          color: isDark ? Colors.grey : AppColors.textGrey)),
                ],
              ),
            ),
            Icon(Icons.arrow_forward_ios,
                size: 14, color: isDark ? Colors.grey : Colors.grey[300])
          ],
        ),
      ),
    );
  }
}

class _GridItem {
  final String title;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  _GridItem(this.title, this.icon, this.color, this.onTap);
}
