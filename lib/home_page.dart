// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:showcaseview/showcaseview.dart';
import 'services/tutorial_service.dart';
import 'widgets/nish_showcase.dart';

import 'profile_page.dart';
import 'cafeteria_manager_dashboard.dart';
import 'main.dart'; // For AppColors, ContactPage
import 'shuttle_page.dart';
import 'notes_page.dart';
import 'queue_page.dart';
import 'course_reviews_page.dart';
import 'mentors_page.dart';
import 'notifications_page.dart';
import 'global_search_page.dart';
import 'ai_chat_page.dart';
import 'events_page.dart';
import 'dining_menu_page.dart';

import 'app_strings.dart'; // Localization

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late Stream<DocumentSnapshot> _userStream;

  // Showcase Keys
  final GlobalKey _profileKey = GlobalKey();
  final GlobalKey _searchKey = GlobalKey();
  final GlobalKey _stripKey = GlobalKey();
  final GlobalKey _gridKey = GlobalKey();
  final GlobalKey _botKey = GlobalKey();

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

    // Trigger Tutorial if first time
    WidgetsBinding.instance
        .addPostFrameCallback((_) => _checkTutorial(context));
  }

  Future<void> _checkTutorial(BuildContext context) async {
    const key = 'home_tutorial';
    if (await TutorialService().shouldShow(key) && context.mounted) {
      ShowcaseView.get().startShowCase([
        _profileKey,
        _searchKey,
        _stripKey,
        _gridKey,
        _botKey,
      ]);
      await TutorialService().markShown(key);
    }
  }

  @override
  Widget build(BuildContext context) {
    return _buildScaffold(context);
  }

  Widget _buildScaffold(BuildContext context) {
    if (FirebaseAuth.instance.currentUser == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: Stack(
        children: [
          StreamBuilder<DocumentSnapshot>(
            stream: _userStream,
            builder: (context, snapshot) {
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }

              final userData = snapshot.data!.data() as Map<String, dynamic>?;
              final name = userData?['name'] ?? 'User';
              final role = userData?['role'] ?? 'student';
              final photo = userData?['photoUrl'] ?? '';

              return SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _HomeHeader(
                        name: name,
                        photoUrl: photo,
                        isDark: isDark,
                        profileKey: _profileKey,
                        searchKey: _searchKey,
                        role: role),
                    const SizedBox(height: 10),

                    // NEW: Auto Scrolling Service Strip
                    _buildProShowcase(
                        key: _stripKey,
                        title: 'Quick Glance',
                        description:
                            'See all available services scrolling here.',
                        child: _AutoScrollingServiceStrip(
                            role: role, isDark: isDark)),

                    const SizedBox(height: 20),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Text(AppStrings.tr('all_services'),
                          style: GoogleFonts.poppins(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: isDark ? Colors.white : AppColors.navy)),
                    ),
                    const SizedBox(height: 15),

                    _buildProShowcase(
                        key: _gridKey,
                        title: 'Services',
                        description: 'Tap any card to open the service.',
                        child: _ServicesGrid(role: role)),

                    const SizedBox(height: 100), // Extra space for bot
                  ],
                ),
              );
            },
          ),
          _DraggableBot(showcaseKey: _botKey),
        ],
      ),
    );
  }
}

class _DraggableBot extends StatefulWidget {
  final GlobalKey showcaseKey;
  const _DraggableBot({required this.showcaseKey});

  @override
  State<_DraggableBot> createState() => _DraggableBotState();
}

class _DraggableBotState extends State<_DraggableBot>
    with SingleTickerProviderStateMixin {
  Offset position = const Offset(20, 100); // Default start pos
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true); // Breathing effect
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Initial position if not set (bottom right area)
    if (position == const Offset(20, 100)) {
      final size = MediaQuery.of(context).size;
      position = Offset(size.width - 80, size.height - 150);
    }

    return Positioned(
      left: position.dx,
      top: position.dy,
      child: GestureDetector(
        onPanUpdate: (details) {
          setState(() {
            final size = MediaQuery.of(context).size;
            // Clamp to keep onscreen
            double newX = (position.dx + details.delta.dx)
                .clamp(0.0, size.width - 70); // 70 is approx width
            double newY =
                (position.dy + details.delta.dy).clamp(0.0, size.height - 100);
            position = Offset(newX, newY);
          });
        },
        onTap: () {
          Navigator.push(
              context, MaterialPageRoute(builder: (_) => const AiChatPage()));
        },
        child: _buildProShowcase(
            key: widget.showcaseKey,
            title: 'NishBot AI',
            description: 'Tap to chat with your AI assistant!',
            shapeBorder: const CircleBorder(),
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, child) {
                return Transform.scale(
                  scale: 1.0 + (_controller.value * 0.1), // Pulp 1.0 to 1.1
                  child: child,
                );
              },
              child: Container(
                width: 65,
                height: 65,
                decoration: BoxDecoration(
                  color: AppColors.navy,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.navy.withValues(alpha: 0.4),
                      blurRadius: 15,
                      spreadRadius: 2,
                      offset: const Offset(0, 5),
                    )
                  ],
                  border: Border.all(color: Colors.white, width: 2),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    const Icon(Icons.smart_toy, color: Colors.white, size: 32),
                    Positioned(
                      bottom: 12,
                      right: 12,
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: Colors.greenAccent,
                          shape: BoxShape.circle,
                        ),
                      ),
                    )
                  ],
                ),
              ),
            )),
      ),
    );
  }
}

class _HomeHeader extends StatelessWidget {
  final String name;
  final String photoUrl;
  final bool isDark;
  final GlobalKey profileKey;
  final GlobalKey searchKey;
  final String role;

  const _HomeHeader({
    required this.name,
    required this.photoUrl,
    required this.isDark,
    required this.profileKey,
    required this.searchKey,
    required this.role,
  });

  @override
  Widget build(BuildContext context) {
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
      child: Column(
        children: [
          Center(
            child: Image.asset('assets/header_logo.png', height: 60),
          ),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(AppStrings.tr('welcome_back'),
                        style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.8),
                            fontSize: 14)),
                    const SizedBox(height: 5),
                    Text(name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.bold)),
                  ],
                ),
              ),
              Row(
                children: [
                  if (role == 'cafeteria_manager')
                    Padding(
                      padding: const EdgeInsets.only(right: 12.0),
                      child: GestureDetector(
                        onTap: () {
                          Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) =>
                                      const CafeteriaManagerDashboard()));
                        },
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.2),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.dashboard_customize,
                              color: Colors.white, size: 24),
                        ),
                      ),
                    ),
                  _buildProShowcase(
                    key: profileKey,
                    title: 'Profile',
                    description: 'Tap here to manage your account & photo.',
                    child: GestureDetector(
                      onTap: () {
                        Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => const ProfilePage()));
                      },
                      child: CircleAvatar(
                        radius: 25,
                        backgroundColor: Colors.white.withValues(alpha: 0.2),
                        backgroundImage: photoUrl.isNotEmpty
                            ? CachedNetworkImageProvider(photoUrl)
                            : null,
                        child: photoUrl.isEmpty
                            ? Text(name.isNotEmpty ? name[0] : "U",
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold))
                            : null,
                      ),
                    ),
                  ),
                ],
              )
            ],
          ),
          const SizedBox(height: 25),
          // Moving Slogan
          const _ScrollingSlogan(),
          const SizedBox(height: 10),
          _buildProShowcase(
            key: searchKey,
            title: 'Global Search',
            description: 'Find events, queues, or anything instantly.',
            child: GestureDetector(
              onTap: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const GlobalSearchPage())),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.search, color: Colors.white70),
                    const SizedBox(width: 10),
                    Text(AppStrings.tr('search_placeholder'),
                        style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.7)))
                  ],
                ),
              ),
            ),
          )
        ],
      ),
    );
  }
}

class _AutoScrollingServiceStrip extends StatefulWidget {
  final String role;
  final bool isDark;
  const _AutoScrollingServiceStrip({required this.role, required this.isDark});

  @override
  State<_AutoScrollingServiceStrip> createState() =>
      _AutoScrollingServiceStripState();
}

class _AutoScrollingServiceStripState
    extends State<_AutoScrollingServiceStrip> {
  final ScrollController _scrollController = ScrollController();
  List<_GridItem> _items = [];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _items = _getAllServices(context, widget.role);
    // Remove NishBot (AI Chat) from the Quick Glance Strip
    _items.removeWhere((item) => item.icon == Icons.smart_toy);
    // Initial kick if not started
    if (!_scrollController.hasClients) {
      Future.delayed(const Duration(milliseconds: 500), _startAutoScroll);
    }
  }

  void _startAutoScroll() async {
    if (!mounted) return;

    if (!_scrollController.hasClients) {
      await Future.delayed(const Duration(seconds: 1));
      if (mounted) _startAutoScroll();
      return;
    }

    try {
      final maxScroll = _scrollController.position.maxScrollExtent;
      if (maxScroll <= 0) {
        await Future.delayed(const Duration(seconds: 2));
        if (mounted) _startAutoScroll();
        return;
      }

      // If we are at the end, jump to start
      if (_scrollController.offset >= maxScroll) {
        _scrollController.jumpTo(0);
      }

      final distance = maxScroll - _scrollController.offset;
      // Adjust speed here: lower multiplier = faster
      final durationMs = (distance * 30).round();
      final safeDuration = durationMs < 500 ? 500 : durationMs;

      await _scrollController.animateTo(maxScroll,
          duration: Duration(milliseconds: safeDuration), curve: Curves.linear);

      if (mounted && _scrollController.hasClients) {
        _scrollController.jumpTo(0);
        _startAutoScroll();
      }
    } catch (e) {
      await Future.delayed(const Duration(seconds: 1));
      if (mounted) _startAutoScroll();
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_items.isEmpty) return const SizedBox.shrink();

    return SizedBox(
      height: 85,
      child: ListView.builder(
        controller: _scrollController,
        scrollDirection: Axis.horizontal,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: _items.length * 100, // Infinite loop illusion
        itemBuilder: (context, index) {
          final item = _items[index % _items.length];
          return GestureDetector(
            onTap: item.onTap,
            child: Container(
              margin: const EdgeInsets.symmetric(
                  horizontal: 12), // Increased spacing
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 52, // Slightly larger
                    height: 52,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: widget.isDark
                          ? LinearGradient(
                              colors: [
                                Colors.white.withValues(alpha: 0.15),
                                Colors.white.withValues(alpha: 0.05)
                              ],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            )
                          : LinearGradient(
                              colors: [
                                Colors.white,
                                Colors.blue.shade50.withValues(alpha: 0.5)
                              ],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                      boxShadow: [
                        BoxShadow(
                          color: widget.isDark
                              ? Colors.black26
                              : Colors.blue.withValues(alpha: 0.1),
                          blurRadius: 8,
                          offset: const Offset(0, 4),
                        )
                      ],
                      border: Border.all(
                        color: widget.isDark
                            ? Colors.white.withValues(alpha: 0.1)
                            : Colors.white,
                        width: 1.5,
                      ),
                    ),
                    child: Center(
                      child: Icon(
                        item.icon,
                        size: 24,
                        color: widget.isDark
                            ? Colors.white
                            : AppColors.navy.withValues(alpha: 0.8),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: 75,
                    child: Text(
                      item.title,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                          color: widget.isDark
                              ? Colors.white70
                              : AppColors.navy.withValues(alpha: 0.8),
                          fontWeight: FontWeight.w500,
                          fontSize: 11), // Slightly larger text
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

// Helper to generate the list (used by both Strip and Grid)
class _ScrollingSlogan extends StatefulWidget {
  const _ScrollingSlogan();

  @override
  State<_ScrollingSlogan> createState() => _ScrollingSloganState();
}

class _ScrollingSloganState extends State<_ScrollingSlogan> {
  final ScrollController _scrollController = ScrollController();
  static const String _slogan =
      "NishServices.. Your digital gateway to everything on campus";

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _startAutoScroll());
  }

  void _startAutoScroll() async {
    if (!mounted) return;
    try {
      if (_scrollController.hasClients) {
        final maxScroll = _scrollController.position.maxScrollExtent;
        if (maxScroll > 0) {
          if (_scrollController.offset >= maxScroll) {
            _scrollController.jumpTo(0);
          }
          final distance = maxScroll - _scrollController.offset;
          await _scrollController.animateTo(maxScroll,
              duration: Duration(milliseconds: (distance * 20).round()),
              curve: Curves.linear);
          if (mounted) {
            _scrollController.jumpTo(0);
            _startAutoScroll();
          }
        }
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 45, // Increased height
      margin: const EdgeInsets.symmetric(horizontal: 20),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.2),
          width: 0.5,
        ),
      ),
      child: ListView.builder(
        controller: _scrollController,
        scrollDirection: Axis.horizontal,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: 1000,
        itemBuilder: (context, index) {
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 30),
            alignment: Alignment.center,
            child: Text(
              _slogan,
              style: GoogleFonts.poppins(
                color: Colors.white.withValues(alpha: 0.95),
                fontSize:
                    14, // Slightly larger font for better fit? User just said widen strip. I'll keep 12 or maybe 13. Let's stick to 12 but maybe centered better.
                fontWeight: FontWeight.w500,
                letterSpacing: 0.5,
              ),
            ),
          );
        },
      ),
    );
  }
}

List<_GridItem> _getAllServices(BuildContext context, String role) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final iconColor = isDark ? Colors.white : AppColors.navy;

  // RESTRICTED VIEW FOR CAFETERIA MANAGERS
  if (role == 'cafeteria_manager') {
    return [
      // 1. Manager Dashboard (His specific restaurant)
      _GridItem(
          "My Dashboard",
          Icons.dashboard_customize,
          iconColor,
          () => Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) => const CafeteriaManagerDashboard()))),

      // 2. Shuttle (Bus Option)
      _GridItem(
          AppStrings.tr('shuttle'),
          Icons.directions_bus,
          iconColor,
          () => Navigator.push(
              context, MaterialPageRoute(builder: (_) => const ShuttlePage()))),
    ];
  }

  return [
    // 1. Queue (First as requested)
    _GridItem(
        AppStrings.tr('queue'),
        Icons.confirmation_number,
        iconColor,
        () => Navigator.push(
            context,
            MaterialPageRoute(
                builder: (_) => const QueueListPage(isAdmin: false)))),

    // 2. NoteHub (Second as requested)
    _GridItem(
        AppStrings.tr('notehub'),
        Icons.library_books,
        iconColor,
        () => Navigator.push(
            context, MaterialPageRoute(builder: (_) => const NotesPage()))),

    // 3. Shuttle
    _GridItem(
        AppStrings.tr('shuttle'),
        Icons.directions_bus,
        iconColor,
        () => Navigator.push(
            context, MaterialPageRoute(builder: (_) => const ShuttlePage()))),

    // 4. Mentors
    _GridItem(
        AppStrings.tr('mentors'),
        Icons.people,
        iconColor,
        () => Navigator.push(
            context, MaterialPageRoute(builder: (_) => const MentorsPage()))),

    // 5. AI Chat
    _GridItem(
        AppStrings.tr('ai_help'),
        Icons.smart_toy,
        iconColor,
        () => Navigator.push(
            context, MaterialPageRoute(builder: (_) => const AiChatPage()))),

    // 7. Cafeteria
    _GridItem(
        AppStrings.tr('cafeteria'),
        Icons.store, // Changed from restaurant to store/fastfood
        iconColor,
        () => Navigator.push(context,
            MaterialPageRoute(builder: (_) => const CafeteriasPage()))),

    // 7. Announcements
    _GridItem(AppStrings.tr('announcements'), Icons.campaign_rounded, iconColor,
        () async {
      final uri = Uri.parse("https://www.nisantasi.edu.tr/duyurular");
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    }),

    // 8. Events
    _GridItem(
        AppStrings.tr('campus_events'),
        Icons.event,
        iconColor,
        () => Navigator.push(context,
            MaterialPageRoute(builder: (_) => EventsPage(role: role)))),

    // 9. Course Reviews
    _GridItem(
        AppStrings.tr('course_reviews'),
        Icons.star_half_rounded,
        iconColor,
        () => Navigator.push(context,
            MaterialPageRoute(builder: (_) => const CourseReviewsPage()))),

    // 10. OBIS
    _GridItem(AppStrings.tr('obis'), Icons.school_rounded, iconColor,
        () => launchUrl(Uri.parse('https://obis.nisantasi.edu.tr/'))),

    // 11. Virtual Campus
    _GridItem(
        AppStrings.tr('virtual_campus'),
        Icons.laptop_chromebook,
        iconColor,
        () =>
            launchUrl(Uri.parse('https://sanalkampus.nisantasi.edu.tr/almsp'))),

    // 12. Contact
    _GridItem(
        AppStrings.tr('contact_us'),
        Icons.headset_mic,
        iconColor,
        () => Navigator.push(
            context, MaterialPageRoute(builder: (_) => const ContactPage()))),

    // 13. Notifications
    _GridItem(
        AppStrings.tr('notifications'),
        Icons.notifications_active,
        iconColor,
        () => Navigator.push(context,
            MaterialPageRoute(builder: (_) => const NotificationsPage()))),
  ];
}

class _ServicesGrid extends StatelessWidget {
  final String role;
  const _ServicesGrid({required this.role});

  @override
  Widget build(BuildContext context) {
    // Merged items
    final services = _getAllServices(context, role);

    return GridView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: services.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 15,
        crossAxisSpacing: 15,
        childAspectRatio: 1.3,
      ),
      itemBuilder: (ctx, i) {
        final item = services[i];
        final isDark = Theme.of(ctx).brightness == Brightness.dark;

        return InkWell(
          onTap: item.onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkSurface : Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 10,
                    offset: const Offset(0, 4))
              ],
              border:
                  Border.all(color: AppColors.border.withValues(alpha: 0.5)),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: item.color.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(item.icon, color: item.color, size: 28),
                ),
                const SizedBox(height: 10),
                Text(item.title,
                    style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: isDark ? Colors.white : AppColors.textDark))
              ],
            ),
          ),
        );
      },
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

// Helper for Professional Showcase Style
Widget _buildProShowcase({
  required GlobalKey key,
  required String title,
  required String description,
  required Widget child,
  ShapeBorder? shapeBorder,
}) {
  return NishShowcase(
    globalKey: key,
    title: title,
    description: description,
    shapeBorder: shapeBorder,
    child: child,
  );
}
