import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'services/firebase_storage_service.dart';
import 'main.dart'; // For AppColors

class CafeteriaMenuPage extends StatefulWidget {
  final String cafeteriaId;
  final String cafeteriaName;
  final String? imageUrl;
  final String? description;
  final String? openTime;
  final String? closeTime;
  final bool isAdmin;

  const CafeteriaMenuPage({
    super.key,
    required this.cafeteriaId,
    required this.cafeteriaName,
    this.imageUrl,
    this.description,
    this.openTime,
    this.closeTime,
    required this.isAdmin,
  });

  @override
  State<CafeteriaMenuPage> createState() => _CafeteriaMenuPageState();
}

class _CafeteriaMenuPageState extends State<CafeteriaMenuPage> {
  // --- ADMIN ACTIONS ---
  void _showAddItemDialog({DocumentSnapshot? doc}) {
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

                // 1. Upload Image if selected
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
                      .doc(widget.cafeteriaId)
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
    return Scaffold(
      backgroundColor: Colors.white,
      body: NestedScrollView(
        headerSliverBuilder: (context, innerBoxIsScrolled) {
          return [
            SliverAppBar(
              expandedHeight: 220,
              pinned: true,
              backgroundColor: Colors.white,
              foregroundColor:
                  innerBoxIsScrolled ? AppColors.navy : Colors.white,
              elevation: 0,
              flexibleSpace: FlexibleSpaceBar(
                title: innerBoxIsScrolled
                    ? Text(widget.cafeteriaName,
                        style: const TextStyle(
                            color: AppColors.navy, fontWeight: FontWeight.bold))
                    : null,
                background: Stack(
                  fit: StackFit.expand,
                  children: [
                    widget.imageUrl != null && widget.imageUrl!.isNotEmpty
                        ? Image.network(widget.imageUrl!, fit: BoxFit.cover)
                        : Container(color: AppColors.navy),
                    Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.black.withValues(alpha: 0.3),
                            Colors.transparent,
                            Colors.black.withValues(alpha: 0.7),
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      bottom: 20,
                      left: 20,
                      right: 20,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(widget.cafeteriaName,
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 28,
                                  fontWeight: FontWeight.bold,
                                  shadows: [
                                    Shadow(
                                        color: Colors.black45, blurRadius: 10)
                                  ])),
                          if (widget.description != null &&
                              widget.description!.isNotEmpty)
                            Text(widget.description!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    color: Colors.white70, fontSize: 14)),
                          if (widget.openTime != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 4.0),
                              child: Row(
                                children: [
                                  const Icon(Icons.access_time,
                                      color: Colors.white, size: 14),
                                  const SizedBox(width: 4),
                                  Text(
                                    "${widget.openTime} - ${widget.closeTime}",
                                    style: const TextStyle(
                                        color: Colors.white, fontSize: 13),
                                  ),
                                  const Spacer(),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                if (widget.isAdmin)
                  IconButton(
                    icon: const Icon(Icons.add),
                    onPressed: () => _showAddItemDialog(),
                  )
              ],
            ),
          ];
        },
        body: StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance
              .collection('cafeterias')
              .doc(widget.cafeteriaId)
              .collection('menu')
              .orderBy('category')
              .snapshots(),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return const Center(child: Text("Error loading menu"));
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }

            final docs = snapshot.data!.docs;
            if (docs.isEmpty) {
              return const Center(
                  child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.restaurant_menu, size: 50, color: Colors.grey),
                  SizedBox(height: 10),
                  Text("No menu items yet.",
                      style: TextStyle(color: Colors.grey)),
                ],
              ));
            }

            // Group by category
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
                      padding: const EdgeInsets.only(bottom: 12.0, top: 8.0),
                      child: Text(entry.key,
                          style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: AppColors.navy)),
                    ),
                    ...entry.value.map((doc) {
                      final data = doc.data() as Map<String, dynamic>;
                      return Container(
                        margin: const EdgeInsets.only(bottom: 16),
                        decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: [
                              BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.05),
                                  blurRadius: 10,
                                  offset: const Offset(0, 4))
                            ]),
                        child: InkWell(
                          onTap: widget.isAdmin
                              ? () => _showAddItemDialog(doc: doc)
                              : null,
                          borderRadius: BorderRadius.circular(12),
                          child: Row(
                            children: [
                              // Image
                              ClipRRect(
                                borderRadius: const BorderRadius.horizontal(
                                    left: Radius.circular(12)),
                                child: Container(
                                  width: 100,
                                  height: 100,
                                  color: Colors.grey[100],
                                  child: data['image_url'] != null
                                      ? Image.network(data['image_url'],
                                          fit: BoxFit.cover)
                                      : const Icon(Icons.fastfood,
                                          color: Colors.grey),
                                ),
                              ),
                              // Info
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(data['name'] ?? '',
                                          style: const TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 16,
                                              color: AppColors.navy)),
                                      const SizedBox(height: 4),
                                      Text("${data['calories']} kcal",
                                          style: TextStyle(
                                              fontSize: 12,
                                              color: Colors.grey[600])),
                                      const SizedBox(height: 8),
                                      Text("${data['price']} TL",
                                          style: const TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 16,
                                              color: Colors.green)),
                                    ],
                                  ),
                                ),
                              ),
                              if (widget.isAdmin)
                                const Padding(
                                  padding: EdgeInsets.only(right: 12),
                                  child: Icon(Icons.edit,
                                      size: 18, color: Colors.grey),
                                )
                            ],
                          ),
                        ),
                      );
                    }),
                    const SizedBox(height: 12),
                  ],
                );
              }).toList(),
            );
          },
        ),
      ),
    );
  }
}
