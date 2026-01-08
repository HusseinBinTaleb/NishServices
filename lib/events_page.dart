import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:intl/intl.dart';
import 'main.dart'; // For AppColors
import 'notification_sender.dart';
import 'app_strings.dart';
import 'package:showcaseview/showcaseview.dart';
import 'services/tutorial_service.dart';
import 'widgets/nish_showcase.dart';

import 'package:image_picker/image_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart'; // for kIsWeb

import 'package:add_2_calendar/add_2_calendar.dart';

class EventsPage extends StatefulWidget {
  final String role;
  const EventsPage({super.key, required this.role});

  @override
  State<EventsPage> createState() => _EventsPageState();
}

class _EventsPageState extends State<EventsPage> {
  // If role is admin, they can add/edit events.
  bool get isAdmin =>
      widget.role == 'professor' ||
      widget.role == 'employee' ||
      widget.role == 'admin';

  bool get canEdit => isAdmin;

  String _searchQuery = "";

  String _selectedCategory = "All";

  final GlobalKey _listKey = GlobalKey();
  final GlobalKey _searchKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _initShowcase());
  }

  Future<void> _initShowcase() async {
    const key = 'events_tutorial';
    if (await TutorialService().shouldShow(key) && mounted) {
      ShowcaseView.get().startShowCase([_searchKey]);
      await TutorialService().markShown(key);
    }
  }

  Widget _buildCategoryChip(String label) {
    final isSelected = _selectedCategory == label;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (selected) {
        if (selected) setState(() => _selectedCategory = label);
      },
      selectedColor: AppColors.navy,
      labelStyle: TextStyle(
          color: isSelected ? Colors.white : Colors.grey,
          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal),
    );
  }

  void _showEventDialog(BuildContext context,
      {Map<String, dynamic>? event, String? docId}) {
    if (!canEdit) return;

    final isEditing = event != null;
    final titleC = TextEditingController(text: event?['title'] ?? '');
    final locC = TextEditingController(text: event?['location'] ?? '');
    final typeC = TextEditingController(text: event?['type'] ?? '');
    final dateC = TextEditingController(text: event?['date'] ?? '');
    final descC = TextEditingController(text: event?['description'] ?? '');

    // Existing image URL
    String? currentImageUrl = event?['imageUrl'];

    XFile? pickedImage;
    Uint8List? pickedImageBytes;
    bool uploading = false;

    showDialog(
        context: context,
        builder: (ctx) {
          return StatefulBuilder(builder: (context, setState) {
            return AlertDialog(
              title: Text(isEditing ? "Edit Event" : "New Event"),
              content: SingleChildScrollView(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  TextField(
                      controller: titleC,
                      decoration: const InputDecoration(hintText: "Title")),
                  const SizedBox(height: 10),
                  const SizedBox(height: 10),
                  GestureDetector(
                    onTap: () async {
                      // 1. Pick Date
                      final pickedDate = await showDatePicker(
                          context: context,
                          initialDate: DateTime.now(),
                          firstDate: DateTime.now(),
                          lastDate: DateTime(2030));

                      if (pickedDate != null && context.mounted) {
                        // 2. Pick Time
                        final pickedTime = await showTimePicker(
                            context: context, initialTime: TimeOfDay.now());

                        if (pickedTime != null) {
                          final dt = DateTime(
                              pickedDate.year,
                              pickedDate.month,
                              pickedDate.day,
                              pickedTime.hour,
                              pickedTime.minute);
                          setState(() {
                            dateC.text =
                                DateFormat("d MMM yyyy HH:mm").format(dt);
                          });
                        }
                      }
                    },
                    child: AbsorbPointer(
                      child: TextField(
                          controller: dateC,
                          decoration: const InputDecoration(
                              hintText: "Date & Time (Tap)",
                              suffixIcon: Icon(Icons.access_time))),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                      controller: locC,
                      decoration: const InputDecoration(hintText: "Location")),
                  const SizedBox(height: 10),
                  TextField(
                      controller: typeC,
                      decoration: const InputDecoration(
                          hintText: "Type (e.g. Workshop)")),
                  const SizedBox(height: 10),
                  TextField(
                      controller: descC,
                      maxLines: 3,
                      decoration:
                          const InputDecoration(hintText: "Description")),
                  const SizedBox(height: 10),

                  // IMAGE PICKER UI
                  if (pickedImageBytes != null)
                    Stack(
                      children: [
                        Container(
                          height: 100,
                          width: double.infinity,
                          decoration: BoxDecoration(
                              color: Colors.grey[200],
                              borderRadius: BorderRadius.circular(8),
                              image: DecorationImage(
                                  image: MemoryImage(pickedImageBytes!),
                                  fit: BoxFit.cover)),
                        ),
                        Positioned(
                          right: 0,
                          top: 0,
                          child: IconButton(
                              onPressed: () => setState(() {
                                    pickedImage = null;
                                    pickedImageBytes = null;
                                  }),
                              icon: const Icon(Icons.close, color: Colors.red)),
                        )
                      ],
                    )
                  else if (currentImageUrl != null &&
                      currentImageUrl!.isNotEmpty)
                    Stack(
                      children: [
                        Container(
                          height: 100,
                          width: double.infinity,
                          decoration: BoxDecoration(
                              color: Colors.grey[200],
                              borderRadius: BorderRadius.circular(8),
                              image: DecorationImage(
                                  image: NetworkImage(currentImageUrl!),
                                  fit: BoxFit.cover)),
                        ),
                        Positioned(
                          right: 0,
                          top: 0,
                          child: IconButton(
                              onPressed: () =>
                                  setState(() => currentImageUrl = null),
                              icon: const Icon(Icons.close, color: Colors.red)),
                        )
                      ],
                    )
                  else
                    OutlinedButton.icon(
                        onPressed: () async {
                          final ImagePicker picker = ImagePicker();
                          final XFile? image = await picker.pickImage(
                              source: ImageSource.gallery);
                          if (image != null) {
                            final bytes = await image.readAsBytes();
                            setState(() {
                              pickedImage = image;
                              pickedImageBytes = bytes;
                            });
                          }
                        },
                        icon: const Icon(Icons.image),
                        label: const Text("Pick Image")),
                ]),
              ),
              actions: [
                if (uploading)
                  const CircularProgressIndicator()
                else
                  ElevatedButton(
                      onPressed: () async {
                        if (titleC.text.isNotEmpty) {
                          setState(() => uploading = true);
                          String imageUrl = currentImageUrl ?? '';

                          try {
                            // 1. Upload Image if new one selected
                            if (pickedImage != null &&
                                pickedImageBytes != null) {
                              try {
                                String ext = 'jpg';
                                if (pickedImage!.name.contains('.')) {
                                  ext = pickedImage!.name
                                      .split('.')
                                      .last
                                      .toLowerCase();
                                }
                                final safeName =
                                    "${DateTime.now().millisecondsSinceEpoch}.$ext";
                                final ref = FirebaseStorage.instance
                                    .ref()
                                    .child('events/$safeName');

                                await ref.putData(
                                    pickedImageBytes!,
                                    SettableMetadata(
                                        contentType: 'image/$ext'));
                                imageUrl = await ref.getDownloadURL();
                              } catch (e) {
                                debugPrint("Image Upload Error: $e");
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                          content:
                                              Text("Image upload failed: $e")));
                                }
                                setState(() => uploading = false);
                                return; // Stop if upload fails
                              }
                            }

                            // 2. Firestore Write
                            final data = {
                              'title': titleC.text.trim(),
                              'date': dateC.text.trim(),
                              'location': locC.text.trim(),
                              'type': typeC.text.trim(),
                              'description': descC.text.trim(),
                              'imageUrl': imageUrl,
                              'timestamp':
                                  Timestamp.now() // Use Client Timestamp
                            };

                            if (isEditing && docId != null) {
                              await FirebaseFirestore.instance
                                  .collection('events')
                                  .doc(docId)
                                  .update(data);
                            } else {
                              await FirebaseFirestore.instance
                                  .collection('events')
                                  .add(data);

                              // 3. Notify (Safe Block)
                              try {
                                await NotificationSender.sendTopicNotification(
                                    'events',
                                    "New Event: ${titleC.text}",
                                    "A new event at ${locC.text}");
                              } catch (n) {
                                debugPrint("Notification ignored: $n");
                              }
                            }

                            if (context.mounted) Navigator.pop(ctx);
                          } catch (e) {
                            debugPrint("Firestore Error: $e");
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text("Save failed: $e")));
                            }
                            setState(() => uploading = false);
                          }
                        }
                      },
                      style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.navy),
                      child: Text(isEditing ? "Save Changes" : "Post Event",
                          style: const TextStyle(color: Colors.white)))
              ],
            );
          });
        });
  }

  void _deleteEvent(String id) {
    if (!canEdit) return;

    // Confirm dialog
    showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
                title: const Text("Delete Event?"),
                content: const Text("This cannot be undone."),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text("Cancel")),
                  TextButton(
                      onPressed: () {
                        FirebaseFirestore.instance
                            .collection('events')
                            .doc(id)
                            .delete();
                        Navigator.pop(ctx);
                      },
                      child: const Text("Delete",
                          style: TextStyle(color: Colors.red)))
                ]));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(AppStrings.tr('events'))),
      floatingActionButton: canEdit
          ? FloatingActionButton(
              onPressed: () => _showEventDialog(context),
              backgroundColor: AppColors.navy,
              child: const Icon(Icons.add, color: Colors.white))
          : null,
      body: StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance
              .collection('events')
              .orderBy('timestamp', descending: true)
              .snapshots(),
          builder: (ctx, snap) {
            if (!snap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }

            // 1. EXTRACT DATA & CATEGORIES
            final allDocs = snap.data!.docs;
            final allEvents =
                allDocs.map((d) => d.data() as Map<String, dynamic>).toList();

            // Dynamic categories + 'All'
            final categories = {'All'};
            for (var e in allEvents) {
              if (e['type'] != null && e['type'].toString().isNotEmpty) {
                categories.add(e['type']);
              }
            }
            final categoryList = categories.toList()..sort();

            // 2. FILTERING
            final filteredDocs = allDocs.where((doc) {
              final data = doc.data() as Map<String, dynamic>;
              final type = data['type'] ?? 'General';
              final matchesCategory =
                  _selectedCategory == "All" || type == _selectedCategory;
              final title = (data['title'] ?? "").toString().toLowerCase();
              final matchesSearch = title.contains(_searchQuery.toLowerCase());
              return matchesCategory && matchesSearch;
            }).toList();

            return Column(
              children: [
                // Search Bar
                Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: NishShowcase(
                    globalKey: _searchKey,
                    description: 'Search for campus events here.',
                    title: 'Search',
                    child: TextField(
                      onChanged: (val) => setState(() => _searchQuery = val),
                      decoration: InputDecoration(
                          hintText: "Search Events...",
                          prefixIcon: const Icon(Icons.search),
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12))),
                    ),
                  ),
                ),
                // Categories
                SizedBox(
                  height: 50,
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    scrollDirection: Axis.horizontal,
                    itemCount: categoryList.length,
                    separatorBuilder: (c, i) => const SizedBox(width: 10),
                    itemBuilder: (c, i) => _buildCategoryChip(categoryList[i]),
                  ),
                ),
                const SizedBox(height: 10),
                // Events List
                Expanded(
                  child: filteredDocs.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.event_busy,
                                  size: 64, color: Colors.grey),
                              const SizedBox(height: 16),
                              Text("No events found",
                                  style: TextStyle(color: Colors.grey[600])),
                            ],
                          ),
                        )
                      : Showcase(
                          key: _listKey,
                          title: AppStrings.tr('tutorial_events_title'),
                          description: AppStrings.tr('tutorial_events_desc'),
                          overlayColor: Colors.black.withValues(alpha: 0.7),
                          targetShapeBorder: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16)),
                          child: ListView.builder(
                            padding: const EdgeInsets.all(16),
                            itemCount: filteredDocs.length,
                            itemBuilder: (c, i) {
                              final doc = filteredDocs[i];
                              final d = doc.data() as Map<String, dynamic>;
                              return GestureDetector(
                                onTap: () {
                                  Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                          builder: (_) =>
                                              EventDetailsPage(data: d)));
                                },
                                child: Stack(
                                  children: [
                                    EventCard(
                                        title: d['title'] ?? 'Event',
                                        date: d['date'] ?? 'SOON',
                                        loc: d['location'] ?? 'Campus',
                                        tag: d['type'] ?? 'General',
                                        imageUrl: d['imageUrl']),
                                    if (canEdit)
                                      Positioned(
                                        top: 10,
                                        right: 10,
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            IconButton(
                                              icon: const Icon(Icons.edit,
                                                  color: Colors.blue),
                                              onPressed: () => _showEventDialog(
                                                  context,
                                                  event: d,
                                                  docId: doc.id),
                                            ),
                                            IconButton(
                                                icon: const Icon(Icons.delete,
                                                    color: Colors.red),
                                                onPressed: () =>
                                                    _deleteEvent(doc.id)),
                                          ],
                                        ),
                                      )
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
                ),
              ],
            );
          }),
    );
  }
}

class EventCard extends StatelessWidget {
  final String title, date, loc, tag;
  final String? imageUrl; // NEW

  const EventCard(
      {super.key,
      required this.title,
      required this.date,
      required this.loc,
      required this.tag,
      this.imageUrl});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // Parse Date Logic
    String day = "";
    String month = "";
    String time = "";

    try {
      final parts = date.split(' ');
      if (parts.length >= 2) {
        day = parts[0];
        month = parts[1];
        // Format: d MMM yyyy HH:mm -> [d, MMM, yyyy, HH:mm]
        if (parts.length == 4) {
          time = parts[3]; // Just the time, skip year
        } else if (parts.length > 2) {
          // Fallback
          time = parts.sublist(2).join(' ');
        }
      } else {
        day = date;
      }
    } catch (e) {
      day = "?";
    }

    // Determine if we show image background
    final showImage = imageUrl != null && imageUrl!.isNotEmpty;

    return Container(
        margin: const EdgeInsets.only(bottom: 15),
        decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 10,
                  offset: const Offset(0, 4))
            ],
            border: isDark
                ? null
                : Border.all(color: AppColors.border.withValues(alpha: 0.5))),
        child: Row(children: [
          // DATE COLUMN - Modified to correct constraints
          Container(
              width: 85,
              height: 100, // Fixed height to match image ratio better
              decoration: BoxDecoration(
                color: isDark ? Colors.black26 : AppColors.background,
                borderRadius:
                    const BorderRadius.horizontal(left: Radius.circular(16)),
                image: showImage
                    ? DecorationImage(
                        image: CachedNetworkImageProvider(imageUrl!),
                        fit: BoxFit.cover)
                    : null,
              ),
              child: Container(
                decoration: BoxDecoration(
                    borderRadius: const BorderRadius.horizontal(
                        left: Radius.circular(16)),
                    color: showImage
                        ? Colors.black.withValues(alpha: 0.4)
                        : null), // Overlay if image exists
                padding: const EdgeInsets.all(8),
                child:
                    Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                  Text(day,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.fade,
                      style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          height: 1.0,
                          // If image shown, always white, else theme dependent
                          color: showImage ? Colors.white : AppColors.navy)),
                  if (month.isNotEmpty)
                    Text(month.toUpperCase(),
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                            color: showImage ? Colors.white70 : Colors.grey)),
                  if (time.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(time,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 10,
                            color: showImage ? Colors.white70 : Colors.grey))
                  ]
                ]),
              )),

          // INFO COLUMN
          Expanded(
              child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // TYPE TAG
                        Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                                color:
                                    AppColors.blueAccent.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(6)),
                            child: Text(tag.toUpperCase(),
                                style: const TextStyle(
                                    color: AppColors.blueAccent,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold))),
                        const SizedBox(height: 8),

                        // TITLE
                        Text(title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 16)),

                        const SizedBox(height: 8),

                        // LOCATION
                        Row(children: [
                          const Icon(Icons.location_on,
                              size: 14, color: Colors.grey),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(loc,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    color: Colors.grey, fontSize: 12)),
                          )
                        ])
                      ])))
        ]));
  }
}

class EventDetailsPage extends StatelessWidget {
  final Map<String, dynamic> data;
  const EventDetailsPage({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    final title = data['title'] ?? 'Event';
    final date = data['date'] ?? '';
    final loc = data['location'] ?? '';
    final desc = data['description'] ?? 'No description available.';
    final img = data['imageUrl'] as String?;

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 250.0,
            floating: false,
            pinned: true,
            flexibleSpace: FlexibleSpaceBar(
              background: img != null && img.isNotEmpty
                  ? CachedNetworkImage(
                      imageUrl: img,
                      fit: BoxFit.cover,
                      errorWidget: (context, url, error) => Container(
                          color: AppColors.navy,
                          child: const Icon(Icons.event,
                              size: 80, color: Colors.white)),
                    )
                  : Container(
                      color: Colors.grey[200],
                      alignment: Alignment.center,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.image, size: 50, color: Colors.grey),
                          const SizedBox(height: 8),
                          Text("Event Image",
                              style: TextStyle(
                                  color: Colors.grey[600],
                                  fontWeight: FontWeight.bold))
                        ],
                      )),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.all(16.0),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                Text(title, style: AppTextStyles.header),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(Icons.calendar_today,
                        size: 16, color: Colors.grey),
                    const SizedBox(width: 8),
                    Text(date,
                        style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: AppColors.navy)),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(Icons.location_on, size: 16, color: Colors.grey),
                    const SizedBox(width: 8),
                    Expanded(
                        child: Text(loc,
                            style: const TextStyle(color: Colors.grey))),
                  ],
                ),
                const SizedBox(height: 24),
                const Text("About Event",
                    style:
                        TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Text(desc, style: const TextStyle(fontSize: 16, height: 1.5)),
                const SizedBox(height: 40),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      DateTime startDate;
                      try {
                        // Attempt to parse format "d MMM yyyy HH:mm"
                        startDate = DateFormat("d MMM yyyy HH:mm").parse(date);
                      } catch (e) {
                        try {
                          // Fallback to just date
                          startDate = DateFormat("d MMM yyyy").parse(date);
                        } catch (e2) {
                          // Fallback now
                          startDate =
                              DateTime.now().add(const Duration(days: 1));
                        }
                      }

                      // Set default time to 9 AM
                      final eventStart = DateTime(
                          startDate.year, startDate.month, startDate.day, 9, 0);
                      final eventEnd = eventStart.add(const Duration(hours: 2));

                      final event = Event(
                        title: title,
                        description: desc,
                        location: loc,
                        startDate: eventStart,
                        endDate: eventEnd,
                        allDay: false,
                      );
                      Add2Calendar.addEvent2Cal(event);
                    },
                    icon: const Icon(Icons.calendar_month),
                    label: const Text("Add to Calendar"),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.navy,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.all(16),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
              ]),
            ),
          )
        ],
      ),
    );
  }
}
