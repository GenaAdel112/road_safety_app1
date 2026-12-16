import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:road_safety_app/constants/app_assets.dart';
import 'package:road_safety_app/theme/app_colors.dart';

/// Centralized image widget supporting bundled assets, local files,
/// `http(s)://` URLs, and `data:image/...;base64,...` URIs.
class AppAssetImage extends StatelessWidget {
  const AppAssetImage({
    super.key,
    required this.assetPath,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.borderRadius = 0,
  });

  static final Map<String, Uint8List> _decodedCache = <String, Uint8List>{};

  static Uint8List _decodeCached(String dataUri, String b64) {
    final key = dataUri.length > 64
        ? '${dataUri.length}:${dataUri.substring(0, 64)}'
        : dataUri;
    final existing = _decodedCache[key];
    if (existing != null) return existing;
    if (_decodedCache.length > 40) {
      _decodedCache.remove(_decodedCache.keys.first);
    }
    final bytes = base64Decode(b64);
    _decodedCache[key] = bytes;
    return bytes;
  }

  final String assetPath;
  final double? width;
  final double? height;
  final BoxFit fit;
  final double borderRadius;

  Widget _errorFallback() => Container(
        width: width,
        height: height,
        color: AppColors.avatarGreyBg,
        alignment: Alignment.center,
        child: const Icon(
          Icons.image_not_supported_outlined,
          color: AppColors.mutedSlate,
        ),
      );

  Widget _buildImage() {
    final path = assetPath.trim();
    if (path.startsWith('http://') || path.startsWith('https://')) {
      return Image.network(
        path,
        width: width,
        height: height,
        fit: fit,
        errorBuilder: (_, _, _) => _errorFallback(),
      );
    }

    if (path.startsWith('data:image/')) {
      final commaIdx = path.indexOf(',');
      if (commaIdx != -1) {
        try {
          final bytes = _decodeCached(path, path.substring(commaIdx + 1));
          return Image.memory(
            bytes,
            width: width,
            height: height,
            fit: fit,
            gaplessPlayback: true,
            errorBuilder: (_, _, _) => _errorFallback(),
          );
        } catch (_) {
          return _errorFallback();
        }
      }
    }

    if (!path.startsWith('assets/')) {
      final file = File(path);
      if (file.existsSync()) {
        return Image.file(
          file,
          width: width,
          height: height,
          fit: fit,
          errorBuilder: (_, _, _) => _errorFallback(),
        );
      }
    }

    return Image.asset(
      path,
      width: width,
      height: height,
      fit: fit,
      errorBuilder: (_, _, _) => _errorFallback(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final image = _buildImage();
    if (borderRadius <= 0) return image;
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: image,
    );
  }
}

/// Reusable circular profile avatar with an optional yellow edit pencil badge.
class ProfileAvatarWidget extends StatelessWidget {
  const ProfileAvatarWidget({
    super.key,
    this.avatarAssetPath,
    this.size = 106,
    this.showEditBadge = false,
    this.onTap,
  });

  final String? avatarAssetPath;
  final double size;
  final bool showEditBadge;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final path = (avatarAssetPath != null && avatarAssetPath!.trim().isNotEmpty)
        ? avatarAssetPath!
        : AppAssets.avatarPlaceholder;
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              width: size,
              height: size,
              decoration: const BoxDecoration(
                color: AppColors.avatarGreyBg,
                shape: BoxShape.circle,
              ),
              child: ClipOval(
                child: AppAssetImage(
                  assetPath: path,
                  width: size,
                  height: size,
                  fit: BoxFit.cover,
                ),
              ),
            ),
            if (showEditBadge)
              Positioned(
                right: 0,
                bottom: 2,
                child: Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.white, width: 1.5),
                  ),
                  child: const Icon(
                    Icons.edit_outlined,
                    size: 16,
                    color: AppColors.white,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
