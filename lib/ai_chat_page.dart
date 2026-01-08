// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';

import 'services/gemini_service.dart';
import 'main.dart'; // For AppColors

// Page Imports for Navigation
import 'profile_page.dart';
import 'shuttle_page.dart';
import 'notes_page.dart';
import 'queue_page.dart'; // QueueListPage
import 'course_reviews_page.dart';
import 'mentors_page.dart';
import 'notifications_page.dart';
import 'global_search_page.dart';
import 'events_page.dart';
import 'campus_map_page.dart';
import 'settings_page.dart'; // Assuming this exists or will be mapped

import 'package:showcaseview/showcaseview.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AiChatPage extends StatefulWidget {
  const AiChatPage({super.key});

  @override
  State<AiChatPage> createState() => _AiChatPageState();
}

class _AiChatPageState extends State<AiChatPage> {
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // Local state for immediate feedback during typing
  bool _isTyping = false;
  final List<Map<String, dynamic>> _messages =
      []; // Local, ephemeral chat history

  // Tutorial Keys
  final GlobalKey _inputKey = GlobalKey();
  final GlobalKey _actionsKey = GlobalKey();

  // Gemini Service
  late final GeminiService _geminiService;

  @override
  void initState() {
    super.initState();
    _geminiService = GeminiService();
  }

  Future<void> _initShowcase(BuildContext context) async {
    final prefs = await SharedPreferences.getInstance();
    final bool shown = prefs.getBool('chat_tutorial_shown') ?? false;

    if (!shown && context.mounted) {
      ShowcaseView.get().startShowCase([_actionsKey, _inputKey]);
      await prefs.setBool('chat_tutorial_shown', true);
    }
  }

  // Helper for Professional Showcase Style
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
      // showcaseBackgroundColor & contentPadding removed as they are undefined
      child: child,
    );
  }

  // Quick Action Chips
  final List<String> _quickActions = [
    "🚌 Shuttle Times",
    "🎫 Get a Ticket",
    "📚 Find Notes",
    "📊 Course Reviews",
    "🗓 Events",
  ];

  // ==========================================================================
  // 🧠 KNOWLEDGE BASE (Enhanced)
  // ==========================================================================
  final List<Map<String, dynamic>> _knowledgeBase = [
    {
      'keywords': [
        'shuttle',
        'bus',
        'transport',
        '41n',
        'metro',
      ],
      'response':
          '🚌 **Shuttle Service**\n\nThe shuttles run frequent between Campus and the Metro.\n\nTap below to check the live schedule!',
      'action': '/shuttle',
      'actionLabel': 'Open Shuttle Page'
    },
    {
      'keywords': [
        'ticket',
        'queue',
        'line',
        'number',
        'appointment',
        'office'
      ],
      'response':
          '🎫 **Smart Queue**\n\nDon\'t wait in line! Get a digital ticket instantly.',
      'action': '/queue',
      'actionLabel': 'Get a Ticket'
    },
    {
      'keywords': [
        'notes',
        'pdf',
        'study',
        // 'exam' removed to allow AI to answer exam date questions
        'material',
        'lecture',
        'past paper'
      ],
      'response':
          '📚 **NoteHub**\n\nAccess thousands of study notes, PDFs, and lecture slides shared by students.',
      'action': '/notes',
      'actionLabel': 'Browse Notes'
    },
    {
      'keywords': [
        'mentor',
        'professor',
        'email',
        'instructor',
        'teacher',
        'advisor'
      ],
      'response':
          '👨‍🏫 **Mentors**\n\nFind contact info and office hours for your professors.',
      'action': '/mentors',
      'actionLabel': 'Find Mentor'
    },
    {
      'keywords': [
        'event',
        'party',
        'seminar',
        'conference',
        'activity',
        'social'
      ],
      'response':
          '🗓 **Campus Events**\n\nSee what\'s happening on campus! From seminars to social gatherings.',
      'action': '/events',
      'actionLabel': 'View Events'
    },
    {
      'keywords': [
        'review',
        'rate',
        'course',
        'hard',
        'easy',
        'gpa',
        'opinion'
      ],
      'response':
          '📊 **Course Reviews**\n\nCheck what other students say about courses and instructors.',
      'action': '/reviews',
      'actionLabel': 'See Reviews'
    },
    {
      'keywords': ['profile', 'id', 'student number', 'info', 'me'],
      'response':
          '👤 **Your Profile**\n\nView and manage your personal student details.',
      'action': '/profile',
      'actionLabel': 'Go to Profile'
    },
    {
      'keywords': [
        'settings',
        'dark mode',
        'theme',
        'language',
        'logout',
        'account'
      ],
      'response':
          '⚙️ **Settings**\n\nCustomize your app experience or manage account settings.',
      'action': '/settings',
      'actionLabel': 'Open Settings'
    },
    {
      'keywords': ['notification', 'alert', 'message', 'inbox'],
      'response':
          '🔔 **Notifications**\n\nCheck your latest updates and alerts.',
      'action': '/notifications',
      'actionLabel': 'View Notifications'
    },
    {
      'keywords': ['search', 'find'],
      'response':
          '🔍 **Search**\n\nYou can use the Global Search to find anything in the app.',
      'action': '/search',
      'actionLabel': 'Open Search'
    },
    {
      'keywords': ['hello', 'hi', 'hey', 'start', 'greet'],
      'response':
          '👋 **Hello!**\n\nI am NishBot, your personal campus assistant. Ask me anything!',
      'action': null
    },
    {
      'keywords': ['thank', 'thanks', 'cool', 'good', 'bye'],
      'response': 'You\'re welcome! happy to help. 😊',
      'action': null
    },
  ];

  Map<String, dynamic> _findBestResponse(String input) {
    final lowerInput = input.toLowerCase();
    Map<String, dynamic>? bestMatch;
    int highestScore = 0;

    for (final topic in _knowledgeBase) {
      int score = 0;
      final List<String> keywords = topic['keywords'] as List<String>;
      for (final k in keywords) {
        if (lowerInput.contains(k)) score += 2;
      }
      if (score > highestScore) {
        highestScore = score;
        bestMatch = topic;
      }
    }

    if (highestScore > 0 && bestMatch != null) {
      return bestMatch;
    }

    // Default fallback - let AI handle it instead of hardcoded failure
    return {};
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _handleMessage(String text) async {
    final user = _auth.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Please log in to chat.")));
      return;
    }

    // 1. Add User Message Locally
    setState(() {
      _messages.add({
        'sender': 'user',
        'text': text,
        'timestamp': DateTime.now(),
      });
      _isTyping = true;
    });

    _controller.clear();
    _scrollToBottom();

    await Future.delayed(const Duration(milliseconds: 600)); // Natural delay

    // 2. Determine Response (Local vs AI)
    String? responseText;
    String? actionRoute;
    String? actionLabel;

    final lower = text.toLowerCase();

    try {
      // A. Check Local Quick Actions / Intents first
      if (lower.contains('get') &&
          (lower.contains('ticket') || lower.contains('queue'))) {
        responseText =
            "ℹ️ Please go to the Queue Page to select your specific service.";
        actionRoute = '/queue';
        actionLabel = 'View Ticket';
      } else {
        // Check Knowledge Base for exact keyword matches (optional, maybe keep for fast navigation)
        final localMatch = _findBestResponse(text);
        if (localMatch.isNotEmpty && localMatch.containsKey('response')) {
          responseText = localMatch['response'];
          actionRoute = localMatch['action'];
          actionLabel = localMatch['actionLabel'];
        } else {
          // B. Fallback to Gemini AI (via Service)
          final reply = await _geminiService.sendMessage(text);
          responseText = reply; // Could be null or error message
        }
      }
    } catch (e) {
      responseText =
          "Sorry, I'm having trouble connecting to my brain right now. 🧠💥\nError: $e";
    }

    // 3. Add Bot Response Locally
    if (mounted) {
      setState(() {
        _messages.add({
          'sender': 'bot',
          'text': responseText ?? "I'm speechless!",
          'action': actionRoute,
          'actionLabel': actionLabel,
          'timestamp': DateTime.now(),
        });
        _isTyping = false;
      });
      _scrollToBottom();
    }
  }

  void _onActionTap(String? route) {
    if (route == null) return;

    Widget? page;
    switch (route) {
      case '/shuttle':
        page = const ShuttlePage();
        break;
      case '/queue':
        page = const QueueListPage(isAdmin: false);
        break;
      case '/notes':
        page = const NotesPage();
        break;
      case '/mentors':
        page = const MentorsPage();
        break;
      case '/events':
        page = const EventsPage(role: 'student');
        break; // Default role
      case '/reviews':
        page = const CourseReviewsPage();
        break;
      case '/map':
        page = const CampusMapPage();
        break;
      case '/profile':
        page = const ProfilePage();
        break;
      case '/settings':
        page = const SettingsPage();
        break;
      case '/notifications':
        page = const NotificationsPage();
        break;
      case '/search':
        page = const GlobalSearchPage();
        break;
    }

    if (page != null) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => page!));
    } else {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text("Action not found for $route")));
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final user = _auth.currentUser;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initShowcase(context);
    });

    return Scaffold(
      backgroundColor: isDark
          ? AppColors.darkBackground
          : const Color(0xFFF5F7FA), // Light Grey Bg
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 16,
              backgroundImage: const AssetImage('assets/icon.png'),
              backgroundColor: Colors.transparent,
              onBackgroundImageError: (_, __) {},
              child: const Icon(Icons.smart_toy,
                  size: 20, color: Colors.white), // Fallback
            ),
            const SizedBox(width: 8),
            Text("NishBot",
                style: GoogleFonts.poppins(fontWeight: FontWeight.w600)),
          ],
        ),
        centerTitle: true,
        backgroundColor: isDark ? AppColors.darkSurface : Colors.white,
        elevation: 0,
        iconTheme: IconThemeData(color: isDark ? Colors.white : AppColors.navy),
        titleTextStyle: TextStyle(
            color: isDark ? Colors.white : AppColors.navy, fontSize: 18),
      ),
      body: Column(
        children: [
          // Chat Area
          Expanded(
            child: user == null
                ? const Center(child: Text("Please log in to use NishBot"))
                : _messages.isEmpty && !_isTyping
                    ? ListView(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 20),
                        children: [
                          _buildMessageBubble({
                            'sender': 'bot',
                            'text':
                                'Hello! I am NishBot 🤖\n\nI\'m your personal assistant for everything at Nişantaşı University.\n\nHow can I help you today?',
                            'action': null
                          }, isDark)
                        ],
                      )
                    : ListView.builder(
                        controller: _scrollController,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 20),
                        itemCount: _messages.length + (_isTyping ? 1 : 0),
                        itemBuilder: (context, index) {
                          if (_isTyping && index == _messages.length) {
                            return _buildTypingIndicator(isDark);
                          }
                          final data = _messages[index];
                          return _buildMessageBubble(data, isDark);
                        },
                      ),
          ),

          // Quick Actions
          _buildProShowcase(
            key: _actionsKey,
            title: 'Quick Actions',
            description: 'One-tap access to Shuttle, Queue, Notes & more!',
            child: Container(
              height: 50,
              margin: const EdgeInsets.only(bottom: 8),
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                scrollDirection: Axis.horizontal,
                itemCount: _quickActions.length,
                separatorBuilder: (c, i) => const SizedBox(width: 8),
                itemBuilder: (c, i) {
                  return ActionChip(
                    label: Text(_quickActions[i],
                        style: TextStyle(
                            color: isDark ? Colors.white : AppColors.navy,
                            fontWeight: FontWeight.w500)),
                    backgroundColor:
                        isDark ? AppColors.darkSurface : Colors.white,
                    surfaceTintColor: Colors.transparent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                      side: BorderSide(
                          color:
                              isDark ? Colors.white24 : Colors.grey.shade300),
                    ),
                    onPressed: () => _handleMessage(_quickActions[i]),
                  );
                },
              ),
            ),
          ),

          // Input Area
          _buildProShowcase(
            key: _inputKey,
            title: 'Ask NishBot',
            description: 'Type questions naturally like "Where is the bus?"',
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                  color: isDark ? AppColors.darkSurface : Colors.white,
                  boxShadow: [
                    BoxShadow(
                        color: Colors.black.withValues(alpha: 0.05),
                        blurRadius: 10,
                        offset: const Offset(0, -5))
                  ]),
              child: Row(
                children: [
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        color:
                            isDark ? Colors.black26 : const Color(0xFFF0F2F5),
                        borderRadius: BorderRadius.circular(30),
                      ),
                      child: TextField(
                        controller: _controller,
                        style: TextStyle(
                            color: isDark ? Colors.white : Colors.black87),
                        decoration: const InputDecoration(
                          hintText: "Type a message...",
                          hintStyle: TextStyle(color: Colors.grey),
                          border: InputBorder.none,
                          contentPadding: EdgeInsets.symmetric(
                              horizontal: 20, vertical: 14),
                        ),
                        onSubmitted: (val) {
                          if (val.trim().isNotEmpty) {
                            _handleMessage(val.trim());
                          }
                        },
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: () {
                      if (_controller.text.trim().isNotEmpty) {
                        _handleMessage(_controller.text.trim());
                      }
                    },
                    child: const CircleAvatar(
                      radius: 24,
                      backgroundColor: AppColors.navy,
                      child: Icon(Icons.send_rounded,
                          color: Colors.white, size: 20),
                    ),
                  ),
                ],
              ),
            ),
          )
        ],
      ),
    );
  }

  Widget _buildTypingIndicator(bool isDark) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          CircleAvatar(
            radius: 14,
            backgroundImage: const AssetImage('assets/icon.png'),
            backgroundColor: Colors.transparent,
            onBackgroundImageError: (_, __) {},
            child: const Icon(Icons.smart_toy, size: 16, color: Colors.white),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
                color: isDark ? AppColors.darkSurface : Colors.white,
                borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(4),
                    topRight: Radius.circular(16),
                    bottomLeft: Radius.circular(16),
                    bottomRight: Radius.circular(16)),
                boxShadow: [
                  BoxShadow(
                      color: Colors.black.withValues(alpha: 0.05),
                      blurRadius: 4,
                      offset: const Offset(0, 2))
                ]),
            child: Text("typing...",
                style: TextStyle(
                    color: Colors.grey.shade500, fontStyle: FontStyle.italic)),
          ),
        ],
      ),
    );
  }

  Widget _buildMessageBubble(Map<String, dynamic> msg, bool isDark) {
    final bool isUser = msg['sender'] == 'user';
    final String text = msg['text'] ?? '';
    final String? actionLabel = msg['actionLabel'];
    final String? actionRoute = msg['action'];

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        mainAxisAlignment:
            isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!isUser) ...[
            CircleAvatar(
              radius: 16,
              backgroundImage: const AssetImage('assets/icon.png'),
              backgroundColor: Colors.transparent,
              onBackgroundImageError: (_, __) {},
              child: const Icon(Icons.smart_toy, size: 18, color: Colors.white),
            ),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Column(
              crossAxisAlignment:
                  isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                      color: isUser
                          ? AppColors.navy
                          : (isDark ? AppColors.darkSurface : Colors.white),
                      borderRadius: BorderRadius.only(
                        topLeft: const Radius.circular(16),
                        topRight: const Radius.circular(16),
                        bottomLeft: isUser
                            ? const Radius.circular(16)
                            : const Radius.circular(4),
                        bottomRight: isUser
                            ? const Radius.circular(4)
                            : const Radius.circular(16),
                      ),
                      boxShadow: [
                        BoxShadow(
                            color: Colors.black.withValues(alpha: 0.05),
                            blurRadius: 4,
                            offset: const Offset(0, 2))
                      ]),
                  child: Text(text,
                      style: TextStyle(
                          color: isUser
                              ? Colors.white
                              : (isDark ? Colors.white : Colors.black87),
                          fontSize: 15,
                          height: 1.4)),
                ),

                // Action Button (if exists)
                if (actionLabel != null && !isUser)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: ElevatedButton.icon(
                      onPressed: () => _onActionTap(actionRoute),
                      icon: const Icon(Icons.arrow_forward, size: 16),
                      label: Text(actionLabel),
                      style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.blueAccent,
                          foregroundColor: Colors.white,
                          textStyle:
                              const TextStyle(fontWeight: FontWeight.bold),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 10),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12))),
                    ),
                  )
              ],
            ),
          ),
        ],
      ),
    );
  }
}
