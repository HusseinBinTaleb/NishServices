import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:google_fonts/google_fonts.dart';
import 'main.dart'; // For AppColors and themeNotifier
import 'profile_page.dart';
import 'language_notifier.dart';
import 'app_strings.dart';
import 'notification_service.dart';
import 'services/tutorial_service.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  bool _notificationsEnabled = true;

  @override
  void initState() {
    super.initState();
    _loadPrefs();
  }

  Future<void> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _notificationsEnabled = prefs.getBool('notifications_enabled') ?? true;
    });
  }

  Future<void> _toggleNotifications(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('notifications_enabled', value);
    setState(() => _notificationsEnabled = value);

    if (value) {
      await NotificationService.subscribeToAllTopics();
    } else {
      await NotificationService.unsubscribeFromAllTopics();
    }
  }

  void _changeLanguage(String code) {
    // 1. Update UI Immediately
    languageNotifier.value = Locale(code);

    // 2. Persist in Background
    SharedPreferences.getInstance().then((prefs) {
      prefs.setString('languageCode', code);
    });
  }

  void _showLanguageDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(AppStrings.tr('language')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: const Text("English"),
              leading: Icon(
                languageNotifier.value.languageCode == 'en'
                    ? Icons.radio_button_checked
                    : Icons.radio_button_unchecked,
                color: languageNotifier.value.languageCode == 'en'
                    ? (Theme.of(context).brightness == Brightness.dark
                        ? AppColors.purple
                        : AppColors.navy)
                    : Colors.grey,
              ),
              onTap: () {
                _changeLanguage('en');
                Navigator.pop(ctx);
              },
            ),
            ListTile(
              title: const Text("Türkçe"),
              leading: Icon(
                languageNotifier.value.languageCode == 'tr'
                    ? Icons.radio_button_checked
                    : Icons.radio_button_unchecked,
                color: languageNotifier.value.languageCode == 'tr'
                    ? (Theme.of(context).brightness == Brightness.dark
                        ? AppColors.purple
                        : AppColors.navy)
                    : Colors.grey,
              ),
              onTap: () {
                _changeLanguage('tr');
                Navigator.pop(ctx);
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showChangePasswordDialog() {
    final currentPassCtrl = TextEditingController();
    final newPassCtrl = TextEditingController();
    bool loading = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogContext, setState) {
          // Note: We renamed 'context' to 'dialogContext' to avoid shadowing the class member 'context'.
          // This allows 'ScaffoldMessenger.of(context)' to use the Page's context, which matches the 'mounted' check.
          return AlertDialog(
            title: const Text("Change Password"),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: currentPassCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(
                      labelText: "Current Password",
                      prefixIcon: Icon(Icons.lock_outline)),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: newPassCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(
                      labelText: "New Password", prefixIcon: Icon(Icons.lock)),
                ),
              ],
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text("Cancel")),
              ElevatedButton(
                onPressed: loading
                    ? null
                    : () async {
                        if (currentPassCtrl.text.isEmpty ||
                            newPassCtrl.text.isEmpty) {
                          return;
                        }
                        setState(() => loading = true);
                        try {
                          final user = FirebaseAuth.instance.currentUser;
                          final cred = EmailAuthProvider.credential(
                              email: user!.email!,
                              password: currentPassCtrl.text);
                          await user.reauthenticateWithCredential(cred);
                          await user.updatePassword(newPassCtrl.text);
                          if (ctx.mounted) Navigator.pop(ctx);
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                    content:
                                        Text("Password updated successfully!"),
                                    backgroundColor: AppColors.success));
                          }
                        } catch (e) {
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                                content: Text("Error: $e"),
                                backgroundColor: AppColors.error));
                          }
                        } finally {
                          if (mounted) setState(() => loading = false);
                        }
                      },
                style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.navy,
                    foregroundColor: Colors.white),
                child: loading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white))
                    : const Text("Update"),
              )
            ],
          );
        },
      ),
    );
  }

  void _showAboutDialog() {
    showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
              title: const Text("About NishServices"),
              content: const Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                      "NishServices is the official campus companion app for Nişantaşı University students.\n\nVersion: 1.0.0"),
                  SizedBox(height: 10),
                  Text("© 2025 NishServices Team",
                      style: TextStyle(fontSize: 12, color: Colors.grey))
                ],
              ),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text("Close"))
              ],
            ));
  }

  Future<void> _deleteAccount() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;

      // 1. Delete from Firestore
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .delete();

      // 2. Delete Auth Account
      await user.delete();

      if (mounted) {
        Navigator.of(context).popUntil((route) => route.isFirst);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text("Account deleted successfully."),
            backgroundColor: Colors.red));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content:
                Text("Failed to delete account: $e. You may need to re-login."),
            backgroundColor: Colors.red));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final iconColor = isDark ? AppColors.purple : AppColors.navy;

    return Scaffold(
      appBar: AppBar(title: Text(AppStrings.tr('settings'))),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          // Section: Account
          Text("Account",
              style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey)),
          const SizedBox(height: 10),
          Card(
            elevation: 0,
            color: Theme.of(context).cardColor,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Column(
              children: [
                if (user != null) ...[
                  ListTile(
                    onTap: () => Navigator.push(context,
                        MaterialPageRoute(builder: (_) => const ProfilePage())),
                    leading: Icon(Icons.person, color: iconColor),
                    title: const Text("My Profile",
                        style: TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: const Text("Edit details & photo"),
                    trailing: const Icon(Icons.arrow_forward_ios, size: 14),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: Icon(Icons.lock_reset, color: iconColor),
                    title: const Text("Change Password",
                        style: TextStyle(fontWeight: FontWeight.bold)),
                    onTap: _showChangePasswordDialog,
                    trailing: const Icon(Icons.arrow_forward_ios, size: 14),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: Icon(Icons.logout, color: iconColor),
                    title: const Text("Sign Out",
                        style: TextStyle(
                            fontWeight: FontWeight.bold, color: Colors.red)),
                    onTap: () async {
                      await FirebaseAuth.instance.signOut();
                      if (context.mounted) {
                        Navigator.pop(context); // Go back if needed
                      }
                    },
                  ),
                  const Divider(height: 1),
                  // DELETE ACCOUNT (Store Requirement)
                  ListTile(
                    leading:
                        const Icon(Icons.delete_forever, color: Colors.red),
                    title: const Text("Delete Account",
                        style: TextStyle(
                            fontWeight: FontWeight.bold, color: Colors.red)),
                    onTap: () {
                      showDialog(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text("Delete Account?"),
                          content: const Text(
                              "This action is PERMANENT. All your data (tickets, notes, profile) will be erased.\n\nAre you sure?"),
                          actions: [
                            TextButton(
                                onPressed: () => Navigator.pop(ctx),
                                child: const Text("Cancel")),
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.red,
                                  foregroundColor: Colors.white),
                              onPressed: () async {
                                Navigator.pop(ctx);
                                await _deleteAccount();
                              },
                              child: const Text("Yes, Delete"),
                            )
                          ],
                        ),
                      );
                    },
                  ),
                ] else
                  ListTile(
                    leading: Icon(Icons.login, color: iconColor),
                    title: const Text("Log In",
                        style: TextStyle(fontWeight: FontWeight.bold)),
                    onTap: () => Navigator.pop(
                        context), // Assuming default is returning to home/login
                    trailing: const Icon(Icons.arrow_forward_ios, size: 14),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 25),

          // Section: General
          Text("General",
              style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey)),
          const SizedBox(height: 10),
          Card(
            elevation: 0,
            color: Theme.of(context).cardColor,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Column(
              children: [
                // Theme
                ListTile(
                  leading: Icon(Icons.dark_mode, color: iconColor),
                  title: Text(AppStrings.tr('dark_mode'),
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  trailing: Switch(
                    value: isDark,
                    activeTrackColor: AppColors.purple,
                    onChanged: (val) {
                      // 1. Update UI Immediately
                      themeNotifier.value =
                          val ? ThemeMode.dark : ThemeMode.light;

                      // 2. Save to Prefs in Background
                      SharedPreferences.getInstance().then((prefs) {
                        prefs.setBool('isDark', val);
                      });
                    },
                  ),
                ),
                const Divider(height: 1),
                // Language
                ListTile(
                  leading: Icon(Icons.language, color: iconColor),
                  title: Text(AppStrings.tr('language'),
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text(languageNotifier.value.languageCode == 'en'
                      ? 'English'
                      : 'Türkçe'),
                  trailing: const Icon(Icons.arrow_forward_ios, size: 14),
                  onTap: _showLanguageDialog,
                ),
                const Divider(height: 1),
                // Notifications
                ListTile(
                  leading: const Icon(Icons.notifications_active,
                      color: Colors.grey),
                  title: const Text("Notifications",
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  trailing: Switch(
                    value: _notificationsEnabled,
                    activeTrackColor: Colors.green,
                    activeThumbColor: Colors.white,
                    onChanged: _toggleNotifications,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 25),

          // Section: More
          Text("More",
              style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey)),
          const SizedBox(height: 10),
          Card(
            elevation: 0,
            color: Theme.of(context).cardColor,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Column(
              children: [
                ListTile(
                  leading: Icon(Icons.share, color: iconColor),
                  title: const Text("Share App Link",
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  trailing: const Icon(Icons.copy, size: 14),
                  onTap: () async {
                    await Clipboard.setData(const ClipboardData(
                        text: "https://nishservices-1673d.web.app"));
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                        content:
                            Text("Link Copied! Share it with your friends."),
                        backgroundColor: AppColors.success,
                        duration: Duration(seconds: 2),
                      ));
                    }
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(Icons.school, color: iconColor),
                  title: const Text("Reset Tutorial",
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  trailing: const Icon(Icons.refresh, size: 14),
                  onTap: () async {
                    await TutorialService().resetAll();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                          content: Text(
                              "All tutorials reset! Re-visit pages to see them."),
                          backgroundColor: AppColors.success));
                    }
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(Icons.info, color: iconColor),
                  title: const Text("About App",
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  trailing: const Icon(Icons.arrow_forward_ios, size: 14),
                  onTap: _showAboutDialog,
                ),
              ],
            ),
          ),

          const SizedBox(height: 30),
          Center(
            child: Text(
              "NishServices v1.0.0",
              style: TextStyle(color: Colors.grey.withValues(alpha: 0.5)),
            ),
          )
        ],
      ),
    );
  }
}
