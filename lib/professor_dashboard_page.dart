import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import 'main.dart'; // AppColors
import 'notes_page.dart';
import 'course_reviews_page.dart';
import 'shuttle_page.dart';
import 'queue_page.dart';
import 'ai_chat_page.dart';
import 'events_page.dart';
import 'app_strings.dart'; // AppStrings

class ProfessorDashboard extends StatefulWidget {
  const ProfessorDashboard({super.key});

  @override
  State<ProfessorDashboard> createState() => _ProfessorDashboardState();
}

class _ProfessorDashboardState extends State<ProfessorDashboard> {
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
          final name = userData?['name'] ?? 'Professor';
          final photo = userData?['photoUrl'] ?? '';
          final department = userData?['department'] ?? 'Faculty';
          final officeHours = userData?['office_hours'] ?? 'Not set';

          return SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader(context, name, photo, department, isDark),
                const SizedBox(height: 20),

                // Academic Tools Section
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Text(AppStrings.tr('academic_tools'),
                      style: GoogleFonts.poppins(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.grey)),
                ),
                const SizedBox(height: 10),
                _buildAcademicTools(context, isDark, officeHours),

                const SizedBox(height: 30),

                // Campus Services Section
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
                  ? Text(name.isNotEmpty ? name[0] : "P",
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
                Text(AppStrings.tr('welcome_professor'),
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

  Widget _buildAcademicTools(
      BuildContext context, bool isDark, String officeHours) {
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      children: [
        // 1. Manage Notes
        _buildToolCard(
          context,
          isDark,
          title: AppStrings.tr('my_lecture_notes'),
          subtitle: AppStrings.tr('upload_manage_materials'),
          icon: Icons.upload_file,
          color: AppColors.purple,
          onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                  // Open NotesPage directly on "My Uploads" tab
                  builder: (_) => const NotesPage(initialTabIndex: 1))),
        ),
        const SizedBox(height: 15),

        // 2. Course Reviews
        _buildToolCard(
          context,
          isDark,
          title: AppStrings.tr('course_reviews'),
          subtitle: AppStrings.tr('see_student_feedback'),
          icon: Icons.rate_review,
          color: Colors.orange,
          onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) => CourseReviewsPage(
                      filterByProfessorUid:
                          FirebaseAuth.instance.currentUser?.uid))),
        ),
        const SizedBox(height: 15),

        // 3. Office Hours
        _buildToolCard(
          context,
          isDark,
          title: AppStrings.tr('my_office_hours'),
          subtitle: officeHours,
          icon: Icons.access_time,
          color: Colors.blue,
          onTap: () => _showEditOfficeHoursDialog(context, officeHours),
        ),
      ],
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

  Widget _buildServicesGrid(BuildContext context, bool isDark) {
    final services = [
      _GridItem(
          AppStrings.tr('shuttle'),
          Icons.directions_bus,
          AppColors.navy,
          () => Navigator.push(
              context, MaterialPageRoute(builder: (_) => const ShuttlePage()))),
      _GridItem(
          AppStrings.tr('events'),
          Icons.event,
          AppColors.navy,
          () => Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) => const EventsPage(role: 'professor')))),
      _GridItem(
          AppStrings.tr('queue'),
          Icons.confirmation_number,
          AppColors.navy,
          () => Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) => const QueueListPage(isAdmin: false)))),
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
        childAspectRatio: 2.5, // Wider cards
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

  void _showEditOfficeHoursDialog(BuildContext context, String current) {
    final ctrl = TextEditingController(text: current);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Update Office Hours"),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(
              labelText: "Office Hours", hintText: "e.g. Mon 10-12, Wed 14-16"),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text("Cancel")),
          ElevatedButton(
              onPressed: () async {
                if (ctrl.text.isEmpty) return;
                try {
                  final uid = FirebaseAuth.instance.currentUser?.uid;
                  if (uid != null) {
                    await FirebaseFirestore.instance
                        .collection('users')
                        .doc(uid)
                        .update({'office_hours': ctrl.text.trim()});
                  }
                  if (ctx.mounted) Navigator.pop(ctx);
                } catch (e) {
                  // error
                }
              },
              child: const Text("Save"))
        ],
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
