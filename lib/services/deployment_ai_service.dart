import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:road_safety_app/config/api_config.dart';
import 'package:road_safety_app/data/api_road_safety_repository.dart';
import 'package:road_safety_app/models/community_post_model.dart';
import 'package:road_safety_app/models/hazard_model.dart';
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

  static Future<List<AiModelDetection>> detectFrame({
    required String imageBase64,
    required double latitude,
    required double longitude,
    String? imagePath,
    ApiRoadSafetyRepository? api,
    double confThreshold = 0.55,
    bool allowOutsideMap = false,
  }) async {
    final result = await detectFrameAndCreatePost(
      imageBase64: imageBase64,
      latitude: latitude,
      longitude: longitude,
      imagePath: imagePath,
      api: api,
      confThreshold: confThreshold,
      allowOutsideMap: allowOutsideMap,
      createPost: false,
    );
    return result.detections;
  }

  /// Runs YOLO11n inference and, ONLY if a real hazard (>= [confThreshold]) is
  /// detected, atomically persists a pending Hazard + pending Community Post.
  static Future<
      ({
        List<AiModelDetection> detections,
        HazardModel? hazard,
        CommunityPostModel? post,
      })> detectFrameAndCreatePost({
    required String imageBase64,
    required double latitude,
    required double longitude,
    String? imagePath,
    ApiRoadSafetyRepository? api,
    double confThreshold = 0.55,
    bool allowOutsideMap = false,
    bool createPost = true,
    String? locationLabel,
    String? hazardTypeOverride,
  }) async {
    if (!_isMapActive && !allowOutsideMap) {
      return (detections: const <AiModelDetection>[], hazard: null, post: null);
    }

    try {
      List<AiModelDetection> detections = const [];

      // 1. Primary: Run on-device offline YOLO11n (last.onnx)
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
          }).where((d) => d.confidence >= confThreshold).toList();
        }
      }

      if (detections.isEmpty) {
        return (detections: const <AiModelDetection>[], hazard: null, post: null);
      }

      HazardModel? createdHazard;
      CommunityPostModel? createdPost;

      // Persist confirmed detection + pending Hazard + pending Post atomically
      if ((_isMapActive || allowOutsideMap) &&
          api != null &&
          api.client.hasToken) {
        final top = detections.first;
        final resolvedType =
            (hazardTypeOverride == 'pothole' || hazardTypeOverride == 'speed_bump')
                ? hazardTypeOverride!
                : top.hazardType;
        final isPothole = resolvedType == 'pothole';
        final label = isPothole ? 'Pothole' : 'Speed Bump';
        final coordsText =
            '${latitude.toStringAsFixed(4)}, ${longitude.toStringAsFixed(4)}';
        final locText = (locationLabel != null && locationLabel.trim().isNotEmpty)
            ? locationLabel.trim()
            : 'Live GPS ($coordsText)';

        final sid = _activeSessionId ??
            await api.startDetectionSession(
              'Mobile-Vision-${DateTime.now().millisecondsSinceEpoch}',
            );
        if (sid != null) {
          final res = await api.logDetection(
            sessionId: sid,
            latitude: latitude,
            longitude: longitude,
            detectedHazardType: resolvedType,
            confidenceScore: top.confidence,
            estimatedSeverity: top.estimatedSeverity,
            modelName: top.modelName,
            distanceFromVehicle: 35,
            imageUrl: imageBase64,
            createPost: createPost,
            postContent:
                'AI Live Detection (${top.confidencePercent}%): $label detected at $locText.',
            postLocation: locText,
            hazardTag: isPothole ? 'Pothole' : 'Speed bump',
          );
          createdHazard = api.tryMapHazard(res['hazard']);
          createdPost = api.tryMapPost(res['post']);
          if (!_isMapActive) {
            unawaited(api.endDetectionSession(sid));
          }
        }
      }
      return (detections: detections, hazard: createdHazard, post: createdPost);
    } catch (e) {
      debugPrint('Deployment AI predict skipped: $e');
      return (detections: const <AiModelDetection>[], hazard: null, post: null);
    }
  }
}
