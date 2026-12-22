import 'package:road_safety_app/l10n/app_strings.dart';

/// Represents a community road-hazard update card in the feed.
class CommunityPostModel {
  const CommunityPostModel({
    required this.id,
    required this.authorInitials,
    required this.authorName,
    required this.timeAgo,
    required this.location,
    required this.tag,
    required this.description,
    required this.likesCount,
    required this.approvesCount,
    required this.sharesCount,
    this.authorId,
    this.authorAvatarUrl,
    this.status = 'approved',
    this.authorNameAr,
    this.timeAgoAr,
    this.locationAr,
    this.tagAr,
    this.descriptionAr,
    this.imageAssetPath,
    this.isLiked = false,
    this.isApproved = false,
    this.isAiVerified = false,
    this.createdAt,
    this.hazardId,
    this.hazardType,
    this.hazardSeverity,
    this.hazardConfidence,
    this.hazardStatus,
    this.hazardModelName,
    this.latitude,
    this.longitude,
  });

  final String id;
  final String authorInitials;
  final String authorName;
  final String timeAgo;
  final String location;
  final String tag;
  final String description;
  final String? authorId;
  final String? authorAvatarUrl;
  final String status;
  final String? authorNameAr;
  final String? timeAgoAr;
  final String? locationAr;
  final String? tagAr;
  final String? descriptionAr;
  final String? imageAssetPath;
  final int likesCount;
  final int approvesCount;
  final int sharesCount;
  final bool isLiked;
  final bool isApproved;
  final bool isAiVerified;
  final DateTime? createdAt;
  final String? hazardId;
  final String? hazardType;
  final String? hazardSeverity;
  final int? hazardConfidence;
  final String? hazardStatus;
  final String? hazardModelName;
  final double? latitude;
  final double? longitude;

  String localizedAuthorName(bool ar) =>
      ar ? (authorNameAr ?? authorName) : authorName;

  String localizedTimeAgo(bool ar) {
    if (createdAt != null) {
      final diff = DateTime.now().difference(createdAt!);
      if (diff.inSeconds < 60) return ar ? 'الآن' : 'Just now';
      if (diff.inMinutes < 60) {
        return ar ? 'منذ ${diff.inMinutes} د' : '${diff.inMinutes} min ago';
      }
      if (diff.inHours < 24) {
        return ar ? 'منذ ${diff.inHours} س' : '${diff.inHours} hr ago';
      }
      return ar ? 'منذ ${diff.inDays} ي' : '${diff.inDays} day ago';
    }
    return ar ? (timeAgoAr ?? AppStrings.timeAgoLabel(ar, timeAgo)) : timeAgo;
  }

  String localizedLocation(bool ar) =>
      ar ? (locationAr ?? AppStrings.locationLabel(ar, location)) : location;

  String localizedTag(bool ar) =>
      ar ? (tagAr ?? AppStrings.hazardType(ar, tag)) : tag;

  String localizedDescription(bool ar) =>
      ar ? (descriptionAr ?? description) : description;

  CommunityPostModel copyWith({
    String? authorId,
    String? authorAvatarUrl,
    String? status,
    String? location,
    String? tag,
    String? description,
    String? imageAssetPath,
    bool clearImage = false,
    int? likesCount,
    int? approvesCount,
    int? sharesCount,
    bool? isLiked,
    bool? isApproved,
  }) {
    return CommunityPostModel(
      id: id,
      authorId: authorId ?? this.authorId,
      authorAvatarUrl: authorAvatarUrl ?? this.authorAvatarUrl,
      status: status ?? this.status,
      authorInitials: authorInitials,
      authorName: authorName,
      timeAgo: timeAgo,
      location: location ?? this.location,
      tag: tag ?? this.tag,
      description: description ?? this.description,
      authorNameAr: authorNameAr,
      timeAgoAr: timeAgoAr,
      locationAr: locationAr,
      tagAr: tagAr,
      descriptionAr: descriptionAr,
      imageAssetPath:
          clearImage ? null : (imageAssetPath ?? this.imageAssetPath),
      likesCount: likesCount ?? this.likesCount,
      approvesCount: approvesCount ?? this.approvesCount,
      sharesCount: sharesCount ?? this.sharesCount,
      isLiked: isLiked ?? this.isLiked,
      isApproved: isApproved ?? this.isApproved,
      isAiVerified: isAiVerified,
      createdAt: createdAt,
      hazardId: hazardId,
      hazardType: hazardType,
      hazardSeverity: hazardSeverity,
      hazardConfidence: hazardConfidence,
      hazardStatus: hazardStatus,
      hazardModelName: hazardModelName,
      latitude: latitude,
      longitude: longitude,
    );
  }
}
