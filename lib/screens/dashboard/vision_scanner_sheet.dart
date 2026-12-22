import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:road_safety_app/constants/app_dimensions.dart';
import 'package:road_safety_app/services/deployment_ai_service.dart';
import 'package:road_safety_app/services/google_maps_service.dart';
import 'package:road_safety_app/services/hazard_alert_sound.dart';
import 'package:road_safety_app/state/app_state.dart';
import 'package:road_safety_app/theme/app_colors.dart';
import 'package:road_safety_app/theme/app_text_styles.dart';
import 'package:road_safety_app/utils/media_picker_helper.dart';
import 'package:road_safety_app/widgets/app_asset_image.dart';
import 'package:road_safety_app/widgets/app_buttons.dart';

/// Live AI Vision Detection sheet opened from Dashboard "Vision detection".
/// Allows real-time camera preview, snapping a photo, or picking a photo from
/// gallery to send directly to the YOLO11n model and view full prediction output.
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
  Timer? _autoTimer;
  bool _autoScanEnabled = true;
  bool _isAnalyzing = false;
  bool _cameraFailed = false;
  String? _previewImagePath;
  List<AiModelDetection> _lastDetections = const [];
  String? _statusMessage;
  String _selectedTypeOverride = 'auto'; // 'auto', 'pothole', 'speed_bump'

  @override
  void initState() {
    super.initState();
    unawaited(_initCamera());
  }

  @override
  void dispose() {
    _autoTimer?.cancel();
    _cameraController?.dispose();
    HazardAlertSound.stop();
    super.dispose();
  }

  Future<void> _initCamera() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty || !mounted) {
        setState(() => _cameraFailed = true);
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
      );
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() => _cameraController = controller);
      _startAutoTimer();
    } catch (_) {
      if (mounted) setState(() => _cameraFailed = true);
    }
  }

  void _startAutoTimer() {
    _autoTimer?.cancel();
    if (!_autoScanEnabled) return;
    _autoTimer = Timer.periodic(
      const Duration(seconds: 2),
      (_) => unawaited(_captureFromLivePreview(isAuto: true)),
    );
  }

  Future<void> _captureFromLivePreview({bool isAuto = false}) async {
    if (!mounted ||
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
        setState(() {
          _statusMessage = appState.isArabicHint
              ? 'فعّل كشف الرؤية من الإعدادات أولاً.'
              : 'Enable Vision Detection in Settings first.';
        });
      }
      return;
    }

    setState(() => _isAnalyzing = true);
    String? tempPath;
    try {
      final file = await _cameraController!.takePicture();
      tempPath = file.path;
      await _runModelOnFile(file.path, deleteIfEmpty: isAuto, keepPreview: !isAuto);
    } catch (e) {
      debugPrint('Vision scanner capture error: $e');
      if (tempPath != null && isAuto) await _safeDelete(tempPath);
    } finally {
      if (mounted) setState(() => _isAnalyzing = false);
    }
  }

  Future<void> _captureWithSystemCamera() async {
    if (_isAnalyzing) return;
    final appState = AppStateScope.of(context);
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
    final path = await MediaPickerHelper.pickFromGallery(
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
    final loc = await GoogleMapsService.getCurrentLocation();
    final coordsLabel =
        '${loc.latitude.toStringAsFixed(4)}, ${loc.longitude.toStringAsFixed(4)}';
    final resolvedAddr = await GoogleMapsService.reverseGeocode(
      loc.latitude,
      loc.longitude,
    );
    final locationLabel = (resolvedAddr != null && resolvedAddr.isNotEmpty)
        ? resolvedAddr
        : 'Live GPS ($coordsLabel)';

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

    if (res.detections.isEmpty) {
      if (deleteIfEmpty) await _safeDelete(path);
      setState(() {
        _lastDetections = const [];
        if (keepPreview) _previewImagePath = path;
        _statusMessage = ar
            ? 'الطريق آمن — لم يكتشف الموديل حفر أو مطبات في هذه الصورة.'
            : 'No hazard detected by YOLO11n model in this image.';
      });
      return;
    }

    final top = res.detections.first;
    setState(() {
      _lastDetections = res.detections;
      if (keepPreview) _previewImagePath = path;
      _statusMessage = ar
          ? 'تم الرصد (قيد المراجعة): ${top.className} (${top.confidencePercent}%)'
          : 'Detected (Pending approval): ${top.className} (${top.confidencePercent}%)';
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

  @override
  Widget build(BuildContext context) {
    final appState = AppStateScope.of(context);
    final ar = appState.isArabicHint;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final top = _lastDetections.isNotEmpty ? _lastDetections.first : null;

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
                child: Text(
                  ar ? 'كاميرا كشف المخاطر (YOLO11n)' : 'AI Vision Detection',
                  style: AppTextStyles.sectionTitle.copyWith(
                    color: isDark ? AppColors.white : AppColors.darkInk,
                  ),
                ),
              ),
              Row(
                children: [
                  Text(
                    ar ? 'فحص تلقائي' : 'Auto 2s',
                    style: AppTextStyles.caption,
                  ),
                  Switch(
                    value: _autoScanEnabled,
                    onChanged: (v) {
                      setState(() => _autoScanEnabled = v);
                      if (v) {
                        _startAutoTimer();
                      } else {
                        _autoTimer?.cancel();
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
                    FittedBox(
                      fit: BoxFit.cover,
                      child: SizedBox(
                        width: _cameraController!.value.previewSize?.height ?? 640,
                        height: _cameraController!.value.previewSize?.width ?? 480,
                        child: CameraPreview(_cameraController!),
                      ),
                    )
                  else
                    Container(
                      color: Colors.black,
                      alignment: Alignment.center,
                      child: Text(
                        _cameraFailed
                            ? (ar
                                ? 'استخدم الأزرار بالأسفل للتصوير أو اختيار صورة'
                                : 'Use buttons below to take or add a photo')
                            : (ar
                                ? 'جاري تشغيل الكاميرا...'
                                : 'Initializing camera...'),
                        style: const TextStyle(color: Colors.white70),
                      ),
                    ),
                  if (_previewImagePath != null)
                    Positioned(
                      top: 10,
                      right: 10,
                      child: ActionChip(
                        label: Text(ar ? 'عودة للبث المباشر' : 'Live Camera'),
                        onPressed: () => setState(() => _previewImagePath = null),
                      ),
                    ),
                  if (_isAnalyzing)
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
                  : (isDark ? AppColors.scaffoldDark : AppColors.communitySurface),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: top != null ? AppColors.accentRed : AppColors.borderLight,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _statusMessage ??
                      (ar
                          ? 'جاهز لفحص الصور بموديل YOLO11n'
                          : 'Ready — point camera at road or add a photo'),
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
                  onPressed: _isAnalyzing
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
                  onPressed: _isAnalyzing ? null : _pickGalleryPhoto,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
