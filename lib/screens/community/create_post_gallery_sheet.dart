import 'package:flutter/material.dart';
import 'package:road_safety_app/utils/media_picker_helper.dart';

/// Opens the real device photo gallery across screens.
class CreatePostGallerySheet {
  const CreatePostGallerySheet._();

  static Future<String?> show(BuildContext context) {
    return MediaPickerHelper.pickFromGallery();
  }
}
