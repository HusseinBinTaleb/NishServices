import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';

class FirebaseStorageService {
  final FirebaseStorage _storage = FirebaseStorage.instance;

  /// Uploads a file (as bytes) to Firebase Storage.
  /// [fileData] must be Uint8List.
  Future<String?> uploadFile(Uint8List fileData, String fileName,
      {String folderName = 'uploads'}) async {
    try {
      final Reference ref = _storage.ref().child('$folderName/$fileName');

      // Upload raw data (works on Web & Mobile consistently)
      final UploadTask task = ref.putData(fileData);

      // Monitoring
      task.snapshotEvents.listen((TaskSnapshot snapshot) {
        double progress =
            (snapshot.bytesTransferred / snapshot.totalBytes) * 100;
        debugPrint('Upload is $progress% complete.');
      });

      final TaskSnapshot snapshot = await task;
      final String downloadUrl = await snapshot.ref.getDownloadURL();

      debugPrint("✅ Upload successful: $downloadUrl");
      return downloadUrl;
    } catch (e) {
      debugPrint("❌ Storage Error: $e");
      throw Exception("Upload failed: $e");
    }
  }

  /// Deletes a file from Firebase Storage given its download URL.
  Future<void> deleteFile(String downloadUrl) async {
    try {
      final Reference ref = _storage.refFromURL(downloadUrl);
      await ref.delete();
      debugPrint("✅ File deleted successfully: $downloadUrl");
    } catch (e) {
      debugPrint("❌ Storage Delete Error: $e");
      // We don't throw here to avoid blocking Firestore deletion if file is already gone
    }
  }
}
