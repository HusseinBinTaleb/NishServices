import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

class MigrationService {
  /// Migrates courses from "Faculty of Engineering" to "Faculty of Engineering and Architecture"
  /// and moves Architecture departments to the new faculty.
  Future<void> migrateEngineeringFaculty() async {
    final firestore = FirebaseFirestore.instance;
    final coursesRef = firestore.collection('courses');
    final batch = firestore.batch();
    int operationCount = 0;

    // 1. Migrate "Faculty of Engineering" -> "Faculty of Engineering and Architecture"
    final engineeringDocs = await coursesRef
        .where('college', isEqualTo: 'Faculty of Engineering')
        .get();

    debugPrint(
        "Found ${engineeringDocs.docs.length} Engineering courses to migrate.");

    for (var doc in engineeringDocs.docs) {
      batch.update(doc.reference, {
        'college': 'Faculty of Engineering and Architecture',
      });
      operationCount++;
    }

    // 2. Migrate Architecture Depts from "Faculty of Art and Design" -> "Faculty of Engineering and Architecture"
    final artDocs = await coursesRef
        .where('college', isEqualTo: 'Faculty of Art and Design')
        .get();

    // Filter client-side because Firestore 'in' queries are limited and we need specific departments
    final archDepts = ['Architecture', 'Interior Architecture'];

    int archCount = 0;
    for (var doc in artDocs.docs) {
      final data = doc.data();
      if (archDepts.contains(data['department'])) {
        batch.update(doc.reference, {
          'college': 'Faculty of Engineering and Architecture',
        });
        operationCount++;
        archCount++;
      }
    }

    debugPrint(
        "Found $archCount Architecture courses in Art Faculty to migrate.");

    if (operationCount > 0) {
      await batch.commit();
      debugPrint("Migration completed. $operationCount documents updated.");
    } else {
      debugPrint("No documents needed migration.");
    }
  }
}
