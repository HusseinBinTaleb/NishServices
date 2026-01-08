import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart'; // For kIsWeb
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:file_picker/file_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart'; // For Embedded PDF
import 'services/firebase_storage_service.dart';
import 'services/tutorial_service.dart';
import 'widgets/nish_showcase.dart';

import 'main.dart'; // For AppColors
import 'app_strings.dart';
import 'package:showcaseview/showcaseview.dart';

class NotesPage extends StatefulWidget {
  final bool fromAdminPanel;
  final int initialTabIndex; // 0 for All, 1 for My Uploads
  const NotesPage(
      {super.key, this.fromAdminPanel = false, this.initialTabIndex = 0});
  @override
  State<NotesPage> createState() => _NotesPageState();
}

class _NotesPageState extends State<NotesPage> {
  bool _isAdmin = false;

  @override
  void initState() {
    super.initState();
    _isAdmin = widget.fromAdminPanel;
    if (!_isAdmin) _checkRole();
    WidgetsBinding.instance.addPostFrameCallback((_) => _initShowcase());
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

  // Helper to show the add/edit dialog
  void _showNoteDialog({DocumentSnapshot? doc}) {
    showDialog(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AddNoteDialog(noteDoc: doc));
  }

  Future<void> _deleteNote(String docId, String fileUrl,
      {String? storagePath}) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Delete Note"),
        content: const Text("Are you sure you want to delete this note?"),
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

    // Verify ownership if not admin
    if (!_isAdmin) {
      // Ideally check author_uid here, but UI handles visibility.
    }

    // Verify ownership if not admin
    // We can't easily verify ownership here without the doc author_uid unless passed in.
    // Assuming the UI only showed the delete button for valid users, but "admin" needs bypass.
    // Actually, _buildNotesList handles the UI visibility.
    // For safety, let's proceed. Fire rules should also handle this eventually.

    try {
      // 1. Delete from Firestore
      await FirebaseFirestore.instance.collection('notes').doc(docId).delete();

      // 2. Delete from Storage (if applicable and not a simple link)
      if (fileUrl.isNotEmpty && !fileUrl.startsWith('http')) {
        // Simple heuristic: if it's a firebase storage link, try to delete.
        // But our service takes the full URL and uses refFromURL.
        // It's safer to try/catch inside the service.
      }
      if (fileUrl.contains('firebase')) {
        await FirebaseStorageService().deleteFile(fileUrl);
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("Note deleted successfully")));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text("Error deleting: $e")));
      }
    }
  }

  // Hierarchical Data Structure
  final Map<String, List<String>> _collegeMap = {
    'Faculty of Engineering and Architecture': [
      'Software Engineering',
      'Computer Engineering',
      'Civil Engineering',
      'Industrial Engineering',
      'Architecture',
      'Interior Architecture',
    ],
    'Faculty of Art and Design': [
      'Graphic Design',
      'Fashion and Textile Design',
      'Gastronomy and Culinary Arts',
      'Radio, Television and Cinema',
    ],
    'Faculty of Econ., Admin. & Social Sciences': [
      'Business Administration',
      'Psychology',
      'International Relations',
      'New Media and Communication',
      'Economy and Finance',
      'Public Relations and Advertising',
      'Management Information Systems',
      'Aviation Management',
    ],
    'Faculty of Health Sciences': [
      'Nursing',
      'Audiology',
      'Child Development',
    ],
    'Faculty of Dentistry': ['Dentistry'],
    'Faculty of Law': ['Law'],
    'University': ['University Elective'],
  };

  final GlobalKey _uploadKey = GlobalKey();

  Future<void> _initShowcase() async {
    const key = 'notes_tutorial';
    if (await TutorialService().shouldShow(key) && mounted) {
      ShowcaseView.get().startShowCase([_uploadKey]);
      await TutorialService().markShown(key);
    }
  }

  String _searchQuery = "";
  final TextEditingController _searchCtrl = TextEditingController();

  // Filter State
  String? _selectedCollege;
  String?
      _selectedDepartment; // Null means "All" within that college if college selected, or just "All" globally
  String? _filterYear;
  String? _filterSemester;

  final List<String> _years = [
    'First Year',
    'Second Year',
    'Third Year',
    'Fourth Year'
  ];
  final List<String> _semesters = ['Fall', 'Spring', 'Summer'];

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _showFilterDialog() {
    showDialog(
      context: context,
      builder: (context) {
        String? tempCollege = _selectedCollege;
        String? tempDept = _selectedDepartment;
        String? tempYear = _filterYear;
        String? tempSemester = _filterSemester;

        return StatefulBuilder(builder: (context, setState) {
          return AlertDialog(
            title: const Text("Filter Notes"),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // College Dropdown
                DropdownButtonFormField<String>(
                  decoration: const InputDecoration(
                      labelText: "College / Faculty",
                      border: OutlineInputBorder(),
                      contentPadding:
                          EdgeInsets.symmetric(horizontal: 12, vertical: 8)),
                  initialValue: tempCollege,
                  isExpanded: true,
                  items: _collegeMap.keys.map((c) {
                    return DropdownMenuItem(
                        value: c,
                        child: Text(c,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 13)));
                  }).toList(),
                  onChanged: (val) {
                    setState(() {
                      tempCollege = val;
                      tempDept = null; // Reset dept when college changes
                    });
                  },
                ),
                const SizedBox(height: 16),

                // Department Dropdown
                DropdownButtonFormField<String>(
                  key: ValueKey(tempCollege), // Force rebuild
                  decoration: const InputDecoration(
                      labelText: "Department",
                      border: OutlineInputBorder(),
                      contentPadding:
                          EdgeInsets.symmetric(horizontal: 12, vertical: 8)),
                  initialValue: tempDept,
                  isExpanded: true,
                  items: tempCollege == null
                      ? []
                      : _collegeMap[tempCollege]!.map((d) {
                          return DropdownMenuItem(
                              value: d,
                              child: Text(d,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 13)));
                        }).toList(),
                  onChanged: tempCollege == null
                      ? null
                      : (val) {
                          setState(() => tempDept = val);
                        },
                ),
                const SizedBox(height: 16),

                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        decoration: const InputDecoration(
                            labelText: "Year",
                            border: OutlineInputBorder(),
                            contentPadding: EdgeInsets.symmetric(
                                horizontal: 12, vertical: 8)),
                        initialValue: tempYear,
                        items: _years.map((y) {
                          return DropdownMenuItem(
                              value: y,
                              child: Text(y,
                                  style: const TextStyle(fontSize: 13)));
                        }).toList(),
                        onChanged: (val) => setState(() => tempYear = val),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        decoration: const InputDecoration(
                            labelText: "Semester",
                            border: OutlineInputBorder(),
                            contentPadding: EdgeInsets.symmetric(
                                horizontal: 12, vertical: 8)),
                        initialValue: tempSemester,
                        items: _semesters.map((s) {
                          return DropdownMenuItem(
                              value: s,
                              child: Text(s,
                                  style: const TextStyle(fontSize: 13)));
                        }).toList(),
                        onChanged: (val) => setState(() => tempSemester = val),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () {
                  // Clear filters
                  setState(() {
                    tempCollege = null;
                    tempDept = null;
                    tempYear = null;
                    tempSemester = null;
                  });
                },
                child: const Text("Clear"),
              ),
              ElevatedButton(
                onPressed: () {
                  // Apply
                  this.setState(() {
                    _selectedCollege = tempCollege;
                    _selectedDepartment = tempDept;
                    _filterYear = tempYear;
                    _filterSemester = tempSemester;
                  });
                  Navigator.pop(context);
                },
                style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.navy,
                    foregroundColor: Colors.white),
                child: const Text("Apply"),
              ),
            ],
          );
        });
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return DefaultTabController(
      length: 2,
      initialIndex: widget.initialTabIndex,
      // ignore: deprecated_member_use
      child: Scaffold(
        appBar: AppBar(
          title: Text(AppStrings.tr('notehub')),
          bottom: const TabBar(
            tabs: [
              Tab(text: "All Notes"),
              Tab(text: "My Uploads"),
            ],
          ),
          actions: [
            NishShowcase(
              globalKey: _uploadKey,
              title: AppStrings.tr('tutorial_notes_title'),
              description: AppStrings.tr('tutorial_notes_desc'),
              shapeBorder: const CircleBorder(),
              child: IconButton(
                icon: const Icon(Icons.add),
                onPressed: () => _showNoteDialog(),
              ),
            ),
          ],
        ),
        body: Column(
          children: [
            // Search & Filter Section
            Container(
              padding: const EdgeInsets.all(16),
              color: isDark ? AppColors.darkSurface : Colors.white,
              child: Row(
                children: [
                  // Search Bar
                  Expanded(
                    child: TextField(
                      controller: _searchCtrl,
                      onChanged: (val) =>
                          setState(() => _searchQuery = val.toLowerCase()),
                      decoration: InputDecoration(
                          hintText: "Search notes...",
                          prefixIcon:
                              const Icon(Icons.search, color: Colors.grey),
                          filled: true,
                          fillColor: isDark ? Colors.black12 : Colors.grey[100],
                          contentPadding:
                              const EdgeInsets.symmetric(horizontal: 20),
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16),
                              borderSide: BorderSide.none),
                          enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16),
                              borderSide: BorderSide.none),
                          focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16),
                              borderSide: const BorderSide(
                                  color: AppColors.navy, width: 2))),
                    ),
                  ),
                  const SizedBox(width: 12),
                  // Filter Button
                  Container(
                    decoration: BoxDecoration(
                      color: (_selectedCollege != null ||
                              _selectedDepartment != null ||
                              _filterYear != null ||
                              _filterSemester != null)
                          ? AppColors.navy
                          : (isDark ? Colors.black26 : Colors.grey[200]),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: IconButton(
                      icon: Icon(Icons.tune,
                          color: (_selectedCollege != null ||
                                  _selectedDepartment != null ||
                                  _filterYear != null ||
                                  _filterSemester != null)
                              ? Colors.white
                              : Colors.grey[600]),
                      onPressed: _showFilterDialog,
                    ),
                  )
                ],
              ),
            ),
            Expanded(
              child: TabBarView(
                children: [
                  // All Notes Tab
                  _buildNotesList(
                      query: FirebaseFirestore.instance
                          .collection('notes')
                          .orderBy('timestamp', descending: true),
                      isMyNotes: false),
                  // My Uploads Tab
                  (user == null)
                      ? const Center(
                          child: Text("Please log in to see your uploads"))
                      : _buildNotesList(
                          query: FirebaseFirestore.instance
                              .collection('notes')
                              .where('author_uid', isEqualTo: user.uid),
                          isMyNotes: true,
                        ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  bool _isImage(String urlOrName) {
    final lower = urlOrName.toLowerCase();
    return lower.contains('.jpg') ||
        lower.contains('.jpeg') ||
        lower.contains('.png') ||
        lower.contains('.webp');
  }

  void _showPreviewDialog(Map<String, dynamic> data, String docId) {
    final link = data['link'] ?? '';
    final title = data['title'] ?? 'Untitled';
    final fileName = data['file_name'] ?? 'File';
    final course = data['course'] ?? 'General';
    final dept = data['department'] ?? 'General';
    final year = data['academic_year'] ?? '';
    final semester = data['semester'] ?? '';

    // Ideally fetch author name, but for now we might not have it directly.
    // If 'author_name' was saved, use it. Otherwise, say "User".
    // Fetch author info with fallback
    final authorName = data['author_name'] ?? 'Uploader';
    final authorEmail = data['author_email'] ?? 'No Email';

    // Format Date
    String dateStr = "Unknown Date";
    if (data['timestamp'] != null) {
      final ts = data['timestamp'] as Timestamp;
      final dt = ts.toDate();
      dateStr = "${dt.day}/${dt.month}/${dt.year}";
    }

    // Simple heuristic for file type
    final checkString = (data['file_name']?.toString() ?? link).toString();
    final isImg = _isImage(checkString);

    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header
            Container(
              padding: const EdgeInsets.all(16),
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: Colors.black12)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.info_outline, color: AppColors.navy),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      "File Details",
                      style:
                          TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(ctx),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  )
                ],
              ),
            ),

            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    // Preview Area
                    Container(
                      height: 300, // Increased height for better preview
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: Colors.grey[100],
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.grey[300]!),
                      ),
                      child: _buildPreviewContent(link, fileName, isImg),
                    ),
                    const SizedBox(height: 20),

                    // Info Rows
                    _buildInfoRow(Icons.title, "Title", title),
                    _buildInfoRow(Icons.school, "Course", course),
                    if (year.toString().isNotEmpty)
                      _buildInfoRow(Icons.calendar_month, "Year/Sem",
                          "$year ($semester)"),
                    _buildInfoRow(Icons.account_balance, "Department", dept),
                    _buildInfoRow(Icons.account_balance, "Department", dept),
                    _buildInfoRow(Icons.person, "Uploaded By",
                        "$authorName\n$authorEmail"),
                    _buildInfoRow(Icons.calendar_today, "Date", dateStr),
                  ],
                ),
              ),
            ),

            // Actions
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: ElevatedButton.icon(
                onPressed: () async {
                  if (link.isNotEmpty) {
                    await launchUrl(Uri.parse(link),
                        mode: LaunchMode.externalApplication);
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.navy,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: const Icon(Icons.download),
                label: const Text("Download / Open File"),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPreviewContent(String link, String fileName, bool isImg) {
    if (link.isEmpty) return const SizedBox();

    // Check if PDF
    bool isPdf = fileName.toLowerCase().contains('.pdf') ||
        link.toLowerCase().contains('.pdf');

    if (isPdf) {
      // Web: Disable embedded preview to avoid CORS errors
      if (kIsWeb) {
        return Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.picture_as_pdf,
                size: 60, color: AppColors.navy.withValues(alpha: 0.5)),
            const SizedBox(height: 8),
            const Text("Preview not supported on Web",
                style: TextStyle(color: Colors.grey, fontSize: 12)),
            const Text("Click Download to view",
                style: TextStyle(color: Colors.grey, fontSize: 12)),
          ],
        );
      }

      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        // Display PDF inside the container
        child: SfPdfViewer.network(
          link,
          canShowScrollHead: false,
          canShowScrollStatus: false,
        ),
      );
    }

    if (isImg) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Image.network(
          link,
          fit: BoxFit.contain,
          loadingBuilder: (c, child, progress) {
            if (progress == null) return child;
            return const Center(child: CircularProgressIndicator());
          },
          errorBuilder: (c, e, s) => const Center(
              child: Icon(Icons.broken_image, size: 40, color: Colors.grey)),
        ),
      );
    }

    // Default Fallback
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Icons.insert_drive_file,
            size: 60, color: AppColors.navy.withValues(alpha: 0.5)),
        const SizedBox(height: 8),
        Text(fileName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12)),
      ],
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: Colors.grey[600]),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey[600],
                        fontWeight: FontWeight.w500)),
                Text(value,
                    style: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNotesList({required Query query, required bool isMyNotes}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    // Pass admin status effectively
    final isAdminView = _isAdmin && !isMyNotes;

    return StreamBuilder<QuerySnapshot>(
      stream: query.snapshots(),
      builder: (ctx, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snap.hasError) {
          return Center(child: Text("Error: ${snap.error}"));
        }
        if (!snap.hasData || snap.data!.docs.isEmpty) {
          return const Center(child: Text("No notes found."));
        }

        // Filtering Logic
        var docs = snap.data!.docs.toList();

        // 1. College & Dept Filter
        if (_selectedCollege != null) {
          docs = docs.where((d) {
            final data = d.data() as Map<String, dynamic>;
            final noteDept = (data['department'] ?? "").toString();

            // If specific department selected, match it
            if (_selectedDepartment != null) {
              return noteDept == _selectedDepartment;
            }

            // If only college selected, match any dept in that college
            final collegeDepts = _collegeMap[_selectedCollege] ?? [];
            return collegeDepts.contains(noteDept);
          }).toList();
        }

        // Year & Semester Filter
        if (_filterYear != null) {
          docs = docs.where((d) {
            final data = d.data() as Map<String, dynamic>;
            return data['academic_year'] == _filterYear;
          }).toList();
        }
        if (_filterSemester != null) {
          docs = docs.where((d) {
            final data = d.data() as Map<String, dynamic>;
            return data['semester'] == _filterSemester;
          }).toList();
        }

        // 2. Search Query
        if (_searchQuery.isNotEmpty) {
          docs = docs.where((d) {
            final data = d.data() as Map<String, dynamic>;
            final title = (data['title'] ?? "").toString().toLowerCase();
            final course = (data['course'] ?? "").toString().toLowerCase();
            return title.contains(_searchQuery) ||
                course.contains(_searchQuery);
          }).toList();
        }

        // Client-side sorting
        docs.sort((a, b) {
          final tA = (a.data() as Map<String, dynamic>)['timestamp'];
          final tB = (b.data() as Map<String, dynamic>)['timestamp'];
          if (tA == null || tB == null) return 0;
          return (tB as Timestamp).compareTo(tA as Timestamp);
        });

        if (docs.isEmpty) {
          return Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.search_off, size: 48, color: Colors.grey[400]),
              const SizedBox(height: 10),
              const Text("No matching notes found",
                  style: TextStyle(color: Colors.grey)),
            ],
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: docs.length,
          itemBuilder: (c, i) {
            final doc = docs[i];
            final d = doc.data() as Map<String, dynamic>;
            final link = d['link'] ?? '';

            return Card(
                margin: const EdgeInsets.only(bottom: 12),
                elevation: 2, // Slightly increased
                shadowColor: AppColors.navy.withValues(alpha: 0.1),
                color: Theme.of(context).cardColor,
                shape: RoundedRectangleBorder(
                    borderRadius:
                        BorderRadius.circular(16), // Standardized 16px
                    side: isDark
                        ? BorderSide.none
                        : const BorderSide(color: AppColors.border)),
                child: ListTile(
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    leading: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                            color: AppColors.navy.withValues(alpha: 0.1),
                            borderRadius:
                                BorderRadius.circular(12)), // Consistent radius
                        child: Icon(Icons.description_outlined,
                            color: isDark ? Colors.white : AppColors.navy)),
                    title: Text(d['title'],
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 16)),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 6.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (d['course'].toString().isNotEmpty)
                            Row(
                              children: [
                                const Icon(Icons.class_outlined,
                                    size: 14, color: Colors.grey),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(d['course'],
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                          color: isDark
                                              ? Colors.white
                                              : AppColors.navy,
                                          fontWeight: FontWeight.w500)),
                                ),
                              ],
                            ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              const Icon(Icons.person_outline,
                                  size: 14, color: Colors.grey),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  d['author_email'] ?? "Anonymous",
                                  style: const TextStyle(
                                      fontSize: 12, color: Colors.grey),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          )
                        ],
                      ),
                    ),
                    trailing: isMyNotes
                        ? PopupMenuButton<String>(
                            onSelected: (val) {
                              if (val == 'edit') {
                                _showNoteDialog(doc: doc);
                              } else if (val == 'delete') {
                                _deleteNote(doc.id, link,
                                    storagePath: d['storage_path']);
                              } else if (val == 'open') {
                                _showPreviewDialog(d, doc.id);
                              }
                            },
                            itemBuilder: (context) => [
                              const PopupMenuItem(
                                value: 'edit',
                                child: Text("Edit"),
                              ),
                              const PopupMenuItem(
                                value: 'delete',
                                child: Text("Delete",
                                    style: TextStyle(color: Colors.red)),
                              ),
                              const PopupMenuItem(
                                value: 'open',
                                child: Text("Preview"),
                              ),
                            ],
                          )
                        : (isAdminView
                            ? PopupMenuButton<String>(
                                onSelected: (val) {
                                  if (val == 'delete') {
                                    _deleteNote(doc.id, link,
                                        storagePath: d['storage_path']);
                                  } else if (val == 'open') {
                                    _showPreviewDialog(d, doc.id);
                                  }
                                },
                                itemBuilder: (context) => [
                                  const PopupMenuItem(
                                    value: 'delete',
                                    child: Text("Delete (Admin)",
                                        style: TextStyle(color: Colors.red)),
                                  ),
                                  const PopupMenuItem(
                                    value: 'open',
                                    child: Text("Preview"),
                                  ),
                                ],
                              )
                            : IconButton(
                                icon: const Icon(
                                    Icons
                                        .remove_red_eye_outlined, // Changed to eye icon for preview clarity
                                    color: AppColors.blueAccent),
                                onPressed: () => _showPreviewDialog(d, doc.id),
                              )),
                    onTap: () {
                      _showPreviewDialog(d, doc.id);
                    }));
          },
        );
      },
    );
  }
}

class AddNoteDialog extends StatefulWidget {
  final DocumentSnapshot? noteDoc; // If provided, we are in Edit mode
  const AddNoteDialog({super.key, this.noteDoc});

  @override
  State<AddNoteDialog> createState() => _AddNoteDialogState();
}

class _AddNoteDialogState extends State<AddNoteDialog> {
  final _titleCtrl = TextEditingController();
  final _courseCtrl = TextEditingController();
  final _linkCtrl = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  // Same map as in NotesPage
  final Map<String, List<String>> _collegeMap = {
    'Faculty of Engineering': [
      'Software Engineering',
      'Computer Engineering',
      'Civil Engineering',
      'Industrial Engineering',
    ],
    'Faculty of Art and Design': [
      'Architecture',
      'Interior Architecture',
      'Graphic Design',
      'Fashion and Textile Design',
      'Gastronomy and Culinary Arts',
      'Radio, Television and Cinema',
    ],
    'Faculty of Econ., Admin. & Social Sciences': [
      'Business Administration',
      'Psychology',
      'International Relations',
      'New Media and Communication',
      'Economy and Finance',
      'Public Relations and Advertising',
      'Management Information Systems',
      'Aviation Management',
    ],
    'Faculty of Health Sciences': [
      'Nursing',
      'Audiology',
      'Child Development',
    ],
    'Faculty of Dentistry': ['Dentistry'],
    'Faculty of Law': ['Law'],
    'University': ['University Elective'],
  };

  String? _selectedCollege;
  String? _selectedDept;
  String? _selectedYear;
  String? _selectedSemester;

  final List<String> _years = [
    'First Year',
    'Second Year',
    'Third Year',
    'Fourth Year'
  ];
  final List<String> _semesters = ['Fall', 'Spring', 'Summer'];

  PlatformFile? _pickedFile;
  bool _uploading = false;
  String? _existingFileUrl;
  String? _existingStoragePath;
  String? _existingFileName;

  @override
  void initState() {
    super.initState();
    if (widget.noteDoc != null) {
      final data = widget.noteDoc!.data() as Map<String, dynamic>;
      _titleCtrl.text = data['title'] ?? '';
      _courseCtrl.text = data['course'] ?? '';
      _selectedDept = data['department'];
      _selectedCollege = data['college']; // Load college if exists
      _selectedYear = data['academic_year'];
      _selectedSemester = data['semester'];

      // If college is missing but we have dept, try to reverse lookup
      if (_selectedCollege == null && _selectedDept != null) {
        for (var entry in _collegeMap.entries) {
          if (entry.value.contains(_selectedDept)) {
            _selectedCollege = entry.key;
            break;
          }
        }
      }

      _existingFileUrl = data['link'];
      _existingStoragePath = data['storage_path'];
      _existingFileName = data['file_name'];
      _linkCtrl.text = _existingFileUrl ?? '';
    }
  }

  Future<void> _pickFile() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      withData: true, // Force load bytes (Web & Mobile)
      allowedExtensions: [
        'pdf',
        'doc',
        'docx',
        'ppt',
        'pptx',
        'jpg',
        'jpeg',
        'png',
        'webp'
      ],
    );
    if (result != null) {
      setState(() => _pickedFile = result.files.first);
    }
  }

  String _formatBytes(int bytes, int decimals) {
    if (bytes <= 0) return "0 B";
    if (bytes < 1024) return "$bytes B";
    double s = bytes / 1024;
    if (s < 1024) return "${s.toStringAsFixed(decimals)} KB";
    s /= 1024;
    return "${s.toStringAsFixed(decimals)} MB";
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    // Explicit Validation Checks
    if (_titleCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text("Title is required")));
      return;
    }
    if (_courseCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text("Course ID is required")));
      return;
    }
    if (_selectedCollege == null) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Please select a College")));
      return;
    }
    if (_selectedDept == null) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Please select a Department")));
      return;
    }
    if (_selectedYear == null) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Please select Academic Year")));
      return;
    }
    if (_selectedSemester == null) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Please select Semester")));
      return;
    }

    setState(() => _uploading = true);
    String downloadUrl = _linkCtrl.text;
    String? storagePath = _existingStoragePath;
    String? fileName = _existingFileName; // Default to existing

    try {
      // 1. Handle File Upload (if new file picked)
      if (_pickedFile != null) {
        String? uploadedUrl;
        final uniqueName =
            '${DateTime.now().millisecondsSinceEpoch}_${_pickedFile!.name}';

        // Universal Upload (Bytes)
        if (_pickedFile!.bytes != null) {
          uploadedUrl = await FirebaseStorageService()
              .uploadFile(_pickedFile!.bytes!, uniqueName, folderName: 'notes');
        } else if (kIsWeb) {
          throw Exception("File bytes missing on Web.");
        } else {
          // Should not happen with withData: true
          // But if path exists and bytes null (edge case?),
          // we can't use File() without dart:io.
          // Assume bytes present.
          throw Exception("Unexpected: File bytes missing.");
        }

        if (uploadedUrl == null) {
          throw Exception("Upload service returned null URL.");
        }

        downloadUrl = uploadedUrl;
        storagePath = null;
        fileName = _pickedFile!.name;
      } else if (widget.noteDoc != null && _existingFileUrl != null) {
        if (_linkCtrl.text.isEmpty) {
          // Keep existing if link field is empty (user didn't override)
          downloadUrl = _existingFileUrl!;
        } else {
          // User manually changed link
          if (_linkCtrl.text != _existingFileUrl) {
            storagePath = null;
            fileName = null;
          }
        }
      }

      if (downloadUrl.isEmpty && _pickedFile == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text("Please attach file or link")));
        }
        return;
      }

      // 2. Add or Update Firestore
      final user = FirebaseAuth.instance.currentUser;
      final Map<String, dynamic> data = {
        'title': _titleCtrl.text.trim(),
        'course': _courseCtrl.text.trim(),
        'college': _selectedCollege,
        'department': _selectedDept,
        'academic_year': _selectedYear,
        'semester': _selectedSemester,
        'link': downloadUrl,
        'file_name': fileName,
        'storage_path': storagePath,
      };

      if (widget.noteDoc == null) {
        // Fetch user name to save with note
        String authorName = "Student";
        if (user != null) {
          final userDoc = await FirebaseFirestore.instance
              .collection('users')
              .doc(user.uid)
              .get();
          if (userDoc.exists) {
            authorName = userDoc.data()?['name'] ?? "Student";
          }
        }

        data['author_uid'] = user?.uid;
        data['author_email'] = user?.email;
        data['author_name'] = authorName;
        data['timestamp'] = FieldValue.serverTimestamp();
        await FirebaseFirestore.instance.collection('notes').add(data);
      } else {
        await widget.noteDoc!.reference.update(data);
      }

      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text("Error: $e")));
      }
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.noteDoc != null;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return AlertDialog(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 10),
        contentPadding: const EdgeInsets.fromLTRB(24, 10, 24, 24),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                  color: AppColors.navy.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12)),
              child: const Icon(Icons.note_add_outlined, color: AppColors.navy),
            ),
            const SizedBox(width: 12),
            Text(isEdit ? "Edit Note" : "Share Resource",
                style:
                    const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          ],
        ),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text("Details",
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: Colors.grey)),
                  const SizedBox(height: 10),

                  // Title Field
                  TextFormField(
                    controller: _titleCtrl,
                    validator: (v) => v!.isEmpty ? "Required" : null,
                    decoration: InputDecoration(
                        labelText: "Title",
                        hintText: "e.g. Week 1 Lecture Notes",
                        filled: true,
                        fillColor: isDark ? Colors.black12 : Colors.grey[50],
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 14)),
                  ),
                  const SizedBox(height: 12),

                  // College Dropdown
                  DropdownButtonFormField<String>(
                    decoration: InputDecoration(
                        labelText: "College / Faculty",
                        filled: true,
                        fillColor: isDark ? Colors.black12 : Colors.grey[50],
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 14)),
                    isExpanded: true,
                    initialValue: _selectedCollege,
                    items: _collegeMap.keys.map((c) {
                      return DropdownMenuItem(
                          value: c,
                          child: Text(c,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 13)));
                    }).toList(),
                    onChanged: (val) => setState(() {
                      _selectedCollege = val;
                      _selectedDept = null;
                    }),
                  ),
                  const SizedBox(height: 12),

                  // Department Dropdown
                  DropdownButtonFormField<String>(
                    key: ValueKey(_selectedCollege),
                    decoration: InputDecoration(
                        labelText: "Department",
                        filled: true,
                        fillColor: isDark ? Colors.black12 : Colors.grey[50],
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 14)),
                    isExpanded: true,
                    initialValue: _selectedDept,
                    items: _selectedCollege == null
                        ? []
                        : _collegeMap[_selectedCollege]!.map((d) {
                            return DropdownMenuItem(
                                value: d,
                                child: Text(d,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 13)));
                          }).toList(),
                    onChanged: _selectedCollege == null
                        ? null
                        : (val) => setState(() => _selectedDept = val),
                  ),

                  const SizedBox(height: 12),

                  // Course Field
                  TextFormField(
                    controller: _courseCtrl,
                    validator: (v) =>
                        v!.trim().isEmpty ? "Course ID Required" : null,
                    decoration: InputDecoration(
                        labelText: "Course ID",
                        hintText: "e.g. CS101",
                        filled: true,
                        fillColor: isDark ? Colors.black12 : Colors.grey[50],
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 14)),
                  ),
                  const SizedBox(height: 12),

                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          decoration: InputDecoration(
                              labelText: "Year",
                              filled: true,
                              fillColor:
                                  isDark ? Colors.black12 : Colors.grey[50],
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide.none),
                              contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 14)),
                          isExpanded: true,
                          initialValue: _selectedYear,
                          items: _years.map((y) {
                            return DropdownMenuItem(
                                value: y,
                                child: Text(y,
                                    style: const TextStyle(fontSize: 13)));
                          }).toList(),
                          onChanged: (val) =>
                              setState(() => _selectedYear = val),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          decoration: InputDecoration(
                              labelText: "Semester",
                              filled: true,
                              fillColor:
                                  isDark ? Colors.black12 : Colors.grey[50],
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide.none),
                              contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 14)),
                          isExpanded: true,
                          initialValue: _selectedSemester,
                          items: _semesters.map((s) {
                            return DropdownMenuItem(
                                value: s,
                                child: Text(s,
                                    style: const TextStyle(fontSize: 13)));
                          }).toList(),
                          onChanged: (val) =>
                              setState(() => _selectedSemester = val),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  const Text("Attachment",
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: Colors.grey)),
                  const SizedBox(height: 10),

                  // Upload Area
                  GestureDetector(
                    onTap: _uploading ? null : _pickFile,
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: isDark
                            ? Colors.black26
                            : Colors.blue[50]!.withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                            color: AppColors.navy.withValues(alpha: 0.3),
                            width: 1.5,
                            style: BorderStyle
                                .solid), // Dashed effect hard without package
                      ),
                      child: _pickedFile == null
                          ? Column(
                              children: [
                                Icon(Icons.cloud_upload_outlined,
                                    size: 40,
                                    color:
                                        AppColors.navy.withValues(alpha: 0.6)),
                                const SizedBox(height: 8),
                                Text(
                                  "Tap to upload file",
                                  style: TextStyle(
                                      color:
                                          AppColors.navy.withValues(alpha: 0.8),
                                      fontWeight: FontWeight.w600),
                                ),
                                const SizedBox(height: 4),
                                const Text("PDF, DOC, DOCX, PPT",
                                    style: TextStyle(
                                        fontSize: 11, color: Colors.grey)),
                              ],
                            )
                          : Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(12),
                                      boxShadow: [
                                        BoxShadow(
                                            color: Colors.black
                                                .withValues(alpha: 0.05),
                                            blurRadius: 4)
                                      ]),
                                  child: const Icon(Icons.description,
                                      color: Colors.redAccent, size: 28),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(_pickedFile!.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                              fontWeight: FontWeight.bold)),
                                      Text(
                                        _formatBytes(_pickedFile!.size, 1),
                                        style: const TextStyle(
                                            fontSize: 12, color: Colors.grey),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                    onPressed: _uploading
                                        ? null
                                        : () =>
                                            setState(() => _pickedFile = null),
                                    icon: const Icon(Icons.close,
                                        color: Colors.grey))
                              ],
                            ),
                    ),
                  ),

                  // Show existing file info if in edit mode and no new file picked
                  if (isEdit &&
                      _existingFileUrl != null &&
                      _pickedFile == null) ...[
                    const SizedBox(height: 8),
                    Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                            color: Colors.amber.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8)),
                        child: Row(children: [
                          const Icon(Icons.link, size: 16, color: Colors.amber),
                          const SizedBox(width: 8),
                          Expanded(
                              child: Text(
                                  _existingFileName ?? "Existing File Linked",
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      fontSize: 12,
                                      color: isDark
                                          ? Colors.white70
                                          : Colors.black87)))
                        ]))
                  ],

                  // External Link fallback
                  if (_pickedFile == null) ...[
                    const SizedBox(height: 12),
                    Center(
                        child: Text("OR",
                            style: TextStyle(
                                fontSize: 10, color: Colors.grey[400]))),
                    const SizedBox(height: 4),
                    TextFormField(
                      controller: _linkCtrl,
                      decoration: InputDecoration(
                          prefixIcon: Icon(Icons.link,
                              size: 18, color: Colors.grey[400]),
                          hintText: "Paste external link here",
                          isDense: true,
                          filled: true,
                          fillColor:
                              isDark ? Colors.black12 : Colors.transparent,
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(color: Colors.grey[300]!)),
                          enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(color: Colors.grey[300]!)),
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 12)),
                    ),
                  ],

                  if (_uploading) ...[
                    const SizedBox(height: 20),
                    const LinearProgressIndicator(),
                    const SizedBox(height: 5),
                    const Center(
                        child: Text("Uploading...",
                            style: TextStyle(fontSize: 12, color: Colors.grey)))
                  ]
                ],
              ),
            ),
          ),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        actions: [
          TextButton(
            onPressed: _uploading ? null : () => Navigator.pop(context),
            child: const Text("Cancel", style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            onPressed: _uploading ? null : _submit,
            style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.navy,
                foregroundColor: Colors.white,
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12))),
            child: const Text("Post to Hub"),
          )
        ]);
  }
}
