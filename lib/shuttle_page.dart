import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'notification_sender.dart'; // For Notifications
import 'main.dart'; // For AppColors
import 'app_strings.dart';
import 'package:showcaseview/showcaseview.dart';
import 'services/tutorial_service.dart';
import 'widgets/nish_showcase.dart';

class ShuttlePage extends StatefulWidget {
  final bool fromAdminPanel;
  const ShuttlePage({super.key, this.fromAdminPanel = false});
  @override
  State<ShuttlePage> createState() => _ShuttlePageState();
}

class _ShuttlePageState extends State<ShuttlePage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  Timer? _timer;
  bool _isAdmin = false;

  final List<String> _docIds = [
    'shuttle_to_uni',
    'shuttle_to_metro',
    '41n_to_uni',
    '41n_to_uni',
    '41n_to_metro'
  ];

  final GlobalKey _tabKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _tabController.addListener(() => setState(() {})); // Rebuild for FAB
    _isAdmin = widget.fromAdminPanel;
    if (!_isAdmin) _checkRole();
    // Refresh UI every 30s to update "time remaining"
    _timer = Timer.periodic(const Duration(seconds: 30), (timer) {});
    WidgetsBinding.instance.addPostFrameCallback((_) => _initShowcase());
  }

  Future<void> _initShowcase() async {
    const key = 'shuttle_tutorial';
    if (await TutorialService().shouldShow(key) && mounted) {
      ShowcaseView.get().startShowCase([_tabKey]);
      await TutorialService().markShown(key);
    }
  }

  Future<void> _checkRole() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();
      if (doc.exists && mounted) {
        setState(() {
          _isAdmin = doc.data()?['role'] == 'admin';
        });
      }
    }
  }

  Future<void> _addTime() async {
    final timeCtrl = TextEditingController();
    final docId = _docIds[_tabController.index];

    await showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
              title: const Text("Add Departure Time"),
              content: TextField(
                controller: timeCtrl,
                decoration: const InputDecoration(
                    hintText: "HH:MM (e.g. 08:30)",
                    border: OutlineInputBorder()),
                keyboardType: TextInputType.datetime,
              ),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text("Cancel")),
                ElevatedButton(
                    onPressed: () async {
                      final t = timeCtrl.text.trim();
                      if (RegExp(r'^\d{2}:\d{2}$').hasMatch(t)) {
                        await FirebaseFirestore.instance
                            .collection('shuttles')
                            .doc(docId)
                            .update({
                          'times': FieldValue.arrayUnion([t])
                        });

                        // NOTIFY
                        NotificationSender.sendTopicNotification(
                            'shuttle',
                            "Shuttle Update",
                            "New departure time added: $t for ${_tabController.index == 0 ? 'To Campus' : (_tabController.index == 1 ? 'To Metro' : (_tabController.index == 2 ? '41N To Uni' : '41N To Metro'))}");

                        if (ctx.mounted) Navigator.pop(ctx);
                      } else {
                        ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(
                            content: Text("Invalid format. Use HH:MM")));
                      }
                    },
                    child: const Text("Add"))
              ],
            ));
  }

  Future<void> _deleteTime(String docId, String time) async {
    final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
              title: const Text("Delete Time"),
              content: Text("Remove $time from schedule?"),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(ctx, false),
                    child: const Text("Cancel")),
                TextButton(
                    onPressed: () => Navigator.pop(ctx, true),
                    child: const Text("Delete",
                        style: TextStyle(color: Colors.red))),
              ],
            ));

    if (confirm == true) {
      await FirebaseFirestore.instance
          .collection('shuttles')
          .doc(docId)
          .update({
        'times': FieldValue.arrayRemove([time])
      });
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _launchMap(bool toUni) async {
    String query = toUni
        ? "ITÜ Ayazağa Metro to Nişantaşı Üniversitesi"
        : "Nişantaşı Üniversitesi to ITÜ Ayazağa Metro";
    final Uri url = Uri.parse(
        "https://www.google.com/maps/dir/?api=1&destination=$query&travelmode=transit");

    if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
      final fallback = Uri.parse("https://www.google.com/maps/search/IETT+41N");
      await launchUrl(fallback, mode: LaunchMode.externalApplication);
    }
  }

  // Calculate next bus
  String getNextBus(List<dynamic> times) {
    if (times.isEmpty) return "No Data";
    // Sort times just in case
    List<String> sortedTimes = List<String>.from(times)..sort();

    final now = TimeOfDay.now();
    final nowMinutes = now.hour * 60 + now.minute;

    for (var t in sortedTimes) {
      final parts = t.split(':');
      if (parts.length != 2) continue;
      final timeMinutes = int.parse(parts[0]) * 60 + int.parse(parts[1]);
      if (timeMinutes > nowMinutes) {
        final diff = timeMinutes - nowMinutes;
        return "$t (in $diff mins)";
      }
    }
    return "No more buses today";
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(AppStrings.tr('shuttle')),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(60),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: NishShowcase(
              globalKey: _tabKey,
              title: 'Bus Schedules',
              description:
                  'Switch tabs to see schedules for Campus, Metro, or Ring buses.',
              child: Container(
                height: 50,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(25),
                  boxShadow: [
                    BoxShadow(
                        color: Colors.black.withValues(alpha: 0.05),
                        blurRadius: 10,
                        offset: const Offset(0, 4))
                  ],
                ),
                child: TabBar(
                  controller: _tabController,
                  indicator: BoxDecoration(
                    color: AppColors.navy,
                    borderRadius: BorderRadius.circular(25),
                  ),
                  labelColor: Colors.white,
                  unselectedLabelColor: Colors.grey,
                  tabs: const [
                    Tab(text: "To Campus"),
                    Tab(text: "To Metro"),
                    Tab(text: "41N To Uni"),
                    Tab(text: "41N To Metro"),
                  ],
                ),
              ),
            ),
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () => setState(() {}),
            tooltip: "Refresh Times",
          ),
        ],
      ),
      body: TabBarView(controller: _tabController, children: [
        _buildScheduleStream('shuttle_to_uni'),
        _buildScheduleStream('shuttle_to_metro'),
        _buildScheduleStream('41n_to_uni'),
        _buildScheduleStream('41n_to_metro'),
      ]),
      floatingActionButton: _isAdmin
          ? FloatingActionButton(
              onPressed: _addTime,
              backgroundColor: AppColors.navy,
              child: const Icon(Icons.add, color: Colors.white),
            )
          : null,
    );
  }

  Widget _buildScheduleStream(String docId) {
    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection('shuttles')
          .doc(docId)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(child: Text("Error: ${snapshot.error}"));
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        if (!snapshot.data!.exists) {
          return const Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.schedule_rounded, size: 64, color: Colors.grey),
                SizedBox(height: 20),
                Text("No Schedule Data", style: TextStyle(color: Colors.grey)),
                SizedBox(height: 20),
              ],
            ),
          );
        }

        final data = snapshot.data!.data() as Map<String, dynamic>;
        final times = List<String>.from(data['times'] ?? []);
        final isPublic = data['is_public'] ?? false;
        final destination = data['destination'] ?? 'Unknown';

        return _buildScheduleList(times, isPublic, destination, docId);
      },
    );
  }

  Widget _buildScheduleList(
      List<String> times, bool isPublicBus, String destination, String docId) {
    final next = getNextBus(times);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final screenWidth = MediaQuery.of(context).size.width;

    // Responsive sizing logic
    final isSmallScreen = screenWidth < 360;
    final titleSize = screenWidth * 0.045; // ~16-18
    final timeSize = screenWidth * 0.12; // ~45-50 for main time
    final iconSize = screenWidth * 0.08; // ~30-35
    final cardPadding = screenWidth * 0.06; // ~22-25

    // Sort for display
    times.sort();

    // Parse next bus time for highlighting
    String nextTimeOnly = next.split(' (')[0];

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        // BIG NEXT BUS CARD
        Container(
          padding: EdgeInsets.all(cardPadding),
          decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: isDark
                    ? [AppColors.blueAccent, AppColors.navy]
                    : [AppColors.navy, AppColors.blueAccent],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(25), // Big distinctive card
              boxShadow: [
                BoxShadow(
                    color: AppColors.navy.withValues(alpha: 0.3),
                    blurRadius: 15,
                    offset: const Offset(0, 8))
              ]),
          child: Column(
            children: [
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Container(
                  padding: EdgeInsets.all(screenWidth * 0.03),
                  decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      shape: BoxShape.circle),
                  child: Icon(
                      isPublicBus
                          ? Icons.directions_bus
                          : Icons.airport_shuttle,
                      color: Colors.white,
                      size: iconSize),
                ),
                if (isPublicBus)
                  Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                          color: Colors.yellow,
                          borderRadius:
                              BorderRadius.circular(12)), // Consistent radius
                      child: const Text("IETT 41N",
                          style: TextStyle(
                              color: Colors.black,
                              fontWeight: FontWeight.bold)))
                else
                  Text("NISHBUS",
                      style: TextStyle(
                          color: Colors.white70,
                          fontWeight: FontWeight.bold,
                          fontSize: isSmallScreen ? 12 : 14,
                          letterSpacing: 1.2))
              ]),
              const SizedBox(height: 25),
              Text("NEXT DEPARTURE",
                  style: TextStyle(
                      color: Colors.white70,
                      fontSize: isSmallScreen ? 11 : 13,
                      letterSpacing: 1)),
              const SizedBox(height: 5),
              Text(
                next.split(' (')[0],
                style: TextStyle(
                    color: Colors.white,
                    fontSize: timeSize, // Responsive
                    fontWeight: FontWeight.bold),
              ),
              if (next.contains('(')) ...[
                const SizedBox(height: 10),
                Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(20)),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.timer, color: Colors.white, size: titleSize),
                        const SizedBox(width: 6),
                        Text(
                            "Departs ${next.split('(')[1].replaceAll(')', '')}", // "in X mins"
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: isSmallScreen ? 12 : 14,
                                fontWeight: FontWeight.w600)),
                      ],
                    ))
              ] else ...[
                const SizedBox(height: 10),
                const Text("No more buses today",
                    style: TextStyle(color: Colors.white70))
              ]
            ],
          ),
        ),

        const SizedBox(height: 25),

        // Action Button (Map)
        if (isPublicBus)
          Padding(
            padding: const EdgeInsets.only(bottom: 25),
            child: ElevatedButton.icon(
                onPressed: () =>
                    _launchMap(destination == 'Nişantaşı Üniversitesi'),
                icon: const Icon(Icons.map_outlined),
                label: const Text("Open Route in Maps"),
                style: ElevatedButton.styleFrom(
                    backgroundColor:
                        isDark ? AppColors.darkSurface : Colors.white,
                    foregroundColor: isDark ? Colors.white : AppColors.navy,
                    elevation: 0,
                    side: const BorderSide(color: AppColors.border),
                    minimumSize: const Size(double.infinity, 54),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16)))),
          ),

        // Full Schedule List
        Text("Full Schedule",
            style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: titleSize + 2,
                color: Colors.grey)),
        const SizedBox(height: 15),

        ...times.map((time) {
          final isNext = time == nextTimeOnly;
          final highlightColor = isDark ? AppColors.blueAccent : AppColors.navy;
          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            decoration: BoxDecoration(
              color: isNext
                  ? highlightColor.withValues(alpha: 0.05)
                  : (isDark ? AppColors.darkSurface : Colors.white),
              borderRadius: BorderRadius.circular(16),
              border: isNext
                  ? Border.all(color: highlightColor, width: 2)
                  : Border.all(color: Colors.transparent),
            ),
            child: ListTile(
                leading: Icon(Icons.access_time_filled,
                    color: isNext ? highlightColor : Colors.grey[400]),
                title: Text(time,
                    style: TextStyle(
                        fontWeight:
                            isNext ? FontWeight.bold : FontWeight.normal,
                        fontSize: titleSize, // Responsive
                        color: isNext ? highlightColor : null)),
                trailing: isNext
                    ? Chip(
                        label: const Text("NEXT",
                            style:
                                TextStyle(fontSize: 10, color: Colors.white)),
                        backgroundColor: highlightColor,
                        padding: EdgeInsets.zero,
                        visualDensity: VisualDensity.compact,
                      )
                    : (_isAdmin
                        ? IconButton(
                            icon: const Icon(Icons.delete,
                                color: Colors.red, size: 20),
                            onPressed: () => _deleteTime(docId, time))
                        : null)),
          );
        }),

        const SizedBox(height: 40), // Spacing for bottom nav
      ],
    );
  }
}
