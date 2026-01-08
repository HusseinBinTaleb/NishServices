import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:file_picker/file_picker.dart';
import 'services/firebase_storage_service.dart';
import 'main.dart'; // AppColors

class CafeteriaManagerDashboard extends StatefulWidget {
  const CafeteriaManagerDashboard({super.key});

  @override
  State<CafeteriaManagerDashboard> createState() =>
      _CafeteriaManagerDashboardState();
}

class _CafeteriaManagerDashboardState extends State<CafeteriaManagerDashboard> {
  String? _managedCafeteriaId;
  Map<String, dynamic>? _cafeteriaData;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadManagerData();
  }

  Future<void> _loadManagerData() async {
    setState(() => _isLoading = true);
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }

    try {
      // 1. Get User Role & Managed ID
      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();

      if (!userDoc.exists || userDoc.data()?['role'] != 'cafeteria_manager') {
        // Not a manager or no doc
        if (mounted) setState(() => _isLoading = false);
        return;
      }

      final managedId = userDoc.data()?['managed_cafeteria_id'];
      if (managedId == null) {
        // No cafeteria assigned
        if (mounted) setState(() => _isLoading = false);
        return;
      }

      // 2. Get Cafeteria Details
      final cafeDoc = await FirebaseFirestore.instance
          .collection('cafeterias')
          .doc(managedId)
          .get();

      if (cafeDoc.exists) {
        if (mounted) {
          setState(() {
            _managedCafeteriaId = managedId;
            _cafeteriaData = cafeDoc.data();
            _isLoading = false;
          });
        }
      } else {
        if (mounted) setState(() => _isLoading = false);
      }
    } catch (e) {
      debugPrint("Error loading manager data: $e");
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _updateVenueDetails() async {
    if (_managedCafeteriaId == null || _cafeteriaData == null) return;

    final nameCtrl = TextEditingController(text: _cafeteriaData!['name']);
    final descCtrl =
        TextEditingController(text: _cafeteriaData!['description']);
    final openCtrl =
        TextEditingController(text: _cafeteriaData!['opening_time']);
    final closeCtrl =
        TextEditingController(text: _cafeteriaData!['closing_time']);

    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Edit Venue Details"),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: "Name"),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: descCtrl,
                decoration: const InputDecoration(labelText: "Description"),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: openCtrl,
                decoration:
                    const InputDecoration(labelText: "Opening Time (HH:mm)"),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: closeCtrl,
                decoration:
                    const InputDecoration(labelText: "Closing Time (HH:mm)"),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Cancel")),
          ElevatedButton(
            onPressed: () async {
              try {
                await FirebaseFirestore.instance
                    .collection('cafeterias')
                    .doc(_managedCafeteriaId)
                    .update({
                  'name': nameCtrl.text.trim(),
                  'description': descCtrl.text.trim(),
                  'opening_time': openCtrl.text.trim(),
                  'closing_time': closeCtrl.text.trim(),
                });
                if (context.mounted) Navigator.pop(context);
                _loadManagerData(); // Refresh local data
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context)
                      .showSnackBar(SnackBar(content: Text("Error: $e")));
                }
              }
            },
            child: const Text("Save"),
          )
        ],
      ),
    );
  }

  void _showAddItemDialog({DocumentSnapshot? doc}) {
    if (_managedCafeteriaId == null) return;

    final nameCtrl = TextEditingController(text: doc?['name']);
    final priceCtrl = TextEditingController(text: doc?['price']?.toString());
    final calCtrl = TextEditingController(text: doc?['calories']?.toString());
    final catCtrl = TextEditingController(text: doc?['category'] ?? 'General');
    PlatformFile? pickedImage;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (context, setDialogState) {
        return AlertDialog(
          title: Text(doc == null ? "Add Menu Item" : "Edit Item"),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                      labelText: "Item Name", border: OutlineInputBorder()),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: priceCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                            labelText: "Price (TL)",
                            border: OutlineInputBorder()),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: calCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                            labelText: "Calories",
                            border: OutlineInputBorder()),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: catCtrl,
                  decoration: const InputDecoration(
                      labelText: "Category (e.g. Main, Drink)",
                      border: OutlineInputBorder()),
                ),
                const SizedBox(height: 10),
                ElevatedButton.icon(
                  onPressed: () async {
                    final result = await FilePicker.platform
                        .pickFiles(type: FileType.image);
                    if (result != null) {
                      setDialogState(() {
                        pickedImage = result.files.first;
                      });
                    }
                  },
                  icon: const Icon(Icons.image),
                  label: Text(pickedImage == null
                      ? "Change/Select Image"
                      : "Image Selected"),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: pickedImage != null ? Colors.green : null,
                  ),
                )
              ],
            ),
          ),
          actions: [
            if (doc != null)
              TextButton(
                onPressed: () async {
                  final confirm = await showDialog(
                      context: context,
                      builder: (dialogCtx) =>
                          AlertDialog(title: const Text("Delete?"), actions: [
                            TextButton(
                                onPressed: () =>
                                    Navigator.pop(dialogCtx, false),
                                child: const Text("No")),
                            TextButton(
                                onPressed: () => Navigator.pop(dialogCtx, true),
                                child: const Text("Yes"))
                          ]));
                  if (confirm == true) {
                    await doc.reference.delete();
                    if (context.mounted) Navigator.pop(ctx);
                  }
                },
                child:
                    const Text("Delete", style: TextStyle(color: Colors.red)),
              ),
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text("Cancel")),
            ElevatedButton(
              onPressed: () async {
                if (nameCtrl.text.isEmpty || priceCtrl.text.isEmpty) return;

                String? imageUrl;
                if (pickedImage != null && pickedImage!.bytes != null) {
                  imageUrl = await FirebaseStorageService().uploadFile(
                      pickedImage!.bytes!,
                      "menu_${DateTime.now().millisecondsSinceEpoch}_${pickedImage!.name}",
                      folderName: 'menu_items');
                }

                final data = {
                  'name': nameCtrl.text.trim(),
                  'price': double.tryParse(priceCtrl.text) ?? 0.0,
                  'calories': int.tryParse(calCtrl.text) ?? 0,
                  'category': catCtrl.text.trim(),
                  if (imageUrl != null) 'image_url': imageUrl,
                  'updated_at': FieldValue.serverTimestamp(),
                };

                if (doc == null) {
                  await FirebaseFirestore.instance
                      .collection('cafeterias')
                      .doc(_managedCafeteriaId)
                      .collection('menu')
                      .add(data);
                } else {
                  await doc.reference.update(data);
                }

                if (context.mounted) Navigator.pop(ctx);
              },
              child: const Text("Save"),
            )
          ],
        );
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (_managedCafeteriaId == null || _cafeteriaData == null) {
      return Scaffold(
        appBar: AppBar(title: const Text("Manager Dashboard")),
        body: const Center(
          child: Text(
            "Access Denied.\nYou are not assigned to manage any cafeteria.\nPlease contact Admin.",
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    final cafeName = _cafeteriaData!['name'] ?? 'My Venue';
    final cafeImage = _cafeteriaData!['image_url'];

    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: Text("Manager: $cafeName"),
        backgroundColor: AppColors.navy,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.edit),
            tooltip: "Edit Venue Details",
            onPressed: _updateVenueDetails,
          )
        ],
      ),
      body: Column(
        children: [
          // Header Info
          Container(
            padding: const EdgeInsets.all(16),
            color: Colors.white,
            child: Row(
              children: [
                Container(
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(
                    color: Colors.grey[200],
                    borderRadius: BorderRadius.circular(8),
                    image: cafeImage != null && cafeImage.isNotEmpty
                        ? DecorationImage(
                            image: NetworkImage(cafeImage), fit: BoxFit.cover)
                        : null,
                  ),
                  child: cafeImage == null || cafeImage.isEmpty
                      ? const Icon(Icons.store, color: Colors.grey)
                      : null,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(cafeName,
                          style: const TextStyle(
                              fontSize: 18, fontWeight: FontWeight.bold)),
                      Text(
                          "Hours: ${_cafeteriaData!['opening_time']} - ${_cafeteriaData!['closing_time']}",
                          style: TextStyle(color: Colors.grey[600])),
                    ],
                  ),
                )
              ],
            ),
          ),
          const Divider(height: 1),

          // Menu List
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('cafeterias')
                  .doc(_managedCafeteriaId)
                  .collection('menu')
                  .orderBy('category')
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.hasError) return const Text("Error loading menu");
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }

                final docs = snapshot.data!.docs;
                if (docs.isEmpty) {
                  return const Center(child: Text("No items. Add one!"));
                }

                // Group by category for cleaner list
                final Map<String, List<QueryDocumentSnapshot>> grouped = {};
                for (var doc in docs) {
                  final data = doc.data() as Map<String, dynamic>;
                  final cat = data['category'] ?? 'General';
                  if (!grouped.containsKey(cat)) grouped[cat] = [];
                  grouped[cat]!.add(doc);
                }

                return ListView(
                  padding: const EdgeInsets.all(16),
                  children: grouped.entries.map((entry) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8, top: 8),
                          child: Text(entry.key,
                              style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.navy)),
                        ),
                        ...entry.value.map((doc) {
                          final data = doc.data() as Map<String, dynamic>;
                          return Card(
                            margin: const EdgeInsets.only(bottom: 10),
                            child: ListTile(
                              leading: data['image_url'] != null
                                  ? Image.network(data['image_url'],
                                      width: 50, height: 50, fit: BoxFit.cover)
                                  : const Icon(Icons.fastfood),
                              title: Text(data['name'] ?? 'Item'),
                              subtitle: Text("${data['price']} TL"),
                              trailing: IconButton(
                                icon: const Icon(Icons.edit,
                                    color: AppColors.navy),
                                onPressed: () => _showAddItemDialog(doc: doc),
                              ),
                            ),
                          );
                        }),
                      ],
                    );
                  }).toList(),
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddItemDialog(),
        icon: const Icon(Icons.add),
        label: const Text("Add Item"),
        backgroundColor: AppColors.navy,
      ),
    );
  }
}
