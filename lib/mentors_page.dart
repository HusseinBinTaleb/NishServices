// ignore_for_file: deprecated_member_use

import 'package:cached_network_image/cached_network_image.dart';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'package:showcaseview/showcaseview.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'main.dart'; // Import for AppColors

class MentorsPage extends StatefulWidget {
  const MentorsPage({super.key});

  @override
  State<MentorsPage> createState() => _MentorsPageState();
}

class _MentorsPageState extends State<MentorsPage> {
  String _searchQuery = "";
  String _selectedCategory = "All";
  String _sortOption = 'name_asc'; // name_asc, name_desc, dept
  bool _isAdmin = false;
  String? _currentUserId;
  Map<String, dynamic>? _myProfile;

  Future<void> _initUser() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      _currentUserId = user.uid;
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();
      if (doc.exists && mounted) {
        setState(() {
          final data = doc.data()!;
          _isAdmin = data['role'] == 'admin';
          if (data['role'] == 'professor') {
            _myProfile = data;
          }
        });
      }
    }
  }

  final List<String> _categories = [
    "All",
    "Engineering & Architecture",
    "Business",
    "Health",
    "Arts",
    "Science",
    "Law"
  ];

  // Tutorial Keys
  final GlobalKey _filterKey = GlobalKey();
  final GlobalKey _cardKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _initUser();
  }

  Future<void> _initShowcase(BuildContext context) async {
    final prefs = await SharedPreferences.getInstance();
    final bool shown = prefs.getBool('mentors_tutorial_shown') ?? false;

    if (!shown && context.mounted) {
      ShowcaseView.get().startShowCase([_filterKey, _cardKey]);
      await prefs.setBool('mentors_tutorial_shown', true);
    }
  }

  // Helper for Professional Showcase Style (Duplicated for now, or move to a shared Util)
  Showcase _buildProShowcase({
    required GlobalKey key,
    required String title,
    required String description,
    required Widget child,
    ShapeBorder? shapeBorder,
  }) {
    return Showcase(
      key: key,
      title: title,
      description: description,
      targetShapeBorder: shapeBorder ??
          const RoundedRectangleBorder(
              borderRadius: BorderRadius.all(Radius.circular(12))),
      overlayColor: Colors.black.withValues(alpha: 0.7),
      child: child,
    );
  }

  void _showFilterModal() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          return Container(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text("Filter & Sort",
                        style: TextStyle(
                            fontSize: 20, fontWeight: FontWeight.bold)),
                    TextButton(
                      onPressed: () {
                        setState(() {
                          _selectedCategory = "All";
                          _sortOption = "name_asc";
                        });
                        setModalState(() {});
                        Navigator.pop(ctx);
                      },
                      child: const Text("Reset"),
                    )
                  ],
                ),
                const Divider(),
                const SizedBox(height: 10),
                const Text("Sort By",
                    style:
                        TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  children: [
                    _buildSortChip(setModalState, "Name (A-Z)", "name_asc"),
                    _buildSortChip(setModalState, "Name (Z-A)", "name_desc"),
                    _buildSortChip(setModalState, "Department", "dept"),
                  ],
                ),
                const SizedBox(height: 20),
                const Text("Department",
                    style:
                        TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _categories.map((cat) {
                    final isSelected = _selectedCategory == cat;
                    return ChoiceChip(
                      label: Text(cat),
                      selected: isSelected,
                      onSelected: (selected) {
                        if (selected) {
                          setModalState(() {});
                          setState(() => _selectedCategory = cat);
                        }
                      },
                      selectedColor: AppColors.navy,
                      labelStyle: TextStyle(
                          color: isSelected ? Colors.white : Colors.black),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 30),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(ctx),
                    style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.navy,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16))),
                    child: const Text("Apply Filters"),
                  ),
                )
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildSortChip(StateSetter setModalState, String label, String value) {
    final isSelected = _sortOption == value;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (selected) {
        if (selected) {
          setModalState(() {});
          setState(() => _sortOption = value);
        }
      },
      selectedColor: AppColors.navy,
      labelStyle: TextStyle(color: isSelected ? Colors.white : Colors.black),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // Re-trigger check
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initShowcase(context);
    });

    return Scaffold(
      appBar: AppBar(title: const Text('Find My Mentor')),
      body: CustomScrollView(
        slivers: [
          // 1. My Profile Section (Only for Professors)
          if (_myProfile != null)
            SliverToBoxAdapter(
              child: _MyMentorProfile(
                profile: _myProfile!,
                isDark: isDark,
                onEdit: () => _showEditProfileDialog(context),
              ),
            ),

          // 2. Search & Filter Header
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      onChanged: (val) => setState(() => _searchQuery = val),
                      style: TextStyle(
                          color: isDark ? Colors.white : AppColors.textDark),
                      decoration: InputDecoration(
                        hintText: "Search Professor...",
                        prefixIcon:
                            const Icon(Icons.search, color: Colors.grey),
                        filled: true,
                        fillColor:
                            isDark ? AppColors.darkSurface : Colors.white,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(15),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding:
                            const EdgeInsets.symmetric(horizontal: 16),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  // FILTER BUTTON
                  InkWell(
                    onTap: _showFilterModal,
                    borderRadius: BorderRadius.circular(15),
                    child: _buildProShowcase(
                      key: _filterKey,
                      title: 'Filter & Sort',
                      description:
                          'Tap to filter by department or sort by name.',
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.navy,
                          borderRadius: BorderRadius.circular(15),
                          boxShadow: [
                            BoxShadow(
                                color: AppColors.navy.withValues(alpha: 0.3),
                                blurRadius: 8,
                                offset: const Offset(0, 4))
                          ],
                        ),
                        child: const Icon(Icons.tune, color: Colors.white),
                      ),
                    ),
                  )
                ],
              ),
            ),
          ),

          // 3. Mentors List
          StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('users')
                .where('role', isEqualTo: 'professor')
                .snapshots(),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return SliverFillRemaining(
                    child: Center(child: Text("Error: ${snapshot.error}")));
              }
              if (!snapshot.hasData) {
                return const SliverFillRemaining(
                    child: Center(child: CircularProgressIndicator()));
              }

              var docs = snapshot.data!.docs.where((doc) {
                final data = doc.data() as Map<String, dynamic>;
                final name = (data['name'] ?? "").toString().toLowerCase();
                final dept =
                    (data['department'] ?? "").toString().toLowerCase();
                final q = _searchQuery.toLowerCase();

                final matchesSearch = name.contains(q) || dept.contains(q);
                final matchesCategory = _selectedCategory == "All" ||
                    (_selectedCategory == "Engineering & Architecture"
                        ? (dept.contains("engineering") ||
                            dept.contains("architecture"))
                        : dept.contains(_selectedCategory.toLowerCase()));

                return matchesSearch && matchesCategory;
              }).toList();

              // SORTING LOGIC
              docs.sort((a, b) {
                final dA = a.data() as Map<String, dynamic>;
                final dB = b.data() as Map<String, dynamic>;

                if (_sortOption == 'name_desc') {
                  return (dB['name'] ?? "")
                      .toString()
                      .compareTo(dA['name'] ?? "");
                } else if (_sortOption == 'dept') {
                  return (dA['department'] ?? "")
                      .toString()
                      .compareTo(dB['department'] ?? "");
                }
                // default name_asc
                return (dA['name'] ?? "")
                    .toString()
                    .compareTo(dB['name'] ?? "");
              });

              if (docs.isEmpty) {
                return SliverFillRemaining(
                    child: _buildEmptyState(context, isDark));
              }

              return SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final mentor = docs[index].data() as Map<String, dynamic>;
                    final docId = docs[index].id;

                    Widget card = Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 8),
                      child: _MentorCard(
                        mentor: mentor,
                        isDark: isDark,
                        docId: docId,
                        isAdmin: _isAdmin,
                      ),
                    );

                    if (index == 0) {
                      return _buildProShowcase(
                        key: _cardKey,
                        title: 'View Profile',
                        description:
                            'Tap any card to see office hours and contact info.',
                        child: card,
                      );
                    }
                    return card;
                  },
                  childCount: docs.length,
                ),
              );
            },
          ),
          const SliverToBoxAdapter(
              child: SizedBox(height: 80)) // Bottom padding
        ],
      ),
      floatingActionButton: _isAdmin
          ? FloatingActionButton.extended(
              onPressed: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const AddMentorPage())),
              label: const Text("Add Mentor"),
              icon: const Icon(Icons.add),
              backgroundColor: AppColors.navy,
              foregroundColor: Colors.white,
            )
          : null,
    );
  }

  Widget _buildEmptyState(BuildContext context, bool isDark) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.person_off_rounded,
                size: 60, color: Colors.grey.withValues(alpha: 0.5)),
            const SizedBox(height: 16),
            Text(
              "No Professors Found",
              style: TextStyle(
                  color: isDark ? Colors.white70 : AppColors.textDark,
                  fontSize: 18,
                  fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
    );
  }

  void _showEditProfileDialog(BuildContext context) {
    if (_myProfile == null) return;

    // Controllers PRE-FILLED with current data
    final officeCtrl =
        TextEditingController(text: _myProfile!['office_hours'] ?? "");
    final bioCtrl = TextEditingController(text: _myProfile!['bio'] ?? "");

    // We can't edit Name/Dept easily without affecting other things,
    // usually those are admin-set. Let's allow Bio/Hours updates.

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Edit My Profile"),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: officeCtrl,
                decoration: const InputDecoration(
                    labelText: "Office Hours",
                    hintText: "e.g. Mon 10-12, Wed 2-4",
                    prefixIcon: Icon(Icons.access_time)),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: bioCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                    labelText: "Biography / About",
                    hintText: "Short bio for students...",
                    prefixIcon: Icon(Icons.info_outline)),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text("Cancel")),
          ElevatedButton(
              style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.navy,
                  foregroundColor: Colors.white),
              onPressed: () async {
                // Update Firestore
                try {
                  await FirebaseFirestore.instance
                      .collection('users')
                      .doc(_currentUserId)
                      .update({
                    'office_hours': officeCtrl.text.trim(),
                    'bio': bioCtrl.text.trim()
                  });
                  // Update local state
                  setState(() {
                    _myProfile!['office_hours'] = officeCtrl.text.trim();
                    _myProfile!['bio'] = bioCtrl.text.trim();
                  });
                  if (ctx.mounted) Navigator.pop(ctx);
                } catch (e) {
                  if (ctx.mounted) {
                    ScaffoldMessenger.of(ctx)
                        .showSnackBar(SnackBar(content: Text("Error: $e")));
                  }
                }
              },
              child: const Text("Save Changes"))
        ],
      ),
    );
  }
}

// --- NEW COMPONENT: MY PROFILE SECTION ---
class _MyMentorProfile extends StatelessWidget {
  final Map<String, dynamic> profile;
  final bool isDark;
  final VoidCallback onEdit;

  const _MyMentorProfile({
    required this.profile,
    required this.isDark,
    required this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    final name = profile['name'] ?? "Prof";
    final dept = profile['department'] ?? "";
    final photo = profile['photoUrl'] ?? "";

    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
          gradient: LinearGradient(
              colors: isDark
                  ? [AppColors.darkSurface, Colors.black87]
                  : [AppColors.navy, AppColors.blueAccent],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight),
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
                color: isDark
                    ? Colors.black54
                    : AppColors.navy.withValues(alpha: 0.3),
                blurRadius: 15,
                offset: const Offset(0, 8))
          ]),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2)),
                child: CircleAvatar(
                  radius: 35,
                  backgroundColor: Colors.white24,
                  backgroundImage: photo.toString().isNotEmpty
                      ? CachedNetworkImageProvider(photo)
                      : null,
                  child: photo.toString().isEmpty
                      ? Text(name[0],
                          style: const TextStyle(
                              fontSize: 28,
                              color: Colors.white,
                              fontWeight: FontWeight.bold))
                      : null,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                            color: Colors.white24,
                            borderRadius: BorderRadius.circular(8)),
                        child: const Text("MY PUBLIC PROFILE",
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.bold))),
                    const SizedBox(height: 4),
                    Text(name,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.bold)),
                    Text(dept,
                        style: const TextStyle(
                            color: Colors.white70, fontSize: 14)),
                  ],
                ),
              ),
              IconButton(
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit, color: Colors.white),
                  tooltip: "Edit Profile")
            ],
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(16)),
            child: Row(
              children: [
                const Icon(Icons.access_time_filled,
                    color: Colors.white70, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    profile['office_hours']?.toString().isNotEmpty == true
                        ? profile['office_hours']
                        : "No office hours set. Tap edit to add.",
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                )
              ],
            ),
          )
        ],
      ),
    );
  }
}

// --- IMPROVED MENTOR CARD ---
class _MentorCard extends StatelessWidget {
  final Map<String, dynamic> mentor;
  final bool isDark;
  final String docId;
  final bool isAdmin;

  const _MentorCard(
      {required this.mentor,
      required this.isDark,
      required this.docId,
      required this.isAdmin});

  Future<void> _delete(BuildContext context) async {
    final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
              title: const Text("Delete Mentor"),
              content:
                  const Text("Are you sure you want to delete this profile?"),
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
      await FirebaseFirestore.instance.collection('users').doc(docId).delete();
    }
  }

  @override
  Widget build(BuildContext context) {
    final name = mentor['name'] ?? "Unknown";
    final dept = mentor['department'] ?? "General";
    final img = mentor['photoUrl'] ?? "";

    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 10,
              offset: const Offset(0, 4))
        ],
        border: Border.all(
            color: isDark
                ? Colors.white10
                : AppColors.border.withValues(alpha: 0.5)),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) => MentorDetailsPage(mentor: mentor))),
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.all(16), // Increased padding
            child: Row(
              children: [
                // Larger, Prominent Photo
                Hero(
                  tag: name + docId, // Unique tag in case of duplicate names
                  child: Container(
                    width: 75,
                    height: 75,
                    decoration: BoxDecoration(
                      color: isDark ? Colors.grey[800] : Colors.grey[100],
                      shape: BoxShape.circle, // Circular is friendlier
                      border: Border.all(
                          color: AppColors.navy.withValues(alpha: 0.1),
                          width: 1),
                      image: img.toString().isNotEmpty
                          ? DecorationImage(
                              image: CachedNetworkImageProvider(img),
                              fit: BoxFit.cover)
                          : null,
                    ),
                    child: img.toString().isEmpty
                        ? Center(
                            child: Text(name.isNotEmpty ? name[0] : "?",
                                style: TextStyle(
                                    fontSize: 30, // Bigger font
                                    fontWeight: FontWeight.bold,
                                    color: isDark
                                        ? Colors.white
                                        : AppColors.navy)))
                        : null,
                  ),
                ),
                const SizedBox(width: 16),

                // Info Section
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Department Badge
                      Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                              color: isDark
                                  ? Colors.blue.withValues(alpha: 0.2)
                                  : Colors.blue.shade50,
                              borderRadius: BorderRadius.circular(6)),
                          child: Text(dept.toUpperCase(),
                              style: TextStyle(
                                  color: isDark
                                      ? Colors.blue.shade100
                                      : Colors.blue.shade800,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold))),
                      const SizedBox(height: 6),
                      Text(name,
                          style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                              color:
                                  isDark ? Colors.white : AppColors.textDark)),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Icon(Icons.arrow_forward,
                              size: 14,
                              color: isDark ? Colors.grey : AppColors.textGrey),
                          const SizedBox(width: 4),
                          Text("View Profile",
                              style: TextStyle(
                                  fontSize: 12,
                                  color: isDark
                                      ? Colors.grey
                                      : AppColors.textGrey)),
                        ],
                      )
                    ],
                  ),
                ),

                // Admin Actions
                if (isAdmin)
                  IconButton(
                    icon: const Icon(Icons.delete_outline, color: Colors.red),
                    onPressed: () => _delete(context),
                  )
                else
                  const Icon(Icons.chevron_right, color: Colors.grey)
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class MentorDetailsPage extends StatelessWidget {
  final Map<String, dynamic> mentor;

  const MentorDetailsPage({super.key, required this.mentor});

  Future<void> _sendEmail(String email) async {
    final Uri emailLaunchUri = Uri(
      scheme: 'mailto',
      path: email,
    );
    if (await canLaunchUrl(emailLaunchUri)) {
      await launchUrl(emailLaunchUri);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.blueAccent : AppColors.navy;

    final name = mentor['name'] ?? "Unknown";
    final dept = mentor['department'] ?? "Unknown";
    final email = mentor['email'] ?? "";
    final officeHours = mentor['office_hours'] ?? "Not specified";
    final bio = mentor['bio'] ?? "No biography available.";
    final photo = mentor['photoUrl'] ?? "";

    return Scaffold(
      appBar: AppBar(title: Text(name)),
      body: SingleChildScrollView(
        child: Column(
          children: [
            const SizedBox(height: 30),
            // Profile Header
            Center(
              child: Hero(
                tag: name + (mentor['uid'] ?? 'x'), // Consistent tag
                child: Container(
                  width: 140,
                  height: 140,
                  decoration: BoxDecoration(
                      color: isDark ? Colors.grey[800] : Colors.white,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                            color: Colors.black.withValues(alpha: 0.1),
                            blurRadius: 20,
                            offset: const Offset(0, 10))
                      ],
                      image: photo.isNotEmpty
                          ? DecorationImage(
                              image: CachedNetworkImageProvider(photo),
                              fit: BoxFit.cover)
                          : null),
                  child: photo.isEmpty
                      ? Center(
                          child: Text(name[0],
                              style: TextStyle(
                                  fontSize: 50,
                                  fontWeight: FontWeight.bold,
                                  color: primaryColor)))
                      : null,
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              name,
              style: GoogleFonts.poppins(
                  fontSize: 24, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              decoration: BoxDecoration(
                  color: primaryColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(20)),
              child: Text(
                dept,
                style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: primaryColor),
              ),
            ),
            const SizedBox(height: 40),

            // Info Cards
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24.0),
              child: Column(
                children: [
                  _InfoCard(
                    icon: Icons.access_time_filled,
                    title: "Office Hours",
                    content: officeHours,
                    isDark: isDark,
                  ),
                  const SizedBox(height: 16),
                  _InfoCard(
                    icon: Icons.info,
                    title: "About",
                    content: bio,
                    isDark: isDark,
                  ),
                  const SizedBox(height: 30),

                  // Contact Button
                  if (email.isNotEmpty)
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: () => _sendEmail(email),
                        icon: const Icon(Icons.email),
                        label: const Text("Send Email"),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primaryColor,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16)),
                          elevation: 4,
                          shadowColor: primaryColor.withValues(alpha: 0.4),
                          textStyle: const TextStyle(
                              fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 50),
          ],
        ),
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String content;
  final bool isDark;

  const _InfoCard({
    required this.icon,
    required this.title,
    required this.content,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
          color: isDark ? AppColors.darkSurface : Colors.white,
          borderRadius: BorderRadius.circular(16),
          // border: Border.all(color: AppColors.border.withValues(alpha: 0.5)),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withValues(alpha: 0.03),
                blurRadius: 15,
                offset: const Offset(0, 5))
          ]),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
                color: isDark ? Colors.white10 : Colors.blue.shade50,
                borderRadius: BorderRadius.circular(10)),
            child: Icon(icon,
                color: isDark ? Colors.white70 : AppColors.navy, size: 24),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: Colors.grey.shade500,
                        letterSpacing: 0.5)),
                const SizedBox(height: 6),
                Text(content,
                    style: TextStyle(
                        fontSize: 15,
                        height: 1.5,
                        fontWeight: FontWeight.w500,
                        color: isDark ? Colors.white : AppColors.textDark)),
              ],
            ),
          )
        ],
      ),
    );
  }
}

// Kept AddMentorPage but simplified imports
class AddMentorPage extends StatefulWidget {
  const AddMentorPage({super.key});

  @override
  State<AddMentorPage> createState() => _AddMentorPageState();
}

class _AddMentorPageState extends State<AddMentorPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _hoursCtrl = TextEditingController();
  final _bioCtrl = TextEditingController();

  String _dept = 'Engineering';
  bool _loading = false;

  final List<String> _departments = [
    'Engineering',
    'Business',
    'Health',
    'Arts',
    'Science',
    'Law',
    'Architecture',
    'Psychology',
    'English Literature',
  ];

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _loading = true);
    try {
      await FirebaseFirestore.instance.collection('users').add({
        'name': _nameCtrl.text.trim(),
        'department': _dept,
        'email': _emailCtrl.text.trim(),
        'role': 'professor',
        'office_hours': _hoursCtrl.text.trim(),
        'bio': _bioCtrl.text.trim(),
        'photoUrl': '', // No image upload for now
        'created_at': FieldValue.serverTimestamp(),
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text("Mentor Added Successfully!"),
            backgroundColor: AppColors.success));
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text("Error: $e"), backgroundColor: AppColors.error));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(title: const Text("Add New Mentor")),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              Text("Create Mentor Profile",
                  style: GoogleFonts.poppins(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.white : AppColors.navy)),
              const SizedBox(height: 20),
              // Fields... (Same logic as before, just kept generic)
              TextFormField(
                controller: _nameCtrl,
                style: TextStyle(color: isDark ? Colors.white : Colors.black),
                decoration: _inputDec("Full Name", Icons.person, isDark),
                validator: (v) => v!.isEmpty ? "Required" : null,
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                initialValue: _dept,
                dropdownColor: isDark ? AppColors.darkSurface : Colors.white,
                style: TextStyle(color: isDark ? Colors.white : Colors.black),
                decoration: _inputDec("Department", Icons.school, isDark),
                items: _departments
                    .map((d) => DropdownMenuItem(value: d, child: Text(d)))
                    .toList(),
                onChanged: (v) => setState(() => _dept = v!),
              ),
              // ... other fields (abbreviated for cleanliness in this Replace op,
              // but will paste full fields normally)
              const SizedBox(height: 16),
              TextFormField(
                controller: _emailCtrl,
                style: TextStyle(color: isDark ? Colors.white : Colors.black),
                decoration: _inputDec("Email", Icons.email, isDark),
                validator: (v) => v!.isEmpty ? "Required" : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _hoursCtrl,
                style: TextStyle(color: isDark ? Colors.white : Colors.black),
                decoration:
                    _inputDec("Office Hours", Icons.access_time, isDark),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _bioCtrl,
                maxLines: 4,
                style: TextStyle(color: isDark ? Colors.white : Colors.black),
                decoration: _inputDec("Biography", Icons.info_outline, isDark),
              ),
              const SizedBox(height: 32),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _loading ? null : _save,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.navy,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  child: _loading
                      ? const CircularProgressIndicator(color: Colors.white)
                      : const Text("SAVE MENTOR",
                          style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              )
            ],
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDec(String label, IconData icon, bool isDark) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon, color: Colors.grey),
      filled: true,
      fillColor: isDark ? AppColors.darkSurface : Colors.white,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.withValues(alpha: 0.3))),
    );
  }
}
