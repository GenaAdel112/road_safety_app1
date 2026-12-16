import 'dart:async';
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
import 'package:road_safety_app/services/route_hazard_graph.dart';
import 'package:road_safety_app/state/app_state.dart';
import 'package:road_safety_app/theme/app_colors.dart';
import 'package:road_safety_app/theme/app_text_styles.dart';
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
  bool _isCameraSplitOpen = false;
  bool _isAnalyzingFrame = false;
  CameraController? _bgCameraController;
  Timer? _bgDetectionTimer;
  StreamSubscription<gmaps.LatLng>? _gpsSub;
  String? _lastAlertedHazardId;
  DateTime? _lastAiReportAt;
  String? _lastAiHazardType;
  String? _lastDetectionLabel;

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
    _gpsSub?.cancel();
    _bgDetectionTimer?.cancel();
    _bgCameraController?.dispose();
    HazardAlertSound.stop();
    unawaited(DeploymentAiService.stopMapSession(_api));
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _initLocation() async {
    final enabled = await GoogleMapsService.isLocationServiceEnabled();
    if (!enabled && mounted && widget.isActiveTab) {
      final ar = AppStateScope.of(context).isArabicHint;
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

    final pos = await GoogleMapsService.getCurrentLocation();
    if (!mounted) return;
    final nextCenter = osm.LatLng(pos.latitude, pos.longitude);
    setState(() => _currentCenter = nextCenter);
    _mapController.move(nextCenter, 14.5);
    await AppStateScope.of(context).refreshHazards();
    if (!mounted) return;
    _checkNearbyHazardsAndAlert(pos);

    _gpsSub?.cancel();
    _gpsSub = GoogleMapsService.watchPositionStream().listen((livePos) {
      if (!mounted || !widget.isActiveTab) return;
      final moved = osm.LatLng(livePos.latitude, livePos.longitude);
      setState(() => _currentCenter = moved);
      _mapController.move(moved, _mapController.camera.zoom);
      _checkNearbyHazardsAndAlert(livePos);
    });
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
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 5),
          backgroundColor: AppColors.accentRed,
          content: Text(
            ar
                ? 'تحذير: ${match.hazard.localizedType(true)} على بعد $dist متر!'
                : 'Alert: ${match.hazard.type} ahead in $dist m!',
          ),
        ),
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
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              AppStrings.byBool(
                ar,
                'Enable Vision Detection in Settings first.',
                'فعّل كشف الرؤية من الإعدادات أولاً.',
              ),
            ),
          ),
        );
      return;
    }
    setState(() {
      _isCameraSplitOpen = true;
      _lastDetectionLabel = null;
    });
    await DeploymentAiService.startMapSession(_api);
    await _initBackgroundCameraLoop();
  }

  void _stopCameraSplit() {
    _bgDetectionTimer?.cancel();
    _bgDetectionTimer = null;
    final controller = _bgCameraController;
    _bgCameraController = null;
    unawaited(controller?.dispose());
    unawaited(DeploymentAiService.stopMapSession(_api));
    if (mounted) {
      setState(() {
        _isCameraSplitOpen = false;
        _isAnalyzingFrame = false;
        _lastDetectionLabel = null;
      });
    }
  }

  /// Opens the device camera and sends a snapshot every 2 seconds to the
  /// Deployment AI model ONLY while on the Map page with split view open.
  Future<void> _initBackgroundCameraLoop() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty || !mounted || !_isCameraSplitOpen) return;
      final backCam = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );
      final controller = CameraController(
        backCam,
        ResolutionPreset.low,
        enableAudio: false,
      );
      await controller.initialize();
      if (!mounted || !_isCameraSplitOpen || !widget.isActiveTab) {
        await controller.dispose();
        return;
      }
      setState(() => _bgCameraController = controller);
      _bgDetectionTimer?.cancel();
      _bgDetectionTimer = Timer.periodic(
        const Duration(seconds: 2),
        (_) => unawaited(_captureAndDetectInBackground()),
      );
    } catch (e) {
      debugPrint('Background camera init skipped: $e');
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

  Future<void> _captureAndDetectInBackground() async {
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

      final detections = await DeploymentAiService.detectFrame(
        imageBase64: dataUri,
        imagePath: file.path,
        latitude: _currentCenter.latitude,
        longitude: _currentCenter.longitude,
        api: _api,
      );

      if (!mounted || !_isCameraSplitOpen || detections.isEmpty) {
        // No hazard detected -> auto-remove the captured frame immediately
        await _safeDeleteFile(file.path);
        if (mounted) setState(() => _lastDetectionLabel = null);
        return;
      }

      final top = detections.first;
      final now = DateTime.now();
      final isCooldown = _lastAiReportAt != null &&
          _lastAiHazardType == top.hazardType &&
          now.difference(_lastAiReportAt!) < const Duration(seconds: 12);

      if (mounted) {
        setState(
          () => _lastDetectionLabel =
              '${top.className} (${top.confidencePercent}%)',
        );
      }
      if (isCooldown) {
        await _safeDeleteFile(file.path);
        return;
      }
      _lastAiReportAt = now;
      _lastAiHazardType = top.hazardType;

      final isPothole = top.hazardType == 'pothole';
      final hazardTypeLabel = isPothole ? 'Pothole' : 'Speed Bump';
      final coordsLabel =
          '${_currentCenter.latitude.toStringAsFixed(4)}, ${_currentCenter.longitude.toStringAsFixed(4)}';
      final locationLabel = 'Live GPS ($coordsLabel)';

      HazardAlertSound.playFiveSecondAlert(force: true);

      // Persist both Map Hazard Report and public Community Post to MongoDB using base64 dataUri
      await Future.wait([
        appState.submitHazardReportAsync(
          hazardType: hazardTypeLabel,
          location: locationLabel,
          description:
              'AI Live Detection (${top.confidencePercent}%): $hazardTypeLabel detected.',
          imageAssetPath: dataUri,
          latitude: _currentCenter.latitude,
          longitude: _currentCenter.longitude,
        ),
        appState.addCommunityPostAsync(
          topic: isPothole ? 'Pothole Alert' : 'Speed Bump',
          locationOverride: locationLabel,
          isAiVerified: true,
          description:
              'Live AI Detection (${top.confidencePercent}%): $hazardTypeLabel detected at $coordsLabel.',
          imageAssetPath: dataUri,
        ),
      ]);

      // Remove temporary local file once encoded and uploaded
      await _safeDeleteFile(file.path);
    } catch (e) {
      debugPrint('Background AI frame error: $e');
      if (tempPath != null) await _safeDeleteFile(tempPath);
    } finally {
      if (mounted) setState(() => _isAnalyzingFrame = false);
    }
  }

  Future<void> _scanPickedPhoto({required bool fromCamera}) async {
    if (_isAnalyzingFrame || !mounted) return;
    final appState = AppStateScope.of(context);
    final ar = appState.isArabicHint;
    final path = fromCamera
        ? await MediaPickerHelper.pickFromCamera(
            lowDataMode: appState.lowDataMode)
        : await MediaPickerHelper.pickFromGallery(
            lowDataMode: appState.lowDataMode);
    if (path == null || !mounted) return;

    setState(() => _isAnalyzingFrame = true);
    try {
      final dataUri = await MediaPickerHelper.toUploadableUrl(path);
      if (dataUri == null || !mounted) return;
      final detections = await DeploymentAiService.detectFrame(
        imageBase64: dataUri,
        imagePath: path,
        latitude: _currentCenter.latitude,
        longitude: _currentCenter.longitude,
        api: _api,
        allowOutsideMap: true,
      );
      if (!mounted) return;
      if (detections.isEmpty) {
        setState(() => _lastDetectionLabel = ar ? 'الطريق سليم' : 'Clear');
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(
                ar
                    ? 'لم يكتشف الموديل حفر أو مطبات في هذه الصورة.'
                    : 'No hazards detected by YOLO11n model in this photo.',
              ),
            ),
          );
        await _safeDeleteFile(path);
        return;
      }

      final top = detections.first;
      final isPothole = top.hazardType == 'pothole';
      final label = isPothole ? 'Pothole' : 'Speed Bump';
      final coordsLabel =
          '${_currentCenter.latitude.toStringAsFixed(4)}, ${_currentCenter.longitude.toStringAsFixed(4)}';
      final locationLabel = 'Live GPS ($coordsLabel)';

      setState(
        () => _lastDetectionLabel =
            '${top.className} (${top.confidencePercent}%)',
      );
      HazardAlertSound.playFiveSecondAlert(force: true);
      await Future.wait([
        appState.submitHazardReportAsync(
          hazardType: label,
          location: locationLabel,
          description:
              'AI Live Detection (${top.confidencePercent}%): $label detected.',
          imageAssetPath: dataUri,
          latitude: _currentCenter.latitude,
          longitude: _currentCenter.longitude,
        ),
        appState.addCommunityPostAsync(
          topic: isPothole ? 'Pothole Alert' : 'Speed Bump',
          locationOverride: locationLabel,
          isAiVerified: true,
          description:
              'Live AI Detection (${top.confidencePercent}%): $label detected at $coordsLabel.',
          imageAssetPath: dataUri,
        ),
      ]);
      await _safeDeleteFile(path);
    } finally {
      if (mounted) setState(() => _isAnalyzingFrame = false);
    }
  }

  List<HazardModel> _filteredHazards(List<HazardModel> hazards) {
    return hazards.where((h) {
      return switch (_selectedFilterKey) {
        'potholes' => h.type.toLowerCase().contains('pothole'),
        'speed_bump' => h.type.toLowerCase().contains('speed'),
        'near_me' => Geolocator.distanceBetween(
              _currentCenter.latitude,
              _currentCenter.longitude,
              h.latitude,
              h.longitude,
            ) <=
            1500,
        _ => true,
      };
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final appState = AppStateScope.of(context);
    final ar = appState.isArabicHint;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final visibleHazards = _filteredHazards(appState.hazards);

    final mapStack = Stack(
      fit: StackFit.expand,
      children: [
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            initialCenter: _currentCenter,
            initialZoom: 14.2,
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
                          '${visibleHazards.length} hazards nearby',
                          '${visibleHazards.length} مخاطر قريبة منك',
                        ),
                        style: AppTextStyles.bodyMedium.copyWith(
                          color: isDark
                              ? AppColors.white
                              : AppColors.darkInk,
                        ),
                      ),
                      Text(
                        _isCameraSplitOpen
                            ? AppStrings.byBool(
                                ar,
                                'YOLO11n AI Camera Active (2s live scan)',
                                'كاميرا الذكاء الاصطناعي نشطة (فحص كل ثانيتين)',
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
                ClipRect(
                  child: FittedBox(
                    fit: BoxFit.cover,
                    child: SizedBox(
                      width:
                          _bgCameraController!.value.previewSize?.height ?? 640,
                      height:
                          _bgCameraController!.value.previewSize?.width ?? 480,
                      child: CameraPreview(_bgCameraController!),
                    ),
                  ),
                )
              else
                Container(
                  color: Colors.black,
                  alignment: Alignment.center,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CircularProgressIndicator(color: AppColors.primary),
                      const SizedBox(height: 8),
                      Text(
                        ar
                            ? 'جاري تشغيل الكاميرا...'
                            : 'Starting AI camera...',
                        style: const TextStyle(color: Colors.white70),
                      ),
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
                    Container(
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
                            _isAnalyzingFrame
                                ? Icons.radar
                                : Icons.visibility_outlined,
                            color: _lastDetectionLabel != null
                                ? Colors.amber
                                : Colors.greenAccent,
                            size: 16,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            _lastDetectionLabel != null
                                ? (ar
                                    ? 'تم رصد: $_lastDetectionLabel'
                                    : 'Detected: $_lastDetectionLabel')
                                : (_isAnalyzingFrame
                                    ? (ar
                                        ? 'جاري فحص الصورة...'
                                        : 'Analyzing frame...')
                                    : (ar
                                        ? 'AI يراقب كل ثانيتين...'
                                        : 'AI scanning every 2s...')),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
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
                      onPressed: _isAnalyzingFrame
                          ? null
                          : () => _captureAndDetectInBackground(),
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
                      onPressed: _isAnalyzingFrame
                          ? null
                          : () => _scanPickedPhoto(fromCamera: false),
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
