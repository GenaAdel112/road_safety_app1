import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:road_safety_app/constants/app_assets.dart';
import 'package:road_safety_app/theme/app_colors.dart';

/// Centralized image widget supporting bundled assets, local files,
/// `http(s)://` URLs, and `data:image/...;base64,...` URIs without
/// blocking the UI thread or decoding oversized bitmaps.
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
  static const int _maxCacheEntries = 48;

  static Uint8List _decodeCached(String dataUri, String b64) {
    final len = dataUri.length;
    final head = len > 48 ? dataUri.substring(0, 48) : dataUri;
    final tail = len > 48 ? dataUri.substring(len - 32) : '';
    final key = '$len:$head:$tail:${b64.hashCode}';
    final existing = _decodedCache[key];
    if (existing != null) return existing;
    if (_decodedCache.length >= _maxCacheEntries) {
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

  int? _cachePx(BuildContext context, double? logical) {
    if (logical == null || !logical.isFinite || logical <= 0) return null;
    final dpr = MediaQuery.devicePixelRatioOf(context).clamp(1.0, 3.0);
    return (logical * dpr).round().clamp(32, 1440);
  }

  ImageProvider _resizeProvider(BuildContext context, ImageProvider provider) {
    final cw = _cachePx(context, width);
    final ch = _cachePx(context, height);
    if (cw == null && ch == null) return provider;
    // Avoid ResizeImagePolicy.exact (Image's cacheWidth+cacheHeight default),
    // which stretches non-square photos to fit circular/square frames.
    if (cw != null && ch != null && fit == BoxFit.cover) {
      final maxDim = cw > ch ? cw : ch;
      final bound = (maxDim * 2).clamp(32, 1440);
      return ResizeImage(
        provider,
        width: bound,
        height: bound,
        policy: ResizeImagePolicy.fit,
        allowUpscaling: false,
      );
    }
    return ResizeImage(
      provider,
      width: cw,
      height: ch,
      policy: ResizeImagePolicy.fit,
      allowUpscaling: false,
    );
  }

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

  Widget _buildImage(BuildContext context) {
    final path = assetPath.trim();

    if (path.startsWith('http://') || path.startsWith('https://')) {
      return Image(
        image: _resizeProvider(context, NetworkImage(path)),
        width: width,
        height: height,
        fit: fit,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => _errorFallback(),
      );
    }

    if (path.startsWith('data:image/')) {
      final commaIdx = path.indexOf(',');
      if (commaIdx != -1) {
        try {
          final bytes = _decodeCached(path, path.substring(commaIdx + 1));
          return Image(
            image: _resizeProvider(context, MemoryImage(bytes)),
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

    if (path.startsWith('assets/')) {
      return Image(
        image: _resizeProvider(context, AssetImage(path)),
        width: width,
        height: height,
        fit: fit,
        errorBuilder: (_, _, _) => _errorFallback(),
      );
    }

    // Avoid synchronous File.existsSync() inside build(); errorBuilder handles missing files.
    return Image(
      image: _resizeProvider(context, FileImage(File(path))),
      width: width,
      height: height,
      fit: fit,
      errorBuilder: (_, _, _) => Image(
        image: _resizeProvider(
          context,
          const AssetImage(AppAssets.avatarPlaceholder),
        ),
        width: width,
        height: height,
        fit: fit,
        errorBuilder: (_, _, _) => _errorFallback(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final image = _buildImage(context);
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

