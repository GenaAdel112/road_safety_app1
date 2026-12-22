import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:road_safety_app/services/google_maps_service.dart';
import 'package:road_safety_app/theme/app_colors.dart';

/// Shared live camera preview widget used by both Map AI Camera and
/// Dashboard Vision Scanner. Handles portrait/landscape aspect ratios
/// properly on Android CameraX and shows clear error + retry UI.
class CameraPreviewSurface extends StatelessWidget {
  const CameraPreviewSurface({
    super.key,
    required this.controller,
    required this.isInitializing,
    required this.isArabic,
    required this.onRetry,
    this.errorMessage,
    this.permissionDenied = false,
  });

  final CameraController? controller;
  final bool isInitializing;
  final bool isArabic;
  final VoidCallback onRetry;
  final String? errorMessage;
  final bool permissionDenied;

  @override
  Widget build(BuildContext context) {
    final active = controller;
    if (active != null && active.value.isInitialized) {
      return LayoutBuilder(
        builder: (context, constraints) {
          final size = constraints.biggest;
          if (!size.isFinite || size.width <= 0 || size.height <= 0) {
            return const SizedBox.shrink();
          }
          final rawAspect = active.value.aspectRatio;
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
              child: CameraPreview(active),
            ),
          );
        },
      );
    }

    return Container(
      color: Colors.black,
      padding: const EdgeInsets.all(16),
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isInitializing)
            const CircularProgressIndicator(color: AppColors.primary)
          else
            const Icon(
              Icons.videocam_off_outlined,
              color: Colors.white70,
              size: 38,
            ),
          const SizedBox(height: 10),
          Text(
            isInitializing
                ? (isArabic ? 'جاري تشغيل الكاميرا...' : 'Starting camera...')
                : (errorMessage ??
                    (isArabic
                        ? 'تعذر تشغيل الكاميرا'
                        : 'Unable to start camera')),
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white70),
          ),
          if (!isInitializing) ...[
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
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh, size: 16),
                  label: Text(isArabic ? 'إعادة المحاولة' : 'Retry'),
                ),
                if (permissionDenied)
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white54),
                    ),
                    onPressed: GoogleMapsService.openAppSettings,
                    icon: const Icon(Icons.settings, size: 16),
                    label: Text(isArabic ? 'الإعدادات' : 'Open Settings'),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
