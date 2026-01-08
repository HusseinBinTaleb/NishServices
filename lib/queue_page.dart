// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'package:flutter/material.dart';
import 'notification_sender.dart';
import 'notification_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'main.dart'; // For AppColors
import 'app_strings.dart';
import 'package:showcaseview/showcaseview.dart';
import 'package:shared_preferences/shared_preferences.dart';

class QueueListPage extends StatelessWidget {
  final bool isAdmin;
  const QueueListPage({super.key, required this.isAdmin});

  @override
  Widget build(BuildContext context) {
    if (isAdmin) {
      return const QueueControlPage();
    }
    return Scaffold(
      appBar: AppBar(title: Text(AppStrings.tr('smart_queue'))),
      body: const StudentQueueView(),
    );
  }
}

// -----------------------------------------------------------------------------
// STUDENT VIEW
// -----------------------------------------------------------------------------
class StudentQueueView extends StatefulWidget {
  const StudentQueueView({super.key});

  @override
  State<StudentQueueView> createState() => _StudentQueueViewState();
}

class _StudentQueueViewState extends State<StudentQueueView> {
  final GlobalKey _queueKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _initShowcase(context));
  }

  Future<void> _initShowcase(BuildContext context) async {
    final prefs = await SharedPreferences.getInstance();

    if (!context.mounted) return;

    final bool shown = prefs.getBool('queue_tutorial_shown') ?? false;

    if (!shown) {
      ShowcaseView.get().startShowCase([_queueKey]);
      await prefs.setBool('queue_tutorial_shown', true);
    }
  }

  // Helper for Professional Showcase Style
  Showcase _buildProShowcase({
    required GlobalKey key,
    required String title,
    required String description,
    required Widget child,
  }) {
    return Showcase(
      key: key,
      title: title,
      description: description,
      targetShapeBorder:
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      overlayColor: Colors.black.withValues(alpha: 0.7),
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('queues')
          .where('status', isEqualTo: 'active')
          .snapshots(),
      builder: (ctx, snap) {
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final docs = snap.data!.docs;
        if (docs.isEmpty) {
          return Center(child: Text(AppStrings.tr('no_active_queues')));
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: docs.length,
          itemBuilder: (c, i) {
            Widget card = QueueCard(doc: docs[i]);
            if (i == 0) {
              return _buildProShowcase(
                key: _queueKey,
                title: 'Join a Queue',
                description: 'Tap "Get Ticket" to join the line virtually.',
                child: card,
              );
            }
            return card;
          },
        );
      },
    );
  }
}

class QueueCard extends StatefulWidget {
  final DocumentSnapshot doc;
  const QueueCard({super.key, required this.doc});

  @override
  State<QueueCard> createState() => _QueueCardState();
}

class _QueueCardState extends State<QueueCard> {
  bool _joined = false;
  int _myNumber = 0;

  // String _ticketId = ""; // Removed unused field

  StreamSubscription? _ticketSub;

  @override
  void initState() {
    super.initState();
    _checkStatus();
  }

  @override
  void dispose() {
    _ticketSub?.cancel();
    super.dispose();
  }

  @override
  void didUpdateWidget(QueueCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.doc.id != widget.doc.id) {
      _ticketSub?.cancel();
      _checkStatus();
    }

    if (_joined && _myNumber > 0) {
      final oldData = oldWidget.doc.data() as Map<String, dynamic>;
      final newData = widget.doc.data() as Map<String, dynamic>;
      final oldCurrent = oldData['current_ticket'] ?? 0;
      final newCurrent = newData['current_ticket'] ?? 0;

      // Check if my turn just arrived
      if (newCurrent == _myNumber && oldCurrent != _myNumber) {
        // Show Dialog
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _showTurnDialog();
        });
      }
    }
  }

  void _showTurnDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title:
            Text(AppStrings.tr('your_turn_title'), textAlign: TextAlign.center),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.campaign, size: 60, color: Colors.green),
            const SizedBox(height: 16),
            Text(
              "${AppStrings.tr('your_turn_msg')}$_myNumber",
              style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              AppStrings.tr('your_turn_msg_2'),
              textAlign: TextAlign.center,
            ),
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green, foregroundColor: Colors.white),
            child: Text(AppStrings.tr('im_coming')),
          )
        ],
      ),
    );
  }

  void _checkStatus() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    _ticketSub?.cancel();
    _ticketSub = widget.doc.reference
        .collection('tickets')
        .doc(user.uid)
        .snapshots()
        .listen((snap) {
      if (mounted) {
        setState(() {
          _joined = snap.exists;
          if (_joined && snap.data() != null) {
            _myNumber = snap.data()!['number'] ?? 0;
            // _ticketId = snap.id;
          } else {
            _joined = false;
            _myNumber = 0;
          }
        });
      }
    });
  }

  bool _isJoining = false;

  Future<void> _join() async {
    if (_isJoining) return;

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(AppStrings.tr('login_required_ticket'))));
      }
      return;
    }

    if (_joined) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(AppStrings.tr('already_have_ticket'))));
      }
      return;
    }

    // Optional: Working Hours Check
    // final now = DateTime.now();
    // if (now.hour < 8 || (now.hour == 17 && now.minute > 30) || now.hour > 17) {
    //   if (mounted) {
    //      ScaffoldMessenger.of(context).showSnackBar(
    //        const SnackBar(content: Text("Queue is closed. Hours: 08:00 - 17:30")));
    //   }
    //   return;
    // }

    setState(() => _isJoining = true);

    try {
      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();
      final userData = userDoc.data();
      final studentName = userData?['name'] ?? "Unknown";
      final studentId = userData?['university_id'] ?? "N/A";

      int? assignedNumber;
      final now = DateTime.now(); // Ensure 'now' is available for day check

      await FirebaseFirestore.instance.runTransaction((transaction) async {
        final myTicketRef =
            widget.doc.reference.collection('tickets').doc(user.uid);
        final myTicketSnap = await transaction.get(myTicketRef);

        if (myTicketSnap.exists) {
          throw Exception(AppStrings.tr('already_have_ticket'));
        }

        final freshSnapshot = await transaction.get(widget.doc.reference);
        if (!freshSnapshot.exists) throw Exception("Queue no longer exists.");

        final data = freshSnapshot.data() as Map<String, dynamic>;

        final todayStr = "${now.year}-${now.month}-${now.day}";
        final lastReset = data['last_reset_str'] as String?;

        int currentLast = data['last_ticket'] ?? 0;
        int currentWaiting = data['waiting_count'] ?? 0;

        if (lastReset != todayStr) {
          currentLast = 0;
          currentWaiting = 0;
          transaction.update(widget.doc.reference, {
            'last_reset_str': todayStr,
            'current_ticket': 0,
          });
        }

        final newNumber = currentLast + 1;
        assignedNumber = newNumber;

        transaction.update(widget.doc.reference,
            {'last_ticket': newNumber, 'waiting_count': currentWaiting + 1});

        transaction.set(myTicketRef, {
          'uid': user.uid,
          'number': newNumber,
          'studentName': studentName,
          'studentId': studentId,
          'timestamp': FieldValue.serverTimestamp()
        });
      });

      if (assignedNumber != null) {
        // ONLY NOTIFY IF STUDENT
        if (userData?['role'] == 'student') {
          await NotificationService.showNotification(
              200,
              AppStrings.tr('ticket_confirmed'),
              "${AppStrings.tr('ticket_confirmed_msg')}$assignedNumber.");
        }

        await NotificationSender.saveNotificationHistory(
            user.uid,
            AppStrings.tr('ticket_confirmed'),
            "${AppStrings.tr('ticket_confirmed_msg')}$assignedNumber.");
      }
    } catch (e) {
      debugPrint("Join Queue Error: $e");
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content:
                Text("Error: ${e.toString().replaceAll("Exception:", "")}"),
            backgroundColor: Colors.red));
      }
    } finally {
      if (mounted) setState(() => _isJoining = false);
    }
  }

  Future<void> _cancel() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final ticketRef = widget.doc.reference.collection('tickets').doc(user.uid);

    await FirebaseFirestore.instance.runTransaction((transaction) async {
      // 1. Check if user actually has a ticket
      final ticketSnap = await transaction.get(ticketRef);
      if (!ticketSnap.exists) return; // Already gone

      // 2. Get current Queue state
      final queueSnap = await transaction.get(widget.doc.reference);
      if (!queueSnap.exists) return;

      final qData = queueSnap.data() as Map<String, dynamic>;
      final currentWaiting = qData['waiting_count'] ?? 0;
      final currentServing = qData['current_ticket'] ?? 0;

      final myTicketData = ticketSnap.data() as Map<String, dynamic>;
      final myNumber = myTicketData['number'] ?? 0;

      // 3. Delete Ticket
      transaction.delete(ticketRef);

      // 4. Update Waiting Count ONLY if I am actually waiting (ahead of current)
      // If myNumber <= currentServing, I was already "served" or "called", so I wasn't in the waiting count.
      if (myNumber > currentServing && currentWaiting > 0) {
        transaction.update(
            widget.doc.reference, {'waiting_count': currentWaiting - 1});
      }
    });
  }

  void _showQrDialog() {
    final user = FirebaseAuth.instance.currentUser;
    // QR Content:  queueId|uid|ticketNumber
    final qrData = "${widget.doc.id}|${user?.uid ?? ''}|$_myNumber";

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(AppStrings.tr('your_eticket'), textAlign: TextAlign.center),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 200,
              width: 200,
              child: QrImageView(
                data: qrData,
                version: QrVersions.auto,
                size: 200.0,
              ),
            ),
            const SizedBox(height: 10),
            Text("Ticket #$_myNumber",
                style:
                    const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
            Text(AppStrings.tr('show_staff'),
                style: const TextStyle(color: Colors.grey)),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text("Close"))
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.doc.data() as Map<String, dynamic>;
    final current = data['current_ticket'] ?? 0;
    final waiting = data['waiting_count'] ?? 0;
    final name = data['name'];
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Card(
      elevation: 4,
      margin: const EdgeInsets.only(bottom: 20),
      color: isDark ? AppColors.darkSurface : Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(name,
                      style: const TextStyle(
                          fontSize: 20, fontWeight: FontWeight.bold),
                      overflow: TextOverflow.ellipsis),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                      color: Colors.green.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(20)),
                  child: Text("$waiting ${AppStrings.tr('waiting')}",
                      style: const TextStyle(
                          color: Colors.green, fontWeight: FontWeight.bold)),
                )
              ],
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _TicketDisplay(
                    label: AppStrings.tr('now_serving'),
                    number: "$current",
                    color: Colors.green),
                if (_joined) ...[
                  const SizedBox(width: 30),
                  GestureDetector(
                    onTap: _showQrDialog, // Tap to show BIG QR
                    child: Column(
                      children: [
                        _TicketDisplay(
                            label: AppStrings.tr('your_ticket'),
                            number: "$_myNumber",
                            color: isDark ? Colors.white : AppColors.navy),
                        const SizedBox(height: 5),
                        Icon(Icons.qr_code,
                            size: 24,
                            color: isDark ? Colors.white : AppColors.navy),
                        Text(AppStrings.tr('tap_qr'),
                            style: const TextStyle(fontSize: 10))
                      ],
                    ),
                  ),
                ]
              ],
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: _joined
                  ? OutlinedButton(
                      onPressed: _cancel,
                      style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.red,
                          side: const BorderSide(color: Colors.red)),
                      child: Text(AppStrings.tr('leave_queue')),
                    )
                  : ElevatedButton(
                      onPressed: _isJoining ? null : _join,
                      style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.navy,
                          padding: const EdgeInsets.symmetric(vertical: 12)),
                      child: _isJoining
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white))
                          : Text(AppStrings.tr('get_ticket'),
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold))),
            )
          ],
        ),
      ),
    );
  }
}

class _TicketDisplay extends StatelessWidget {
  final String label;
  final String number;
  final Color color;
  const _TicketDisplay(
      {required this.label, required this.number, required this.color});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(label,
            style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
        const SizedBox(height: 5),
        Text(number,
            style: TextStyle(
                fontSize: 36, fontWeight: FontWeight.bold, color: color))
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// ADMIN / STAFF VIEW
// -----------------------------------------------------------------------------
class QueueControlPage extends StatefulWidget {
  const QueueControlPage({super.key});

  @override
  State<QueueControlPage> createState() => _QueueControlPageState();
}

class _QueueControlPageState extends State<QueueControlPage> {
  String? _assignedQueueId;
  bool _loadingAssignment = true;

  @override
  void initState() {
    super.initState();
    _checkAutoReset();
    _checkAssignment();
  }

  Future<void> _checkAssignment() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    final doc =
        await FirebaseFirestore.instance.collection('users').doc(uid).get();
    if (doc.exists && mounted) {
      final userData = doc.data() as Map<String, dynamic>;
      String? assigned = userData['managed_queue_id'];

      // AUTO-ASSIGN BY DEPARTMENT if not manually assigned
      if (assigned == null) {
        final dept = userData['department'];
        if (dept != null) {
          final qSnap = await FirebaseFirestore.instance
              .collection('queues')
              .where('name', isEqualTo: dept)
              .limit(1)
              .get();
          if (qSnap.docs.isNotEmpty) {
            assigned = qSnap.docs.first.id;
          }
        }
      }

      setState(() {
        _assignedQueueId = assigned;
        _loadingAssignment = false;
      });
    } else {
      setState(() => _loadingAssignment = false);
    }
  }

  Future<void> _assignSelf(String queueId) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    await FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .update({'managed_queue_id': queueId});
    _checkAssignment(); // Reload
  }

  Future<void> _unassignSelf() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    await FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .update({'managed_queue_id': FieldValue.delete()});
    setState(() => _assignedQueueId = null);
  }

  // Auto-Reset at 6 PM (18:00)
  Future<void> _checkAutoReset() async {
    final now = DateTime.now();
    if (now.hour >= 18) {
      final snap = await FirebaseFirestore.instance
          .collection('queues')
          .where('status', isEqualTo: 'active')
          .get();

      final batch = FirebaseFirestore.instance.batch();
      bool needsCommit = false;

      for (var doc in snap.docs) {
        final data = doc.data();
        final waiting = data['waiting_count'] ?? 0;
        final current = data['current_ticket'] ?? 0;
        final last = data['last_ticket'] ?? 0;

        if (waiting > 0 || current > 0 || last > 0) {
          batch.update(doc.reference, {
            'waiting_count': 0,
            'current_ticket': 0,
            'last_ticket': 0,
          });
          needsCommit = true;
        }
      }

      if (needsCommit) {
        await batch.commit();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text("Queue counters auto-reset (After 6 PM) 🌙")));
        }
      }
    }
  }

  // Scanner State
  bool _isScanning = false;
  MobileScannerController cameraController = MobileScannerController();

  // Scanned Data
  Map<String, dynamic>? _scannedTicket;
  String? _scannedQueueId;
  String? _scannedUid;

  void _addQueue(BuildContext ctx) {
    final t = TextEditingController();
    final c = TextEditingController();
    showDialog(
        context: ctx,
        builder: (ctx) => AlertDialog(
                title: const Text("New Queue"),
                content: Column(mainAxisSize: MainAxisSize.min, children: [
                  TextField(
                      controller: t,
                      decoration: const InputDecoration(
                          hintText: "Queue Name (e.g. Student Affairs)")),
                  const SizedBox(height: 10),
                  TextField(
                      controller: c,
                      decoration:
                          const InputDecoration(hintText: "Prefix (e.g. SA)"))
                ]),
                actions: [
                  ElevatedButton(
                      onPressed: () {
                        if (t.text.isNotEmpty) {
                          FirebaseFirestore.instance.collection('queues').add({
                            'name': t.text,
                            'prefix': c.text,
                            'current_ticket': 0,
                            'last_ticket': 0,
                            'waiting_count': 0,
                            'status': 'active'
                          });
                          Navigator.pop(ctx);
                        }
                      },
                      child: const Text("Create"))
                ]));
  }

  // --- ACTIONS ---

  Future<void> _processTicket(String action) async {
    if (_scannedQueueId == null || _scannedUid == null) return;
    final queueId = _scannedQueueId!; // Capture for use
    final uid = _scannedUid!; // Capture for use
    final ticketData = _scannedTicket; // Capture for use

    final queueRef =
        FirebaseFirestore.instance.collection('queues').doc(queueId);
    final ticketRef = queueRef.collection('tickets').doc(uid);

    await FirebaseFirestore.instance.runTransaction((tx) async {
      final qSnap = await tx.get(queueRef);
      if (!qSnap.exists) return;
      tx.delete(ticketRef);

      final currentWaiting = qSnap.data()?['waiting_count'] ?? 0;

      if (action == 'done' || action == 'skip') {
        // Decrement waiting only if > 0
        if (currentWaiting > 0) {
          tx.update(queueRef, {
            'waiting_count': currentWaiting - 1,
          });
        }

        if (action == 'done') {
          final ticketNum = ticketData?['number'] ?? 0;
          final current = qSnap.data()?['current_ticket'] ?? 0;
          if (ticketNum > current) {
            tx.update(queueRef, {'current_ticket': ticketNum});
          }
        }
      } else if (action == 'delete') {
        if (currentWaiting > 0) {
          tx.update(queueRef, {'waiting_count': currentWaiting - 1});
        }
      }
    });

    // NOTIFICATION: COMPLETED
    if (action == 'done') {
      try {
        const title = "Service Completed";
        const body =
            "Your request has been processed. Thank you for using Nish Services.";

        // 1. History
        await NotificationSender.saveNotificationHistory(uid, title, body);

        // 2. Push
        final userDoc =
            await FirebaseFirestore.instance.collection('users').doc(uid).get();
        final token = userDoc.data()?['fcm_token'] as String?;
        if (token != null) {
          await NotificationSender.sendNotification(token, title, body);
        }
      } catch (e) {
        debugPrint("Failed to send completion notification: $e");
      }
    }

    setState(() {
      _scannedTicket = null;
      _scannedQueueId = null;
      _scannedUid = null;
      _isScanning = false;
    });

    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text("Ticket $action!")));
    }
  }

  // Reset Queue Manually
  Future<void> _resetQueue(DocumentReference docRef) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Reset Queue?"),
        content: const Text(
            "This will set all counters (Current, Waiting, Last) to 0.\nAre you sure?"),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text("Cancel")),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text("Reset", style: TextStyle(color: Colors.red))),
        ],
      ),
    );

    if (confirm != true) return;

    final now = DateTime.now();
    final todayStr = "${now.year}-${now.month}-${now.day}";

    final batch = FirebaseFirestore.instance.batch();

    // 1. Reset Queue Counters
    batch.update(docRef, {
      'last_reset_str': todayStr,
      'current_ticket': 0,
      'last_ticket': 0,
      'waiting_count': 0,
    });

    // 2. Delete All Tickets
    // Note: If there are more than 500 tickets, this simple batch might fail (batch limit is 500 actions).
    // Assuming realistic employee queue usage is < 500 active waiting at once.
    final ticketsSnap = await docRef.collection('tickets').get();
    for (var doc in ticketsSnap.docs) {
      batch.delete(doc.reference);
    }

    await batch.commit();

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text("Queue has been reset & tickets cleared!")));
    }
  }

  // Delete Queue
  Future<void> _deleteQueue(String queueId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Delete Queue?"),
        content: const Text(
            "This will permanently delete this queue and all its tickets.\nAction cannot be undone."),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text("Cancel")),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text("Delete", style: TextStyle(color: Colors.red))),
        ],
      ),
    );

    if (confirm != true) return;

    final docRef = FirebaseFirestore.instance.collection('queues').doc(queueId);
    final batch = FirebaseFirestore.instance.batch();

    // 1. Delete Tickets (to prevent orphans)
    final tickets = await docRef.collection('tickets').get();
    for (var t in tickets.docs) {
      batch.delete(t.reference);
    }

    // 2. Delete Queue
    batch.delete(docRef);

    await batch.commit();

    // If we were managing this queue, unassign
    if (_assignedQueueId == queueId) {
      await _unassignSelf();
    }

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Queue deleted successfully.")));
    }
  }

  // Manually Call Next
  Future<void> _manualNext(DocumentReference docRef, int current) async {
    await FirebaseFirestore.instance.runTransaction((tx) async {
      final snap = await tx.get(docRef);
      if (!snap.exists) return;
      final data = snap.data() as Map<String, dynamic>;

      final waiting = data['waiting_count'] ?? 0;
      if (waiting <= 0) {
        // Prevent negative or if no one is waiting
        return;
      }

      final now = DateTime.now();
      final todayStr = "${now.year}-${now.month}-${now.day}";
      final lastReset = data['last_reset_str'] as String?;

      if (lastReset != todayStr) {
        // ... (Reset logic remains)
        tx.update(docRef, {
          'last_reset_str': todayStr,
          'current_ticket': 1,
          'last_ticket': 0,
          'waiting_count': 0
        });
        // Notify #1
        _notifyNextUser(docRef, 1, data['name'],
            title: "Now Serving",
            body:
                "It is your turn. Please proceed to the counter for ${data['name']} (Ticket #1).");
      } else {
        final nextNum = (data['current_ticket'] ?? 0) + 1;
        tx.update(docRef, {
          'current_ticket': nextNum,
          'waiting_count': FieldValue.increment(-1)
        });

        // 1. Notify "Now Serving" (Ticket #nextNum)
        _notifyNextUser(docRef, nextNum, data['name'],
            title: "Now Serving",
            body:
                "It is your turn. Please proceed to the counter for ${data['name']} (Ticket #$nextNum).");

        // 2. Notify "Approaching" (Ticket #nextNum + 3)
        // This alerts the person who is 3rd in line behind the current one.
        _notifyNextUser(docRef, nextNum + 3, data['name'],
            title: "Approaching Turn",
            body:
                "Your turn is approaching. Please prepare to proceed to the counter. Ticket #${nextNum + 3}.");
      }
    });
  }

  // Trigger Notification for the specific user
  Future<void> _notifyNextUser(
      DocumentReference queueRef, int ticketNum, String queueName,
      {required String title, required String body}) async {
    try {
      // 1. Find the ticket holder
      final snap = await queueRef
          .collection('tickets')
          .where('number', isEqualTo: ticketNum)
          .limit(1)
          .get();

      if (snap.docs.isEmpty) return;

      final uid = snap.docs.first.id;

      // 2. Save to User's Notification History
      await NotificationSender.saveNotificationHistory(uid, title, body);

      // 3. Get User's FCM Token & Push
      final userDoc =
          await FirebaseFirestore.instance.collection('users').doc(uid).get();

      final data = userDoc.data();
      final token = data?['fcm_token'] as String?;
      final role = data?['role'];

      // ONLY NOTIFY IF STUDENT
      if (token != null && role == 'student') {
        await NotificationSender.sendNotification(token, title, body);
      }
    } catch (e) {
      debugPrint("Failed to notify user $ticketNum: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loadingAssignment) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (_isScanning) {
      return _buildScanner();
    }

    if (_scannedTicket != null) {
      return _buildTicketActionScreen();
    }

    // SINGLE QUEUE DASHBOARD
    if (_assignedQueueId != null) {
      return _buildSingleQueueDashboard(_assignedQueueId!);
    }

    // DEFAULT ADMIN LIST
    return _buildAdminList();
  }

  Widget _buildSingleQueueDashboard(String queueId) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance
            .collection('queues')
            .doc(queueId)
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Scaffold(
                body: Center(child: CircularProgressIndicator()));
          }
          final qDoc = snapshot.data!;
          if (!qDoc.exists) {
            return Scaffold(
              appBar: AppBar(title: const Text("Error")),
              body: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text("Assigned Queue not found."),
                    TextButton(
                        onPressed: _unassignSelf,
                        child: const Text("Leave Dashboard"))
                  ],
                ),
              ),
            );
          }

          final data = qDoc.data() as Map<String, dynamic>;
          final name = data['name'];
          final current = data['current_ticket'] ?? 0;
          final waiting = data['waiting_count'] ?? 0;

          return Scaffold(
            appBar: AppBar(
              title: Text("Dashboard - $name"),
              actions: [
                IconButton(
                  icon: const Icon(Icons.refresh),
                  tooltip: "Reset Queue",
                  onPressed: () => _resetQueue(qDoc.reference),
                ),
                IconButton(
                    icon: const Icon(Icons.qr_code_scanner),
                    onPressed: () => setState(() => _isScanning = true)),
                PopupMenuButton(
                    onSelected: (v) {
                      if (v == 'leave') _unassignSelf();
                      if (v == 'delete') _deleteQueue(qDoc.id);
                    },
                    itemBuilder: (c) => [
                          const PopupMenuItem(
                              value: 'leave', child: Text("Switch Queue")),
                          const PopupMenuItem(
                              value: 'delete',
                              child: Text("Delete Queue",
                                  style: TextStyle(color: Colors.red)))
                        ])
              ],
            ),
            floatingActionButton: FloatingActionButton.extended(
              onPressed: waiting > 0
                  ? () => _manualNext(qDoc.reference, current)
                  : null, // Disable if no one is waiting
              label: const Text("Call Next"),
              icon: const Icon(Icons.campaign),
              backgroundColor: waiting > 0 ? AppColors.navy : Colors.grey,
            ),
            body: Column(
              children: [
                // 1. Stats Header
                Container(
                  padding: const EdgeInsets.all(20),
                  color: isDark ? AppColors.darkSurface : Colors.white,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      Column(
                        children: [
                          const Text("SERVING NOW",
                              style: TextStyle(
                                  fontSize: 12, fontWeight: FontWeight.bold)),
                          Text("$current",
                              style: const TextStyle(
                                  fontSize: 40,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.green)),
                        ],
                      ),
                      Container(width: 1, height: 50, color: Colors.grey),
                      Column(
                        children: [
                          const Text("WAITING",
                              style: TextStyle(
                                  fontSize: 12, fontWeight: FontWeight.bold)),
                          Text("$waiting",
                              style: const TextStyle(
                                  fontSize: 40, fontWeight: FontWeight.bold)),
                        ],
                      )
                    ],
                  ),
                ),
                const Divider(height: 1),
                // 2. Waiting List Title
                Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  color: AppColors.navy.withValues(alpha: 0.05),
                  child: const Text("WAITING LIST",
                      style: TextStyle(
                          color: Colors.grey, fontWeight: FontWeight.bold)),
                ),
                // 3. List
                Expanded(
                  child: StreamBuilder<QuerySnapshot>(
                    stream: qDoc.reference
                        .collection('tickets')
                        .orderBy('number')
                        .snapshots(),
                    builder: (ctx, tSnap) {
                      if (!tSnap.hasData) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      final tickets = tSnap.data!.docs;

                      if (tickets.isEmpty) {
                        return Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.people_outline,
                                  size: 64,
                                  color: Colors.grey.withValues(alpha: 0.3)),
                              const SizedBox(height: 16),
                              const Text("No students waiting.",
                                  style: TextStyle(color: Colors.grey)),
                            ],
                          ),
                        );
                      }

                      return ListView.builder(
                        itemCount: tickets.length,
                        itemBuilder: (c, i) {
                          final tData =
                              tickets[i].data() as Map<String, dynamic>;

                          // TIMESTAMP LOGIC
                          String timeStr = "";
                          if (tData['timestamp'] != null) {
                            final ts = tData['timestamp'] as Timestamp;
                            final dt = ts.toDate();
                            final hour = dt.hour.toString().padLeft(2, '0');
                            final minute = dt.minute.toString().padLeft(2, '0');
                            timeStr = "$hour:$minute";
                          }

                          return ListTile(
                            leading: CircleAvatar(
                                backgroundColor: AppColors.navy,
                                child: Text("${tData['number']}",
                                    style:
                                        const TextStyle(color: Colors.white))),
                            title: Text(tData['studentName'] ?? 'Unknown'),
                            subtitle: Text("ID: ${tData['studentId'] ?? 'NA'}"),
                            trailing: Text(timeStr,
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: Colors.grey)),
                          );
                        },
                      );
                    },
                  ),
                )
              ],
            ),
          );
        });
  }

  Widget _buildAdminList() {
    return Scaffold(
        appBar: AppBar(title: const Text("Queue Selection"), actions: [
          IconButton(
              icon: const Icon(Icons.add_circle),
              onPressed: () => _addQueue(context)),
        ]),
        body: StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance
              .collection('queues')
              .where('status', isEqualTo: 'active')
              .snapshots(),
          builder: (ctx, snap) {
            if (!snap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final docs = snap.data!.docs;
            return ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: docs.length,
                itemBuilder: (c, i) {
                  final doc = docs[i];
                  final data = doc.data() as Map<String, dynamic>;
                  return Card(
                    child: ListTile(
                      title: Text(data['name']),
                      subtitle: Text("Waiting: ${data['waiting_count']}"),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.delete, color: Colors.red),
                            onPressed: () => _deleteQueue(doc.id),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton(
                            child: const Text("Manage This"),
                            onPressed: () => _assignSelf(doc.id),
                          ),
                        ],
                      ),
                    ),
                  );
                });
          },
        ));
  }

  Widget _buildScanner() {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Scan Ticket"),
        leading: IconButton(
            icon: const Icon(Icons.close),
            onPressed: () => setState(() => _isScanning = false)),
      ),
      body: MobileScanner(
        controller: cameraController,
        onDetect: (capture) async {
          final List<Barcode> barcodes = capture.barcodes;
          for (final barcode in barcodes) {
            if (barcode.rawValue != null) {
              final parts = barcode.rawValue!.split('|');
              if (parts.length >= 3) {
                final qId = parts[0];
                final uid = parts[1];

                // If in Dashboard mode, prevent scanning other queues?
                if (_assignedQueueId != null && qId != _assignedQueueId) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                      content: Text("Ticket belongs to another queue!")));
                  continue;
                }

                final doc = await FirebaseFirestore.instance
                    .collection('queues')
                    .doc(qId)
                    .collection('tickets')
                    .doc(uid)
                    .get();

                if (!mounted) return;

                if (doc.exists) {
                  setState(() {
                    _scannedTicket = doc.data();
                    _scannedQueueId = qId;
                    _scannedUid = uid;
                    _isScanning = false;
                  });
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                      content: Text("Ticket not found or expired")));
                  setState(() => _isScanning = false);
                }
                break;
              }
            }
          }
        },
      ),
    );
  }

  Widget _buildTicketActionScreen() {
    final name = _scannedTicket!['studentName'] ?? 'Unknown';
    final id = _scannedTicket!['studentId'] ?? 'N/A';
    final number = _scannedTicket!['number'] ?? 0;

    return Scaffold(
      appBar: AppBar(title: const Text("Processing Ticket")),
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Icon(Icons.account_circle, size: 80, color: AppColors.navy),
            const SizedBox(height: 20),
            Text(name,
                textAlign: TextAlign.center,
                style:
                    const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
            Text("Student ID: $id",
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 16, color: Colors.grey)),
            const Divider(height: 40),
            Text("Ticket #$number",
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 48,
                    fontWeight: FontWeight.bold,
                    color: AppColors.navy)),
            const Spacer(),
            ElevatedButton.icon(
              icon: const Icon(Icons.check),
              label: const Text("DONE (COMPLETE)"),
              style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green,
                  padding: const EdgeInsets.all(16)),
              onPressed: () => _processTicket('done'),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              icon: const Icon(Icons.skip_next),
              label: const Text("SKIP"),
              onPressed: () => _processTicket('skip'),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              icon: const Icon(Icons.delete),
              label: const Text("DELETE / NO SHOW"),
              style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
              onPressed: () => _processTicket('delete'),
            ),
            const SizedBox(height: 20),
            TextButton(
                onPressed: () => setState(() => _scannedTicket = null),
                child: const Text("Cancel"))
          ],
        ),
      ),
    );
  }
}
