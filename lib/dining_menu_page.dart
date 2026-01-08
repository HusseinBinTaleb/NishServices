import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:file_picker/file_picker.dart';
import 'services/firebase_storage_service.dart';
import 'cafeteria_menu_page.dart';
import 'main.dart'; // For AppColors
import 'app_strings.dart';
import 'services/tutorial_service.dart';

class CafeteriasPage extends StatefulWidget {
  const CafeteriasPage({super.key});

  @override
  State<CafeteriasPage> createState() => _CafeteriasPageState();
}

class _CafeteriasPageState extends State<CafeteriasPage> {
  bool _isAdmin = false;
  final GlobalKey _addVenueKey = GlobalKey();
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _checkRole();
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkTutorial());
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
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

  Future<void> _checkTutorial() async {
    const key = 'dining_tutorial';
    if (await TutorialService().shouldShow(key) && mounted) {
      // Tutorial logic
    }
  }

  /// Helper to parse "HH:mm" and check if current time is within range
  bool _isOpen(String? openTime, String? closeTime) {
    if (openTime == null || closeTime == null) return false;
    try {
      final now = TimeOfDay.now();
      final currentMinutes = now.hour * 60 + now.minute;

      final openParts = openTime.split(':');
      final openMinutes =
          int.parse(openParts[0]) * 60 + int.parse(openParts[1]);

      final closeParts = closeTime.split(':');
      final closeMinutes =
          int.parse(closeParts[0]) * 60 + int.parse(closeParts[1]);

      return currentMinutes >= openMinutes && currentMinutes <= closeMinutes;
    } catch (e) {
      return false; // Default to closed on error
    }
  }

  void _showAddVenueDialog({QueryDocumentSnapshot? doc}) {
    final nameCtrl = TextEditingController(text: doc?['name']);
    final detailsCtrl = TextEditingController(text: doc?['description']);
    PlatformFile? logoImage;

    // Parse times if editing
    TimeOfDay? parseTime(String? t) {
      if (t == null) return null;
      try {
        final parts = t.split(':');
        return TimeOfDay(
            hour: int.parse(parts[0]), minute: int.parse(parts[1]));
      } catch (_) {
        return null;
      }
    }

    TimeOfDay? openingTime = doc != null
        ? parseTime(doc['opening_time'])
        : const TimeOfDay(hour: 8, minute: 0);
    TimeOfDay? closingTime = doc != null
        ? parseTime(doc['closing_time'])
        : const TimeOfDay(hour: 17, minute: 0);
    bool isUploading = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(builder: (context, setDialogState) {
        Future<void> pickImage(bool isLogo) async {
          final result =
              await FilePicker.platform.pickFiles(type: FileType.image);
          if (result != null) {
            setDialogState(() {
              if (isLogo) {
                logoImage = result.files.first;
              }
            });
          }
        }

        Future<void> pickTime(bool isOpening) async {
          final t = await showTimePicker(
              context: context,
              initialTime: TimeOfDay(hour: isOpening ? 8 : 17, minute: 0));
          if (t != null) {
            setDialogState(() {
              if (isOpening) {
                openingTime = t;
              } else {
                closingTime = t;
              }
            });
          }
        }

        String formatTime(TimeOfDay? t) {
          if (t == null) return "Select Time";
          final hour = t.hour.toString().padLeft(2, '0');
          final min = t.minute.toString().padLeft(2, '0');
          return "$hour:$min";
        }

        return AlertDialog(
          title: Text(doc == null ? "Add Food Court Venue" : "Edit Venue"),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                      labelText: "Venue Name", border: OutlineInputBorder()),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () => pickImage(true),
                        icon:
                            Icon(logoImage != null ? Icons.check : Icons.image),
                        label: Text(logoImage != null ? "Logo Set" : "Logo"),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: logoImage != null
                              ? Colors.green
                              : Colors.grey[700],
                          foregroundColor: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => pickTime(true),
                        child: Text("Opens: ${formatTime(openingTime)}"),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => pickTime(false),
                        child: Text("Closes: ${formatTime(closingTime)}"),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: detailsCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                      labelText: "Description / Cuisines",
                      hintText: "Italian, Burgers, Coffee...",
                      border: OutlineInputBorder()),
                ),
                if (isUploading)
                  const Padding(
                    padding: EdgeInsets.only(top: 16),
                    child: LinearProgressIndicator(),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: isUploading ? null : () => Navigator.pop(ctx),
                child: const Text("Cancel")),
            ElevatedButton(
              onPressed: isUploading
                  ? null
                  : () async {
                      if (nameCtrl.text.isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text("Name is required")));
                        return;
                      }
                      setDialogState(() => isUploading = true);
                      try {
                        String? logoUrl;

                        final storage = FirebaseStorageService();
                        final timestamp = DateTime.now().millisecondsSinceEpoch;

                        if (logoImage != null && logoImage!.bytes != null) {
                          logoUrl = await storage.uploadFile(logoImage!.bytes!,
                              "cafeteria_logo_${timestamp}_${logoImage!.name}",
                              folderName: 'cafeterias/logos');
                        }

                        final data = {
                          'name': nameCtrl.text.trim(),
                          'description': detailsCtrl.text.trim(),
                          'opening_time': formatTime(openingTime),
                          'closing_time': formatTime(closingTime),
                          if (logoUrl != null) 'image_url': logoUrl,
                        };

                        if (doc == null) {
                          await FirebaseFirestore.instance
                              .collection('cafeterias')
                              .add({
                            ...data,
                            'image_url': logoUrl ?? '',
                            'created_at': FieldValue.serverTimestamp(),
                          });
                        } else {
                          await doc.reference.update(data);
                        }

                        if (context.mounted) Navigator.pop(ctx);
                      } catch (e) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text("Error: $e")));
                        }
                        setDialogState(() => isUploading = false);
                      }
                    },
              child: Text(doc == null ? "Save Venue" : "Update Venue"),
            )
          ],
        );
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: Text(AppStrings.tr('cafeteria'), // "Food Court"
            style: const TextStyle(fontWeight: FontWeight.bold)),
        centerTitle: true,
        elevation: 0,
        backgroundColor: Colors.white,
        foregroundColor: AppColors.navy,
      ),
      body: Column(
        children: [
          // 1. Search Bar
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: TextField(
              controller: _searchController,
              onChanged: (val) => setState(() => _searchQuery = val),
              decoration: InputDecoration(
                hintText: "Find Sushi, Burgers, Coffee...",
                prefixIcon: const Icon(Icons.search, color: Colors.grey),
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(vertical: 0),
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(30),
                    borderSide: BorderSide.none),
                enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(30),
                    borderSide: BorderSide.none),
                focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(30),
                    borderSide:
                        const BorderSide(color: AppColors.navy, width: 1)),
              ),
            ),
          ),

          // 2. Stream & Content
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('cafeterias')
                  .orderBy('created_at', descending: true)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Center(child: Text("Error loading venues"));
                }
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                // Filter docs based on search
                final allDocs = snapshot.data!.docs;
                final docs = allDocs.where((d) {
                  final data = d.data() as Map<String, dynamic>;
                  final name = (data['name'] ?? '').toString().toLowerCase();
                  final desc =
                      (data['description'] ?? '').toString().toLowerCase();
                  final q = _searchQuery.toLowerCase();
                  return name.contains(q) || desc.contains(q);
                }).toList();

                if (docs.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.search_off,
                            size: 60, color: Colors.grey[300]),
                        const SizedBox(height: 10),
                        Text("No venues found.",
                            style: TextStyle(color: Colors.grey[600])),
                      ],
                    ),
                  );
                }

                return ListView(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                  children: [
                    // 3. Featured Carousel (Only if search is empty to not distract)
                    if (_searchQuery.isEmpty && docs.isNotEmpty) ...[
                      const Text("Featured",
                          style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: AppColors.navy)),
                      const SizedBox(height: 10),
                      SizedBox(
                        height: 180,
                        child: PageView.builder(
                          itemCount: docs.length > 5 ? 5 : docs.length,
                          controller: PageController(viewportFraction: 0.9),
                          itemBuilder: (context, index) {
                            final data =
                                docs[index].data() as Map<String, dynamic>;
                            return _buildFeaturedCard(docs[index], data);
                          },
                        ),
                      ),
                      const SizedBox(height: 20),
                      const Text("All Venues",
                          style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: AppColors.navy)),
                      const SizedBox(height: 10),
                    ],

                    // 4. Venue List
                    ...docs.map((doc) {
                      final data = doc.data() as Map<String, dynamic>;
                      return _buildVenueCard(doc, data);
                    }),
                  ],
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: _isAdmin
          ? FloatingActionButton.extended(
              key: _addVenueKey,
              onPressed: _showAddVenueDialog,
              backgroundColor: AppColors.navy,
              icon: const Icon(Icons.add, color: Colors.white),
              label: const Text("Add Venue",
                  style: TextStyle(color: Colors.white)),
            )
          : null,
    );
  }

  Widget _buildFeaturedCard(
      QueryDocumentSnapshot doc, Map<String, dynamic> data) {
    return GestureDetector(
      onTap: () => _openMenu(doc, data),
      child: Container(
        margin: const EdgeInsets.only(right: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          image: DecorationImage(
            image: data['image_url'] != null && data['image_url'].isNotEmpty
                ? CachedNetworkImageProvider(data['image_url'])
                : const AssetImage('assets/placeholder_food.png')
                    as ImageProvider, // Fallback need asset or network
            fit: BoxFit.cover,
          ),
        ),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.transparent, Colors.black.withValues(alpha: 0.8)],
            ),
          ),
          padding: const EdgeInsets.all(16),
          alignment: Alignment.bottomLeft,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(data['name'] ?? 'Unknown',
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.bold)),
              Text(data['description'] ?? '',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white70)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildVenueCard(QueryDocumentSnapshot doc, Map<String, dynamic> data) {
    bool isOpen = _isOpen(
        data['opening_time'] as String?, data['closing_time'] as String?);

    return GestureDetector(
      onTap: () => _openMenu(doc, data),
      child: Container(
        margin: const EdgeInsets.only(bottom: 16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 10,
                offset: const Offset(0, 4))
          ],
        ),
        child: Column(
          children: [
            // Image Area
            Stack(
              children: [
                ClipRRect(
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(16)),
                  child: Container(
                    height: 140,
                    width: double.infinity,
                    color: Colors.grey[200],
                    child: data['image_url'] != null &&
                            data['image_url'].isNotEmpty
                        ? CachedNetworkImage(
                            imageUrl: data['image_url'],
                            fit: BoxFit.cover,
                            placeholder: (context, url) => Container(
                                color: Colors.grey[200],
                                child: const Center(
                                    child: CircularProgressIndicator())),
                            errorWidget: (context, url, error) => Icon(
                                Icons.store,
                                size: 50,
                                color: Colors.grey[400]))
                        : Icon(Icons.store, size: 50, color: Colors.grey[400]),
                  ),
                ),
                // Status Badge
                Positioned(
                  top: 12,
                  left: 12,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: isOpen ? Colors.green : Colors.red,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      isOpen ? "Open Now" : "Closed",
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
                // Admin Edit Button
                if (_isAdmin)
                  Positioned(
                    top: 10,
                    right: 10,
                    child: GestureDetector(
                      onTap: () => _showAddVenueDialog(doc: doc),
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: const BoxDecoration(
                            color: Colors.white, shape: BoxShape.circle),
                        child: const Icon(Icons.edit,
                            size: 16, color: AppColors.navy),
                      ),
                    ),
                  ),
              ],
            ),
            // Info Area
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(data['name'] ?? 'Venue',
                            style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: AppColors.navy)),
                        const SizedBox(height: 4),
                        Text(
                          data['description'] ?? 'No description',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: Colors.grey[600]),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Icon(Icons.access_time,
                                size: 14, color: Colors.grey[500]),
                            const SizedBox(width: 4),
                            Text(
                              "${data['opening_time'] ?? '--:--'} - ${data['closing_time'] ?? '--:--'}",
                              style: TextStyle(
                                  fontSize: 12, color: Colors.grey[500]),
                            ),
                          ],
                        )
                      ],
                    ),
                  ),
                  const CircleAvatar(
                    backgroundColor: Colors.transparent, // or button bg
                    child: Icon(Icons.arrow_forward_ios,
                        size: 16, color: Colors.grey),
                  )
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openMenu(QueryDocumentSnapshot doc, Map<String, dynamic> data) {
    Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => CafeteriaMenuPage(
                  cafeteriaId: doc.id,
                  cafeteriaName: data['name'] ?? 'Venue',
                  imageUrl: data['image_url'],
                  description: data['description'],
                  openTime: data['opening_time'],
                  closeTime: data['closing_time'],
                  isAdmin: _isAdmin,
                )));
  }
}
