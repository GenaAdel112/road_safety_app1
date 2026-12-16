import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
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
  const MainMapScreen({super.key});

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
  bool _sessionStarted = false;
  bool _isAnalyzingFrame = false;
  CameraController? _bgCameraController;
  Timer? _bgDetectionTimer;
  StreamSubscription<gmaps.LatLng>? _gpsSub;
  String? _lastAlertedHazardId;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _api = AppStateScope.of(context).apiRepository;
    if (!_sessionStarted) {
      _sessionStarted = true;
      // Primary Deployment AI Model runs ONLY while Map screen is open
      unawaited(DeploymentAiService.startMapSession(_api));
      if (_api != null && _api!.client.hasToken) {
        unawaited(FcmService.initAndRegister(api: _api!));
      }
      unawaited(_initLocation());
      unawaited(_initBackgroundCameraLoop());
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
    if (!enabled && mounted) {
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
    _checkNearbyHazardsAndAlert(pos);

    _gpsSub?.cancel();
    _gpsSub = GoogleMapsService.watchPositionStream().listen((livePos) {
      if (!mounted) return;
      final moved = osm.LatLng(livePos.latitude, livePos.longitude);
      setState(() => _currentCenter = moved);
      _mapController.move(moved, _mapController.camera.zoom);
      _checkNearbyHazardsAndAlert(livePos);
    });
  }

  void _checkNearbyHazardsAndAlert(gmaps.LatLng userPos) {
    if (!mounted) return;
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

  /// Runs camera in the background on a periodic timer and sends frames
  /// to the Deployment YOLO11n model in a separate Isolate while Map is open.
  Future<void> _initBackgroundCameraLoop() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty || !mounted) return;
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
      if (!mounted) {
        await controller.dispose();
        return;
      }
      _bgCameraController = controller;
      _bgDetectionTimer = Timer.periodic(
        const Duration(seconds: 6),
        (_) => unawaited(_captureAndDetectInBackground()),
      );
    } catch (e) {
      debugPrint('Background camera init skipped: $e');
    }
  }

  Future<void> _captureAndDetectInBackground() async {
    if (!mounted ||
        _isAnalyzingFrame ||
        _bgCameraController == null ||
        !_bgCameraController!.value.isInitialized) {
      return;
    }
    final appState = AppStateScope.of(context);
    if (!appState.visionDetection) return;

    _isAnalyzingFrame = true;
    try {
      final file = await _bgCameraController!.takePicture();
      final dataUri = await MediaPickerHelper.toUploadableUrl(file.path);
      if (dataUri == null || !mounted) return;

      final detections = await DeploymentAiService.detectFrame(
        imageBase64: dataUri,
        imagePath: file.path,
        latitude: _currentCenter.latitude,
        longitude: _currentCenter.longitude,
        api: _api,
      );

      if (!mounted || detections.isEmpty) return;
      final top = detections.first;
      final isPothole = top.hazardType == 'pothole';
      final hazardTypeLabel = isPothole ? 'Pothole' : 'Speed Bump';
      final detectedHazard = HazardModel(
        id: 'AI-${DateTime.now().millisecondsSinceEpoch}',
        type: hazardTypeLabel,
        severityLabel:
            top.estimatedSeverity == 'high' ? 'HIGH SEVERITY' : 'MODERATE',
        distanceText: '35 m',
        location:
            'Live GPS (${_currentCenter.latitude.toStringAsFixed(4)}, '
            '${_currentCenter.longitude.toStringAsFixed(4)})',
        confidencePercent: top.confidencePercent,
        verificationSource: 'AI Model (${top.modelName})',
        resolutionStatus: 'Active · Unresolved',
        mapPosition: const Offset(0.5, 0.5),
        isHighSeverity: isPothole,
        isConfirmed: true,
        imageAssetPath: file.path,
        latitude: _currentCenter.latitude,
        longitude: _currentCenter.longitude,
        modelName: top.modelName,
      );

      appState.addLiveDetectedHazard(detectedHazard);
      HazardAlertSound.playFiveSecondAlert(force: true);
      // Automatically publish live detection as a Community Post
      appState.addCommunityPost(
        topic: isPothole ? 'Pothole Alert' : 'Speed Bump',
        description:
            'Live AI Detection (${top.confidencePercent}%): $hazardTypeLabel detected at ${_currentCenter.latitude.toStringAsFixed(4)}, ${_currentCenter.longitude.toStringAsFixed(4)}.',
        imageAssetPath: file.path,
      );
    } catch (e) {
      debugPrint('Background AI frame error: $e');
    } finally {
      _isAnalyzingFrame = false;
    }
  }

  Future<void> _runLiveAiDetection() async {
    if (_isAnalyzingFrame) return;
    final appState = AppStateScope.of(context);
    final ar = appState.isArabicHint;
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

    setState(() => _isAnalyzingFrame = true);
    try {
      final path = await MediaPickerHelper.pickFromCamera();
      if (path == null || !mounted) return;
      final dataUri = await MediaPickerHelper.toUploadableUrl(path);
      if (dataUri == null || !mounted) return;

      final detections = await DeploymentAiService.detectFrame(
        imageBase64: dataUri,
        imagePath: path,
        latitude: _currentCenter.latitude,
        longitude: _currentCenter.longitude,
        api: _api,
      );

      if (!mounted) return;
      if (detections.isEmpty) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(
                AppStrings.byBool(
                  ar,
                  'No hazards detected by YOLO11n model in this frame.',
                  'لم يكتشف موديل YOLO11n أي مخاطر في هذه الصورة.',
                ),
              ),
            ),
          );
        return;
      }

      final top = detections.first;
      final isPothole = top.hazardType == 'pothole';
      final hazardTypeLabel = isPothole ? 'Pothole' : 'Speed Bump';
      final detectedHazard = HazardModel(
        id: 'AI-${DateTime.now().millisecondsSinceEpoch}',
        type: hazardTypeLabel,
        severityLabel:
            top.estimatedSeverity == 'high' ? 'HIGH SEVERITY' : 'MODERATE',
        distanceText: '35 m',
        location: 'Live GPS (${_currentCenter.latitude.toStringAsFixed(4)}, '
            '${_currentCenter.longitude.toStringAsFixed(4)})',
        confidencePercent: top.confidencePercent,
        verificationSource: 'AI Model (${top.modelName})',
        resolutionStatus: 'Active · Unresolved',
        mapPosition: const Offset(0.5, 0.5),
        isHighSeverity: isPothole,
        isConfirmed: true,
        imageAssetPath: path,
        latitude: _currentCenter.latitude,
        longitude: _currentCenter.longitude,
        modelName: top.modelName,
      );

      appState.addLiveDetectedHazard(detectedHazard);
      appState.addCommunityPost(
        topic: isPothole ? 'Pothole Alert' : 'Speed Bump',
        description:
            'Live AI Detection (${top.confidencePercent}%): $hazardTypeLabel detected.',
        imageAssetPath: path,
      );
      Navigator.pushNamed(
        context,
        AppRoutes.liveDetection,
        arguments: detectedHazard,
      );
    } finally {
      if (mounted) setState(() => _isAnalyzingFrame = false);
    }
  }

  List<HazardModel> _filteredHazards(List<HazardModel> hazards) {
    return hazards.where((h) {
      return switch (_selectedFilterKey) {
        'potholes' => h.type.toLowerCase().contains('pothole'),
        'speed_bump' => h.type.toLowerCase().contains('speed'),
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
                      const Icon(
                        Icons.videocam_off_outlined,
                        color: Colors.white54,
                        size: 36,
                      ),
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
                            color: _isAnalyzingFrame
                                ? Colors.amber
                                : Colors.greenAccent,
                            size: 16,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            _isAnalyzingFrame
                                ? (ar
                                    ? 'جاري تحليل الطريق...'
                                    : 'Analyzing frame...')
                                : (ar
                                    ? 'AI يراقب الطريق...'
                                    : 'AI scanning road...'),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          flex: 6,
          child: Stack(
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
                onTap: _runLiveAiDetection,
                child: _isAnalyzingFrame
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(
                        Icons.add_a_photo_outlined,
                        size: 20,
                        color: AppColors.secondary,
                      ),
              ),
              const SizedBox(height: 10),
              _MapCircleAction(
                tooltip: AppStrings.selectDirectionRoute(ar),
                onTap: () => Navigator.pushNamed(
                  context,
                  AppRoutes.directionRoute,
                ),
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
                        AppStrings.byBool(
                          ar,
                          'YOLO11n AI Detector Active · Map Live',
                          'كاشف الذكاء الاصطناعي نشط على الخريطة',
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
                onPressed: () =>
                    Navigator.pushNamed(context, AppRoutes.reportHazard),
              ),
            ],
          ),
        ),
            ],
          ),
        ),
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
