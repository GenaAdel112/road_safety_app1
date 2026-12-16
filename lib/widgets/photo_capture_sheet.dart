import 'package:flutter/material.dart';
import 'package:road_safety_app/state/app_state.dart';
import 'package:road_safety_app/utils/media_picker_helper.dart';

/// Opens the real device camera across screens (Profile, Report Hazard, Community Post).
class SimulatedCameraSheet {
  const SimulatedCameraSheet._();

  static Future<String?> show(BuildContext context) {
    final lowData = AppStateScope.of(context).lowDataMode;
    return MediaPickerHelper.pickFromCamera(lowDataMode: lowData);
  }
}
