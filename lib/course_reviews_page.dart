import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'main.dart'; // For AppColors, CourseDetailsPage, etc.
import 'dart:math';

class CourseReviewsPage extends StatefulWidget {
  final String? filterByProfessorUid;
  const CourseReviewsPage({super.key, this.filterByProfessorUid});

  @override
  State<CourseReviewsPage> createState() => _CourseReviewsPageState();
}

class _CourseReviewsPageState extends State<CourseReviewsPage> {
  bool canEdit = false;

  @override
  void initState() {
    super.initState();
    _checkRole();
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
          final r = doc.data()?['role'];
          canEdit = r == 'professor' || r == 'admin';
        });
      }
    }
  }

  final _searchController = TextEditingController();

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

  String? _selectedCollege;
  String? _selectedDepartment;

  void _addCourse() {
    final cCode = TextEditingController();
    final cName = TextEditingController();

    // Add Course State
    String? addCollege;
    String? addDept;

    showDialog(
        context: context,
        builder: (ctx) => StatefulBuilder(
            builder: (context, setState) => AlertDialog(
                    title: const Text("Add Course"),
                    content: SingleChildScrollView(
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        TextField(
                            controller: cCode,
                            decoration: const InputDecoration(
                                hintText: "Code (e.g. SE101)")),
                        const SizedBox(height: 8),
                        TextField(
                            controller: cName,
                            decoration:
                                const InputDecoration(hintText: "Course Name")),
                        const SizedBox(height: 16),

                        // College Dropdown
                        InputDecorator(
                          decoration: const InputDecoration(
                              labelText: "College / Faculty",
                              border: OutlineInputBorder()),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: addCollege,
                              isExpanded: true,
                              isDense: true,
                              items: _collegeMap.keys
                                  .map((c) => DropdownMenuItem(
                                      value: c,
                                      child: Text(c,
                                          overflow: TextOverflow.ellipsis)))
                                  .toList(),
                              onChanged: (v) {
                                setState(() {
                                  addCollege = v;
                                  addDept =
                                      null; // Reset dept when college changes
                                });
                              },
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Department Dropdown
                        InputDecorator(
                          decoration: const InputDecoration(
                              labelText: "Department",
                              border: OutlineInputBorder()),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: addDept,
                              isExpanded: true,
                              isDense: true,
                              items: (addCollege == null
                                      ? <String>[]
                                      : _collegeMap[addCollege]!)
                                  .map((d) => DropdownMenuItem(
                                      value: d,
                                      child: Text(d,
                                          overflow: TextOverflow.ellipsis)))
                                  .toList(),
                              onChanged: addCollege == null
                                  ? null
                                  : (v) => setState(() => addDept = v),
                            ),
                          ),
                        )
                      ]),
                    ),
                    actions: [
                      ElevatedButton(
                          onPressed: () {
                            if (cCode.text.isNotEmpty &&
                                addCollege != null &&
                                addDept != null) {
                              FirebaseFirestore.instance
                                  .collection('courses')
                                  .doc(cCode.text.toUpperCase()) // Idempotent
                                  .set({
                                'code': cCode.text.toUpperCase(),
                                'name': cName.text,
                                'college': addCollege,
                                'department': addDept,
                                'professor_uid':
                                    FirebaseAuth.instance.currentUser!.uid
                              }, SetOptions(merge: true));
                              Navigator.pop(ctx);
                            } else {
                              ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                      content: Text("Please fill all fields")));
                            }
                          },
                          child: const Text("Add"))
                    ])));
  }

  Future<void> _seedSECourses() async {
    final List<Map<String, String>> seCourses = [
      {
        'code': 'SE101',
        'name': 'Introduction to Software Engineering',
        'notes': 'Introduction to the major'
      },
      {
        'code': 'SE103',
        'name': 'Computer Programming I',
        'notes': '(Shared with CEN103)'
      },
      {
        'code': 'SE104',
        'name': 'Computer Programming II',
        'notes': '(Shared with CEN104)'
      },
      {'code': 'MATH101', 'name': 'Calculus I', 'notes': ''},
      {
        'code': 'SE201',
        'name': 'Software Requirements Analysis',
        'notes': 'Very Important'
      },
      {
        'code': 'SE202',
        'name': 'Software Design and Architecture',
        'notes': ''
      },
      {'code': 'SE301', 'name': 'Software Testing and Quality', 'notes': 'QA'},
      {'code': 'SE304', 'name': 'Web Application Development', 'notes': ''},
      {'code': 'SE306', 'name': 'Mobile Application Development', 'notes': ''},
      {'code': 'SE401', 'name': 'Software Project Management', 'notes': ''},
    ];

    bool confirm = await showDialog(
            context: context,
            builder: (ctx) => AlertDialog(
                  title: const Text("Seed SE Courses"),
                  content:
                      Text("Add ${seCourses.length} courses to Engineering?"),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: const Text("Cancel")),
                    TextButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        child: const Text("Add",
                            style: TextStyle(color: Colors.green))),
                  ],
                )) ??
        false;

    if (!confirm) return;

    final batch = FirebaseFirestore.instance.batch();
    final col = FirebaseFirestore.instance.collection('courses');
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';

    for (var c in seCourses) {
      // Use course code as ID to prevent duplicates (idempotent)
      final docRef = col.doc(c['code']);
      batch.set(docRef, {
        'code': c['code'],
        'name': c['name'],
        'college': 'Faculty of Engineering and Architecture',
        'department': 'Software Engineering',
        'description': c['notes'], // Storing notes as description
        'professor_uid': uid,
      });
    }

    await batch.commit();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Courses Added Successfully!")));
    }
  }

  Future<void> _seedElectives() async {
    final List<Map<String, String>> electives = [
      {'code': 'TURK101', 'name': 'Turkish Language I'},
      {'code': 'TURK102', 'name': 'Turkish Language II'},
      {'code': 'HIST101', 'name': 'Ataturk\'s Principles and History I'},
      {'code': 'HIST102', 'name': 'Ataturk\'s Principles and History II'},
      {'code': 'ENG101', 'name': 'English I (Academic Skills)'},
      {'code': 'ENG102', 'name': 'English II'},
    ];

    bool confirm = await showDialog(
            context: context,
            builder: (ctx) => AlertDialog(
                  title: const Text("Seed University Electives"),
                  content: Text("Add ${electives.length} elective courses?"),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: const Text("Cancel")),
                    TextButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        child: const Text("Add",
                            style: TextStyle(color: Colors.green))),
                  ],
                )) ??
        false;

    if (!confirm) return;

    final batch = FirebaseFirestore.instance.batch();
    final col = FirebaseFirestore.instance.collection('courses');
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';

    for (var c in electives) {
      final docRef = col.doc(c['code']);
      batch.set(docRef, {
        'code': c['code'],
        'name': c['name'],
        'college': 'University',
        'department': 'University Elective',
        'description': '',
        'professor_uid': uid,
      });
    }

    await batch.commit();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Electives Added Successfully!")));
    }
  }

  Future<void> _seedCEN() async {
    final List<Map<String, String>> cenCourses = [
      {'code': 'CEN101', 'name': 'Introduction to Computer Engineering'},
      {'code': 'CEN103', 'name': 'Algorithms and Programming I'},
      {'code': 'CEN104', 'name': 'Algorithms and Programming II'},
      {'code': 'MATH101', 'name': 'Calculus I'},
      {'code': 'MATH102', 'name': 'Calculus II'},
      {'code': 'PHYS101', 'name': 'Physics I'},
      {'code': 'PHYS102', 'name': 'Physics II'},
      {'code': 'CEN201', 'name': 'Data Structures'},
      {'code': 'CEN203', 'name': 'Object Oriented Programming (Java/C++)'},
      {'code': 'CEN205', 'name': 'Digital Logic Design'},
    ];

    bool confirm = await showDialog(
            context: context,
            builder: (ctx) => AlertDialog(
                  title: const Text("Seed Computer Engineering"),
                  content: Text(
                      "Add ${cenCourses.length} CEN courses to Engineering?"),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: const Text("Cancel")),
                    TextButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        child: const Text("Add",
                            style: TextStyle(color: Colors.green))),
                  ],
                )) ??
        false;

    if (!confirm) return;

    final batch = FirebaseFirestore.instance.batch();
    final col = FirebaseFirestore.instance.collection('courses');
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';

    for (var c in cenCourses) {
      final docRef = col.doc(c['code']);
      batch.set(docRef, {
        'code': c['code'],
        'name': c['name'],
        'college': 'Faculty of Engineering and Architecture',
        'department': 'Computer Engineering',
        'description': '',
        'professor_uid': uid,
      });
    }

    await batch.commit();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("CEN Courses Added Successfully!")));
    }
  }

  void _showFilterDialog() {
    showDialog(
      context: context,
      builder: (context) {
        String? tempCollege = _selectedCollege;
        String? tempDept = _selectedDepartment;

        return StatefulBuilder(builder: (context, setState) {
          return AlertDialog(
            title: const Text("Filter Courses"),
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
                  key: ValueKey(
                      tempCollege), // Force rebuild when college changes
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
              ],
            ),
            actions: [
              TextButton(
                onPressed: () {
                  // Clear filters
                  setState(() {
                    tempCollege = null;
                    tempDept = null;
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
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text("Course Reviews"),
        actions: [
          if (canEdit)
            PopupMenuButton<String>(
              onSelected: (value) {
                if (value == 'se') _seedSECourses();
                if (value == 'cen') _seedCEN();
                if (value == 'electives') _seedElectives();
              },
              itemBuilder: (context) => [
                const PopupMenuItem(
                  value: 'se',
                  child: Text("Seed SE Courses"),
                ),
                const PopupMenuItem(
                  value: 'cen',
                  child: Text("Seed Computer Engineering"),
                ),
                const PopupMenuItem(
                  value: 'electives',
                  child: Text("Seed Electives"),
                ),
              ],
              icon: const Icon(Icons.playlist_add),
              tooltip: "Seed Courses",
            )
        ],
      ),
      floatingActionButton: canEdit
          ? FloatingActionButton(
              onPressed: _addCourse,
              backgroundColor: AppColors.navy,
              child: const Icon(Icons.add, color: Colors.white))
          : null,
      body: Column(children: [
        // Filter Section
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 10,
                offset: const Offset(0, 5),
              )
            ],
            borderRadius:
                const BorderRadius.vertical(bottom: Radius.circular(20)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Search Bar
              Expanded(
                child: TextField(
                    controller: _searchController,
                    onChanged: (v) => setState(() {}),
                    style: TextStyle(
                        color: isDark ? Colors.white : AppColors.textDark),
                    decoration: InputDecoration(
                      hintText: "Search by code or name...",
                      hintStyle: TextStyle(color: Colors.grey.shade500),
                      prefixIcon: Icon(Icons.search,
                          color: isDark ? Colors.white70 : AppColors.navy),
                      filled: true,
                      fillColor:
                          isDark ? AppColors.darkSurface : Colors.grey[100],
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none),
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 12),
                    )),
              ),
              const SizedBox(width: 12),

              // Filter Button
              Container(
                decoration: BoxDecoration(
                  color:
                      (_selectedCollege != null || _selectedDepartment != null)
                          ? AppColors.navy
                          : (isDark ? AppColors.darkSurface : Colors.grey[100]),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: IconButton(
                  icon: Icon(Icons.filter_list,
                      color: (_selectedCollege != null ||
                              _selectedDepartment != null)
                          ? Colors.white
                          : (isDark ? Colors.white70 : Colors.grey[700])),
                  onPressed: _showFilterDialog,
                ),
              ),
            ],
          ),
        ),

        Expanded(
            child: StreamBuilder<QuerySnapshot>(stream: () {
          Query q = FirebaseFirestore.instance.collection('courses');
          if (widget.filterByProfessorUid != null) {
            q = q.where('professor_uid',
                isEqualTo: widget.filterByProfessorUid);
            // Cannot use orderBy('code') without composite index if we filter by field
            // So we skip orderBy in query if filtering, and can sort client side if needed.
          } else {
            q = q.orderBy('code');
          }
          return q.snapshots();
        }(), builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(child: Text("Error loading courses"));
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          var docs = snapshot.data!.docs;

          // 1. Filter by Department if selected, otherwise show empty or prompt
          if (_selectedDepartment != null) {
            docs = docs.where((d) {
              final data = d.data() as Map<String, dynamic>;
              return data['department'] == _selectedDepartment;
            }).toList();
          } else {
            // Nothing selected
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.filter_list_alt,
                      size: 80, color: Colors.grey.shade300),
                  const SizedBox(height: 16),
                  Text(
                    "Select College & Department to view courses",
                    style: TextStyle(color: Colors.grey.shade500, fontSize: 16),
                  ),
                ],
              ),
            );
          }

          // 2. Search Filter
          final query = _searchController.text.toLowerCase();
          if (query.isNotEmpty) {
            docs = docs.where((d) {
              final data = d.data() as Map<String, dynamic>;
              final code = data['code'].toString().toLowerCase();
              final name = data['name'].toString().toLowerCase();
              return code.contains(query) || name.contains(query);
            }).toList();
          }

          if (docs.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.folder_open,
                      size: 80, color: Colors.grey.shade300),
                  const SizedBox(height: 16),
                  Text(
                    "No courses found",
                    style: TextStyle(color: Colors.grey.shade500, fontSize: 16),
                  ),
                ],
              ),
            );
          }

          return ListView.builder(
              itemCount: docs.length,
              padding: const EdgeInsets.all(16),
              itemBuilder: (context, i) {
                final d = docs[i].data() as Map<String, dynamic>;
                final desc = d['description']?.toString() ?? '';
                final hasArabic = RegExp(r'[\u0600-\u06FF]').hasMatch(desc);

                return Container(
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardColor,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.05),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      )
                    ],
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => CourseDetailsPage(
                                courseId: docs[i].id,
                                courseData: d,
                                isStudent: !canEdit))),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 50,
                            height: 50,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  AppColors.navy,
                                  AppColors.navy.withValues(alpha: 0.7)
                                ],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              borderRadius: BorderRadius.circular(12),
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.navy.withValues(alpha: 0.3),
                                  blurRadius: 8,
                                  offset: const Offset(0, 4),
                                )
                              ],
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              d['code'].substring(
                                  0, min(3, d['code'].toString().length)),
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      d['code'],
                                      style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: isDark
                                              ? Colors.white
                                              : AppColors.navy,
                                          fontSize: 14),
                                    ),
                                    const Spacer(),
                                    if (d['department'] != null)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 8, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: AppColors.blueAccent
                                              .withValues(alpha: 0.1),
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                        child: Text(
                                          d['department'],
                                          style: TextStyle(
                                              fontSize: 10,
                                              color: isDark
                                                  ? Colors.blue[200]
                                                  : AppColors.blueAccent,
                                              fontWeight: FontWeight.w600),
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  d['name'],
                                  style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      color: isDark
                                          ? Colors.white
                                          : AppColors.textDark),
                                ),
                                if (desc.isNotEmpty && !hasArabic) ...[
                                  const SizedBox(height: 8),
                                  Text(
                                    desc,
                                    style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.grey.shade600,
                                        height: 1.4),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ]
                              ],
                            ),
                          ),
                          if (canEdit)
                            IconButton(
                                icon: const Icon(Icons.delete_outline,
                                    color: Colors.redAccent, size: 20),
                                onPressed: () async {
                                  final confirm = await showDialog<bool>(
                                      context: context,
                                      builder: (ctx) => AlertDialog(
                                              title:
                                                  const Text("Delete Course"),
                                              content: const Text(
                                                  "Are you sure you want to delete this course?"),
                                              actions: [
                                                TextButton(
                                                    onPressed: () =>
                                                        Navigator.pop(
                                                            ctx, false),
                                                    child:
                                                        const Text("Cancel")),
                                                TextButton(
                                                    onPressed: () =>
                                                        Navigator.pop(
                                                            ctx, true),
                                                    child: const Text("Delete",
                                                        style: TextStyle(
                                                            color: Colors.red)))
                                              ]));
                                  if (confirm == true) {
                                    await FirebaseFirestore.instance
                                        .collection('courses')
                                        .doc(docs[i].id)
                                        .delete();
                                  }
                                })
                        ],
                      ),
                    ),
                  ),
                );
              });
        }))
      ]),
    );
  }
}
