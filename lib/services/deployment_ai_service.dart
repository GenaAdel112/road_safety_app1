import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:road_safety_app/config/api_config.dart';
import 'package:road_safety_app/data/api_road_safety_repository.dart';
import 'package:road_safety_app/services/offline_yolo_detector.dart';

class AiModelDetection {
  const AiModelDetection({
    required this.className,
    required this.hazardType,
    required this.confidence,
    required this.confidencePercent,
    required this.estimatedSeverity,
    required this.modelName,
  });

  final String className;
  final String hazardType;
  final double confidence;
  final int confidencePercent;
  final String estimatedSeverity;
  final String modelName;
}

/// Primary Deployment YOLO11n AI Model service (`ai_deployment/api_server.py`).
///
/// Runs ONLY while the Map screen (`MainMapScreen`) is open, and automatically
/// stops its detection session when the user leaves the Map screen.
class DeploymentAiService {
  DeploymentAiService._();

  static String? _activeSessionId;
  static bool _isMapActive = false;

  static bool get isActive => _isMapActive;

  static Future<void> startMapSession(ApiRoadSafetyRepository? api) async {
    _isMapActive = true;
    if (api == null || !api.client.hasToken) return;
    _activeSessionId ??= await api.startDetectionSession(
      'Mobile-YOLO11n-${DateTime.now().millisecondsSinceEpoch}',
    );
  }

  static Future<void> stopMapSession(ApiRoadSafetyRepository? api) async {
    _isMapActive = false;
    final sid = _activeSessionId;
    _activeSessionId = null;
    if (sid != null && api != null && api.client.hasToken) {
      await api.endDetectionSession(sid);
    }
  }

  /// Sends a captured road frame to the Deployment YOLO11n model (and optional
  /// Python `/predict` API) inside a background Isolate and logs confirmed
  /// hazards to MongoDB. Set [allowOutsideMap] = true when invoked explicitly
  /// from the Dashboard Vision Scanner.
  static Future<List<AiModelDetection>> detectFrame({
    required String imageBase64,
    required double latitude,
    required double longitude,
    String? imagePath,
    ApiRoadSafetyRepository? api,
    double confThreshold = 0.25,
    bool allowOutsideMap = false,
  }) async {
    if (!_isMapActive && !allowOutsideMap) return const [];

    try {
      List<AiModelDetection> detections = const [];

      // 1. Primary: Run on-device offline YOLO11n (last.onnx) so any user
      // can detect hazards anywhere without needing a local server.
      if (imagePath != null && imagePath.isNotEmpty) {
        detections = await OfflineYoloDetector.detectFromFile(
          imagePath,
          confThreshold: confThreshold,
        );
      }

      // 2. Optional fallback: Remote/local Python AI server if configured
      if (detections.isEmpty) {
        final url = '${ApiConfig.aiModelBaseUrl}/predict';
        final raw = await Isolate.run(() async {
          final client = HttpClient();
          client.connectionTimeout = const Duration(seconds: 3);
          try {
            final req = await client.postUrl(Uri.parse(url));
            req.headers.contentType = ContentType.json;
            req.write(jsonEncode({
              'image_base64': imageBase64,
              'conf': confThreshold,
            }));
            final res = await req.close().timeout(const Duration(seconds: 4));
            final body = await res.transform(utf8.decoder).join();
            if (res.statusCode < 200 || res.statusCode >= 300) {
              return '';
            }
            return body;
          } finally {
            client.close(force: true);
          }
        }).catchError((_) => '');

        if (raw.isNotEmpty) {
          final data = jsonDecode(raw) as Map<String, dynamic>;
          final modelName =
              (data['model_name'] ?? 'YOLO11n (last.pt)').toString();
          final list = data['detections'] as List<dynamic>? ?? const [];
          detections = list.whereType<Map<String, dynamic>>().map((d) {
            return AiModelDetection(
              className: (d['class_name'] ?? 'Hazard').toString(),
              hazardType: (d['hazard_type'] ?? 'pothole').toString(),
              confidence: (d['confidence'] as num?)?.toDouble() ?? 0.85,
              confidencePercent:
                  (d['confidence_percent'] as num?)?.toInt() ?? 85,
              estimatedSeverity:
                  (d['estimated_severity'] ?? 'medium').toString(),
              modelName: modelName,
            );
          }).toList();
        }
      }

      // Persist confirmed detections to MongoDB
      if ((_isMapActive || allowOutsideMap) &&
          api != null &&
          api.client.hasToken) {
        final sid = _activeSessionId ??
            await api.startDetectionSession(
              'Mobile-Vision-${DateTime.now().millisecondsSinceEpoch}',
            );
        if (sid != null) {
          for (final det in detections) {
            unawaited(
              api
                  .logDetection(
                    sessionId: sid,
                    latitude: latitude,
                    longitude: longitude,
                    detectedHazardType: det.hazardType,
                    confidenceScore: det.confidence,
                    estimatedSeverity: det.estimatedSeverity,
                    modelName: det.modelName,
                    distanceFromVehicle: 35,
                    imageUrl: imageBase64,
                  )
                  .catchError((_) => <String, dynamic>{}),
            );
          }
          if (!_isMapActive) {
            unawaited(api.endDetectionSession(sid));
          }
        }
      }
      return detections;
    } catch (e) {
      debugPrint('Deployment AI predict skipped: $e');
      return const [];
    }
  }
}
