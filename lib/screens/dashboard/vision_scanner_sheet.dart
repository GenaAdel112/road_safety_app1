import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:road_safety_app/constants/app_dimensions.dart';
import 'package:road_safety_app/services/deployment_ai_service.dart';
import 'package:road_safety_app/services/google_maps_service.dart';
import 'package:road_safety_app/services/hazard_alert_sound.dart';
import 'package:road_safety_app/services/offline_yolo_detector.dart';
import 'package:road_safety_app/state/app_state.dart';
import 'package:road_safety_app/theme/app_colors.dart';
import 'package:road_safety_app/theme/app_text_styles.dart';
import 'package:road_safety_app/utils/app_feedback.dart';
import 'package:road_safety_app/utils/media_picker_helper.dart';
import 'package:road_safety_app/widgets/app_asset_image.dart';
import 'package:road_safety_app/widgets/app_buttons.dart';

/// Live AI Vision Detection sheet opened from Dashboard "Vision detection".
/// Streams live camera frames directly to YOLO11n at the device's measured
/// inference speed, with snapping and gallery fallback.
class VisionScannerSheet extends StatefulWidget {
  const VisionScannerSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const VisionScannerSheet(),
    );
  }

  @override
  State<VisionScannerSheet> createState() => _VisionScannerSheetState();
}

class _VisionScannerSheetState extends State<VisionScannerSheet> {
  CameraController? _cameraController;
  bool _autoScanEnabled = true;
  bool _isAnalyzing = false;
  bool _isStreaming = false;
  bool _isInitializing = true;
  bool _isDisposed = false;
  bool _isAdaptiveFallbackRunning = false;
  bool _permissionDenied = false;
  String? _cameraError;
  String? _previewImagePath;
  List<AiModelDetection> _lastDetections = const [];
  String? _statusMessage;
  int _lastInferenceMs = 0;
  DateTime? _lastAutoReportAt;
  String? _lastAutoHazardType;
  String? _cachedLocationLabel;
  DateTime? _lastGeocodeAt;
  String _selectedTypeOverride = 'auto'; // 'auto', 'pothole', 'speed_bump'

  @override
  void initState() {
    super.initState();
    unawaited(_initCamera());
  }

  @override
  void dispose() {
    _isDisposed = true;
    _isAdaptiveFallbackRunning = false;
    final controller = _cameraController;
    _cameraController = null;
    unawaited(_disposeCameraSafely(controller));
    HazardAlertSound.stop();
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
      debugPrint('Vision scanner stopImageStream skipped: $e');
    }
  }

  Future<void> _initCamera() async {
    if (mounted) {
      setState(() {
        _isInitializing = true;
        _cameraError = null;
        _permissionDenied = false;
      });
    }
    final oldController = _cameraController;
    _cameraController = null;
    _isStreaming = false;
    await _disposeCameraSafely(oldController);

    try {
      final cameras = await availableCameras();
      if (_isDisposed || !mounted) return;
      if (cameras.isEmpty) {
        setState(() {
          _isInitializing = false;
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
      if (_isDisposed || !mounted) {
        await _disposeCameraSafely(controller);
        return;
      }
      setState(() {
        _cameraController = controller;
        _isInitializing = false;
        _cameraError = null;
      });
      if (_autoScanEnabled && _previewImagePath == null) {
        await _startAdaptiveScan();
      }
    } on CameraException catch (e) {
      if (!mounted) return;
      final denied = e.code.toLowerCase().contains('denied') ||
          e.code.toLowerCase().contains('permission') ||
          e.code.toLowerCase().contains('access');
      setState(() {
        _isInitializing = false;
        _permissionDenied = denied;
        _cameraError = denied
            ? 'Camera permission is denied. Please allow camera access in Settings.'
            : (e.description?.trim().isNotEmpty == true
                ? e.description!.trim()
                : 'Could not open the camera (${e.code}).');
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isInitializing = false;
        _cameraError = 'Could not start live camera preview.';
      });
      debugPrint('Vision scanner init error: $e');
    }
  }

  /// Starts zero-lag frame streaming that runs inference back-to-back at the
  /// model's actual measured latency (no fixed 2-second timer).
  Future<void> _startAdaptiveScan() async {
    final controller = _cameraController;
    if (_isDisposed ||
        !mounted ||
        !_autoScanEnabled ||
        _previewImagePath != null ||
        controller == null ||
        !controller.value.isInitialized) {
      return;
    }
    if (_isStreaming) return;

    try {
      await controller.startImageStream(_onStreamFrame);
      _isStreaming = true;
      _isAdaptiveFallbackRunning = false;
    } catch (e) {
      debugPrint('startImageStream unavailable, using adaptive loop: $e');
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
          _autoScanEnabled &&
          _previewImagePath == null &&
          _cameraController != null &&
          _cameraController!.value.isInitialized) {
        final sw = Stopwatch()..start();
        await _captureFromLivePreview(isAuto: true);
        final elapsed = sw.elapsedMilliseconds;
        final waitMs = (_lastInferenceMs > 0 ? _lastInferenceMs ~/ 4 : elapsed ~/ 4)
            .clamp(16, 250);
        await Future<void>.delayed(Duration(milliseconds: waitMs));
      }
      _isAdaptiveFallbackRunning = false;
    }());
  }

  Future<void> _stopAdaptiveScan() async {
    _isAdaptiveFallbackRunning = false;
    await _stopImageStreamSafely(_cameraController);
  }

  Future<void> _onStreamFrame(CameraImage frame) async {
    if (_isDisposed ||
        !mounted ||
        !_autoScanEnabled ||
        _previewImagePath != null ||
        _isAnalyzing) {
      return;
    }
    final appState = AppStateScope.of(context);
    if (!appState.visionDetection) return;

    _isAnalyzing = true;
    try {
      final loc = GoogleMapsService.lastKnownRealLocation ??
          GoogleMapsService.defaultAswanCenter;
      final ar = appState.isArabicHint;
      final label = await _getCachedOrFreshLocationLabel(loc.latitude, loc.longitude);

      final res = await DeploymentAiService.detectCameraFrame(
        frame: frame,
        latitude: loc.latitude,
        longitude: loc.longitude,
        api: appState.apiRepository,
        allowOutsideMap: true,
        createPost: true,
        locationLabel: label,
        hazardTypeOverride:
            _selectedTypeOverride == 'auto' ? null : _selectedTypeOverride,
      );

      if (!mounted || _isDisposed) return;

      final updatedMs = res.inferenceMs > 0
          ? res.inferenceMs
          : OfflineYoloDetector.lastInferenceMs;

      if (res.detections.isEmpty) {
        if ((updatedMs - _lastInferenceMs).abs() >= 4 || _lastInferenceMs == 0) {
          setState(() => _lastInferenceMs = updatedMs);
        }
        return;
      }

      final top = res.detections.first;
      final now = DateTime.now();
      final isCooldown = _lastAutoReportAt != null &&
          _lastAutoHazardType == top.hazardType &&
          now.difference(_lastAutoReportAt!) < const Duration(seconds: 10);

      setState(() {
        _lastInferenceMs = updatedMs;
        _lastDetections = res.detections;
        _statusMessage = ar
            ? 'تم الرصد (قيد المراجعة): ${top.className} (${top.confidencePercent}%) · ${updatedMs}ms'
            : 'Detected (Pending): ${top.className} (${top.confidencePercent}%) · ${updatedMs}ms';
      });

      if (isCooldown) return;
      _lastAutoReportAt = now;
      _lastAutoHazardType = top.hazardType;

      HazardAlertSound.playFiveSecondAlert(force: true);
      if (res.hazard != null || res.post != null) {
        appState.addAtomicAiDetectionResult(
          hazard: res.hazard,
          post: res.post,
        );
      } else if (appState.apiRepository == null ||
          !appState.apiRepository!.client.hasToken) {
        final jpeg = await OfflineYoloDetector.encodeCameraImageToJpeg(frame);
        final dataUri =
            jpeg != null ? 'data:image/jpeg;base64,${base64Encode(jpeg)}' : null;
        final resolvedType =
            (_selectedTypeOverride == 'pothole' ||
                    _selectedTypeOverride == 'speed_bump')
                ? _selectedTypeOverride
                : top.hazardType;
        final isPothole = resolvedType == 'pothole';
        await appState.addCommunityPostAsync(
          topic: isPothole ? 'Pothole Alert' : 'Speed Bump',
          locationOverride: label,
          isAiVerified: true,
          pendingApproval: true,
          latitude: loc.latitude,
          longitude: loc.longitude,
          description:
              'Live AI Detection (${top.confidencePercent}%): ${isPothole ? 'Pothole' : 'Speed Bump'} at $label.',
          imageAssetPath: dataUri,
        );
      }
      unawaited(appState.refreshDashboardData(force: true));
    } catch (e) {
      debugPrint('Vision scanner stream error: $e');
    } finally {
      _isAnalyzing = false;
    }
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

  Future<void> _captureFromLivePreview({bool isAuto = false}) async {
    if (!mounted ||
        _isDisposed ||
        _isAnalyzing ||
        _cameraController == null ||
        !_cameraController!.value.isInitialized) {
      if (!isAuto && _cameraController == null) {
        await _captureWithSystemCamera();
      }
      return;
    }
    final appState = AppStateScope.of(context);
    if (!appState.visionDetection) {
      if (!isAuto) {
        AppFeedback.showWarning(
          context,
          appState.isArabicHint
              ? 'فعّل كشف الرؤية من الإعدادات أولاً.'
              : 'Enable Vision Detection in Settings first.',
        );
      }
      return;
    }

    final wasStreaming = _isStreaming;
    if (wasStreaming && !isAuto) {
      await _stopImageStreamSafely(_cameraController);
    }

    setState(() => _isAnalyzing = true);
    String? tempPath;
    try {
      final file = await _cameraController!.takePicture();
      tempPath = file.path;
      await _runModelOnFile(
        file.path,
        deleteIfEmpty: isAuto,
        keepPreview: !isAuto,
      );
    } catch (e) {
      debugPrint('Vision scanner capture error: $e');
      if (tempPath != null && isAuto) await _safeDelete(tempPath);
      if (!isAuto && mounted) {
        AppFeedback.showError(
          context,
          appState.isArabicHint
              ? 'تعذر التقاط الصورة. حاول مرة أخرى.'
              : 'Could not capture photo. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _isAnalyzing = false);
      if (wasStreaming &&
          isAuto &&
          _autoScanEnabled &&
          _previewImagePath == null &&
          !_isDisposed) {
        await _startAdaptiveScan();
      }
    }
  }

  Future<void> _captureWithSystemCamera() async {
    if (_isAnalyzing) return;
    final appState = AppStateScope.of(context);
    await _stopAdaptiveScan();
    final path = await MediaPickerHelper.pickFromCamera(
      lowDataMode: appState.lowDataMode,
    );
    if (path == null || !mounted) return;
    setState(() {
      _isAnalyzing = true;
      _previewImagePath = path;
    });
    try {
      await _runModelOnFile(path, deleteIfEmpty: false, keepPreview: true);
    } finally {
      if (mounted) setState(() => _isAnalyzing = false);
    }
  }

  Future<void> _pickGalleryPhoto() async {
    if (_isAnalyzing) return;
    final appState = AppStateScope.of(context);
    await _stopAdaptiveScan();
    final path = await MediaPickerHelper.pickFromGallery(
      lowDataMode: appState.lowDataMode,
    );
    if (path == null || !mounted) {
      if (_autoScanEnabled && _previewImagePath == null) {
        await _startAdaptiveScan();
      }
      return;
    }
    setState(() {
      _isAnalyzing = true;
      _previewImagePath = path;
    });
    try {
      await _runModelOnFile(path, deleteIfEmpty: false, keepPreview: true);
    } finally {
      if (mounted) setState(() => _isAnalyzing = false);
    }
  }

  Future<void> _runModelOnFile(
    String path, {
    required bool deleteIfEmpty,
    required bool keepPreview,
  }) async {
    final appState = AppStateScope.of(context);
    final ar = appState.isArabicHint;
    final dataUri = await MediaPickerHelper.toUploadableUrl(path);
    if (dataUri == null || !mounted) {
      if (deleteIfEmpty) await _safeDelete(path);
      return;
    }
    final locRes = await GoogleMapsService.getCurrentLocationDetailed();
    final loc = locRes.position;
    final coordsLabel =
        '${loc.latitude.toStringAsFixed(4)}, ${loc.longitude.toStringAsFixed(4)}';
    final resolvedAddr = await GoogleMapsService.reverseGeocode(
      loc.latitude,
      loc.longitude,
    );
    final locationLabel = (resolvedAddr != null && resolvedAddr.isNotEmpty)
        ? resolvedAddr
        : 'Live GPS ($coordsLabel)';
    _cachedLocationLabel = locationLabel;
    _lastGeocodeAt = DateTime.now();

    final res = await DeploymentAiService.detectFrameAndCreatePost(
      imageBase64: dataUri,
      imagePath: path,
      latitude: loc.latitude,
      longitude: loc.longitude,
      api: appState.apiRepository,
      allowOutsideMap: true,
      createPost: true,
      locationLabel: locationLabel,
      hazardTypeOverride:
          _selectedTypeOverride == 'auto' ? null : _selectedTypeOverride,
    );
    if (!mounted) return;

    final ms = res.inferenceMs > 0
        ? res.inferenceMs
        : OfflineYoloDetector.lastInferenceMs;

    if (res.detections.isEmpty) {
      if (deleteIfEmpty) await _safeDelete(path);
      setState(() {
        _lastInferenceMs = ms;
        _lastDetections = const [];
        if (keepPreview) _previewImagePath = path;
        _statusMessage = ar
            ? 'الطريق آمن — لم يكتشف الموديل حفر أو مطبات (${ms}ms).'
            : 'No hazard detected by YOLO11n (${ms}ms).';
      });
      return;
    }

    final top = res.detections.first;
    setState(() {
      _lastInferenceMs = ms;
      _lastDetections = res.detections;
      if (keepPreview) _previewImagePath = path;
      _statusMessage = ar
          ? 'تم الرصد (قيد المراجعة): ${top.className} (${top.confidencePercent}%) · ${ms}ms'
          : 'Detected (Pending approval): ${top.className} (${top.confidencePercent}%) · ${ms}ms';
    });

    HazardAlertSound.playFiveSecondAlert(force: true);
    if (res.hazard != null || res.post != null) {
      appState.addAtomicAiDetectionResult(
        hazard: res.hazard,
        post: res.post,
      );
    }
    await appState.refreshDashboardData(force: true);
    if (deleteIfEmpty) await _safeDelete(path);
  }

  Future<void> _safeDelete(String path) async {
    try {
      final f = File(path);
      if (await f.exists()) await f.delete();
    } catch (_) {}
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
    final top = _lastDetections.isNotEmpty ? _lastDetections.first : null;
    final speedLabel = _lastInferenceMs > 0
        ? '${_lastInferenceMs}ms'
        : (ar ? 'تكيّفي' : 'Adaptive');

    return Container(
      height: MediaQuery.of(context).size.height * 0.86,
      decoration: BoxDecoration(
        color: isDark ? AppColors.cardDark : AppColors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 48,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.borderSubtle,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ar ? 'كاميرا كشف المخاطر (YOLO11n)' : 'AI Vision Detection',
                      style: AppTextStyles.sectionTitle.copyWith(
                        color: isDark ? AppColors.white : AppColors.darkInk,
                      ),
                    ),
                    Text(
                      ar
                          ? 'السرعة: $speedLabel (حسب سرعة الموديل)'
                          : 'Speed: $speedLabel (model-paced)',
                      style: AppTextStyles.caption,
                    ),
                  ],
                ),
              ),
              Row(
                children: [
                  Text(
                    ar ? 'تلقائي' : 'Auto',
                    style: AppTextStyles.caption,
                  ),
                  Switch(
                    value: _autoScanEnabled,
                    onChanged: (v) async {
                      setState(() => _autoScanEnabled = v);
                      if (v) {
                        await _startAdaptiveScan();
                      } else {
                        await _stopAdaptiveScan();
                      }
                    },
                  ),
                ],
              ),
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppDimensions.radiusCard),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (_previewImagePath != null)
                    AppAssetImage(
                      assetPath: _previewImagePath!,
                      fit: BoxFit.cover,
                    )
                  else if (_cameraController != null &&
                      _cameraController!.value.isInitialized)
                    _buildCameraPreview(_cameraController!)
                  else
                    Container(
                      color: Colors.black,
                      padding: const EdgeInsets.all(20),
                      alignment: Alignment.center,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (_isInitializing)
                            const CircularProgressIndicator(
                              color: AppColors.primary,
                            )
                          else
                            const Icon(
                              Icons.videocam_off_outlined,
                              color: Colors.white70,
                              size: 40,
                            ),
                          const SizedBox(height: 12),
                          Text(
                            _isInitializing
                                ? (ar
                                    ? 'جاري تشغيل الكاميرا...'
                                    : 'Initializing camera...')
                                : (_cameraError ??
                                    (ar
                                        ? 'استخدم الأزرار بالأسفل للتصوير أو اختيار صورة'
                                        : 'Use buttons below to take or add a photo')),
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.white70),
                          ),
                          if (!_isInitializing) ...[
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              alignment: WrapAlignment.center,
                              children: [
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.primary,
                                    foregroundColor: AppColors.darkInk,
                                  ),
                                  onPressed: _initCamera,
                                  icon: const Icon(Icons.refresh, size: 16),
                                  label: Text(ar ? 'إعادة المحاولة' : 'Retry'),
                                ),
                                if (_permissionDenied)
                                  OutlinedButton.icon(
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: Colors.white,
                                      side: const BorderSide(
                                        color: Colors.white54,
                                      ),
                                    ),
                                    onPressed: () =>
                                        GoogleMapsService.openAppSettings(),
                                    icon: const Icon(Icons.settings, size: 16),
                                    label: Text(
                                      ar ? 'الإعدادات' : 'Open Settings',
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  if (_previewImagePath != null)
                    Positioned(
                      top: 10,
                      right: 10,
                      child: ActionChip(
                        label: Text(ar ? 'عودة للبث المباشر' : 'Live Camera'),
                        onPressed: () async {
                          setState(() => _previewImagePath = null);
                          if (_autoScanEnabled) {
                            await _startAdaptiveScan();
                          }
                        },
                      ),
                    ),
                  if (_previewImagePath == null &&
                      _cameraController != null &&
                      _cameraController!.value.isInitialized)
                    Positioned(
                      top: 10,
                      left: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(
                          _autoScanEnabled
                              ? (ar
                                  ? 'بث مباشر · $speedLabel'
                                  : 'LIVE · $speedLabel')
                              : (ar ? 'متوقف مؤقتاً' : 'PAUSED'),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  if (_isAnalyzing && _previewImagePath != null)
                    const Positioned(
                      left: 0,
                      right: 0,
                      top: 0,
                      child: LinearProgressIndicator(minHeight: 3),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: top != null
                  ? AppColors.accentRed.withValues(alpha: 0.12)
                  : (isDark
                      ? AppColors.scaffoldDark
                      : AppColors.communitySurface),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color:
                    top != null ? AppColors.accentRed : AppColors.borderLight,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _statusMessage ??
                      (ar
                          ? 'جاهز لفحص الصور بموديل YOLO11n بأقصى سرعة للجهاز'
                          : 'Ready — live stream runs at full model speed'),
                  style: AppTextStyles.bodyMedium.copyWith(
                    fontWeight: FontWeight.w600,
                    color: isDark ? AppColors.white : AppColors.darkInk,
                  ),
                ),
                if (top != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Model: ${top.modelName} · Type: ${top.hazardType} · Confidence: ${top.confidencePercent}% · Severity: ${top.estimatedSeverity}',
                    style: AppTextStyles.caption,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                AppFilterChip(
                  label: ar ? 'تلقائي (الموديل)' : 'Auto (AI Model)',
                  isSelected: _selectedTypeOverride == 'auto',
                  onTap: () => setState(() => _selectedTypeOverride = 'auto'),
                  height: 30,
                ),
                const SizedBox(width: 8),
                AppFilterChip(
                  label: ar ? 'حفرة' : 'Pothole',
                  isSelected: _selectedTypeOverride == 'pothole',
                  onTap: () =>
                      setState(() => _selectedTypeOverride = 'pothole'),
                  height: 30,
                ),
                const SizedBox(width: 8),
                AppFilterChip(
                  label: ar ? 'مطب صناعي' : 'Speed Bump',
                  isSelected: _selectedTypeOverride == 'speed_bump',
                  onTap: () =>
                      setState(() => _selectedTypeOverride = 'speed_bump'),
                  height: 30,
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: AppButton(
                  label: ar ? 'التقاط وفحص' : 'Take Picture',
                  height: 44,
                  variant: AppButtonVariant.yellowSolid,
                  onPressed: (_isAnalyzing && _previewImagePath != null)
                      ? null
                      : () => _captureFromLivePreview(isAuto: false),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: AppButton(
                  label: ar ? 'إضافة صورة' : 'Add Photo',
                  height: 44,
                  variant: AppButtonVariant.blackPill,
                  onPressed: (_isAnalyzing && _previewImagePath != null)
                      ? null
                      : _pickGalleryPhoto,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
