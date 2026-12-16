import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';

/// Real device camera & gallery picker + Base64 data URI encoder for MongoDB.
class MediaPickerHelper {
  MediaPickerHelper._();

  static final ImagePicker _picker = ImagePicker();

  static Future<String?> pickFromCamera({bool lowDataMode = false}) async {
    try {
      final picked = await _picker.pickImage(
        source: ImageSource.camera,
        maxWidth: lowDataMode ? 512 : 1024,
        maxHeight: lowDataMode ? 512 : 1024,
        imageQuality: lowDataMode ? 45 : 78,
      );
      return picked?.path;
    } catch (e) {
      debugPrint('Camera pick error: $e');
      return null;
    }
  }

  static Future<String?> pickFromGallery({bool lowDataMode = false}) async {
    try {
      final picked = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: lowDataMode ? 512 : 1024,
        maxHeight: lowDataMode ? 512 : 1024,
        imageQuality: lowDataMode ? 45 : 78,
      );
      return picked?.path;
    } catch (e) {
      debugPrint('Gallery pick error: $e');
      return null;
    }
  }

  /// Converts a local file path to a `data:image/jpeg;base64,...` URI so it
  /// persists in MongoDB and renders across devices. Passes through existing
  /// `http(s)://` or `data:image/` URLs unchanged.
  static Future<String?> toUploadableUrl(String? path) async {
    if (path == null || path.trim().isEmpty) return null;
    if (path.startsWith('http://') ||
        path.startsWith('https://') ||
        path.startsWith('data:image/')) {
      return path;
    }
    if (path.startsWith('assets/')) {
      return null;
    }
    try {
      final file = File(path);
      if (!await file.exists()) return null;
      final bytes = await file.readAsBytes();
      final lower = path.toLowerCase();
      final mime = lower.endsWith('.png')
          ? 'image/png'
          : lower.endsWith('.webp')
              ? 'image/webp'
              : 'image/jpeg';
      return 'data:$mime;base64,${base64Encode(bytes)}';
    } catch (e) {
      debugPrint('Failed to encode image: $e');
      return null;
    }
  }
}
