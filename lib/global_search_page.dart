import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import 'main.dart'; // For AppColors and Pages
import 'course_reviews_page.dart';
import 'mentors_page.dart';
import 'events_page.dart';
import 'notifications_page.dart';
import 'ai_chat_page.dart';
import 'profile_page.dart' as profile;
import 'shuttle_page.dart';
import 'queue_page.dart';
import 'notes_page.dart';

import 'settings_page.dart';

class GlobalSearchPage extends StatefulWidget {
  const GlobalSearchPage({super.key});

  @override
  State<GlobalSearchPage> createState() => _GlobalSearchPageState();
}

class _GlobalSearchPageState extends State<GlobalSearchPage> {
  String _query = "";
  final FocusNode _focusNode = FocusNode();

  // Define all searchable services
  late final List<Map<String, dynamic>> _allServices;

  @override
  void initState() {
    super.initState();
    // Auto-focus the search field
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focusNode.requestFocus();
    });

    _allServices = [
      {
        'title': 'Queue Management',
        'subtitle': 'Join queues remotely',
        'icon': Icons.confirmation_number,
        'page': const QueueListPage(isAdmin: false),
      },
      {
        'title': 'Shuttle Tracker',
        'subtitle': 'Track university buses',
        'icon': Icons.directions_bus,
        'page': const ShuttlePage(),
      },
      {
        'title': 'Mentors & Doctors',
        'subtitle': 'Find professors and seed data',
        'icon': Icons.people,
        'page': const MentorsPage(),
      },
      {
        'title': 'Course Reviews',
        'subtitle': 'Rate and review courses',
        'icon': Icons.star_half_rounded,
        'page': const CourseReviewsPage(),
      },
      {
        'title': 'Notehub',
        'subtitle': 'Share and find resources',
        'icon': Icons.library_books,
        'page': const NotesPage(),
      },
      {
        'title': 'Notifications',
        'subtitle': 'Latest updates and alerts',
        'icon': Icons.notifications_active,
        'page': const NotificationsPage(),
      },
      {
        'title': 'Contact Us',
        'subtitle': 'Get help and support',
        'icon': Icons.headset_mic,
        'page': const ContactPage(),
      },
      {
        'title': 'NishBot',
        'subtitle': 'Chat with NishBot',
        'icon': Icons.smart_toy,
        'page': const AiChatPage(),
      },
      {
        'title': 'Profile',
        'subtitle': 'Manage your account',
        'icon': Icons.person,
        'page':
            const profile.ProfilePage(), // Assuming ProfilePage is accessible
      },
      {
        'title': 'Settings',
        'subtitle': 'App preferences',
        'icon': Icons.settings,
        'page':
            const SettingsPage(), // Assuming SettingsPage is accessible here
      },
    ];
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back,
              color: isDark ? Colors.white : AppColors.navy),
          onPressed: () => Navigator.pop(context),
        ),
        title: TextField(
          focusNode: _focusNode,
          onChanged: (val) => setState(() => _query = val),
          style: TextStyle(color: isDark ? Colors.white : AppColors.textDark),
          decoration: InputDecoration(
            hintText: "Search services, queues, events...",
            hintStyle: TextStyle(color: isDark ? Colors.white54 : Colors.grey),
            border: InputBorder.none,
          ),
        ),
      ),
      body: _buildBody(isDark),
    );
  }

  Widget _buildBody(bool isDark) {
    // 1. Filter filtered static services
    final staticResults = _allServices.where((s) {
      final t = s['title'].toString().toLowerCase();
      final sub = s['subtitle'].toString().toLowerCase();
      final q = _query.toLowerCase();
      return t.contains(q) || sub.contains(q);
    }).toList();

    // 2. If query is empty, just show static services
    if (_query.trim().isEmpty) {
      return ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: staticResults.length,
        itemBuilder: (context, index) =>
            _buildResultItem(staticResults[index], isDark),
      );
    }

    // 3. If query exists, search Backend (Queues, Events, Mentors, Courses)
    return FutureBuilder(
      future: Future.wait([
        FirebaseFirestore.instance.collection('queues').get(),
        FirebaseFirestore.instance.collection('events').get(),
        FirebaseFirestore.instance.collection('mentors').get(),
        FirebaseFirestore.instance.collection('courses').get(),
        // Also need user role for CourseDetailsPage
        FirebaseFirestore.instance
            .collection('users')
            .doc(FirebaseAuth.instance.currentUser?.uid)
            .get(),
      ]),
      builder: (context, AsyncSnapshot<List<dynamic>> snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final queues = (snapshot.data![0] as QuerySnapshot).docs;
        final events = (snapshot.data![1] as QuerySnapshot).docs;
        final mentors = (snapshot.data![2] as QuerySnapshot).docs;
        final courses = (snapshot.data![3] as QuerySnapshot).docs;
        final userDoc = snapshot.data![4] as DocumentSnapshot;

        final role =
            userDoc.exists ? (userDoc.data() as Map)['role'] : 'student';
        final isStudent = role != 'professor';

        final q = _query.toLowerCase();

        // Process Queues
        final queueResults = queues.where((doc) {
          final data = doc.data() as Map<String, dynamic>;
          final name = (data['name'] ?? '').toString().toLowerCase();
          return name.contains(q);
        }).map((doc) {
          final data = doc.data() as Map<String, dynamic>;
          return {
            'title': data['name'],
            'subtitle': 'Queue • ${data['status'] ?? 'Active'}',
            'icon': Icons.confirmation_number_outlined,
            'page': const QueueListPage(isAdmin: false)
          };
        });

        // Process Events
        final eventResults = events.where((doc) {
          final data = doc.data() as Map<String, dynamic>;
          final title = (data['title'] ?? '').toString().toLowerCase();
          return title.contains(q);
        }).map((doc) {
          final data = doc.data() as Map<String, dynamic>;
          return {
            'title': data['title'],
            'subtitle': 'Event • ${data['date'] ?? ''}',
            'icon': Icons.event_outlined,
            'page': const EventsPage(role: 'student') // Safe default
          };
        });

        // Process Mentors
        final mentorResults = mentors.where((doc) {
          final data = doc.data() as Map<String, dynamic>;
          final name = (data['name'] ?? '').toString().toLowerCase();
          final dept = (data['dept'] ?? '').toString().toLowerCase();
          return name.contains(q) || dept.contains(q);
        }).map((doc) {
          final data = doc.data() as Map<String, dynamic>;
          return {
            'title': data['name'],
            'subtitle': 'Mentor • ${data['dept'] ?? ''}',
            'icon': Icons.school,
            'page': MentorDetailsPage(mentor: data)
          };
        });

        // Process Courses
        final courseResults = courses.where((doc) {
          final data = doc.data() as Map<String, dynamic>;
          final code = (data['code'] ?? '').toString().toLowerCase();
          final name = (data['name'] ?? '').toString().toLowerCase();
          return code.contains(q) || name.contains(q);
        }).map((doc) {
          final data = doc.data() as Map<String, dynamic>;
          return {
            'title': "${data['code']} - ${data['name']}",
            'subtitle': 'Course • ${data['department'] ?? ''}',
            'icon': Icons.class_outlined,
            'page': CourseDetailsPage(
                courseId: doc.id, courseData: data, isStudent: isStudent)
          };
        });

        // Combined list
        final combined = [
          ...staticResults,
          ...queueResults,
          ...eventResults,
          ...mentorResults,
          ...courseResults
        ];

        if (combined.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.search_off,
                    size: 64, color: Colors.grey.withValues(alpha: 0.5)),
                const SizedBox(height: 16),
                Text("No results found for '$_query'",
                    style:
                        TextStyle(color: Colors.grey.withValues(alpha: 0.8))),
              ],
            ),
          );
        }

        return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: combined.length,
            itemBuilder: (context, index) =>
                _buildResultItem(combined[index], isDark));
      },
    );
  }

  Widget _buildResultItem(Map<String, dynamic> item, bool isDark) {
    return Card(
      color: isDark ? AppColors.darkSurface : Colors.white,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      elevation: 2,
      child: ListTile(
        leading: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: AppColors.navy.withValues(alpha: 0.1),
            shape: BoxShape.circle,
          ),
          child: Icon(item['icon'] as IconData, color: AppColors.navy),
        ),
        title: Text(
          item['title'] as String,
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.w600,
            color: isDark ? Colors.white : AppColors.textDark,
          ),
        ),
        subtitle: Text(
          item['subtitle'] as String,
          style: TextStyle(color: isDark ? Colors.white60 : Colors.grey),
        ),
        trailing:
            const Icon(Icons.arrow_forward_ios, size: 14, color: Colors.grey),
        onTap: () {
          // If page is Widget, push it.
          // For events, we might need special handling if we want to pass role.
          // But 'item['page']' already has it if static.
          // For dynamic, we defined it above.
          if (item['page'] is Widget) {
            Navigator.push(context,
                MaterialPageRoute(builder: (_) => item['page'] as Widget));
          }
        },
      ),
    );
  }
}
