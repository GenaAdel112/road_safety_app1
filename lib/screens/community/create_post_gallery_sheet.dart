import 'package:flutter/material.dart';
import 'package:road_safety_app/state/app_state.dart';
import 'package:road_safety_app/utils/media_picker_helper.dart';

/// Opens the real device photo gallery across screens.
class CreatePostGallerySheet {
  const CreatePostGallerySheet._();

  static Future<String?> show(BuildContext context) {
    final lowData = AppStateScope.of(context).lowDataMode;
    return MediaPickerHelper.pickFromGallery(lowDataMode: lowData);
  }
}
