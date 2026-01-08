import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';
import 'services/firebase_storage_service.dart';
import 'admin_dashboard_page.dart';
import 'main.dart'; // For AppColors and themeNotifier
import 'app_strings.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  bool _uploading = false;

  Future<void> _uploadImage(ImageSource source) async {
    final ImagePicker picker = ImagePicker();
    final XFile? image = await picker.pickImage(source: source);

    if (image == null) return;

    setState(() => _uploading = true);
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;

      // Upload using FirebaseStorageService
      // ALWAYS use bytes (works on Web & Mobile without dart:io)
      final fileName =
          'pfp_${user.uid}_${DateTime.now().millisecondsSinceEpoch}.jpg';

      final bytes = await image.readAsBytes();
      final url = await FirebaseStorageService()
          .uploadFile(bytes, fileName, folderName: 'profile_images');

      if (url == null) throw "Upload failed";

      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .update({'photoUrl': url});

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text("Profile updated!"), backgroundColor: Colors.green));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text("Error: $e")));
      }
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _deleteImage() async {
    final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
                title: const Text("Remove Photo"),
                content: const Text(
                    "Are you sure you want to remove your profile photo?"),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text("Cancel")),
                  TextButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text("Remove",
                          style: TextStyle(color: Colors.red))),
                ]));

    if (confirm != true) return;

    setState(() => _uploading = true);
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;

      // Update Firestore to remove photoUrl
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .update({'photoUrl': ''}); // Set to empty string

      // Optionally delete from Storage if you track the path,
      // but simplest MVP is just unlinking it.

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text("Profile photo removed."),
            backgroundColor: Colors.green));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text("Error: $e")));
      }
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  void _showImageSourceActionSheet(BuildContext context, bool hasImage) {
    showModalBottomSheet(
      context: context,
      builder: (BuildContext context) {
        return SafeArea(
          child: Wrap(
            children: <Widget>[
              ListTile(
                leading: const Icon(Icons.photo_library),
                title: const Text('Photo Library'),
                onTap: () {
                  _uploadImage(ImageSource.gallery);
                  Navigator.of(context).pop();
                },
              ),
              ListTile(
                leading: const Icon(Icons.photo_camera),
                title: const Text('Camera'),
                onTap: () {
                  _uploadImage(ImageSource.camera);
                  Navigator.of(context).pop();
                },
              ),
              ListTile(
                leading: const Icon(Icons.delete, color: Colors.red),
                title: const Text('Remove Photo',
                    style: TextStyle(color: Colors.red)),
                onTap: () {
                  Navigator.of(context).pop();
                  _deleteImage();
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _editProfile(BuildContext context, String currentName,
      String currentBio, String currentHours, String role) async {
    final nameCtrl = TextEditingController(text: currentName);
    final bioCtrl = TextEditingController(text: currentBio);
    final hoursCtrl = TextEditingController(text: currentHours);
    final isStudent = (role.toLowerCase() == 'student');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(AppStrings.tr('edit_profile')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 16),
            Text(
                isStudent
                    ? "Update your Display Name below."
                    : "Update your Bio and Office Hours below.",
                style: const TextStyle(fontSize: 12, color: Colors.grey)),
            const SizedBox(height: 16),
            if (isStudent)
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(
                  labelText: "Full Name",
                  prefixIcon: Icon(Icons.person),
                ),
              )
            else ...[
              TextField(
                controller: bioCtrl,
                decoration: const InputDecoration(
                  labelText: "Biography",
                  prefixIcon: Icon(Icons.info),
                ),
              ),
              const SizedBox(height: 16),
              if (role == 'professor' || role == 'admin')
                TextField(
                  controller: hoursCtrl,
                  decoration: const InputDecoration(
                    labelText: "Office Hours",
                    prefixIcon: Icon(Icons.access_time),
                  ),
                ),
            ]
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(AppStrings.tr('cancel')),
          ),
          ElevatedButton(
            onPressed: () async {
              final Map<String, dynamic> updates = {};

              if (isStudent) {
                if (nameCtrl.text.trim().isNotEmpty) {
                  updates['name'] = nameCtrl.text.trim();
                }
              } else {
                updates['bio'] = bioCtrl.text.trim();
                updates['office_hours'] = hoursCtrl.text.trim();
              }

              if (updates.isNotEmpty) {
                await FirebaseFirestore.instance
                    .collection('users')
                    .doc(FirebaseAuth.instance.currentUser!.uid)
                    .update(updates);
              }

              if (ctx.mounted) Navigator.pop(ctx);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.navy,
              foregroundColor: Colors.white,
            ),
            child: Text(AppStrings.tr('save')),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance
            .collection('users')
            .doc(FirebaseAuth.instance.currentUser?.uid)
            .snapshots(),
        builder: (ctx, snap) {
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          if (!snap.data!.exists || snap.data!.data() == null) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.error_outline,
                      size: 48, color: Colors.orange),
                  const SizedBox(height: 16),
                  const Text("Profile not found."),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text("Go Back"),
                  )
                ],
              ),
            );
          }

          final d = snap.data!.data() as Map<String, dynamic>;
          final photo = d['photoUrl'] ?? '';
          final name = d['name'] ?? 'User';
          final email = d['email'] ?? '';
          final dept = d['department'] ?? 'General';
          final role = d['role'] ?? 'Student';
          final uid = d['university_id'] ?? 'N/A';
          final bio = d['bio'] ?? '';
          final hours = d['office_hours'] ?? '';

          return SingleChildScrollView(
            child: Column(
              children: [
                // HEADER
                Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.center,
                  children: [
                    Container(
                      height: 200,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: isDark
                              ? [AppColors.darkSurface, Colors.black]
                              : [AppColors.navy, AppColors.blueAccent],
                        ),
                        borderRadius: const BorderRadius.vertical(
                            bottom: Radius.circular(30)),
                      ),
                    ),
                    // Back Button Overlay
                    Positioned(
                      top: 40, // Adjust for status bar
                      left: 10,
                      child: IconButton(
                        icon: const Icon(Icons.arrow_back, color: Colors.white),
                        onPressed: () => Navigator.of(context).pop(),
                        tooltip: "Back",
                      ),
                    ),
                    Positioned(
                      top: 60,
                      right: 20,
                      child: IconButton(
                        icon: const Icon(Icons.edit, color: Colors.white),
                        onPressed: () =>
                            _editProfile(context, name, bio, hours, role),
                        tooltip: "Edit Profile",
                      ),
                    ),
                    Positioned(
                      bottom: -50,
                      child: Stack(
                        children: [
                          Container(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                  color:
                                      Theme.of(context).scaffoldBackgroundColor,
                                  width: 4),
                            ),
                            child: _uploading
                                ? const CircleAvatar(
                                    radius: 60,
                                    child: CircularProgressIndicator())
                                : CircleAvatar(
                                    radius: 60,
                                    backgroundImage: photo.isNotEmpty
                                        ? NetworkImage(photo)
                                        : null,
                                    backgroundColor: isDark
                                        ? Colors.grey.shade800
                                        : Colors.grey.shade200,
                                    child: photo.isEmpty
                                        ? Text(name[0].toUpperCase(),
                                            style: TextStyle(
                                                fontSize: 40,
                                                fontWeight: FontWeight.bold,
                                                color: isDark
                                                    ? Colors.white
                                                    : AppColors.navy))
                                        : null),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 70),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    TextButton(
                      onPressed: _uploading
                          ? null
                          : () => _showImageSourceActionSheet(
                              context, photo.isNotEmpty),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.camera_alt,
                              color: isDark ? AppColors.purple : AppColors.navy,
                              size: 20),
                          const SizedBox(width: 8),
                          Text(
                            "Change Photo",
                            style: TextStyle(
                                color:
                                    isDark ? AppColors.purple : AppColors.navy,
                                fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ),
                    if (photo.isNotEmpty) ...[
                      const SizedBox(width: 12),
                      Container(
                          height: 24, width: 1, color: Colors.grey.shade400),
                      const SizedBox(width: 4),
                      TextButton.icon(
                        onPressed: _uploading ? null : _deleteImage,
                        icon: const Icon(Icons.delete_outline,
                            size: 20, color: Colors.red),
                        label: const Text("Remove",
                            style: TextStyle(
                                color: Colors.red,
                                fontWeight: FontWeight.bold)),
                      )
                    ]
                  ],
                ),
                const SizedBox(height: 20),

                // NAME & EMAIL
                Text(name,
                    style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: isDark ? Colors.white : AppColors.navy)),
                const SizedBox(height: 4),
                Text(email,
                    style:
                        TextStyle(fontSize: 14, color: Colors.grey.shade600)),

                const SizedBox(height: 30),

                // INFO CARDS
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Column(
                    children: [
                      _ProfileCard(
                        icon: Icons.badge,
                        title: AppStrings.tr('university_id'),
                        value: uid,
                        isDark: isDark,
                      ),
                      const SizedBox(height: 12),
                      _ProfileCard(
                        icon: Icons.school,
                        title: AppStrings.tr('role'),
                        value: role.toString().toUpperCase(),
                        isDark: isDark,
                      ),
                      const SizedBox(height: 12),
                      _ProfileCard(
                        icon: Icons.business,
                        title: AppStrings.tr('department'),
                        value: dept,
                        isDark: isDark,
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 30),

                const SizedBox(height: 20),

                const SizedBox(height: 30),

                if (role == 'admin') ...[
                  Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 30),
                      child: SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            icon: const Icon(Icons.dashboard),
                            label: const Text("Admin Dashboard"),
                            style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.orange,
                                foregroundColor: Colors.white,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 16),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12))),
                            onPressed: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (_) =>
                                        const AdminDashboardPage())),
                          ))),
                  const SizedBox(height: 20),
                ],

                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 30),
                  child: SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () => FirebaseAuth.instance.signOut(),
                      icon: const Icon(Icons.logout),
                      label: Text(AppStrings.tr('logout')),
                      style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.error,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12))),
                    ),
                  ),
                ),
                const SizedBox(height: 40),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _ProfileCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String value;
  final bool isDark;

  const _ProfileCard({
    required this.icon,
    required this.title,
    required this.value,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          )
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: isDark ? Colors.grey.shade800 : AppColors.background,
              borderRadius: BorderRadius.circular(12),
            ),
            child:
                Icon(icon, color: isDark ? AppColors.purple : AppColors.navy),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style:
                        TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                Text(value,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: isDark ? Colors.white : AppColors.textDark)),
              ],
            ),
          )
        ],
      ),
    );
  }
}
