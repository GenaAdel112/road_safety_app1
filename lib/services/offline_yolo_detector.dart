import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:image/image.dart' as img;
import 'package:onnxruntime/onnxruntime.dart';
import 'package:road_safety_app/services/deployment_ai_service.dart';
import 'package:road_safety_app/utils/background_executor.dart';

class _FramePayload {
  const _FramePayload({
    required this.isBgra,
    required this.yBytes,
    required this.width,
    required this.height,
    required this.yRowStride,
    this.uBytes,
    this.vBytes,
    this.uvRowStride = 0,
    this.uvPixelStride = 1,
  });

  final bool isBgra;
  final Uint8List yBytes;
  final int width;
  final int height;
  final int yRowStride;
  final Uint8List? uBytes;
  final Uint8List? vBytes;
  final int uvRowStride;
  final int uvPixelStride;
}

class RawYoloResult {
  const RawYoloResult({
    required this.detections,
    required this.inferenceMs,
  });

  final List<AiModelDetection> detections;
  final int inferenceMs;
}

/// On-device offline YOLO11n detector using `assets/models/last.onnx`.
///
/// Supports both still image files and zero-copy live [CameraImage] streams,
/// running preprocessing in a background [Isolate] and measuring exact per-frame
/// inference speed so auto-detect adapts directly to the device's model speed.
class OfflineYoloDetector {
  OfflineYoloDetector._();

  static const String modelAssetPath = 'assets/models/last.onnx';
  static const String modelName = 'YOLO11n-OnDevice (last.onnx)';
  static const int inputSize = 480;

  static OrtSession? _session;
  static bool _initializing = false;
  static int _lastInferenceMs = 0;

  static int get lastInferenceMs => _lastInferenceMs;

  static Future<void> ensureInitialized() async {
    if (_session != null) return;
    while (_initializing) {
      await Future<void>.delayed(const Duration(milliseconds: 25));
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

  /// Frees native ONNX session memory when AI scanning is closed.
  static void releaseModel() {
    try {
      _session?.release();
    } catch (_) {}
    _session = null;
  }

  static Future<List<AiModelDetection>> detectFromFile(
    String imagePath, {
    double confThreshold = 0.55,
  }) async {
    final res = await detectFromFileTimed(
      imagePath,
      confThreshold: confThreshold,
    );
    return res.detections;
  }

  static Future<RawYoloResult> detectFromFileTimed(
    String imagePath, {
    double confThreshold = 0.55,
  }) async {
    final sw = Stopwatch()..start();
    await ensureInitialized();
    final session = _session;
    if (session == null) {
      return RawYoloResult(
        detections: const [],
        inferenceMs: sw.elapsedMilliseconds,
      );
    }

    try {
      final bytes = await File(imagePath).readAsBytes();
      final inputFloats =
          await BackgroundExecutor.computeReused(_preprocessImage, bytes);
      if (inputFloats == null) {
        return RawYoloResult(
          detections: const [],
          inferenceMs: sw.elapsedMilliseconds,
        );
      }

      final detections = await _runTensor(
        session,
        inputFloats,
        confThreshold: confThreshold,
      );
      sw.stop();
      _lastInferenceMs = sw.elapsedMilliseconds;
      return RawYoloResult(
        detections: detections,
        inferenceMs: _lastInferenceMs,
      );
    } catch (e) {
      debugPrint('OfflineYoloDetector inference error: $e');
      return RawYoloResult(
        detections: const [],
        inferenceMs: sw.elapsedMilliseconds,
      );
    }
  }

  /// Directly inspects a live [CameraImage] frame without shutter lag or disk I/O.
  /// Supports Android YUV420 (`yuv420`) and iOS BGRA8888 (`bgra8888`).
  static Future<RawYoloResult> detectFromCameraImage(
    CameraImage frame, {
    double confThreshold = 0.55,
  }) async {
    final sw = Stopwatch()..start();
    await ensureInitialized();
    final session = _session;
    if (session == null || frame.planes.isEmpty) {
      return RawYoloResult(
        detections: const [],
        inferenceMs: sw.elapsedMilliseconds,
      );
    }

    try {
      final width = frame.width;
      final height = frame.height;
      final formatGroup = frame.format.group;
      final yBytes = Uint8List.fromList(frame.planes[0].bytes);
      final yRowStride = frame.planes[0].bytesPerRow;

      Uint8List? uBytes;
      Uint8List? vBytes;
      int uvRowStride = 0;
      int uvPixelStride = 1;
      if (frame.planes.length >= 3) {
        uBytes = Uint8List.fromList(frame.planes[1].bytes);
        vBytes = Uint8List.fromList(frame.planes[2].bytes);
        uvRowStride = frame.planes[1].bytesPerRow;
        uvPixelStride = frame.planes[1].bytesPerPixel ?? 1;
      }

      final payload = _FramePayload(
        isBgra: formatGroup == ImageFormatGroup.bgra8888,
        yBytes: yBytes,
        width: width,
        height: height,
        yRowStride: yRowStride,
        uBytes: uBytes,
        vBytes: vBytes,
        uvRowStride: uvRowStride,
        uvPixelStride: uvPixelStride,
      );
      final inputFloats =
          await BackgroundExecutor.computeReused(_preprocessFramePayload, payload);

      final detections = await _runTensor(
        session,
        inputFloats,
        confThreshold: confThreshold,
      );
      sw.stop();
      _lastInferenceMs = sw.elapsedMilliseconds;
      return RawYoloResult(
        detections: detections,
        inferenceMs: _lastInferenceMs,
      );
    } catch (e) {
      debugPrint('OfflineYoloDetector stream error: $e');
      return RawYoloResult(
        detections: const [],
        inferenceMs: sw.elapsedMilliseconds,
      );
    }
  }

  /// Encodes a live [CameraImage] to JPEG bytes only when a hazard is confirmed,
  /// avoiding expensive encoding on every empty frame.
  static Future<Uint8List?> encodeCameraImageToJpeg(CameraImage frame) async {
    try {
      final width = frame.width;
      final height = frame.height;
      final formatGroup = frame.format.group;
      final yBytes = Uint8List.fromList(frame.planes[0].bytes);
      final yRowStride = frame.planes[0].bytesPerRow;
      Uint8List? uBytes;
      Uint8List? vBytes;
      int uvRowStride = 0;
      int uvPixelStride = 1;
      if (frame.planes.length >= 3) {
        uBytes = Uint8List.fromList(frame.planes[1].bytes);
        vBytes = Uint8List.fromList(frame.planes[2].bytes);
        uvRowStride = frame.planes[1].bytesPerRow;
        uvPixelStride = frame.planes[1].bytesPerPixel ?? 1;
      }

      final payload = _FramePayload(
        isBgra: formatGroup == ImageFormatGroup.bgra8888,
        yBytes: yBytes,
        width: width,
        height: height,
        yRowStride: yRowStride,
        uBytes: uBytes,
        vBytes: vBytes,
        uvRowStride: uvRowStride,
        uvPixelStride: uvPixelStride,
      );
      return await BackgroundExecutor.computeReused(
        _encodeFramePayloadToJpeg,
        payload,
      );
    } catch (_) {
      return null;
    }
  }

  static Future<List<AiModelDetection>> _runTensor(
    OrtSession session,
    Float32List inputFloats, {
    required double confThreshold,
  }) async {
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
    final rawValue = outputs.first?.value;
    for (final o in outputs) {
      o?.release();
    }
    if (rawValue is! List) return const [];
    return _parseYolo11Output(rawValue, confThreshold: confThreshold);
  }

  static Float32List _preprocessFramePayload(_FramePayload p) {
    if (p.isBgra) {
      return _preprocessBgra(p.yBytes, p.width, p.height, p.yRowStride);
    }
    if (p.uBytes != null && p.vBytes != null) {
      return _preprocessYuv420(
        p.yBytes,
        p.uBytes!,
        p.vBytes!,
        p.width,
        p.height,
        p.yRowStride,
        p.uvRowStride,
        p.uvPixelStride,
      );
    }
    return _preprocessGrayscale(p.yBytes, p.width, p.height, p.yRowStride);
  }

  static Uint8List? _encodeFramePayloadToJpeg(_FramePayload p) {
    final image = img.Image(width: p.width, height: p.height);
    if (p.isBgra) {
      for (int y = 0; y < p.height; y++) {
        final rowOffset = y * p.yRowStride;
        for (int x = 0; x < p.width; x++) {
          final i = rowOffset + x * 4;
          if (i + 2 < p.yBytes.length) {
            image.setPixelRgb(
                x, y, p.yBytes[i + 2], p.yBytes[i + 1], p.yBytes[i]);
          }
        }
      }
    } else if (p.uBytes != null && p.vBytes != null) {
      final uBytes = p.uBytes!;
      final vBytes = p.vBytes!;
      for (int y = 0; y < p.height; y++) {
        final uvRow = (y >> 1) * p.uvRowStride;
        final yRow = y * p.yRowStride;
        for (int x = 0; x < p.width; x++) {
          final yIdx = yRow + x;
          final uvIdx = uvRow + (x >> 1) * p.uvPixelStride;
          if (yIdx >= p.yBytes.length ||
              uvIdx >= uBytes.length ||
              uvIdx >= vBytes.length) {
            continue;
          }
          final yp = p.yBytes[yIdx];
          final up = uBytes[uvIdx];
          final vp = vBytes[uvIdx];
          final r = (yp + (1.370705 * (vp - 128))).round().clamp(0, 255);
          final g = (yp - (0.337633 * (up - 128)) - (0.698001 * (vp - 128)))
              .round()
              .clamp(0, 255);
          final b = (yp + (1.732446 * (up - 128))).round().clamp(0, 255);
          image.setPixelRgb(x, y, r, g, b);
        }
      }
    } else {
      return null;
    }
    final resized = p.width > 720 ? img.copyResize(image, width: 720) : image;
    return Uint8List.fromList(img.encodeJpg(resized, quality: 70));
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

  static Float32List _preprocessBgra(
    Uint8List bytes,
    int width,
    int height,
    int rowStride,
  ) {
    const planeSize = inputSize * inputSize;
    final tensor = Float32List(3 * planeSize);
    final scaleX = width / inputSize;
    final scaleY = height / inputSize;

    for (int y = 0; y < inputSize; y++) {
      final sy = (y * scaleY).toInt().clamp(0, height - 1);
      final rowOff = sy * rowStride;
      for (int x = 0; x < inputSize; x++) {
        final sx = (x * scaleX).toInt().clamp(0, width - 1);
        final i = rowOff + sx * 4;
        final idx = y * inputSize + x;
        if (i + 2 < bytes.length) {
          tensor[idx] = bytes[i + 2] / 255.0;
          tensor[planeSize + idx] = bytes[i + 1] / 255.0;
          tensor[2 * planeSize + idx] = bytes[i] / 255.0;
        }
      }
    }
    return tensor;
  }

  static Float32List _preprocessYuv420(
    Uint8List yBytes,
    Uint8List uBytes,
    Uint8List vBytes,
    int width,
    int height,
    int yRowStride,
    int uvRowStride,
    int uvPixelStride,
  ) {
    const planeSize = inputSize * inputSize;
    final tensor = Float32List(3 * planeSize);
    final scaleX = width / inputSize;
    final scaleY = height / inputSize;

    for (int y = 0; y < inputSize; y++) {
      final sy = (y * scaleY).toInt().clamp(0, height - 1);
      final yRow = sy * yRowStride;
      final uvRow = (sy >> 1) * uvRowStride;
      for (int x = 0; x < inputSize; x++) {
        final sx = (x * scaleX).toInt().clamp(0, width - 1);
        final yIdx = yRow + sx;
        final uvIdx = uvRow + (sx >> 1) * uvPixelStride;
        final idx = y * inputSize + x;
        if (yIdx >= yBytes.length ||
            uvIdx >= uBytes.length ||
            uvIdx >= vBytes.length) {
          continue;
        }
        final yp = yBytes[yIdx];
        final up = uBytes[uvIdx] - 128;
        final vp = vBytes[uvIdx] - 128;
        tensor[idx] = ((yp + 1.370705 * vp) / 255.0).clamp(0.0, 1.0);
        tensor[planeSize + idx] =
            ((yp - 0.337633 * up - 0.698001 * vp) / 255.0).clamp(0.0, 1.0);
        tensor[2 * planeSize + idx] =
            ((yp + 1.732446 * up) / 255.0).clamp(0.0, 1.0);
      }
    }
    return tensor;
  }

  static Float32List _preprocessGrayscale(
    Uint8List yBytes,
    int width,
    int height,
    int yRowStride,
  ) {
    const planeSize = inputSize * inputSize;
    final tensor = Float32List(3 * planeSize);
    final scaleX = width / inputSize;
    final scaleY = height / inputSize;
    for (int y = 0; y < inputSize; y++) {
      final sy = (y * scaleY).toInt().clamp(0, height - 1);
      final yRow = sy * yRowStride;
      for (int x = 0; x < inputSize; x++) {
        final sx = (x * scaleX).toInt().clamp(0, width - 1);
        final yIdx = yRow + sx;
        final v = yIdx < yBytes.length ? yBytes[yIdx] / 255.0 : 0.0;
        final idx = y * inputSize + x;
        tensor[idx] = v;
        tensor[planeSize + idx] = v;
        tensor[2 * planeSize + idx] = v;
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
