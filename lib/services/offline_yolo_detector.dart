import 'dart:io';
import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:image/image.dart' as img;
import 'package:onnxruntime/onnxruntime.dart';
import 'package:road_safety_app/services/deployment_ai_service.dart';

/// On-device offline YOLO11n detector using `assets/models/last.onnx`.
///
/// Runs image decoding & tensor preprocessing in a background [Isolate],
/// so any user can detect Potholes & Speed Bumps offline without a server.
class OfflineYoloDetector {
  OfflineYoloDetector._();

  static const String modelAssetPath = 'assets/models/last.onnx';
  static const String modelName = 'YOLO11n-OnDevice (last.onnx)';
  static const int inputSize = 480;

  static OrtSession? _session;
  static bool _initializing = false;

  static Future<void> ensureInitialized() async {
    if (_session != null) return;
    while (_initializing) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
      if (_session != null) return;
    }
    _initializing = true;
    try {
      OrtEnv.instance.init();
      final rawAsset = await rootBundle.load(modelAssetPath);
      final bytes = rawAsset.buffer.asUint8List();
      final options = OrtSessionOptions();
      _session = OrtSession.fromBuffer(bytes, options);
    } catch (e) {
      debugPrint('OfflineYoloDetector init error: $e');
    } finally {
      _initializing = false;
    }
  }

  static Future<List<AiModelDetection>> detectFromFile(
    String imagePath, {
    double confThreshold = 0.55,
  }) async {
    await ensureInitialized();
    final session = _session;
    if (session == null) return const [];

    try {
      final bytes = await File(imagePath).readAsBytes();
      final inputFloats = await Isolate.run(() => _preprocessImage(bytes));
      if (inputFloats == null) return const [];

      final inputOrt = OrtValueTensor.createTensorWithDataList(
        inputFloats,
        [1, 3, inputSize, inputSize],
      );
      final runOptions = OrtRunOptions();
      final inputName = session.inputNames.first;
      final outputs = await session.runAsync(runOptions, {inputName: inputOrt});
      inputOrt.release();
      runOptions.release();

      if (outputs == null || outputs.isEmpty) return const [];
      final firstOut = outputs.first;
      final rawValue = firstOut?.value;
      for (final o in outputs) {
        o?.release();
      }

      if (rawValue is! List) return const [];
      return _parseYolo11Output(rawValue, confThreshold: confThreshold);
    } catch (e) {
      debugPrint('OfflineYoloDetector inference error: $e');
      return const [];
    }
  }

  static Float32List? _preprocessImage(Uint8List bytes) {
    final decodedRaw = img.decodeImage(bytes);
    if (decodedRaw == null) return null;
    final decoded = img.bakeOrientation(decodedRaw);
    final resized = img.copyResize(
      decoded,
      width: inputSize,
      height: inputSize,
    );

    const planeSize = inputSize * inputSize;
    final tensor = Float32List(3 * planeSize);
    for (int y = 0; y < inputSize; y++) {
      for (int x = 0; x < inputSize; x++) {
        final pixel = resized.getPixel(x, y);
        final idx = y * inputSize + x;
        tensor[idx] = pixel.r / 255.0;
        tensor[planeSize + idx] = pixel.g / 255.0;
        tensor[2 * planeSize + idx] = pixel.b / 255.0;
      }
    }
    return tensor;
  }

  /// Parses YOLO11n output tensor of shape [1, 6, 8400]
  /// where rows 4 & 5 are class scores for Pothole (0) and Speed_Bump (1).
  static List<AiModelDetection> _parseYolo11Output(
    List<dynamic> rawBatch, {
    required double confThreshold,
  }) {
    if (rawBatch.isEmpty || rawBatch.first is! List) return const [];
    final channels = rawBatch.first as List<dynamic>;
    if (channels.length < 6) return const [];

    final potholeScores = channels[4] as List<dynamic>;
    final bumpScores = channels[5] as List<dynamic>;
    final count = potholeScores.length;

    double bestPothole = 0;
    double bestBump = 0;

    for (int i = 0; i < count; i++) {
      final p = (potholeScores[i] as num).toDouble();
      final b = (bumpScores[i] as num).toDouble();
      if (p > bestPothole) bestPothole = p;
      if (b > bestBump) bestBump = b;
    }

    final detections = <AiModelDetection>[];
    if (bestPothole >= confThreshold) {
      detections.add(
        AiModelDetection(
          className: 'Pothole',
          hazardType: 'pothole',
          confidence: bestPothole.clamp(0.0, 1.0),
          confidencePercent: (bestPothole * 100).round().clamp(0, 100),
          estimatedSeverity: bestPothole >= 0.65 ? 'high' : 'medium',
          modelName: modelName,
        ),
      );
    }
    if (bestBump >= confThreshold) {
      detections.add(
        AiModelDetection(
          className: 'Speed_Bump',
          hazardType: 'speed_bump',
          confidence: bestBump.clamp(0.0, 1.0),
          confidencePercent: (bestBump * 100).round().clamp(0, 100),
          estimatedSeverity: bestBump >= 0.55 ? 'medium' : 'low',
          modelName: modelName,
        ),
      );
    }

    detections.sort((a, b) => b.confidence.compareTo(a.confidence));
    return detections;
  }
}
