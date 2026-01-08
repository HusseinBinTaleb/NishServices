import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:file_picker/file_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import 'main.dart'; // For AppColors

class CampusMapPage extends StatefulWidget {
  const CampusMapPage({super.key});

  @override
  State<CampusMapPage> createState() => _CampusMapPageState();
}

class _CampusMapPageState extends State<CampusMapPage> {
  String? _selectedFloorId;

  // REPLACED hardcoded map with Firestore logic
  // final Map<String, List<Map<String, dynamic>>> _floorPois = ...

  Future<void> _seedPois() async {
    // Seed default POIs if collection is empty
    final pois = [
      {
        'floorId': 'local_-2',
        'x': 0.5,
        'y': 0.4,
        'icon':
            'local_dining', // We save IconData Code or Name mapping? simplified: 'local_dining' string
        'label': 'Cafeteria',
        'color': 0xFFFF9800 // Colors.orange value
      },
      {
        'floorId': 'local_-2',
        'x': 0.2,
        'y': 0.6,
        'icon': 'print',
        'label': 'Copy Center',
        'color': 0xFF2196F3 // Colors.blue
      },
      {
        'floorId': 'local_-2',
        'x': 0.8,
        'y': 0.6,
        'icon': 'meeting_room',
        'label': 'Student Club',
        'color': 0xFF9C27B0 // Colors.purple
      },
    ];

    final batch = FirebaseFirestore.instance.batch();
    for (var p in pois) {
      final ref = FirebaseFirestore.instance.collection('map_pois').doc();
      batch.set(ref, p);
    }
    await batch.commit();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text("POIs Seemded!"), backgroundColor: Colors.green));
    }
  }

  // Helper to map string/int to Icon
  IconData _getIcon(String name) {
    switch (name) {
      case 'local_dining':
        return Icons.local_dining;
      case 'print':
        return Icons.print;
      case 'meeting_room':
        return Icons.meeting_room;
      default:
        return Icons.location_on;
    }
  }

  Future<void> _launchExternalMap() async {
    const double lat = 41.1275;
    const double lng = 29.0250; // Approx location for Nişantaşı NeoTech
    final Uri url =
        Uri.parse("https://www.google.com/maps/search/?api=1&query=$lat,$lng");
    if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("Could not launch maps")));
      }
    }
  }

  void _showUploadDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => const UploadMapDialog(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text("Campus Map"),
        actions: [
          IconButton(
            icon: const Icon(Icons.map),
            tooltip: "Open Google Maps",
            onPressed: _launchExternalMap,
          ),
          IconButton(
            icon: const Icon(Icons.add_photo_alternate),
            tooltip: "Upload Floor Plan",
            onPressed: () => _showUploadDialog(context),
          ),
          IconButton(
              icon: const Icon(Icons.pin_drop),
              tooltip: "Seed POIs", // Dev helper
              onPressed: _seedPois)
        ],
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('campus_maps')
            .orderBy('order')
            .snapshots(),
        builder: (context, snapshot) {
          // 1. Static/Local Maps
          List<Map<String, dynamic>> allMaps = [
            {
              'id': 'local_-2',
              'title': '-2. Floor',
              'imageUrl': 'assets/floor_plans/floor_-2.png',
              'type': 'asset',
              'description': 'Student Center & Cafeteria (-2. Kat)',
              'order': -2
            }
          ];

          // 2. Merge with Firestore Maps
          if (snapshot.hasData) {
            final docs = snapshot.data!.docs;
            for (var doc in docs) {
              final data = doc.data() as Map<String, dynamic>;
              allMaps.add({
                'id': doc.id,
                'title': data['title'],
                'imageUrl': data['imageUrl'],
                'type': 'network',
                'description': data['description'],
                'order': data['order'] ?? 0
              });
            }
          }

          // 3. Sort by Order
          allMaps
              .sort((a, b) => (a['order'] as int).compareTo(b['order'] as int));

          // Auto-select
          if (_selectedFloorId == null && allMaps.isNotEmpty) {
            _selectedFloorId = allMaps.first['id'];
          }

          // Find current
          final selectedMap = allMaps.firstWhere(
              (m) => m['id'] == _selectedFloorId,
              orElse: () => allMaps.firstOrNull ?? allMaps.first); // fallback

          if (allMaps.isEmpty) {
            return const Center(child: Text("No maps available"));
          }

          return Stack(
            children: [
              // MAP VIEWER
              Positioned.fill(
                child: InteractiveViewer(
                  minScale: 0.5,
                  maxScale: 4.0,
                  constrained: false, // Allows the child to be its natural size
                  child: StreamBuilder<QuerySnapshot>(
                    stream: FirebaseFirestore.instance
                        .collection('map_pois')
                        .where('floorId', isEqualTo: selectedMap['id'])
                        .snapshots(),
                    builder: (ctx, poiSnap) {
                      final List<Map<String, dynamic>> pois = [];
                      if (poiSnap.hasData) {
                        for (var d in poiSnap.data!.docs) {
                          pois.add(d.data() as Map<String, dynamic>);
                        }
                      }
                      return _buildMapContent(selectedMap, pois);
                    },
                  ),
                ),
              ),

              // FLOATING CONTROLS (Right Side)
              Positioned(
                right: 16,
                top: 20,
                bottom: 100, // Leave space for bottom details
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                        color: isDark
                            ? AppColors.darkSurface.withValues(alpha: 0.9)
                            : Colors.white.withValues(alpha: 0.9),
                        borderRadius: BorderRadius.circular(25),
                        boxShadow: [
                          BoxShadow(
                              blurRadius: 10,
                              color: Colors.black.withValues(alpha: 0.1))
                        ]),
                    width: 60,
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: allMaps.map((map) {
                          final isSelected = map['id'] == _selectedFloorId;
                          return GestureDetector(
                            onTap: () =>
                                setState(() => _selectedFloorId = map['id']),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              margin: const EdgeInsets.symmetric(vertical: 8),
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                  color: isSelected
                                      ? AppColors.navy
                                      : Colors.transparent,
                                  shape: BoxShape.circle,
                                  border: isSelected
                                      ? null
                                      : Border.all(
                                          color: Colors.grey
                                              .withValues(alpha: 0.3))),
                              alignment: Alignment.center,
                              child: Text(
                                map['order'].toString(),
                                style: TextStyle(
                                    color: isSelected
                                        ? Colors.white
                                        : (isDark
                                            ? Colors.white70
                                            : Colors.black87),
                                    fontWeight: FontWeight.bold),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                ),
              ),

              // BOTTOM INFO CARD
              Positioned(
                  left: 20,
                  right: 20,
                  bottom: 30,
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                        color: isDark ? AppColors.darkSurface : Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                              blurRadius: 15,
                              color: Colors.black.withValues(alpha: 0.15),
                              offset: const Offset(0, 5))
                        ]),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                              color: AppColors.navy.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(12)),
                          child: const Icon(Icons.map_outlined,
                              color: AppColors.navy, size: 24),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(selectedMap['title'],
                                  style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold)),
                              const SizedBox(height: 4),
                              Text(selectedMap['description'] ?? "",
                                  style: const TextStyle(
                                      color: Colors.grey, fontSize: 12)),
                            ],
                          ),
                        )
                      ],
                    ),
                  ))
            ],
          );
        },
      ),
    );
  }

  Widget _buildMapContent(
      Map<String, dynamic> mapData, List<Map<String, dynamic>> pois) {
    // final pois = _floorPois[mapData['id']] ?? []; // REMOVED

    return Stack(
      children: [
        mapData['type'] == 'asset'
            ? Image.asset(mapData['imageUrl'])
            : Image.network(mapData['imageUrl']),
        ...pois.map((poi) {
          // FractionalOffset (0,0 is top-left, 1,1 is bottom-right)
          return Positioned.fill(
            child: Align(
              alignment: FractionalOffset(poi['x'], poi['y']),
              child: _buildMarker(poi),
            ),
          );
        })
      ],
    );
  }

// In _buildMarker logic, we need to adapt since 'icon' is now string and 'color' is int
  Widget _buildMarker(Map<String, dynamic> poi) {
    final iconData = _getIcon(poi['icon'] ?? 'location_on');
    final color = Color(poi['color'] ?? 0xFFFF0000); // Default Red

    return GestureDetector(
      onTap: () {
        showDialog(
            context: context,
            builder: (_) => AlertDialog(
                  title: Row(
                    children: [
                      Icon(iconData, color: color),
                      const SizedBox(width: 8),
                      Text(poi['label'] ?? 'Marker'),
                    ],
                  ),
                  content:
                      const Text("Open: 09:00 - 17:00\nCapacity: 50 Students"),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text("Close"))
                  ],
                ));
      },
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: const BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            boxShadow: [BoxShadow(blurRadius: 4, color: Colors.black26)]),
        child: Icon(iconData, color: color, size: 24),
      ),
    );
  }
}

class UploadMapDialog extends StatefulWidget {
  const UploadMapDialog({super.key});

  @override
  State<UploadMapDialog> createState() => _UploadMapDialogState();
}

class _UploadMapDialogState extends State<UploadMapDialog> {
  final _titleCtrl = TextEditingController(); // e.g., "-2. Kat"
  final _orderCtrl = TextEditingController(); // e.g., -2
  PlatformFile? _pickedFile;
  bool _uploading = false;

  Future<void> _pickImage() async {
    final result = await FilePicker.platform
        .pickFiles(type: FileType.image, withData: true); // Force bytes
    if (result != null) {
      setState(() => _pickedFile = result.files.first);
    }
  }

  Future<void> _submit() async {
    if (_titleCtrl.text.isEmpty || _pickedFile == null) return;

    setState(() => _uploading = true);

    try {
      // 1. Upload Image (Universal Bytes)
      final ref = FirebaseStorage.instance.ref().child(
          'campus_maps/${DateTime.now().millisecondsSinceEpoch}_${_pickedFile!.name}');

      if (_pickedFile!.bytes != null) {
        await ref.putData(_pickedFile!.bytes!);
      } else {
        throw Exception("File bytes missing (should be loaded).");
      }

      final url = await ref.getDownloadURL();

      // 2. Save to Firestore
      final order = int.tryParse(_orderCtrl.text) ?? 0;

      await FirebaseFirestore.instance.collection('campus_maps').add({
        'title': _titleCtrl.text,
        'imageUrl': url,
        'order': order, // For sorting floors
        'description': "Floor Plan: ${_titleCtrl.text}",
        'timestamp': FieldValue.serverTimestamp()
      });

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

  // Quick web check helper
  bool get kIsWeb => identical(0, 0.0);

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text("Upload Floor Plan"),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _titleCtrl,
            decoration:
                const InputDecoration(hintText: "Floor Name (e.g. -2. Floor)"),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _orderCtrl,
            keyboardType: TextInputType.number,
            decoration:
                const InputDecoration(hintText: "Order (e.g. -2) for sorting"),
          ),
          const SizedBox(height: 20),
          if (_pickedFile != null)
            Text("Selected: ${_pickedFile!.name}",
                style: const TextStyle(color: Colors.green))
          else
            ElevatedButton.icon(
              icon: const Icon(Icons.image),
              label: const Text("Pick Image"),
              onPressed: _pickImage,
            )
        ],
      ),
      actions: [
        if (_uploading)
          const CircularProgressIndicator()
        else
          ElevatedButton(
            onPressed: _submit,
            child: const Text("Upload"),
          )
      ],
    );
  }
}
