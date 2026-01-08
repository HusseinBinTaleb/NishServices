import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/services.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter/foundation.dart'; // For kIsWeb and defaultTargetPlatform
import 'dart:async'; // For runZonedGuarded

import 'firebase_options.dart';
import 'home_page.dart';
import 'notifications_page.dart';
import 'notification_manager.dart';
import 'notification_service.dart';
import 'language_notifier.dart';

import 'settings_page.dart';

import 'professor_dashboard_page.dart';
import 'worker_dashboard_page.dart';
import 'package:showcaseview/showcaseview.dart';

// ============================================================================
// 1. GLOBAL CONFIGURATION & MAIN
// ============================================================================

final ValueNotifier<ThemeMode> themeNotifier = ValueNotifier(ThemeMode.light);
final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
    FlutterLocalNotificationsPlugin();

// 🔔 BACKGROUND NOTIFICATION HANDLER
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  debugPrint("Handling a background message: ${message.messageId}");
}

// 🔔 ANDROID NOTIFICATION CHANNEL
const AndroidNotificationChannel channel = AndroidNotificationChannel(
  'high_importance_channel', // id
  'High Importance Notifications', // title
  description:
      'This channel is used for important notifications.', // description
  importance: Importance.max,
  playSound: true,
  enableVibration: true,
);

void main() async {
  runZonedGuarded<Future<void>>(() async {
    WidgetsFlutterBinding.ensureInitialized();

    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarDividerColor: Colors.transparent,
      systemNavigationBarIconBrightness: Brightness.dark,
    ));

    // Initialize Firebase
    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    } catch (e) {
      await Firebase.initializeApp();
    }

    // Register ShowcaseView globally (New API)
    ShowcaseView.register();

    // --- SEEDING VERIFICATION SETTINGS (Fix for missing doc error) ---
    await _ensureVerificationSettings();
    // -----------------------------------------------------------------

    // --- SETUP ANALYTICS & CRASHLYTICS ---
    try {
      if (!kIsWeb &&
          (defaultTargetPlatform == TargetPlatform.android ||
              defaultTargetPlatform == TargetPlatform.iOS)) {
        FlutterError.onError =
            FirebaseCrashlytics.instance.recordFlutterFatalError;
      }
      // Analytics works on Web, Android, and iOS
      await FirebaseAnalytics.instance.logAppOpen();
    } catch (e) {
      debugPrint("Analytics/Crashlytics Init Note: $e");
    }
    // -------------------------------------

    // Initialize Local Notifications
    const AndroidInitializationSettings initializationSettingsAndroid =
        AndroidInitializationSettings('ic_notification');
    const InitializationSettings initializationSettings =
        InitializationSettings(
      android: initializationSettingsAndroid,
    );
    await flutterLocalNotificationsPlugin.initialize(initializationSettings);

    // 🔔 SETUP FIREBASE MESSAGING
    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

    // Theme setup
    final prefs = await SharedPreferences.getInstance();
    final isDark = prefs.getBool('isDark') ?? false;
    themeNotifier.value = isDark ? ThemeMode.dark : ThemeMode.light;

    // Language setup
    final langCode = prefs.getString('languageCode') ?? 'en';
    languageNotifier.value = Locale(langCode);

    runApp(const NishServicesApp());
  }, (error, stack) {
    if (!kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS)) {
      FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
    }
    debugPrint("🔥 Uncaught Error: $error");
  });
}

// Helper to seed settings if missing
Future<void> _ensureVerificationSettings() async {
  try {
    final docRef =
        FirebaseFirestore.instance.collection('app_metadata').doc('settings');
    final doc = await docRef.get();
    if (!doc.exists) {
      debugPrint("⚠️ Seeding Verification Settings...");
      await docRef.set({
        'professor_access_code': 'NISH_PROF_2024',
        'worker_access_codes': {
          'Help Center': 'NISH_WORK_HELP',
          'Student Affairs': 'NISH_WORK_STU',
          'International Office': 'NISH_WORK_INT',
          'Finance': 'NISH_WORK_FIN',
          'Printer Center': 'NISH_WORK_PRINT',
          'General Staff': 'NISH_WORK_GEN',
        }
      });
      debugPrint("✅ Seeding Validation Codes Complete.");
    }
  } catch (e) {
    debugPrint("Errors seeding settings: $e");
  }
}

// ============================================================================
// 2. APP COLORS & STYLES
// ============================================================================

class AppColors {
  // Brand Colors (Sugar & Navy)
  static const Color navy = Color(0xFF002147); // distinct deep navy
  static const Color blueAccent = Color(0xFF1E3A5F); // lighter navy
  static const Color background = Color(0xFFFAF9F6); // "Sugar" cream
  static const Color surface = Colors.white;

  // Dark Colors
  // Dark Colors - Dark Navy, White & Grey Palette
  static const Color darkBackground = Color(0xFF001221); // Deep Dark Navy
  static const Color darkSurface = Color(0xFF0D2339); // Lighter Navy for cards

  // Common
  static const Color success = Color(0xFF059669);
  static const Color warning = Color(0xFFD97706);
  static const Color error = Color(0xFFB91C1C);
  static const Color border = Color(0xFFE2E8F0);
  static const Color textDark = Color(0xFF002147); // Navy text
  static const Color textGrey = Color(0xFF64748B);
  static const Color purple = Color(0xFF8B5CF6);
}

class AppTextStyles {
  static TextStyle get header =>
      GoogleFonts.poppins(fontSize: 26, fontWeight: FontWeight.bold);
  static TextStyle get subHeader =>
      GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w600);
  static TextStyle get body => GoogleFonts.inter(fontSize: 14);
}

class AppTheme {
  static final ThemeData light = ThemeData(
    brightness: Brightness.light,
    scaffoldBackgroundColor: AppColors.background,
    primaryColor: AppColors.navy,
    useMaterial3: true,
    colorScheme: const ColorScheme.light(
        primary: AppColors.navy, surface: AppColors.surface),
    textTheme: GoogleFonts.poppinsTextTheme(),
    appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.background,
        elevation: 0,
        centerTitle: true,
        iconTheme: IconThemeData(color: AppColors.navy),
        titleTextStyle: TextStyle(
            color: AppColors.navy, fontSize: 18, fontWeight: FontWeight.w600)),
  );

  static final ThemeData dark = ThemeData(
    brightness: Brightness.dark,
    scaffoldBackgroundColor: AppColors.darkBackground,
    primaryColor: AppColors.blueAccent,
    useMaterial3: true,
    colorScheme: const ColorScheme.dark(
        primary: AppColors.blueAccent, surface: AppColors.darkSurface),
    textTheme: GoogleFonts.poppinsTextTheme(ThemeData.dark().textTheme),
    appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.darkBackground,
        elevation: 0,
        centerTitle: true,
        iconTheme: IconThemeData(color: Colors.white),
        titleTextStyle: TextStyle(
            color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600)),
  );
}

class NishServicesApp extends StatelessWidget {
  const NishServicesApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeNotifier,
      builder: (_, mode, __) {
        return ValueListenableBuilder<Locale>(
            valueListenable: languageNotifier,
            builder: (_, locale, __) {
              return MaterialApp(
                debugShowCheckedModeBanner: false,
                title: 'Nishservices',
                themeMode: mode,
                locale: locale,
                supportedLocales: const [Locale('en'), Locale('tr')],
                localizationsDelegates: const [
                  GlobalMaterialLocalizations.delegate,
                  GlobalWidgetsLocalizations.delegate,
                  GlobalCupertinoLocalizations.delegate,
                ],
                theme: AppTheme.light,
                darkTheme: AppTheme.dark,
                home: const SplashScreen(),
              );
            });
      },
    );
  }
}

// ============================================================================
// 3. REUSABLE CUSTOM WIDGETS
// ============================================================================

class CustomTextField extends StatefulWidget {
  final TextEditingController controller;
  final String label;
  final IconData icon;
  final bool isPassword;
  final int maxLines;

  const CustomTextField({
    super.key,
    required this.controller,
    required this.label,
    required this.icon,
    this.isPassword = false,
    this.maxLines = 1,
  });

  @override
  State<CustomTextField> createState() => _CustomTextFieldState();
}

class _CustomTextFieldState extends State<CustomTextField> {
  late bool _obscureText;

  @override
  void initState() {
    super.initState();
    _obscureText = widget.isPassword;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return TextField(
      controller: widget.controller,
      obscureText: _obscureText,
      maxLines: widget.maxLines,
      style: TextStyle(color: isDark ? Colors.white : AppColors.textDark),
      decoration: InputDecoration(
        labelText: widget.label,
        prefixIcon:
            Icon(widget.icon, color: isDark ? Colors.white70 : Colors.grey),
        // Password Visibility Toggle
        suffixIcon: widget.isPassword
            ? IconButton(
                icon: Icon(
                  _obscureText ? Icons.visibility_off : Icons.visibility,
                  color: isDark ? Colors.white70 : Colors.grey,
                ),
                onPressed: () {
                  setState(() {
                    _obscureText = !_obscureText;
                  });
                },
              )
            : null,
        filled: true,
        fillColor: isDark ? AppColors.darkSurface : Colors.white,
        contentPadding: const EdgeInsets.all(16),
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: AppColors.border)),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: AppColors.border)),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide(
                color: isDark ? AppColors.blueAccent : AppColors.navy,
                width: 2)),
      ),
    );
  }
}

class CustomButton extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;
  final Color? color;
  const CustomButton(
      {super.key, required this.text, required this.onPressed, this.color});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor:
              color ?? (isDark ? AppColors.blueAccent : AppColors.navy),
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          elevation: 2,
        ),
        child: onPressed == null
            ? const SizedBox(
                height: 20,
                width: 20,
                child: CircularProgressIndicator(
                    color: Colors.white, strokeWidth: 2))
            : Text(text,
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
      ),
    );
  }
}

class SectionHeader extends StatelessWidget {
  final String title;
  const SectionHeader({super.key, required this.title});
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.only(bottom: 15, top: 10),
      child: Text(title.toUpperCase(),
          style: GoogleFonts.inter(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: Colors.grey,
              letterSpacing: 1.5)));
}

class FadeInUp extends StatefulWidget {
  final Widget child;
  final int delay;
  const FadeInUp({super.key, required this.child, this.delay = 0});
  @override
  State<FadeInUp> createState() => _FadeInUpState();
}

class _FadeInUpState extends State<FadeInUp>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _fade;
  late Animation<Offset> _slide;
  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 800));
    _fade = Tween<double>(begin: 0.0, end: 1.0)
        .animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeOut));
    _slide = Tween<Offset>(begin: const Offset(0, 0.2), end: Offset.zero)
        .animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeOut));
    Future.delayed(Duration(milliseconds: widget.delay), () {
      if (mounted) {
        _ctrl.forward();
      }
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
      opacity: _fade,
      child: SlideTransition(position: _slide, child: widget.child));
}

// ============================================================================
// 4. SCREENS: SPLASH & ONBOARDING
// ============================================================================

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _initializeAndNavigate();
  }

  Future<void> _initializeAndNavigate() async {
    // 1. Initialize Services concurrently
    // We launch these tasks but don't strictly wait for them to visually block
    // the splash screen for too long, but we do need the 'seen' check.

    final minSplashDuration =
        Future.delayed(const Duration(milliseconds: 1500)); // Reduced from 2s

    // A. Check Onboarding (Critical)
    final checkOnboarding = SharedPreferences.getInstance()
        .then((prefs) => prefs.getBool('onboarding_seen') ?? false);

    // B. Init Notifications (Background - Fire and Forget / Timeout)
    // We do NOT want to block app start if user ignores permission prompt or OS blocks it.
    NotificationService.initialize().then((_) async {
      try {
        await flutterLocalNotificationsPlugin
            .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin>()
            ?.createNotificationChannel(channel);
      } catch (e) {
        debugPrint("Notification channel creation failed: $e");
      }
    }).catchError((e) {
      debugPrint("Notification init failed: $e");
    });

    // Wait for Critical tasks only (Splash Delay + Onboarding Check)
    final results = await Future.wait([minSplashDuration, checkOnboarding]);
    final bool seen = results[1] as bool;

    if (mounted) {
      Navigator.pushReplacement(
          context,
          MaterialPageRoute(
              builder: (_) =>
                  seen ? const AuthWrapper() : const OnboardingScreen()));
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.surface,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
                padding: const EdgeInsets.all(20),
                child: Image.asset('assets/splash_logo.png',
                    width: 250) // NEW SPLASH LOGO
                ),
          ],
        ),
      ),
    );
  }
}

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});
  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;
  final List<Map<String, dynamic>> _pages = [
    {
      "title": "Welcome",
      "desc": "Your all-in-one digital campus companion.",
      "icon": Icons.school_outlined
    },
    {
      "title": "Smart Queue",
      "desc": "Join queues remotely and save time.",
      "icon": Icons.hourglass_empty_rounded
    },
    {
      "title": "Shuttle Service",
      "desc": "Track university buses in real-time.",
      "icon": Icons.directions_bus_filled_rounded
    },
    {
      "title": "Find a Mentor",
      "desc": "Connect with experienced students for guidance.",
      "icon": Icons.people_alt_rounded
    },
    {
      "title": "NishBot",
      "desc": "Ask NishBot about anything, anytime.",
      "icon": Icons.smart_toy_outlined
    },
    {
      "title": "Study Notes",
      "desc": "Keep your lecture notes organized and handy.",
      "icon": Icons.edit_note_rounded
    },
    {
      "title": "Stay Updated",
      "desc": "Receive real-time alerts and announcements.",
      "icon": Icons.notifications_active_outlined
    },
  ];

  Future<void> _finish() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('onboarding_seen', true);
    if (mounted) {
      Navigator.pushReplacement(
          context, MaterialPageRoute(builder: (_) => const AuthWrapper()));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            Align(
                alignment: Alignment.topRight,
                child: TextButton(
                    onPressed: _finish,
                    child: const Text("SKIP",
                        style: TextStyle(color: Colors.grey)))),
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                onPageChanged: (idx) => setState(() => _currentPage = idx),
                itemCount: _pages.length,
                itemBuilder: (context, index) => Padding(
                  padding: const EdgeInsets.all(40),
                  child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (index == 0)
                          Image.asset('assets/logo.png',
                              height: 120) // Use Logo for first slide
                        else
                          Icon(_pages[index]['icon'],
                              size: 100, color: Colors.blueGrey),
                        const SizedBox(height: 40),
                        FadeInUp(
                            child: Text(_pages[index]['title'],
                                style: AppTextStyles.header
                                    .copyWith(color: Colors.black))),
                        const SizedBox(height: 20),
                        FadeInUp(
                            delay: 200,
                            child: Text(_pages[index]['desc'],
                                textAlign: TextAlign.center,
                                style: AppTextStyles.body
                                    .copyWith(color: Colors.grey))),
                      ]),
                ),
              ),
            ),
            Padding(
                padding: const EdgeInsets.all(30),
                child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                          children: List.generate(
                              _pages.length,
                              (i) => AnimatedContainer(
                                  duration: const Duration(milliseconds: 300),
                                  margin: const EdgeInsets.only(right: 5),
                                  height: 8,
                                  width: _currentPage == i ? 20 : 8,
                                  decoration: BoxDecoration(
                                      color: _currentPage == i
                                          ? AppColors.navy
                                          : Colors.grey.shade300,
                                      borderRadius:
                                          BorderRadius.circular(4))))),
                      FloatingActionButton(
                          onPressed: () => _currentPage == _pages.length - 1
                              ? _finish()
                              : _pageController.nextPage(
                                  duration: const Duration(milliseconds: 500),
                                  curve: Curves.ease),
                          backgroundColor: AppColors.navy,
                          child: const Icon(Icons.arrow_forward,
                              color: Colors.white)),
                    ]))
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// 5. AUTHENTICATION & ROLE MANAGEMENT
// ============================================================================

class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});
  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
              body: Center(child: CircularProgressIndicator()));
        }
        if (snapshot.hasData) {
          return const NotificationManager(child: RoleResolver());
        }
        return const LoginScreen();
      },
    );
  }
}

class RoleResolver extends StatefulWidget {
  const RoleResolver({super.key});

  @override
  State<RoleResolver> createState() => _RoleResolverState();
}

class _RoleResolverState extends State<RoleResolver> {
  late Future<DocumentSnapshot> _userFuture;

  @override
  void initState() {
    super.initState();
    final uid = FirebaseAuth.instance.currentUser!.uid;
    _userFuture = FirebaseFirestore.instance.collection('users').doc(uid).get();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<DocumentSnapshot>(
      future: _userFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
              body: Center(child: CircularProgressIndicator()));
        }

        if (snapshot.hasError) {
          // Show error screen instead of silently looping
          return Scaffold(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(20.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.error_outline,
                        color: Colors.red, size: 48),
                    const SizedBox(height: 16),
                    const Text("Database Connection Error",
                        style: TextStyle(
                            fontSize: 18, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    const Text(
                        "This is likely a browser cache issue. Please try refreshing the page or clearing your browser cache.",
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.grey)),
                    Text("Error: ${snapshot.error}",
                        textAlign: TextAlign.center,
                        style:
                            const TextStyle(fontSize: 10, color: Colors.grey)),
                    const SizedBox(height: 24),
                    ElevatedButton(
                      onPressed: () {
                        FirebaseAuth.instance.signOut();
                        // Ideally we would force a reload here, but signOut triggers a rebuild
                      },
                      child: const Text("Log Out & Retry"),
                    )
                  ],
                ),
              ),
            ),
          );
        }

        if (!snapshot.hasData || !snapshot.data!.exists) {
          // If simply no data found (not an error), then sign out
          FirebaseAuth.instance.signOut();
          return const LoginScreen();
        }
        final data = snapshot.data!.data() as Map<String, dynamic>;
        return MainLayout(role: data['role'] ?? 'student');
      },
    );
  }
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _pass = TextEditingController();
  bool _loading = false;

  Future<void> _login() async {
    if (_email.text.isEmpty || _pass.text.isEmpty) {
      return;
    }
    setState(() => _loading = true);
    try {
      await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: _email.text.trim(), password: _pass.text.trim());
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text("Login Failed"), backgroundColor: AppColors.error));
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _resetPassword() async {
    final emailCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Reset Password"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
                "Enter your email address and we'll send you a link to reset your password."),
            const SizedBox(height: 16),
            TextField(
              controller: emailCtrl,
              decoration: const InputDecoration(
                labelText: "Email",
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.email),
              ),
              keyboardType: TextInputType.emailAddress,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            onPressed: () async {
              if (emailCtrl.text.trim().isEmpty) return;
              try {
                debugPrint(
                    "📨 Sending Reset Email to: ${emailCtrl.text.trim()}");
                await FirebaseAuth.instance
                    .sendPasswordResetEmail(email: emailCtrl.text.trim());
                debugPrint("✅ Firebase Reset Email SUCCESS");
                if (ctx.mounted) {
                  Navigator.pop(ctx);
                }
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                      content: Text("Reset link sent! Check your email."),
                      backgroundColor: AppColors.success));
                }
              } catch (e) {
                if (ctx.mounted) {
                  Navigator.pop(ctx);
                }
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                      content: Text("Error: $e"),
                      backgroundColor: AppColors.error));
                }
              }
            },
            style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.navy, foregroundColor: Colors.white),
            child: const Text("Send Link"),
          ),
        ],
      ),
    );
  }

  void _showRoleSelectionDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Select Account Type"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildRoleOption(ctx, "Student", Icons.school, "student"),
            _buildRoleOption(
                ctx, "Professor", Icons.person_outline, "professor"),
            _buildRoleOption(ctx, "Employee", Icons.badge, "worker"),
          ],
        ),
      ),
    );
  }

  Widget _buildRoleOption(
      BuildContext ctx, String label, IconData icon, String roleKey) {
    return ListTile(
      leading: Icon(icon, color: AppColors.navy),
      title: Text(label),
      onTap: () {
        Navigator.pop(ctx);
        Navigator.push(
            context,
            MaterialPageRoute(
                builder: (_) => SignUpScreen(initialRole: roleKey)));
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(32),
          child: Column(
            children: [
              Image.asset('assets/login_logo.png', height: 100), // LOGIN LOGO
              const SizedBox(height: 20),
              FadeInUp(
                  child: Text("Welcome",
                      textAlign: TextAlign.center,
                      style:
                          AppTextStyles.header.copyWith(color: Colors.black))),
              const SizedBox(height: 10),
              FadeInUp(
                  delay: 100,
                  child: Text("Sign in to access your portal",
                      textAlign: TextAlign.center,
                      style: AppTextStyles.body.copyWith(color: Colors.grey))),
              const SizedBox(height: 40),
              CustomTextField(
                  controller: _email,
                  label: "Email",
                  icon: Icons.email_outlined),
              const SizedBox(height: 20),
              CustomTextField(
                  controller: _pass,
                  label: "Password",
                  icon: Icons.lock_outline,
                  isPassword: true),
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: _resetPassword,
                  child: const Text("Forgot Password?",
                      style: TextStyle(
                          color: Colors.grey, fontWeight: FontWeight.w600)),
                ),
              ),
              const SizedBox(height: 20),
              CustomButton(text: "LOGIN", onPressed: _loading ? null : _login),
              const SizedBox(height: 20),
              TextButton(
                  onPressed: _showRoleSelectionDialog,
                  child: const Text("Create Account",
                      style: TextStyle(
                          color: AppColors.navy, fontWeight: FontWeight.bold))),
            ],
          ),
        ),
      ),
    );
  }
}

class SignUpScreen extends StatefulWidget {
  final String? initialRole;
  const SignUpScreen({super.key, this.initialRole});
  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _pass = TextEditingController();
  final _id = TextEditingController();
  final _code = TextEditingController();

  String _role = 'student';

  @override
  void initState() {
    super.initState();
    if (widget.initialRole != null) {
      _role = widget.initialRole!;
      // Adjust default worker department if user selected worker
      if (_role == 'worker' && _workerDept == 'Help Center') {
        // keep default
      }
    }

    // Initialize with first faculty and its first major
    _dept = facultiesAndDepartments.keys.first;
    _major = facultiesAndDepartments[_dept]!.first;
  }

  // Faculty & Department Data
  final Map<String, List<String>> facultiesAndDepartments = {
    'Faculty of Engineering and Architecture': [
      'Computer Engineering',
      'Software Engineering',
      'Civil Engineering',
      'Electrical and Electronics Engineering',
      'Mechanical Engineering',
      'Mechatronics Engineering',
      'Industrial Engineering',
      'AI Engineering',
      'Molecular Biology & Genetics',
      'Architecture',
      'Interior Architecture',
    ],
    'Faculty of Econ, Admin & Social Sciences': [
      'Business Administration',
      'International Relations',
      'Psychology',
      'New Media and Communication',
      'International Trade and Logistics',
      'Finance and Banking',
      'Management Information Systems',
      'Political Science and Public Administration',
      'Sociology',
      'Economics',
      'Aviation Management',
      'English Language and Literature',
      'English Translation and Interpretation',
    ],
    'Faculty of Health Sciences': [
      'Nursing',
      'Physiotherapy and Rehabilitation',
      'Nutrition & Dietetics',
      'Speech and Language Therapy',
      'Midwifery',
    ],
    'Faculty of Art and Design': [
      'Interior Architecture & Environmental Design',
      'Graphic Design',
      'Gastronomy and Culinary Arts',
      'Radio, TV & Cinema',
      'Digital Game Design',
      'Fashion Design',
      'Music',
      'Performing Arts',
    ],
    'Faculty of Medicine': ['Medicine'],
    'Faculty of Dentistry': ['Dentistry'],
    'Faculty of Law': ['Law'],
  };

  late String _dept;
  late String _major;

  // Worker Departments
  String _workerDept = 'Help Center';
  final List<String> workerDepts = [
    'Help Center',
    'Student Affairs',
    'International Office',
    'Finance',
    'Printer Center',
    'General Staff'
  ];

  bool _loading = false;

  void _onFacultyChanged(String? newFaculty) {
    if (newFaculty != null) {
      setState(() {
        _dept = newFaculty;
        _major = facultiesAndDepartments[newFaculty]!.first;
      });
    }
  }

  Future<void> _register() async {
    if (_name.text.isEmpty || _email.text.isEmpty || _pass.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text("All fields are required"),
          backgroundColor: AppColors.error));
      return;
    }

    // STRONG PASSWORD VALIDATION
    final password = _pass.text;
    final hasMinLength = password.length >= 8;
    final hasUppercase = password.contains(RegExp(r'[A-Z]'));
    final hasLowercase = password.contains(RegExp(r'[a-z]'));
    final hasDigits = password.contains(RegExp(r'[0-9]'));
    final hasSpecialCharacters =
        password.contains(RegExp(r'[!@#$%^&*(),.?":{}|<>]'));

    if (!hasMinLength ||
        !hasUppercase ||
        !hasLowercase ||
        !hasDigits ||
        !hasSpecialCharacters) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text(
          "Password must be strong:\n- At least 8 characters\n- Uppercase & Lowercase letters\n- A number\n- A special character (!@#\$...)",
        ),
        backgroundColor: AppColors.error,
        duration: Duration(seconds: 5),
      ));
      return;
    }

    // STRICT EMAIL VALIDATION
    final emailInput = _email.text.trim().toLowerCase();

    // ACCESS CODE VALIDATION (FIRESTORE w/ FALLBACK)
    if (_role != 'student') {
      setState(() => _loading = true);

      String? requiredCode;

      // 1. Try Fetching from Firestore
      try {
        final settingsDoc = await FirebaseFirestore.instance
            .collection('app_metadata')
            .doc('settings')
            .get();

        if (settingsDoc.exists) {
          final data = settingsDoc.data() as Map<String, dynamic>;
          if (_role == 'professor') {
            requiredCode = data['professor_access_code'];
          } else if (_role == 'worker') {
            final workerCodes =
                data['worker_access_codes'] as Map<String, dynamic>?;
            requiredCode = workerCodes?[_workerDept];
          }
        }
      } catch (e) {
        debugPrint("Verify fetch failed, using defaults: $e");
      }

      // 2. Fail-safe: Use Hardcoded Defaults if DB failed or empty
      if (requiredCode == null) {
        if (_role == 'admin') {
          requiredCode = 'NISH_ADMIN_2024';
        } else if (_role == 'professor') {
          requiredCode = 'NISH_PROF_2024';
        } else if (_role == 'worker') {
          const defaults = {
            'Help Center': 'NISH_WORK_HELP',
            'Student Affairs': 'NISH_WORK_STU',
            'International Office': 'NISH_WORK_INT',
            'Finance': 'NISH_WORK_FIN',
            'Printer Center': 'NISH_WORK_PRINT',
            'General Staff': 'NISH_WORK_GEN',
          };
          requiredCode = defaults[_workerDept];
        }
      }

      if (requiredCode == null) {
        // Should rarely happen unless code structure changes
        setState(() => _loading = false);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text("System Error: Unknown role/dept config."),
              backgroundColor: AppColors.error));
        }
        return;
      }

      if (_code.text.trim() != requiredCode) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text("Invalid Access Code"),
              backgroundColor: AppColors.error));
        }
        setState(() => _loading = false);
        return;
      }

      // Success - continue
    }

    if (_role == 'student') {
      // Rule: [Student ID]@std.nisantasi.edu.tr
      final expectedEmail = "${_id.text.trim()}@std.nisantasi.edu.tr";
      if (emailInput != expectedEmail) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text("Student email must be: $expectedEmail"),
              backgroundColor: AppColors.error));
        }
        return;
      }
    } else {
      // Rule: Must be @nisantasi.edu.tr (Faculty/Staff)
      if (!emailInput.endsWith("@nisantasi.edu.tr") ||
          emailInput.contains("@std.nisantasi.edu.tr")) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text("Staff email must end with @nisantasi.edu.tr"),
              backgroundColor: AppColors.error));
        }
        return;
      }
    }

    if (!_loading) setState(() => _loading = true);

    // For Student/Professor: Dept = FacultyName, Major = DepartmentName
    // For Worker: Dept = WorkerDeptName, Major = null
    String finalDepartment = (_role == 'worker') ? _workerDept : _dept;
    String? finalMajor = (_role == 'worker') ? null : _major;

    try {
      UserCredential cr = await FirebaseAuth.instance
          .createUserWithEmailAndPassword(
              email: _email.text.trim(), password: _pass.text.trim());
      await FirebaseFirestore.instance
          .collection('users')
          .doc(cr.user!.uid)
          .set({
        'uid': cr.user!.uid,
        'name': _name.text.trim(),
        'email': _email.text.trim(),
        'university_id': _id.text.trim(),
        'role': _role,
        'department': finalDepartment, // Stores Faculty Name for academic roles
        'major': finalMajor, // Stores Major/Dept Name for academic roles
        'photoUrl': '',
        'created_at': FieldValue.serverTimestamp(),
      });
      if (mounted) {
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(e.toString()), backgroundColor: AppColors.error));
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Create Profile")),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            DropdownButtonFormField<String>(
                initialValue: _role,
                decoration: const InputDecoration(
                    labelText: "I am a...", border: OutlineInputBorder()),
                items: ['student', 'professor', 'worker']
                    .map((e) => DropdownMenuItem(
                        value: e, child: Text(e.toUpperCase())))
                    .toList(),
                onChanged: widget.initialRole != null
                    ? null // Disable if pre-selected
                    : (v) => setState(() => _role = v!)),
            const SizedBox(height: 15),

            // Worker Logic
            if (_role == 'worker')
              DropdownButtonFormField<String>(
                  initialValue: _workerDept,
                  decoration: const InputDecoration(
                      labelText: "Office / Unit", border: OutlineInputBorder()),
                  items: workerDepts
                      .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                      .toList(),
                  onChanged: (v) => setState(() => _workerDept = v!))

            // Professor & Student Logic (Identical now)
            else ...[
              // FACULTY SELECTION
              DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: _dept,
                  decoration: const InputDecoration(
                      labelText: "Faculty", border: OutlineInputBorder()),
                  items: facultiesAndDepartments.keys
                      .map((e) => DropdownMenuItem(
                          value: e,
                          child: Text(e, overflow: TextOverflow.ellipsis)))
                      .toList(),
                  onChanged: _onFacultyChanged),
              const SizedBox(height: 15),

              // MAJOR / DEPARTMENT SELECTION
              DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: _major,
                  decoration: const InputDecoration(
                      labelText: "Major Department",
                      border: OutlineInputBorder()),
                  items: facultiesAndDepartments[_dept]!
                      .map((e) => DropdownMenuItem(
                          value: e,
                          child: Text(e, overflow: TextOverflow.ellipsis)))
                      .toList(),
                  onChanged: (v) => setState(() => _major = v!)),
            ],

            const SizedBox(height: 15),
            CustomTextField(
                controller: _name, label: "Full Name", icon: Icons.person),
            const SizedBox(height: 15),
            CustomTextField(
                controller: _email, label: "Email", icon: Icons.email),
            const SizedBox(height: 15),
            CustomTextField(
                controller: _id,
                label: "University ID / Staff ID",
                icon: Icons.badge),
            const SizedBox(height: 15),
            CustomTextField(
                controller: _pass,
                label: "Password",
                icon: Icons.lock,
                isPassword: true),
            const SizedBox(height: 15),

            if (_role != 'student') ...[
              CustomTextField(
                  controller: _code, label: "Access Code", icon: Icons.vpn_key),
              const SizedBox(height: 15),
            ],

            const SizedBox(height: 30),
            CustomButton(
                text: "REGISTER",
                onPressed: _loading ? null : _register,
                color: AppColors.success),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// 6. MAIN LAYOUT
// ============================================================================

class MainLayout extends StatefulWidget {
  final String role;
  const MainLayout({super.key, required this.role});
  @override
  State<MainLayout> createState() => _MainLayoutState();
}

class _MainLayoutState extends State<MainLayout> {
  int _idx = 1; // Default to Home (Center)
  late final PageController _pageController;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: _idx);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  List<Widget> _buildPages() {
    if (widget.role == 'professor') {
      return [
        const KeepAliveWrapper(child: NotificationsPage()),
        const KeepAliveWrapper(child: ProfessorDashboard()),
        // Removed AiChatPage as per user request
        const KeepAliveWrapper(child: SettingsPage())
      ];
    } else if (widget.role == 'student' || widget.role == 'admin') {
      return [
        const KeepAliveWrapper(child: NotificationsPage()),
        const KeepAliveWrapper(child: HomePage()),
        // Removed AiChatPage as per user request
        const KeepAliveWrapper(child: SettingsPage())
      ];
    } else {
      // Worker
      return [
        const KeepAliveWrapper(child: NotificationsPage()),
        const KeepAliveWrapper(child: WorkerDashboard()),
        // Removed AiChatPage as per user request
        const KeepAliveWrapper(child: SettingsPage())
      ];
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pages = _buildPages();

    return Scaffold(
      extendBody: true, // Key for floating effect
      body: PageView(
        controller: _pageController,
        physics:
            const NeverScrollableScrollPhysics(), // Disable swipe to avoid conflict with maps/lists
        children: pages,
      ),
      bottomNavigationBar: Container(
        margin: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        decoration: BoxDecoration(
          color: isDark
              ? AppColors.darkSurface.withValues(alpha: 0.8)
              : Colors.white.withValues(alpha: 0.8),
          borderRadius: BorderRadius.circular(30),
          boxShadow: [
            BoxShadow(
              color: AppColors.navy.withValues(alpha: 0.15),
              blurRadius: 20,
              offset: const Offset(0, 10),
            )
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(30),
          child: BottomNavigationBar(
            currentIndex: _idx,
            onTap: (i) {
              setState(() => _idx = i);
              _pageController.jumpToPage(i);
            },
            type: BottomNavigationBarType.fixed,
            backgroundColor:
                Colors.transparent, // Transparent to show container color
            elevation: 0, // Remove built-in shadow
            selectedItemColor: isDark ? AppColors.purple : AppColors.navy,
            unselectedItemColor: AppColors.textGrey,
            showUnselectedLabels: false,
            showSelectedLabels: false,
            iconSize: 28,
            items: (widget.role == 'student' || widget.role == 'admin')
                ? const [
                    BottomNavigationBarItem(
                        icon: Icon(Icons.notifications_active_rounded),
                        label: "Notifications"),
                    BottomNavigationBarItem(
                        icon: Icon(Icons.home_rounded), label: "Home"),
                    BottomNavigationBarItem(
                        icon: Icon(Icons.settings_rounded), label: "Settings"),
                  ]
                : (widget.role == 'professor')
                    ? const [
                        BottomNavigationBarItem(
                            icon: Icon(Icons.notifications_active_rounded),
                            label: "Notifications"),
                        BottomNavigationBarItem(
                            icon: Icon(Icons.dashboard_customize_rounded),
                            label: "Dashboard"), // Distinct icon for Prof
                        BottomNavigationBarItem(
                            icon: Icon(Icons.settings_rounded),
                            label: "Settings"),
                      ]
                    : const [
                        BottomNavigationBarItem(
                            icon: Icon(Icons.notifications_active_rounded),
                            label: "Notifications"),
                        BottomNavigationBarItem(
                            icon: Icon(Icons.dashboard_rounded),
                            label: "Dashboard"),
                        BottomNavigationBarItem(
                            icon: Icon(Icons.settings_rounded),
                            label: "Settings"),
                      ],
          ),
        ),
      ),
    );
  }
}

class KeepAliveWrapper extends StatefulWidget {
  final Widget child;
  const KeepAliveWrapper({super.key, required this.child});
  @override
  State<KeepAliveWrapper> createState() => _KeepAliveWrapperState();
}

class _KeepAliveWrapperState extends State<KeepAliveWrapper>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

// ============================================================================
// 7. AI CHAT PAGE
// ============================================================================

// ============================================================================
// 8. DASHBOARDS
// ============================================================================

// WorkerDashboard is now in worker_dashboard_page.dart

// ============================================================================
// 10. CONTACT SUPPORT
// ============================================================================

class ContactPage extends StatefulWidget {
  const ContactPage({super.key});
  @override
  State<ContactPage> createState() => _ContactPageState();
}

class _ContactPageState extends State<ContactPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final _msg = TextEditingController();
  final _subject = TextEditingController();
  bool _isSending = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  Future<void> _send() async {
    if (_msg.text.trim().isEmpty || _subject.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text("Please fill in all fields"),
          backgroundColor: Colors.red));
      return;
    }

    setState(() => _isSending = true);

    try {
      await FirebaseFirestore.instance.collection('support_tickets').add({
        'uid': FirebaseAuth.instance.currentUser!.uid,
        'subject': _subject.text.trim(),
        'message': _msg.text.trim(),
        'status': 'Pending',
        'timestamp': FieldValue.serverTimestamp()
      });

      _subject.clear();
      _msg.clear();
      _tabController.animateTo(1); // Switch to My Tickets tab

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text("Ticket Sent Successfully!"),
            backgroundColor: AppColors.success));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text("Error: $e"), backgroundColor: Colors.red));
      }
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // ignore: unused_local_variable
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text("Support Center"),
        bottom: TabBar(
            controller: _tabController,
            indicatorColor: isDark ? Colors.white : AppColors.navy,
            labelColor: isDark ? Colors.white : AppColors.navy,
            unselectedLabelColor: isDark ? Colors.white70 : Colors.grey,
            tabs: const [
              Tab(text: "New Ticket", icon: Icon(Icons.edit_note)),
              Tab(text: "My Tickets", icon: Icon(Icons.history)),
            ]),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          // TAB 1: NEW TICKET
          SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Contact Info Cards
                Row(
                  children: [
                    Expanded(
                      child: _buildInfoCard(
                          icon: Icons.email,
                          title: "Email Us",
                          subtitle: "support@nish.edu.tr",
                          color: Colors.blue,
                          context: context),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: _buildInfoCard(
                          icon: Icons.phone,
                          title: "Call Us",
                          subtitle: "+90 212 210 1010",
                          color: Colors.green,
                          context: context),
                    ),
                  ],
                ),
                const SizedBox(height: 30),

                const Text("Submit a Request",
                    style:
                        TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 5),
                const Text("We usually respond within 24 hours.",
                    style: TextStyle(color: Colors.grey)),
                const SizedBox(height: 20),

                CustomTextField(
                    controller: _subject, label: "Subject", icon: Icons.title),
                const SizedBox(height: 15),
                CustomTextField(
                    controller: _msg,
                    label: "Message",
                    icon: Icons.message,
                    maxLines: 5),
                const SizedBox(height: 25),

                SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton.icon(
                        onPressed: _isSending ? null : _send,
                        style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.navy,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12))),
                        icon: _isSending
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.white))
                            : const Icon(Icons.send),
                        label:
                            Text(_isSending ? "Sending..." : "Submit Ticket"))),
              ],
            ),
          ),

          // TAB 2: MY TICKETS
          StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('support_tickets')
                  .where('uid',
                      isEqualTo: FirebaseAuth.instance.currentUser!.uid)
                  .snapshots(),
              builder: (ctx, snap) {
                if (snap.hasError) {
                  return Center(child: Text("Error: ${snap.error}"));
                }
                if (snap.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                // Client-side sorting
                final docs = snap.data!.docs.toList();
                docs.sort((a, b) {
                  final tA =
                      (a['timestamp'] as Timestamp?)?.toDate() ?? DateTime(0);
                  final tB =
                      (b['timestamp'] as Timestamp?)?.toDate() ?? DateTime(0);
                  return tB.compareTo(tA);
                });

                if (docs.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.confirmation_number_outlined,
                            size: 80, color: Colors.grey.shade300),
                        const SizedBox(height: 20),
                        Text("No tickets yet",
                            style: TextStyle(
                                fontSize: 18, color: Colors.grey.shade400)),
                        const SizedBox(height: 10),
                        TextButton(
                          onPressed: () => _tabController.animateTo(0),
                          child: const Text("Create your first ticket"),
                        )
                      ],
                    ),
                  );
                }

                return ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: docs.length,
                    itemBuilder: (ctx, i) {
                      final data = docs[i].data() as Map<String, dynamic>;
                      final status = data['status'] ?? 'Pending';
                      final isResolved = status == 'Resolved';
                      final hasReply = data['reply'] != null;

                      return Card(
                        elevation: 2,
                        margin: const EdgeInsets.only(bottom: 12),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: BorderSide(
                                color: isResolved
                                    ? Colors.green.withValues(alpha: 0.3)
                                    : Colors.orange.withValues(alpha: 0.3))),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => _showTicketDetails(context, data),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 4),
                                      decoration: BoxDecoration(
                                          color: isResolved
                                              ? Colors.green
                                                  .withValues(alpha: 0.1)
                                              : Colors.orange
                                                  .withValues(alpha: 0.1),
                                          borderRadius:
                                              BorderRadius.circular(8)),
                                      child: Text(status.toUpperCase(),
                                          style: TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.bold,
                                              color: isResolved
                                                  ? Colors.green
                                                  : Colors.orange)),
                                    ),
                                    const Spacer(),
                                    if (hasReply)
                                      const Row(
                                        children: [
                                          Icon(Icons.mark_email_unread,
                                              size: 16, color: AppColors.navy),
                                          SizedBox(width: 4),
                                          Text("New Reply",
                                              style: TextStyle(
                                                  fontSize: 12,
                                                  color: AppColors.navy,
                                                  fontWeight: FontWeight.bold))
                                        ],
                                      )
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Text(data['subject'] ?? "No Subject",
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16)),
                                const SizedBox(height: 4),
                                Text(data['message'] ?? "",
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style:
                                        TextStyle(color: Colors.grey.shade600))
                              ],
                            ),
                          ),
                        ),
                      );
                    });
              })
        ],
      ),
    );
  }

  Widget _buildInfoCard(
      {required IconData icon,
      required String title,
      required String subtitle,
      required Color color,
      required BuildContext context}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
          color: isDark ? AppColors.darkSurface : Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 10,
                offset: const Offset(0, 4))
          ]),
      child: Column(
        children: [
          CircleAvatar(
            backgroundColor: color.withValues(alpha: 0.1),
            child: Icon(icon, color: color),
          ),
          const SizedBox(height: 10),
          Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          FittedBox(
              child: Text(subtitle,
                  style: const TextStyle(fontSize: 12, color: Colors.grey))),
        ],
      ),
    );
  }

  void _showTicketDetails(BuildContext context, Map<String, dynamic> data) {
    showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
        builder: (ctx) => DraggableScrollableSheet(
              initialChildSize: 0.7,
              maxChildSize: 0.9,
              minChildSize: 0.5,
              expand: false,
              builder: (ctx, scrollController) => SingleChildScrollView(
                controller: scrollController,
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                          width: 40,
                          height: 4,
                          margin: const EdgeInsets.only(bottom: 20),
                          decoration: BoxDecoration(
                              color: Colors.grey.shade300,
                              borderRadius: BorderRadius.circular(2))),
                    ),
                    Text(data['subject'] ?? "Ticket Details",
                        style: const TextStyle(
                            fontSize: 22, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        const Icon(Icons.info_outline,
                            size: 16, color: Colors.grey),
                        const SizedBox(width: 6),
                        Text("Status: ${data['status']}",
                            style: const TextStyle(color: Colors.grey)),
                      ],
                    ),
                    const Divider(height: 30),
                    const Text("Your Message",
                        style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: AppColors.navy)),
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                          color: Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(12)),
                      child: Text(data['message'] ?? "",
                          style: const TextStyle(fontSize: 16)),
                    ),
                    const SizedBox(height: 30),
                    if (data['reply'] != null) ...[
                      const Row(
                        children: [
                          Icon(Icons.support_agent, color: Colors.green),
                          SizedBox(width: 8),
                          Text("Support Team Reply",
                              style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.green,
                                  fontSize: 18)),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                            color: Colors.green.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                                color: Colors.green.withValues(alpha: 0.3))),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(data['reply'] ?? "",
                                style: const TextStyle(fontSize: 16)),
                            if (data['replyTimestamp'] != null) ...[
                              const SizedBox(height: 10),
                              Text("Replied recently",
                                  style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.green.shade700,
                                      fontStyle: FontStyle.italic))
                            ]
                          ],
                        ),
                      ),
                    ] else ...[
                      Center(
                        child: Column(
                          children: [
                            Icon(Icons.hourglass_empty,
                                size: 40, color: Colors.grey.shade300),
                            const SizedBox(height: 10),
                            Text("Waiting for a response...",
                                style: TextStyle(color: Colors.grey.shade400))
                          ],
                        ),
                      )
                    ]
                  ],
                ),
              ),
            ));
  }
}

// ============================================================================
// 12. COURSE REVIEWS (Fixed & Safe)
// ============================================================================

class CourseReviewsPageLegacy extends StatefulWidget {
  const CourseReviewsPageLegacy({super.key});
  @override
  State<CourseReviewsPageLegacy> createState() =>
      _CourseReviewsPageStateLegacy();
}

class _CourseReviewsPageStateLegacy extends State<CourseReviewsPageLegacy> {
  // Verified access

  String _q = "";
  void _addCourse() {
    final cCode = TextEditingController();
    final cName = TextEditingController();
    showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
                title: const Text("Add Course"),
                content: Column(mainAxisSize: MainAxisSize.min, children: [
                  TextField(
                      controller: cCode,
                      decoration: const InputDecoration(hintText: "Code")),
                  TextField(
                      controller: cName,
                      decoration: const InputDecoration(hintText: "Name"))
                ]),
                actions: [
                  ElevatedButton(
                      onPressed: () {
                        if (cCode.text.isNotEmpty) {
                          FirebaseFirestore.instance.collection('courses').add({
                            'code': cCode.text.toUpperCase(),
                            'name': cName.text,
                            'professor_uid':
                                FirebaseAuth.instance.currentUser!.uid
                          });
                          Navigator.pop(ctx);
                        }
                      },
                      child: const Text("Add"))
                ]));
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<DocumentSnapshot>(
        future: FirebaseFirestore.instance
            .collection('users')
            .doc(FirebaseAuth.instance.currentUser?.uid)
            .get(),
        builder: (context, userSnap) {
          // âœ… ط§ظ„طھط­ظ‚ظ‚ ط§ظ„ط¢ظ…ظ† ظ„ظ…ظ†ط¹ ط§ظ„ط£ط®ط·ط§ط،
          if (!userSnap.hasData || !userSnap.data!.exists) {
            return const Scaffold(
                body: Center(child: CircularProgressIndicator()));
          }

          final userData = userSnap.data!.data() as Map<String, dynamic>;
          final role = userData['role'] ?? 'student';
          final isProf = (role == 'professor');

          return Scaffold(
            appBar: AppBar(title: const Text("Courses")),
            floatingActionButton: isProf
                ? FloatingActionButton(
                    onPressed: _addCourse,
                    backgroundColor: AppColors.navy,
                    child: const Icon(Icons.add, color: Colors.white))
                : null,
            body: Column(children: [
              Container(
                  padding: const EdgeInsets.all(16),
                  color: Theme.of(context).cardColor,
                  child: TextField(
                      onChanged: (v) => setState(() => _q = v),
                      decoration: const InputDecoration(
                          hintText: "Search...",
                          prefixIcon: Icon(Icons.search)))),
              Expanded(
                  child: StreamBuilder<QuerySnapshot>(
                stream: FirebaseFirestore.instance
                    .collection('courses')
                    .snapshots(),
                builder: (ctx, snap) {
                  if (!snap.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final docs = snap.data!.docs
                      .where((d) =>
                          d['code'].toString().contains(_q.toUpperCase()))
                      .toList();
                  return ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: docs.length,
                      itemBuilder: (c, i) {
                        final d = docs[i].data() as Map<String, dynamic>;
                        return Card(
                          color: Theme.of(context).cardColor,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                              side: BorderSide.none),
                          child: ListTile(
                              leading: Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                      color: Theme.of(context).brightness ==
                                              Brightness.dark
                                          ? AppColors.blueAccent
                                              .withValues(alpha: 0.2)
                                          : AppColors.navy
                                              .withValues(alpha: 0.1),
                                      borderRadius: BorderRadius.circular(8)),
                                  child: Text(d['code'],
                                      style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: Theme.of(context).brightness ==
                                                  Brightness.dark
                                              ? Colors.white
                                              : AppColors.navy))),
                              title: Text(d['name']),
                              trailing:
                                  const Icon(Icons.arrow_forward_ios, size: 14),
                              onTap: () =>
                                  Navigator.push(context, MaterialPageRoute(builder: (_) => CourseDetailsPage(courseId: docs[i].id, courseData: d, isStudent: !isProf)))),
                        );
                      });
                },
              ))
            ]),
          );
        });
  }
}

class CourseDetailsPage extends StatelessWidget {
  final String courseId;
  final Map<String, dynamic> courseData;
  final bool isStudent;

  const CourseDetailsPage({
    super.key,
    required this.courseId,
    required this.courseData,
    required this.isStudent,
  });

  Future<void> _addOrEditReview(BuildContext context,
      {DocumentSnapshot? existingReview}) async {
    final ratingCtrl = TextEditingController(
        text:
            existingReview != null ? existingReview['rating'].toString() : "5");
    final commentCtrl = TextEditingController(
        text: existingReview != null ? existingReview['comment'] : "");
    double currentRating = double.tryParse(ratingCtrl.text) ?? 5.0;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom,
            left: 20,
            right: 20,
            top: 20),
        child: StatefulBuilder(
          builder: (ctx, setModalState) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(existingReview != null ? "Edit Review" : "Write a Review",
                  style: const TextStyle(
                      fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 20),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                for (int i = 1; i <= 5; i++)
                  GestureDetector(
                    onTap: () =>
                        setModalState(() => currentRating = i.toDouble()),
                    child: Icon(Icons.star,
                        size: 32,
                        color: i <= currentRating
                            ? AppColors.warning
                            : Colors.grey.shade300),
                  )
              ]),
              const SizedBox(height: 20),
              TextField(
                controller: commentCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                    hintText: "Share your experience...",
                    border: OutlineInputBorder()),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.navy,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(double.infinity, 50)),
                onPressed: () async {
                  // Allow rating without comment
                  if (true) {
                    final user = FirebaseAuth.instance.currentUser!;
                    // Update user name just in case
                    final userDoc = await FirebaseFirestore.instance
                        .collection('users')
                        .doc(user.uid)
                        .get();
                    final authorName = userDoc.exists
                        ? (userDoc.data()!['name'] ?? "Student")
                        : "Student";

                    final data = {
                      'course_id': courseId,
                      'uid': user.uid,
                      'author_name': authorName,
                      'rating': currentRating,
                      'comment': commentCtrl.text,
                      'timestamp': FieldValue.serverTimestamp(),
                      if (existingReview == null) ...{
                        'liked_by': [],
                        'reply_count': 0
                      }
                    };

                    if (existingReview != null) {
                      await existingReview.reference.update({
                        'rating': currentRating,
                        'comment': commentCtrl.text,
                      });
                    } else {
                      await FirebaseFirestore.instance
                          .collection('reviews')
                          .add(data);
                    }
                    if (ctx.mounted) Navigator.pop(ctx);
                  }
                },
                child: Text(existingReview != null ? "Update" : "Post"),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  void _handleLike(DocumentSnapshot doc) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    final likes = List<String>.from(doc['liked_by'] ?? []);
    if (likes.contains(uid)) {
      doc.reference.update({
        'liked_by': FieldValue.arrayRemove([uid])
      });
    } else {
      doc.reference.update({
        'liked_by': FieldValue.arrayUnion([uid])
      });
    }
  }

  void _showComments(BuildContext context, DocumentSnapshot reviewDoc) {
    final commentCtrl = TextEditingController();
    showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
        builder: (ctx) => Container(
              height: MediaQuery.of(context).size.height * 0.8,
              padding:
                  EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
              child: Column(
                children: [
                  const SizedBox(height: 10),
                  Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                          color: Colors.grey.shade300,
                          borderRadius: BorderRadius.circular(2))),
                  const SizedBox(height: 10),
                  const Text("Replies",
                      style:
                          TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const Divider(),
                  Expanded(
                    child: StreamBuilder<QuerySnapshot>(
                      stream: reviewDoc.reference
                          .collection('replies')
                          .orderBy('timestamp', descending: false)
                          .snapshots(),
                      builder: (context, snapshot) {
                        if (!snapshot.hasData) {
                          return const Center(
                              child: CircularProgressIndicator());
                        }
                        if (snapshot.data!.docs.isEmpty) {
                          return const Center(child: Text("No replies yet."));
                        }
                        return ListView.builder(
                            padding: const EdgeInsets.all(16),
                            itemCount: snapshot.data!.docs.length,
                            itemBuilder: (context, index) {
                              final r = snapshot.data!.docs[index].data()
                                  as Map<String, dynamic>;
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 16),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    CircleAvatar(
                                      radius: 16,
                                      backgroundColor: Colors.grey.shade200,
                                      child: Text((r['author_name'] ?? "U")[0],
                                          style: const TextStyle(
                                              fontSize: 12,
                                              color: Colors.black)),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(r['author_name'] ?? "User",
                                              style: const TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 13)),
                                          const SizedBox(height: 2),
                                          Text(r['text'] ?? "",
                                              style: const TextStyle(
                                                  fontSize: 14)),
                                        ],
                                      ),
                                    ),
                                    if (r['uid'] ==
                                        FirebaseAuth.instance.currentUser?.uid)
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          IconButton(
                                            icon: const Icon(Icons.edit,
                                                size: 16, color: Colors.blue),
                                            onPressed: () {
                                              final replyCtrl =
                                                  TextEditingController(
                                                      text: r['text']);
                                              showDialog(
                                                  context: context,
                                                  builder: (ctx) => AlertDialog(
                                                        title: const Text(
                                                            "Edit Reply"),
                                                        content: TextField(
                                                            controller:
                                                                replyCtrl),
                                                        actions: [
                                                          TextButton(
                                                              onPressed: () =>
                                                                  Navigator.pop(
                                                                      ctx),
                                                              child: const Text(
                                                                  "Cancel")),
                                                          TextButton(
                                                              onPressed:
                                                                  () async {
                                                                if (replyCtrl
                                                                    .text
                                                                    .isNotEmpty) {
                                                                  await snapshot
                                                                      .data!
                                                                      .docs[
                                                                          index]
                                                                      .reference
                                                                      .update({
                                                                    'text': replyCtrl
                                                                        .text
                                                                        .trim()
                                                                  });
                                                                  if (ctx
                                                                      .mounted) {
                                                                    Navigator
                                                                        .pop(
                                                                            ctx);
                                                                  }
                                                                }
                                                              },
                                                              child: const Text(
                                                                  "Save"))
                                                        ],
                                                      ));
                                            },
                                          ),
                                          IconButton(
                                            icon: const Icon(Icons.delete,
                                                size: 16, color: Colors.red),
                                            onPressed: () async {
                                              final confirm =
                                                  await showDialog<bool>(
                                                      context: context,
                                                      builder:
                                                          (ctx) => AlertDialog(
                                                                title: const Text(
                                                                    "Delete"),
                                                                content: const Text(
                                                                    "Delete this reply?"),
                                                                actions: [
                                                                  TextButton(
                                                                      onPressed: () =>
                                                                          Navigator.pop(
                                                                              ctx,
                                                                              false),
                                                                      child: const Text(
                                                                          "Cancel")),
                                                                  TextButton(
                                                                      onPressed: () =>
                                                                          Navigator.pop(
                                                                              ctx,
                                                                              true),
                                                                      child: const Text(
                                                                          "Delete",
                                                                          style:
                                                                              TextStyle(color: Colors.red)))
                                                                ],
                                                              ));
                                              if (confirm == true) {
                                                await snapshot
                                                    .data!.docs[index].reference
                                                    .delete();
                                                // Decrement reply count
                                                reviewDoc.reference.update({
                                                  'reply_count':
                                                      FieldValue.increment(-1)
                                                });
                                              }
                                            },
                                          ),
                                        ],
                                      )
                                  ],
                                ),
                              );
                            });
                      },
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: commentCtrl,
                            decoration: InputDecoration(
                                hintText: "Post your reply",
                                filled: true,
                                fillColor:
                                    Theme.of(context).scaffoldBackgroundColor,
                                border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(20),
                                    borderSide: BorderSide.none),
                                contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 16, vertical: 8)),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                            onPressed: () async {
                              if (commentCtrl.text.trim().isNotEmpty) {
                                final user = FirebaseAuth.instance.currentUser!;
                                // Get name
                                final userDoc = await FirebaseFirestore.instance
                                    .collection('users')
                                    .doc(user.uid)
                                    .get();
                                final name = userDoc.exists
                                    ? (userDoc.data()!['name'] ?? "Student")
                                    : "Student";

                                await reviewDoc.reference
                                    .collection('replies')
                                    .add({
                                  'text': commentCtrl.text.trim(),
                                  'uid': user.uid,
                                  'author_name': name,
                                  'timestamp': FieldValue.serverTimestamp()
                                });
                                // Update reply count
                                reviewDoc.reference.update(
                                    {'reply_count': FieldValue.increment(1)});
                                commentCtrl.clear();
                              }
                            },
                            icon: const Icon(Icons.send, color: AppColors.navy))
                      ],
                    ),
                  )
                ],
              ),
            ));
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      appBar: AppBar(title: Text(courseData['code'])),
      floatingActionButton: isStudent
          ? FloatingActionButton.extended(
              onPressed: () => _addOrEditReview(context),
              label:
                  const Text("Review", style: TextStyle(color: Colors.white)),
              icon: const Icon(Icons.rate_review, color: Colors.white),
              backgroundColor: AppColors.navy)
          : null,
      body: Column(children: [
        Container(
            padding: const EdgeInsets.all(20),
            width: double.infinity,
            color: Theme.of(context).cardColor,
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(courseData['name'],
                  style: AppTextStyles.header.copyWith(fontSize: 22)),
              const Text("Reviews & Feedback",
                  style: TextStyle(color: Colors.grey))
            ])),
        Expanded(
            child: StreamBuilder<QuerySnapshot>(
                stream: FirebaseFirestore.instance
                    .collection('reviews')
                    .where('course_id', isEqualTo: courseId)
                    .snapshots(),
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return Center(child: Text("Error: ${snapshot.error}"));
                  }
                  if (!snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  final docs = snapshot.data!.docs.toList();

                  // Client-side sorting to avoid missing index issues
                  docs.sort((a, b) {
                    final tA =
                        (a['timestamp'] as Timestamp?)?.toDate() ?? DateTime(0);
                    final tB =
                        (b['timestamp'] as Timestamp?)?.toDate() ?? DateTime(0);
                    return tB.compareTo(tA); // Descending
                  });

                  // Calculate Average
                  double avgRating = 0;
                  if (docs.isNotEmpty) {
                    double total = 0;
                    for (var d in docs) {
                      final r = d.data() as Map<String, dynamic>;
                      total += (r['rating'] ?? 0).toDouble();
                    }
                    avgRating = total / docs.length;
                  }

                  if (docs.isEmpty) {
                    return const Center(child: Text("No reviews yet."));
                  }

                  return ListView.builder(
                      padding: const EdgeInsets.all(16),
                      // +1 for the Header
                      itemCount: docs.length + 1,
                      itemBuilder: (context, index) {
                        if (index == 0) {
                          // HEADER: Summary
                          return Container(
                            margin: const EdgeInsets.only(bottom: 20),
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                                color: isDark
                                    ? AppColors.darkSurface
                                    : Colors.white,
                                borderRadius: BorderRadius.circular(16),
                                boxShadow: [
                                  BoxShadow(
                                      color:
                                          Colors.black.withValues(alpha: 0.05),
                                      blurRadius: 10,
                                      offset: const Offset(0, 4))
                                ]),
                            child: Column(children: [
                              Text("Average Rating",
                                  style: TextStyle(
                                      color: Colors.grey.shade600,
                                      fontSize: 14)),
                              const SizedBox(height: 8),
                              Text(avgRating.toStringAsFixed(1),
                                  style: TextStyle(
                                      fontSize: 48,
                                      fontWeight: FontWeight.bold,
                                      color: isDark
                                          ? Colors.white
                                          : AppColors.navy)),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: List.generate(5, (i) {
                                  return Icon(Icons.star,
                                      size: 24,
                                      color: i < avgRating.round()
                                          ? AppColors.warning
                                          : Colors.grey.shade300);
                                }),
                              ),
                              const SizedBox(height: 8),
                              Text("Based on ${docs.length} reviews",
                                  style: TextStyle(
                                      color: Colors.grey.shade500,
                                      fontSize: 13)),
                            ]),
                          );
                        }

                        // Actual Reviews
                        final rDoc = docs[index - 1];
                        final r = rDoc.data() as Map<String, dynamic>;
                        final isMyReview =
                            r['uid'] == FirebaseAuth.instance.currentUser?.uid;

                        // Like Logic
                        final myUid = FirebaseAuth.instance.currentUser?.uid;
                        final likedBy = (r['liked_by'] as List<dynamic>?)
                                ?.map((e) => e.toString())
                                .toList() ??
                            [];
                        final isLiked =
                            myUid != null && likedBy.contains(myUid);
                        final likeCount = likedBy.length;
                        final replyCount = r['reply_count'] ?? 0;

                        return Container(
                          decoration: BoxDecoration(
                            border: Border(
                                bottom: BorderSide(
                                    color: isDark
                                        ? Colors.white10
                                        : Colors.grey.shade200)),
                          ),
                          padding: const EdgeInsets.symmetric(
                              vertical: 12, horizontal: 16),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Avatar
                              CircleAvatar(
                                radius: 20,
                                backgroundColor: isMyReview
                                    ? AppColors.navy
                                    : Colors.blueGrey,
                                child: Text(
                                  (r['author_name'] ?? "S")[0].toUpperCase(),
                                  style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold),
                                ),
                              ),
                              const SizedBox(width: 12),
                              // Content
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    // Header: Name + Username/Time
                                    Row(
                                      children: [
                                        Text(
                                          r['author_name'] ?? "Student",
                                          style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 15,
                                              color: isDark
                                                  ? Colors.white
                                                  : Colors.black87),
                                        ),
                                        const SizedBox(width: 5),
                                        Text(
                                          "@${(r['author_name'] ?? 'student').toString().replaceAll(' ', '').toLowerCase()}", // Fake handle
                                          style: const TextStyle(
                                              color: Colors.grey, fontSize: 13),
                                        ),
                                        const Spacer(),
                                        if (isMyReview || !isStudent) ...[
                                          IconButton(
                                              padding: EdgeInsets.zero,
                                              constraints:
                                                  const BoxConstraints(),
                                              onPressed: () => _addOrEditReview(
                                                  context,
                                                  existingReview: rDoc),
                                              icon: const Icon(Icons.edit,
                                                  size: 16,
                                                  color: Colors.blue)),
                                          const SizedBox(width: 10),
                                          IconButton(
                                              padding: EdgeInsets.zero,
                                              constraints:
                                                  const BoxConstraints(),
                                              onPressed: () async {
                                                final confirm =
                                                    await showDialog<bool>(
                                                  context: context,
                                                  builder: (ctx) => AlertDialog(
                                                    title: const Text(
                                                        "Delete Review"),
                                                    content: const Text(
                                                        "Delete this review?"),
                                                    actions: [
                                                      TextButton(
                                                          onPressed: () =>
                                                              Navigator.pop(
                                                                  ctx, false),
                                                          child: const Text(
                                                              "Cancel")),
                                                      TextButton(
                                                          onPressed: () =>
                                                              Navigator.pop(
                                                                  ctx, true),
                                                          child: const Text(
                                                              "Delete",
                                                              style: TextStyle(
                                                                  color: Colors
                                                                      .red))),
                                                    ],
                                                  ),
                                                );
                                                if (confirm == true) {
                                                  await rDoc.reference.delete();
                                                }
                                              },
                                              icon: const Icon(Icons.delete,
                                                  size: 16, color: Colors.red)),
                                        ]
                                      ],
                                    ),
                                    const SizedBox(height: 4),

                                    // Rating
                                    Row(
                                      children: List.generate(
                                          5,
                                          (i) => Icon(
                                                Icons.star,
                                                size: 14,
                                                color: i < (r['rating'] ?? 0)
                                                    ? AppColors.warning
                                                    : Colors.grey.shade300,
                                              )),
                                    ),
                                    const SizedBox(height: 6),

                                    // Comment
                                    Text(
                                      r['comment'] ?? "",
                                      style: TextStyle(
                                          fontSize: 15,
                                          height: 1.3,
                                          color: isDark
                                              ? Colors.white70
                                              : Colors.black87),
                                    ),
                                    const SizedBox(height: 12),

                                    // Actions (Like, Comment, Share)
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        _buildTweetAction(
                                            Icons.chat_bubble_outline,
                                            replyCount > 0
                                                ? "$replyCount"
                                                : "Reply",
                                            onTap: () =>
                                                _showComments(context, rDoc)),
                                        _buildTweetAction(
                                            isLiked
                                                ? Icons.favorite
                                                : Icons.favorite_border,
                                            likeCount > 0
                                                ? "$likeCount"
                                                : "Like",
                                            color: isLiked ? Colors.red : null,
                                            onTap: () => _handleLike(rDoc)),
                                      ],
                                    )
                                  ],
                                ),
                              )
                            ],
                          ),
                        );
                      });
                }))
      ]),
    );
  }

  Widget _buildTweetAction(IconData icon, String label,
      {VoidCallback? onTap, Color? color}) {
    return InkWell(
      onTap: onTap,
      child: Row(
        children: [
          Icon(icon, size: 18, color: color ?? Colors.grey),
          const SizedBox(width: 6),
          Text(label,
              style: TextStyle(color: color ?? Colors.grey, fontSize: 13)),
        ],
      ),
    );
  }
}

// ============================================================================
// 14. EVENTS PAGE (NEW: WORKER CAN ADD/DELETE)
// ============================================================================

// ============================================================================
// 15. PROFILE PAGE (WITH UPLOAD & DARK MODE)
// ============================================================================
// ============================================================================
// 15. SETTINGS PAGE
// ============================================================================
