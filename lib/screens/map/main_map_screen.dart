import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' as gmaps;
import 'package:latlong2/latlong.dart' as osm;
import 'package:road_safety_app/constants/app_assets.dart';
import 'package:road_safety_app/data/api_road_safety_repository.dart';
import 'package:road_safety_app/l10n/app_strings.dart';
import 'package:road_safety_app/models/hazard_model.dart';
import 'package:road_safety_app/routes/app_routes.dart';
import 'package:road_safety_app/screens/map/map_hazard_details_sheet.dart';
import 'package:road_safety_app/services/deployment_ai_service.dart';
import 'package:road_safety_app/services/fcm_service.dart';
import 'package:road_safety_app/services/google_maps_service.dart';
import 'package:road_safety_app/services/hazard_alert_sound.dart';
import 'package:road_safety_app/services/offline_yolo_detector.dart';
import 'package:road_safety_app/services/route_hazard_graph.dart';
import 'package:road_safety_app/state/app_state.dart';
import 'package:road_safety_app/theme/app_colors.dart';
import 'package:road_safety_app/theme/app_text_styles.dart';
import 'package:road_safety_app/utils/app_feedback.dart';
import 'package:road_safety_app/utils/media_picker_helper.dart';
import 'package:road_safety_app/widgets/app_buttons.dart';
import 'package:road_safety_app/widgets/hazard_pin_widget.dart';
import 'package:road_safety_app/widgets/map_filter_bar.dart';

class MainMapScreen extends StatefulWidget {
  const MainMapScreen({super.key, this.isActiveTab = true});

  final bool isActiveTab;

  @override
  State<MainMapScreen> createState() => _MainMapScreenState();
}

class _MainMapScreenState extends State<MainMapScreen> {
  String _selectedFilterKey = 'near_me';
  final MapController _mapController = MapController();
  osm.LatLng _currentCenter = osm.LatLng(
    GoogleMapsService.defaultAswanCenter.latitude,
    GoogleMapsService.defaultAswanCenter.longitude,
  );
  ApiRoadSafetyRepository? _api;
  bool _gpsInitialized = false;
  bool _followUserGps = true;
  bool _isLocating = false;
  bool _isCameraSplitOpen = false;
  bool _isCameraInitializing = false;
  bool _isAnalyzingFrame = false;
  bool _isStreaming = false;
  bool _isAdaptiveFallbackRunning = false;
  bool _isDisposed = false;
  bool _cameraPermissionDenied = false;
  String? _cameraError;
  CameraController? _bgCameraController;
  StreamSubscription<gmaps.LatLng>? _gpsSub;
  String? _lastAlertedHazardId;
  DateTime? _lastAiReportAt;
  String? _lastAiHazardType;
  String? _lastDetectionLabel;
  int _lastInferenceMs = 0;
  String? _cachedLocationLabel;
  DateTime? _lastGeocodeAt;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _api = AppStateScope.of(context).apiRepository;
    if (widget.isActiveTab && !_gpsInitialized) {
      _gpsInitialized = true;
      if (_api != null && _api!.client.hasToken) {
        unawaited(FcmService.initAndRegister(api: _api!));
      }
      unawaited(_initLocation());
    }
  }

  @override
  void didUpdateWidget(covariant MainMapScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.isActiveTab && widget.isActiveTab) {
      if (!_gpsInitialized) {
        _gpsInitialized = true;
        unawaited(_initLocation());
      }
      unawaited(AppStateScope.of(context).refreshHazards());
    } else if (oldWidget.isActiveTab && !widget.isActiveTab) {
      // Stop deployment AI model and camera immediately when leaving the Map page
      if (_isCameraSplitOpen) {
        _stopCameraSplit();
      }
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    _isAdaptiveFallbackRunning = false;
    _gpsSub?.cancel();
    final controller = _bgCameraController;
    _bgCameraController = null;
    unawaited(_disposeCameraSafely(controller));
    HazardAlertSound.stop();
    unawaited(DeploymentAiService.stopMapSession(_api));
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _disposeCameraSafely(CameraController? controller) async {
    if (controller == null) return;
    try {
      if (controller.value.isStreamingImages) {
        await controller.stopImageStream();
      }
    } catch (_) {}
    try {
      await controller.dispose();
    } catch (_) {}
  }

  Future<void> _stopImageStreamSafely(CameraController? controller) async {
    if (controller == null || !_isStreaming) return;
    _isStreaming = false;
    try {
      if (controller.value.isInitialized &&
          controller.value.isStreamingImages) {
        await controller.stopImageStream();
      }
    } catch (e) {
      debugPrint('Main map stopImageStream skipped: $e');
    }
  }

  Future<void> _initLocation({
    bool promptIfDisabled = true,
    bool showSpinner = false,
  }) async {
    if (showSpinner && mounted) setState(() => _isLocating = true);
    final ar = mounted ? AppStateScope.of(context).isArabicHint : false;
    try {
      final fix = await GoogleMapsService.getCurrentLocationDetailed();
      if (!mounted) return;

      if (fix.status == LocationFixStatus.serviceDisabled) {
        AppFeedback.showWarning(
          context,
          ar
              ? 'يرجى تفعيل خدمة الموقع (GPS) لعرض موقعك الحقيقي بدقة.'
              : 'Turn on GPS location services to see your accurate position.',
          title: ar ? 'الـ GPS متوقف' : 'GPS Disabled',
        );
        if (promptIfDisabled && widget.isActiveTab) {
          await showDialog<void>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: Text(ar ? 'تفعيل الـ GPS' : 'Enable GPS Location'),
              content: Text(
                ar
                    ? 'يرجى تفعيل خدمة الموقع (GPS) لعرض مكانك الفعلي والعوائق القريبة على الخريطة.'
                    : 'Please enable GPS location to see your live position and nearby road hazards.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: Text(ar ? 'لاحقاً' : 'Later'),
                ),
                TextButton(
                  onPressed: () async {
                    Navigator.pop(ctx);
                    await GoogleMapsService.openLocationSettings();
                  },
                  child: Text(ar ? 'تفعيل الآن' : 'Enable Now'),
                ),
              ],
            ),
          );
        }
      } else if (fix.status == LocationFixStatus.permissionDenied) {
        AppFeedback.showWarning(
          context,
          ar
              ? 'تم رفض إذن الموقع. فعّل الإذن من إعدادات التطبيق.'
              : 'Location permission denied. Enable it in app settings.',
          title: ar ? 'إذن الموقع مطلوب' : 'Location Permission',
        );
      } else if (fix.isFallback) {
        AppFeedback.showWarning(
          context,
          ar
              ? 'تعذر الحصول على إشارة GPS دقيقة حالياً، يتم عرض آخر موقع معروف.'
              : 'Waiting for accurate GPS signal — showing last known location.',
        );
      }

      final nextCenter = osm.LatLng(fix.position.latitude, fix.position.longitude);
      if (!mounted) return;
      setState(() => _currentCenter = nextCenter);
      if (_followUserGps) {
        _mapController.move(nextCenter, 15.0);
      }
      await AppStateScope.of(context).refreshHazards();
      if (!mounted) return;
      _checkNearbyHazardsAndAlert(fix.position);

      _gpsSub?.cancel();
      _gpsSub = GoogleMapsService.watchPositionStream().listen((livePos) {
        if (!mounted || !widget.isActiveTab) return;
        final moved = osm.LatLng(livePos.latitude, livePos.longitude);
        setState(() => _currentCenter = moved);
        if (_followUserGps) {
          _mapController.move(moved, _mapController.camera.zoom);
        }
        _checkNearbyHazardsAndAlert(livePos);
      });
    } finally {
      if (showSpinner && mounted) setState(() => _isLocating = false);
    }
  }

  Future<void> _recenterOnUser() async {
    setState(() => _followUserGps = true);
    _mapController.move(_currentCenter, 15.5);
    await _initLocation(promptIfDisabled: true, showSpinner: true);
  }

  void _checkNearbyHazardsAndAlert(gmaps.LatLng userPos) {
    if (!mounted || !widget.isActiveTab) return;
    final appState = AppStateScope.of(context);
    if (!appState.nearbyHazardAlerts) return;

    final match = RouteHazardGraph.findNearestHazard(
      userPosition: userPos,
      hazards: appState.hazards,
      maxAlertMeters: 120.0,
    );
    if (match == null) {
      _lastAlertedHazardId = null;
      return;
    }
    if (_lastAlertedHazardId == match.hazard.id) return;
    _lastAlertedHazardId = match.hazard.id;

    HazardAlertSound.playFiveSecondAlert();
    final ar = appState.isArabicHint;
    final dist = match.distanceMeters.round();
    AppFeedback.showError(
      context,
      ar
          ? 'تحذير: ${match.hazard.localizedType(true)} على بعد $dist متر!'
          : '${match.hazard.type} ahead in $dist m — slow down!',
      title: ar ? 'خطر قريب على الطريق' : 'Nearby Road Hazard',
      duration: const Duration(milliseconds: 3500),
    );
  }

  Future<void> _toggleCameraSplit() async {
    final appState = AppStateScope.of(context);
    final ar = appState.isArabicHint;
    if (_isCameraSplitOpen) {
      _stopCameraSplit();
      return;
    }
    if (!appState.visionDetection) {
      AppFeedback.showWarning(
        context,
        AppStrings.byBool(
          ar,
          'Enable Vision Detection in Settings first.',
          'فعّل كشف الرؤية من الإعدادات أولاً.',
        ),
      );
      return;
    }
    setState(() {
      _isCameraSplitOpen = true;
      _isCameraInitializing = true;
      _cameraError = null;
      _cameraPermissionDenied = false;
      _lastDetectionLabel = null;
    });
    await DeploymentAiService.startMapSession(_api);
    await _initBackgroundCameraLoop();
  }

  void _stopCameraSplit() {
    _isAdaptiveFallbackRunning = false;
    _isStreaming = false;
    final controller = _bgCameraController;
    _bgCameraController = null;
    unawaited(_disposeCameraSafely(controller));
    unawaited(DeploymentAiService.stopMapSession(_api));
    if (mounted) {
      setState(() {
        _isCameraSplitOpen = false;
        _isCameraInitializing = false;
        _isAnalyzingFrame = false;
        _cameraError = null;
        _cameraPermissionDenied = false;
        _lastDetectionLabel = null;
      });
    }
  }

  /// Opens the rear camera with proper format/error handling and runs live
  /// frame streaming paced directly by the model's measured inference speed.
  Future<void> _initBackgroundCameraLoop() async {
    if (mounted) {
      setState(() {
        _isCameraInitializing = true;
        _cameraError = null;
        _cameraPermissionDenied = false;
      });
    }
    final oldController = _bgCameraController;
    _bgCameraController = null;
    _isStreaming = false;
    _isAdaptiveFallbackRunning = false;
    await _disposeCameraSafely(oldController);

    try {
      final cameras = await availableCameras();
      if (_isDisposed || !mounted || !_isCameraSplitOpen) return;
      if (cameras.isEmpty) {
        setState(() {
          _isCameraInitializing = false;
          _cameraError = 'No camera found on this device.';
        });
        return;
      }
      final backCam = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );
      final controller = CameraController(
        backCam,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: Platform.isIOS
            ? ImageFormatGroup.bgra8888
            : ImageFormatGroup.yuv420,
      );
      await controller.initialize();
      if (_isDisposed || !mounted || !_isCameraSplitOpen || !widget.isActiveTab) {
        await _disposeCameraSafely(controller);
        return;
      }
      setState(() {
        _bgCameraController = controller;
        _isCameraInitializing = false;
        _cameraError = null;
      });
      await _startAdaptiveStream();
    } on CameraException catch (e) {
      if (!mounted) return;
      final denied = e.code.toLowerCase().contains('denied') ||
          e.code.toLowerCase().contains('permission') ||
          e.code.toLowerCase().contains('access');
      setState(() {
        _isCameraInitializing = false;
        _cameraPermissionDenied = denied;
        _cameraError = denied
            ? 'Camera permission is denied. Enable it in Settings.'
            : (e.description?.trim().isNotEmpty == true
                ? e.description!.trim()
                : 'Could not open the camera (${e.code}).');
      });
    } catch (e) {
      debugPrint('Background camera init error: $e');
      if (!mounted) return;
      setState(() {
        _isCameraInitializing = false;
        _cameraError = 'Could not start live camera preview.';
      });
    }
  }

  Future<void> _startAdaptiveStream() async {
    final controller = _bgCameraController;
    if (_isDisposed ||
        !mounted ||
        !_isCameraSplitOpen ||
        !widget.isActiveTab ||
        controller == null ||
        !controller.value.isInitialized) {
      return;
    }
    if (_isStreaming) return;
    try {
      await controller.startImageStream(_onCameraStreamFrame);
      _isStreaming = true;
      _isAdaptiveFallbackRunning = false;
    } catch (e) {
      debugPrint('Main map startImageStream unavailable, using adaptive loop: $e');
      _isStreaming = false;
      _startAdaptiveFallbackLoop();
    }
  }

  void _startAdaptiveFallbackLoop() {
    if (_isAdaptiveFallbackRunning || _isDisposed) return;
    _isAdaptiveFallbackRunning = true;
    unawaited(() async {
      while (_isAdaptiveFallbackRunning &&
          !_isDisposed &&
          mounted &&
          _isCameraSplitOpen &&
          widget.isActiveTab &&
          _bgCameraController != null &&
          _bgCameraController!.value.isInitialized) {
        final sw = Stopwatch()..start();
        await _captureAndDetectInBackground();
        final elapsed = sw.elapsedMilliseconds;
        final waitMs =
            (_lastInferenceMs > 0 ? _lastInferenceMs ~/ 4 : elapsed ~/ 4)
                .clamp(16, 250);
        await Future<void>.delayed(Duration(milliseconds: waitMs));
      }
      _isAdaptiveFallbackRunning = false;
    }());
  }

  Future<String> _getCachedOrFreshLocationLabel(double lat, double lng) async {
    final now = DateTime.now();
    if (_cachedLocationLabel != null &&
        _lastGeocodeAt != null &&
        now.difference(_lastGeocodeAt!) < const Duration(seconds: 15)) {
      return _cachedLocationLabel!;
    }
    _lastGeocodeAt = now;
    final coordsLabel = '${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)}';
    final fallback = _cachedLocationLabel ?? 'Live GPS ($coordsLabel)';
    unawaited(() async {
      final addr = await GoogleMapsService.reverseGeocode(lat, lng);
      if (addr != null && addr.isNotEmpty) {
        _cachedLocationLabel = addr;
      }
    }());
    return fallback;
  }

  Future<void> _onCameraStreamFrame(CameraImage frame) async {
    if (_isDisposed ||
        !mounted ||
        !widget.isActiveTab ||
        !_isCameraSplitOpen ||
        _isAnalyzingFrame) {
      return;
    }
    final appState = AppStateScope.of(context);
    if (!appState.visionDetection) return;

    _isAnalyzingFrame = true;
    try {
      final lat = _currentCenter.latitude;
      final lng = _currentCenter.longitude;
      final locationLabel = await _getCachedOrFreshLocationLabel(lat, lng);

      final res = await DeploymentAiService.detectCameraFrame(
        frame: frame,
        latitude: lat,
        longitude: lng,
        api: _api,
        createPost: true,
        locationLabel: locationLabel,
      );

      if (!mounted || _isDisposed || !_isCameraSplitOpen) return;

      final updatedMs = res.inferenceMs > 0
          ? res.inferenceMs
          : OfflineYoloDetector.lastInferenceMs;

      if (res.detections.isEmpty) {
        if ((updatedMs - _lastInferenceMs).abs() >= 4 ||
            _lastInferenceMs == 0 ||
            _lastDetectionLabel != null) {
          setState(() {
            _lastInferenceMs = updatedMs;
            _lastDetectionLabel = null;
          });
        }
        return;
      }

      final top = res.detections.first;
      final now = DateTime.now();
      final isCooldown = _lastAiReportAt != null &&
          _lastAiHazardType == top.hazardType &&
          now.difference(_lastAiReportAt!) < const Duration(seconds: 10);

      setState(() {
        _lastInferenceMs = updatedMs;
        _lastDetectionLabel = '${top.className} (${top.confidencePercent}%)';
      });
      if (isCooldown) return;
      _lastAiReportAt = now;
      _lastAiHazardType = top.hazardType;

      HazardAlertSound.playFiveSecondAlert(force: true);

      if (res.hazard != null || res.post != null) {
        appState.addAtomicAiDetectionResult(
          hazard: res.hazard,
          post: res.post,
        );
      } else if (_api == null || !_api!.client.hasToken) {
        final jpeg = await OfflineYoloDetector.encodeCameraImageToJpeg(frame);
        final dataUri =
            jpeg != null ? 'data:image/jpeg;base64,${base64Encode(jpeg)}' : null;
        final isPothole = top.hazardType == 'pothole';
        final hazardTypeLabel = isPothole ? 'Pothole' : 'Speed Bump';
        await appState.addCommunityPostAsync(
          topic: isPothole ? 'Pothole Alert' : 'Speed Bump',
          locationOverride: locationLabel,
          isAiVerified: true,
          pendingApproval: true,
          latitude: lat,
          longitude: lng,
          description:
              'Live AI Detection (${top.confidencePercent}%): $hazardTypeLabel detected at $locationLabel.',
          imageAssetPath: dataUri,
        );
      }
    } catch (e) {
      debugPrint('Background AI stream error: $e');
    } finally {
      _isAnalyzingFrame = false;
    }
  }

  Future<void> _safeDeleteFile(String path) async {
    try {
      final f = File(path);
      if (await f.exists()) {
        await f.delete();
      }
    } catch (_) {}
  }

  Future<void> _captureAndDetectInBackground({bool manual = false}) async {
    if (!mounted ||
        !widget.isActiveTab ||
        !_isCameraSplitOpen ||
        _isAnalyzingFrame ||
        _bgCameraController == null ||
        !_bgCameraController!.value.isInitialized) {
      return;
    }
    final appState = AppStateScope.of(context);
    if (!appState.visionDetection) return;

    final wasStreaming = _isStreaming;
    if (wasStreaming && manual) {
      await _stopImageStreamSafely(_bgCameraController);
    }

    setState(() => _isAnalyzingFrame = true);
    String? tempPath;
    try {
      final file = await _bgCameraController!.takePicture();
      tempPath = file.path;
      final dataUri = await MediaPickerHelper.toUploadableUrl(file.path);
      if (dataUri == null || !mounted || !_isCameraSplitOpen) {
        await _safeDeleteFile(file.path);
        return;
      }

      final lat = _currentCenter.latitude;
      final lng = _currentCenter.longitude;
      final locationLabel = await _getCachedOrFreshLocationLabel(lat, lng);

      final res = await DeploymentAiService.detectFrameAndCreatePost(
        imageBase64: dataUri,
        imagePath: file.path,
        latitude: lat,
        longitude: lng,
        api: _api,
        createPost: true,
        locationLabel: locationLabel,
      );

      if (!mounted || !_isCameraSplitOpen) {
        await _safeDeleteFile(file.path);
        return;
      }
      final ms = res.inferenceMs > 0
          ? res.inferenceMs
          : OfflineYoloDetector.lastInferenceMs;

      if (res.detections.isEmpty) {
        await _safeDeleteFile(file.path);
        if (!mounted) return;
        setState(() {
          _lastInferenceMs = ms;
          _lastDetectionLabel = null;
        });
        if (manual) {
          final ar = appState.isArabicHint;
          AppFeedback.showInfo(
            context,
            ar
                ? 'الطريق سليم — لم يُرصد خطر (${ms}ms).'
                : 'Clear road — no hazard detected (${ms}ms).',
          );
        }
        return;
      }

      final top = res.detections.first;
      final now = DateTime.now();
      final isCooldown = !manual &&
          _lastAiReportAt != null &&
          _lastAiHazardType == top.hazardType &&
          now.difference(_lastAiReportAt!) < const Duration(seconds: 10);

      setState(() {
        _lastInferenceMs = ms;
        _lastDetectionLabel = '${top.className} (${top.confidencePercent}%)';
      });
      if (isCooldown) {
        await _safeDeleteFile(file.path);
        return;
      }
      _lastAiReportAt = now;
      _lastAiHazardType = top.hazardType;

      HazardAlertSound.playFiveSecondAlert(force: true);

      if (res.hazard != null || res.post != null) {
        appState.addAtomicAiDetectionResult(
          hazard: res.hazard,
          post: res.post,
        );
      } else {
        final isPothole = top.hazardType == 'pothole';
        final hazardTypeLabel = isPothole ? 'Pothole' : 'Speed Bump';
        await appState.addCommunityPostAsync(
          topic: isPothole ? 'Pothole Alert' : 'Speed Bump',
          locationOverride: locationLabel,
          isAiVerified: true,
          pendingApproval: true,
          latitude: lat,
          longitude: lng,
          description:
              'Live AI Detection (${top.confidencePercent}%): $hazardTypeLabel detected at $locationLabel.',
          imageAssetPath: dataUri,
        );
      }

      await _safeDeleteFile(file.path);
    } catch (e) {
      debugPrint('Background AI frame error: $e');
      if (tempPath != null) await _safeDeleteFile(tempPath);
    } finally {
      if (mounted) setState(() => _isAnalyzingFrame = false);
      if (wasStreaming &&
          manual &&
          _isCameraSplitOpen &&
          widget.isActiveTab &&
          !_isDisposed) {
        await _startAdaptiveStream();
      }
    }
  }

  Future<void> _scanPickedPhoto({required bool fromCamera}) async {
    if (_isAnalyzingFrame || !mounted) return;
    final appState = AppStateScope.of(context);
    final ar = appState.isArabicHint;
    final wasStreaming = _isStreaming;
    if (wasStreaming) {
      await _stopImageStreamSafely(_bgCameraController);
    }

    final path = fromCamera
        ? await MediaPickerHelper.pickFromCamera(
            lowDataMode: appState.lowDataMode)
        : await MediaPickerHelper.pickFromGallery(
            lowDataMode: appState.lowDataMode);
    if (path == null || !mounted) {
      if (wasStreaming && _isCameraSplitOpen && widget.isActiveTab) {
        await _startAdaptiveStream();
      }
      return;
    }

    setState(() => _isAnalyzingFrame = true);
    try {
      final dataUri = await MediaPickerHelper.toUploadableUrl(path);
      if (dataUri == null || !mounted) return;
      final coordsLabel =
          '${_currentCenter.latitude.toStringAsFixed(4)}, ${_currentCenter.longitude.toStringAsFixed(4)}';
      final resolvedAddr = await GoogleMapsService.reverseGeocode(
        _currentCenter.latitude,
        _currentCenter.longitude,
      );
      final locationLabel = (resolvedAddr != null && resolvedAddr.isNotEmpty)
          ? resolvedAddr
          : 'Live GPS ($coordsLabel)';

      final res = await DeploymentAiService.detectFrameAndCreatePost(
        imageBase64: dataUri,
        imagePath: path,
        latitude: _currentCenter.latitude,
        longitude: _currentCenter.longitude,
        api: _api,
        allowOutsideMap: true,
        createPost: true,
        locationLabel: locationLabel,
      );
      if (!mounted) return;
      final ms = res.inferenceMs > 0
          ? res.inferenceMs
          : OfflineYoloDetector.lastInferenceMs;
      if (res.detections.isEmpty) {
        setState(() {
          _lastInferenceMs = ms;
          _lastDetectionLabel = ar ? 'الطريق سليم' : 'Clear';
        });
        AppFeedback.showInfo(
          context,
          ar
              ? 'لم يكتشف الموديل حفر أو مطبات في هذه الصورة (${ms}ms).'
              : 'No potholes or speed bumps detected (${ms}ms).',
        );
        await _safeDeleteFile(path);
        return;
      }

      final top = res.detections.first;
      setState(() {
        _lastInferenceMs = ms;
        _lastDetectionLabel = '${top.className} (${top.confidencePercent}%)';
      });
      HazardAlertSound.playFiveSecondAlert(force: true);
      if (res.hazard != null || res.post != null) {
        appState.addAtomicAiDetectionResult(
          hazard: res.hazard,
          post: res.post,
        );
      }
      AppFeedback.showSuccess(
        context,
        ar
            ? 'تم رصد ${top.className} (${top.confidencePercent}%) وإضافته قيد المراجعة.'
            : 'Detected ${top.className} (${top.confidencePercent}%) — added as pending approval.',
      );
      await _safeDeleteFile(path);
    } finally {
      if (mounted) setState(() => _isAnalyzingFrame = false);
      if (wasStreaming && _isCameraSplitOpen && widget.isActiveTab) {
        await _startAdaptiveStream();
      }
    }
  }

  List<HazardModel> _filteredHazards(List<HazardModel> hazards) {
    return hazards.where((h) {
      final typeLower = h.type.toLowerCase();
      final statusLower = h.resolutionStatus.toLowerCase();
      return switch (_selectedFilterKey) {
        'near_me' => Geolocator.distanceBetween(
              _currentCenter.latitude,
              _currentCenter.longitude,
              h.latitude,
              h.longitude,
            ) <=
            5000,
        'potholes' => typeLower.contains('pothole'),
        'speed_bumps' => typeLower.contains('speed'),
        'approved' =>
          statusLower.contains('active') || statusLower.contains('approved'),
        'pending' => statusLower.contains('pending'),
        _ => true,
      };
    }).toList();
  }

  Widget _buildCameraPreview(CameraController controller) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        if (!size.isFinite || size.width <= 0 || size.height <= 0) {
          return const SizedBox.shrink();
        }
        final rawAspect = controller.value.aspectRatio;
        final isLandscape =
            MediaQuery.orientationOf(context) == Orientation.landscape;
        final safeAspect =
            (rawAspect.isFinite && rawAspect > 0) ? rawAspect : (4 / 3);
        final previewAspect = isLandscape ? safeAspect : (1 / safeAspect);
        final boxAspect = size.width / size.height;

        final double childWidth;
        final double childHeight;
        if (boxAspect > previewAspect) {
          childWidth = size.width;
          childHeight = size.width / previewAspect;
        } else {
          childHeight = size.height;
          childWidth = size.height * previewAspect;
        }

        return ClipRect(
          child: OverflowBox(
            alignment: Alignment.center,
            minWidth: childWidth,
            maxWidth: childWidth,
            minHeight: childHeight,
            maxHeight: childHeight,
            child: CameraPreview(controller),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final appState = AppStateScope.of(context);
    final ar = appState.isArabicHint;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final visibleHazards = _filteredHazards(appState.hazards);
    final speedLabel = _lastInferenceMs > 0
        ? '${_lastInferenceMs}ms'
        : (ar ? 'تكيّفي' : 'adaptive');

    final mapStack = Stack(
      fit: StackFit.expand,
      children: [
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            initialCenter: _currentCenter,
            initialZoom: 14.5,
            onPositionChanged: (_, hasGesture) {
              if (hasGesture && _followUserGps) {
                setState(() => _followUserGps = false);
              }
            },
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.roadsafety.app',
            ),
            MarkerLayer(
              markers: [
                Marker(
                  point: _currentCenter,
                  width: 28,
                  height: 28,
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.blueAccent,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 3),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x44000000),
                          blurRadius: 6,
                        ),
                      ],
                    ),
                  ),
                ),
                ...visibleHazards.map((hazard) {
                  return Marker(
                    point: osm.LatLng(hazard.latitude, hazard.longitude),
                    width: 36,
                    height: 36,
                    child: HazardPinWidget(
                      isHighSeverity: hazard.isHighSeverity,
                      onTap: () => MapHazardDetailsSheet.show(
                        context,
                        hazard: hazard,
                      ),
                    ),
                  );
                }),
              ],
            ),
          ],
        ),
        Positioned(
          left: 0,
          right: 0,
          top: 12,
          child: MapFilterBar(
            selectedKey: _selectedFilterKey,
            onSelected: (k) => setState(() => _selectedFilterKey = k),
          ),
        ),
        Positioned(
          right: 12,
          top: 64,
          child: Column(
            children: [
              _MapCircleAction(
                tooltip: AppStrings.liveDetectionResult(ar),
                onTap: _toggleCameraSplit,
                child: Icon(
                  _isCameraSplitOpen
                      ? Icons.videocam_off_outlined
                      : Icons.add_a_photo_outlined,
                  size: 20,
                  color: _isCameraSplitOpen
                      ? AppColors.accentRed
                      : AppColors.secondary,
                ),
              ),
              const SizedBox(height: 10),
              _MapCircleAction(
                tooltip: AppStrings.selectDirectionRoute(ar),
                onTap: () {
                  if (_isCameraSplitOpen) _stopCameraSplit();
                  Navigator.pushNamed(
                    context,
                    AppRoutes.directionRoute,
                  );
                },
                child: Image.asset(
                  AppAssets.iconDirection,
                  width: 20,
                  height: 20,
                ),
              ),
              const SizedBox(height: 10),
              _MapCircleAction(
                tooltip: ar ? 'موقعي الحالي' : 'My Location',
                onTap: _recenterOnUser,
                child: _isLocating
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.secondary,
                        ),
                      )
                    : Icon(
                        Icons.my_location_rounded,
                        size: 20,
                        color: _followUserGps
                            ? Colors.blueAccent
                            : AppColors.secondary,
                      ),
              ),
            ],
          ),
        ),
        Positioned(
          left: 18,
          right: 18,
          bottom: 14,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              InkWell(
                onTap: () {
                  if (visibleHazards.isNotEmpty) {
                    MapHazardDetailsSheet.show(
                      context,
                      hazard: visibleHazards.first,
                    );
                  }
                },
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.cardDark : AppColors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isDark
                          ? AppColors.borderDark
                          : AppColors.secondary,
                      width: 1,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppStrings.byBool(
                          ar,
                          '${visibleHazards.length} hazards shown',
                          '${visibleHazards.length} مخاطر معروضة',
                        ),
                        style: AppTextStyles.bodyMedium.copyWith(
                          color: isDark ? AppColors.white : AppColors.darkInk,
                        ),
                      ),
                      Text(
                        _isCameraSplitOpen
                            ? AppStrings.byBool(
                                ar,
                                'YOLO11n AI Camera Active (speed: $speedLabel)',
                                'كاميرا الذكاء الاصطناعي نشطة (السرعة: $speedLabel)',
                              )
                            : AppStrings.byBool(
                                ar,
                                'Tap camera icon above to start AI detection',
                                'اضغط أيقونة الكاميرا بالأعلى لتشغيل الكشف',
                              ),
                        style: AppTextStyles.caption,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              AppButton(
                label: '+  ${AppStrings.reportHazard(ar)}',
                height: 42,
                borderRadius: 14,
                variant: AppButtonVariant.blackPill,
                onPressed: () {
                  if (_isCameraSplitOpen) _stopCameraSplit();
                  Navigator.pushNamed(context, AppRoutes.reportHazard);
                },
              ),
            ],
          ),
        ),
      ],
    );

    if (!_isCameraSplitOpen) {
      return mapStack;
    }

    return Column(
      children: [
        Expanded(
          flex: 4,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (_bgCameraController != null &&
                  _bgCameraController!.value.isInitialized)
                _buildCameraPreview(_bgCameraController!)
              else
                Container(
                  color: Colors.black,
                  padding: const EdgeInsets.all(16),
                  alignment: Alignment.center,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_isCameraInitializing)
                        const CircularProgressIndicator(
                          color: AppColors.primary,
                        )
                      else
                        const Icon(
                          Icons.videocam_off_outlined,
                          color: Colors.white70,
                          size: 36,
                        ),
                      const SizedBox(height: 8),
                      Text(
                        _isCameraInitializing
                            ? (ar
                                ? 'جاري تشغيل الكاميرا...'
                                : 'Starting AI camera...')
                            : (_cameraError ??
                                (ar
                                    ? 'تعذر تشغيل الكاميرا'
                                    : 'Unable to start camera')),
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white70),
                      ),
                      if (!_isCameraInitializing) ...[
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          alignment: WrapAlignment.center,
                          children: [
                            ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primary,
                                foregroundColor: AppColors.darkInk,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                              ),
                              onPressed: _initBackgroundCameraLoop,
                              icon: const Icon(Icons.refresh, size: 15),
                              label: Text(ar ? 'إعادة المحاولة' : 'Retry'),
                            ),
                            if (_cameraPermissionDenied)
                              OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: Colors.white,
                                  side: const BorderSide(color: Colors.white54),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 6,
                                  ),
                                ),
                                onPressed: () =>
                                    GoogleMapsService.openAppSettings(),
                                icon: const Icon(Icons.settings, size: 15),
                                label: Text(ar ? 'الإعدادات' : 'Settings'),
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              Positioned(
                left: 12,
                right: 12,
                top: 10,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _lastDetectionLabel != null
                                  ? Icons.warning_amber_rounded
                                  : Icons.visibility_outlined,
                              color: _lastDetectionLabel != null
                                  ? Colors.amber
                                  : Colors.greenAccent,
                              size: 16,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                _lastDetectionLabel != null
                                    ? (ar
                                        ? 'رُصد: $_lastDetectionLabel · $speedLabel'
                                        : 'Detected: $_lastDetectionLabel · $speedLabel')
                                    : (ar
                                        ? 'AI بث مباشر · $speedLabel'
                                        : 'AI live · $speedLabel'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Material(
                      color: Colors.black.withValues(alpha: 0.65),
                      shape: const CircleBorder(),
                      child: IconButton(
                        iconSize: 18,
                        padding: const EdgeInsets.all(6),
                        constraints: const BoxConstraints(),
                        onPressed: _stopCameraSplit,
                        icon: const Icon(Icons.close, color: Colors.white),
                      ),
                    ),
                  ],
                ),
              ),
              Positioned(
                right: 12,
                bottom: 10,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: AppColors.darkInk,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        textStyle: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      onPressed: () =>
                          _captureAndDetectInBackground(manual: true),
                      icon: const Icon(Icons.camera_alt_outlined, size: 15),
                      label: Text(ar ? 'فحص الآن' : 'Scan Now'),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.black87,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        textStyle: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      onPressed: () => _scanPickedPhoto(fromCamera: false),
                      icon: const Icon(Icons.photo_library_outlined, size: 15),
                      label: Text(ar ? 'صورة' : 'Photo'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(flex: 6, child: mapStack),
      ],
    );
  }
}

class _MapCircleAction extends StatelessWidget {
  const _MapCircleAction({
    required this.tooltip,
    required this.onTap,
    required this.child,
  });

  final String tooltip;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: AppColors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.borderSubtle),
        ),
        elevation: 2,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: SizedBox(
            width: 38,
            height: 34,
            child: Center(child: child),
          ),
        ),
      ),
    );
  }
}
