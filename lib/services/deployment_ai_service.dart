import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:camera/camera.dart';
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

class AiFrameResult {
  const AiFrameResult({
    required this.detections,
    required this.inferenceMs,
    this.hazard,
    this.post,
  });

  final List<AiModelDetection> detections;
  final int inferenceMs;
  final HazardModel? hazard;
  final CommunityPostModel? post;
}

/// Primary Deployment YOLO11n AI Model service (`ai_deployment/api_server.py`
/// + on-device offline `assets/models/last.onnx`).
class DeploymentAiService {
  DeploymentAiService._();

  static String? _activeSessionId;
  static bool _isMapActive = false;

  /// Reused HTTP client for optional remote AI server (async I/O needs no isolate).
  static final HttpClient _aiHttpClient = HttpClient()
    ..connectionTimeout = const Duration(seconds: 2)
    ..idleTimeout = const Duration(seconds: 20);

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

  /// Fast zero-disk inference directly on a live [CameraImage] frame.
  /// Only encodes JPEG & uploads to MongoDB when a real hazard is confirmed.
  static Future<AiFrameResult> detectCameraFrame({
    required CameraImage frame,
    required double latitude,
    required double longitude,
    ApiRoadSafetyRepository? api,
    double confThreshold = 0.55,
    bool allowOutsideMap = false,
    bool createPost = true,
    String? locationLabel,
    String? hazardTypeOverride,
  }) async {
    if (!_isMapActive && !allowOutsideMap) {
      return const AiFrameResult(detections: [], inferenceMs: 0);
    }

    final raw = await OfflineYoloDetector.detectFromCameraImage(
      frame,
      confThreshold: confThreshold,
    );
    if (raw.detections.isEmpty) {
      return AiFrameResult(detections: const [], inferenceMs: raw.inferenceMs);
    }

    String? dataUri;
    if (createPost && api != null && api.client.hasToken) {
      final jpeg = await OfflineYoloDetector.encodeCameraImageToJpeg(frame);
      if (jpeg != null) {
        dataUri = 'data:image/jpeg;base64,${base64Encode(jpeg)}';
      }
    }

    final persisted = await _persistTopDetection(
      detections: raw.detections,
      imageBase64: dataUri,
      latitude: latitude,
      longitude: longitude,
      api: api,
      allowOutsideMap: allowOutsideMap,
      createPost: createPost,
      locationLabel: locationLabel,
      hazardTypeOverride: hazardTypeOverride,
    );

    return AiFrameResult(
      detections: raw.detections,
      inferenceMs: raw.inferenceMs,
      hazard: persisted.hazard,
      post: persisted.post,
    );
  }

  /// Runs YOLO11n inference on a file and, ONLY if a real hazard (>= [confThreshold])
  /// is detected, atomically persists a pending Hazard + pending Community Post.
  static Future<
      ({
        List<AiModelDetection> detections,
        int inferenceMs,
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
      return (
        detections: const <AiModelDetection>[],
        inferenceMs: 0,
        hazard: null,
        post: null,
      );
    }

    try {
      final sw = Stopwatch()..start();
      List<AiModelDetection> detections = const [];
      int inferenceMs = 0;

      // 1. Primary: Run on-device offline YOLO11n (last.onnx)
      if (imagePath != null && imagePath.isNotEmpty) {
        final raw = await OfflineYoloDetector.detectFromFileTimed(
          imagePath,
          confThreshold: confThreshold,
        );
        detections = raw.detections;
        inferenceMs = raw.inferenceMs;
      }

      // 2. Optional fallback: Remote/local Python AI server if configured
      if (detections.isEmpty) {
        final url = '${ApiConfig.aiModelBaseUrl}/predict';
        final rawBody = await () async {
          try {
            final req = await _aiHttpClient.postUrl(Uri.parse(url));
            req.headers.contentType = ContentType.json;
            req.write(jsonEncode({
              'image_base64': imageBase64,
              'conf': confThreshold,
            }));
            final res = await req.close().timeout(const Duration(seconds: 3));
            final body = await res.transform(utf8.decoder).join();
            if (res.statusCode < 200 || res.statusCode >= 300) {
              return '';
            }
            return body;
          } catch (_) {
            return '';
          }
        }();

        if (rawBody.isNotEmpty) {
          final data = jsonDecode(rawBody) as Map<String, dynamic>;
          final modelName =
              (data['model_name'] ?? 'YOLO11n (last.pt)').toString();
          final list = data['detections'] as List<dynamic>? ?? const [];
          detections = list
              .whereType<Map<String, dynamic>>()
              .map((d) {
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
              })
              .where((d) => d.confidence >= confThreshold)
              .toList();
          inferenceMs = sw.elapsedMilliseconds;
        }
      }

      if (detections.isEmpty) {
        return (
          detections: const <AiModelDetection>[],
          inferenceMs: inferenceMs,
          hazard: null,
          post: null,
        );
      }

      final persisted = await _persistTopDetection(
        detections: detections,
        imageBase64: imageBase64,
        latitude: latitude,
        longitude: longitude,
        api: api,
        allowOutsideMap: allowOutsideMap,
        createPost: createPost,
        locationLabel: locationLabel,
        hazardTypeOverride: hazardTypeOverride,
      );

      return (
        detections: detections,
        inferenceMs: inferenceMs,
        hazard: persisted.hazard,
        post: persisted.post,
      );
    } catch (e) {
      debugPrint('Deployment AI predict skipped: $e');
      return (
        detections: const <AiModelDetection>[],
        inferenceMs: 0,
        hazard: null,
        post: null,
      );
    }
  }

  static Future<({HazardModel? hazard, CommunityPostModel? post})>
      _persistTopDetection({
    required List<AiModelDetection> detections,
    required String? imageBase64,
    required double latitude,
    required double longitude,
    required ApiRoadSafetyRepository? api,
    required bool allowOutsideMap,
    required bool createPost,
    String? locationLabel,
    String? hazardTypeOverride,
  }) async {
    HazardModel? createdHazard;
    CommunityPostModel? createdPost;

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
      final locText =
          (locationLabel != null && locationLabel.trim().isNotEmpty)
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

    return (hazard: createdHazard, post: createdPost);
  }
}
