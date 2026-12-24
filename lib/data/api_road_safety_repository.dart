import 'package:flutter/material.dart';
import 'package:road_safety_app/data/api_client.dart';
import 'package:road_safety_app/data/mock_data.dart';
import 'package:road_safety_app/data/road_safety_repository.dart';
import 'package:road_safety_app/models/community_post_model.dart';
import 'package:road_safety_app/models/faq_item_model.dart';
import 'package:road_safety_app/models/hazard_model.dart';
import 'package:road_safety_app/models/notification_model.dart';
import 'package:road_safety_app/models/route_place_model.dart';
import 'package:road_safety_app/models/user_model.dart';

/// Repository backed by the Node.js + MongoDB REST API.
///
/// Implements [RoadSafetyRepository] so initial app startup stays synchronous
/// with zero UI changes, and exposes async methods used by [AppState] to sync
/// live data with MongoDB on both Android and iOS.
class ApiRoadSafetyRepository implements RoadSafetyRepository {
  ApiRoadSafetyRepository({ApiClient? client})
      : client = client ?? ApiClient();

  final ApiClient client;
  Map<String, bool> lastUserSettings = const {};

  @override
  UserModel getInitialUser() => MockData.defaultUser;

  @override
  List<CommunityPostModel> getCommunityPosts() =>
      List<CommunityPostModel>.from(MockData.initialPosts);

  @override
  List<HazardModel> getHazards() =>
      List<HazardModel>.from(MockData.initialHazards);

  @override
  List<HazardModel> getDashboardRecentDetections() =>
      List<HazardModel>.from(MockData.dashboardRecentDetections);

  @override
  List<NotificationModel> getNotifications() =>
      List<NotificationModel>.from(MockData.initialNotifications);

  @override
  List<RoutePlaceModel> getRecentPlaces() =>
      List<RoutePlaceModel>.from(MockData.recentPlaces);

  @override
  List<FaqItemModel> getHelpFaqs() => List<FaqItemModel>.from(MockData.helpFaqs);

  // ---------------- Auth & User ----------------

  Future<UserModel> login({
    required String identifier,
    required String password,
  }) async {
    final res = await client.post('/api/auth/login', body: {
      'identifier': identifier.trim(),
      'password': password,
    });
    final token = res['token'] as String?;
    if (token != null && token.isNotEmpty) {
      client.setToken(token);
    }
    final userJson = res['user'] as Map<String, dynamic>;
    return _mapUser(userJson, password: password);
  }

  Future<UserModel> register({
    required String fullName,
    required String password,
    required String email,
    required String phoneNumber,
    required String dateOfBirth,
    required String city,
  }) async {
    final username = _buildUsername(fullName, email);
    final res = await client.post('/api/auth/register', body: {
      'username': username,
      'password': password,
      'email': email.trim(),
      'phoneNumber': phoneNumber.trim(),
      'fullName': fullName.trim(),
      'dateOfBirth': _parseDobIso(dateOfBirth),
      'city': city.trim(),
    });
    final token = res['token'] as String?;
    if (token != null && token.isNotEmpty) {
      client.setToken(token);
    }
    final userJson = res['user'] as Map<String, dynamic>;
    return _mapUser(userJson, password: password);
  }

  Future<List<Map<String, dynamic>>> fetchSocialAccounts(
    String provider,
  ) async {
    final res = await client.get(
      '/api/auth/social/accounts',
      query: {'provider': provider.toLowerCase()},
    );
    final list = res['accounts'] as List<dynamic>? ?? const [];
    return list.whereType<Map<String, dynamic>>().toList();
  }

  Future<UserModel> socialLogin({
    required String provider,
    String? email,
    String? fullName,
    String? providerId,
    String? idToken,
    String? accessToken,
  }) async {
    final res = await client.post('/api/auth/social', body: {
      'provider': provider.toLowerCase(),
      if (email != null && email.trim().isNotEmpty) 'email': email.trim(),
      if (fullName != null && fullName.trim().isNotEmpty)
        'fullName': fullName.trim(),
      if (providerId != null && providerId.trim().isNotEmpty)
        'providerId': providerId.trim(),
      if (idToken != null && idToken.isNotEmpty) 'idToken': idToken,
      if (accessToken != null && accessToken.isNotEmpty)
        'accessToken': accessToken,
    });
    final token = res['token'] as String?;
    if (token != null && token.isNotEmpty) {
      client.setToken(token);
    }
    final userJson = res['user'] as Map<String, dynamic>;
    return _mapUser(userJson);
  }

  Future<void> logout({String? fcmToken}) async {
    await client.post('/api/auth/logout', body: {
      if (fcmToken != null && fcmToken.isNotEmpty) 'fcmToken': fcmToken,
    });
  }

  Future<Map<String, dynamic>> fetchProfileStats() async {
    return client.get('/api/auth/me/stats');
  }

  Future<UserModel> updateProfile({
    required String fullName,
    required String password,
    required String email,
    required String phoneNumber,
    required String city,
  }) async {
    final body = <String, dynamic>{
      'fullName': fullName.trim(),
      'email': email.trim(),
      'phoneNumber': phoneNumber.trim(),
      'city': city.trim(),
    };
    if (password.trim().isNotEmpty) {
      body['password'] = password;
    }
    final res = await client.patch('/api/auth/me', body: body);
    return _mapUser(res['user'] as Map<String, dynamic>, password: password);
  }

  Future<UserModel> updateProfileImage(String? imageUrl) async {
    final res = await client.patch('/api/auth/me', body: {'profileImage': imageUrl});
    return _mapUser(res['user'] as Map<String, dynamic>);
  }

  Future<UserModel> fetchMe() async {
    final res = await client.get('/api/auth/me');
    return _mapUser(res['user'] as Map<String, dynamic>);
  }

  Future<void> deleteAccount() async {
    await client.delete('/api/auth/me');
  }

  Future<void> changePassword({
    required String oldPassword,
    required String newPassword,
  }) async {
    await client.post('/api/auth/change-password', body: {
      'oldPassword': oldPassword,
      'newPassword': newPassword,
    });
  }

  Future<({String maskedEmail, int expiresInMinutes})> requestForgotOtp(
    String identifier,
  ) async {
    final res = await client.post('/api/auth/forgot-password/request-otp', body: {
      'identifier': identifier.trim(),
    });
    return (
      maskedEmail: (res['maskedEmail'] ?? '').toString(),
      expiresInMinutes: (res['expiresInMinutes'] as num?)?.toInt() ?? 15,
    );
  }

  Future<({String resetToken, String fullName})> verifyForgotOtp({
    required String identifier,
    required String otp,
  }) async {
    final res = await client.post('/api/auth/forgot-password/verify-otp', body: {
      'identifier': identifier.trim(),
      'otp': otp.trim(),
    });
    return (
      resetToken: (res['resetToken'] ?? '').toString(),
      fullName: (res['fullName'] ?? '').toString(),
    );
  }

  Future<void> resetForgotPassword({
    required String identifier,
    required String resetToken,
    required String newPassword,
  }) async {
    await client.post('/api/auth/forgot-password/reset', body: {
      'identifier': identifier.trim(),
      'resetToken': resetToken,
      'newPassword': newPassword,
    });
  }

  Future<void> registerFcmToken(String token) async {
    await client.post('/api/auth/me/fcm-token', body: {'token': token});
  }

  Future<void> removeFcmToken(String token) async {
    await client.delete('/api/auth/me/fcm-token', query: {'token': token});
  }

  Future<void> updateSettings(Map<String, bool> settings) async {
    await client.patch('/api/auth/me/settings', body: settings);
  }

  // ---------------- Hazards & Reports ----------------

  Future<List<HazardModel>> fetchHazards() async {
    final res = await client.get('/api/hazards');
    final list = (res['hazards'] as List<dynamic>? ?? const []);
    return list
        .whereType<Map<String, dynamic>>()
        .map(_mapHazard)
        .toList();
  }

  Future<List<HazardModel>> fetchNearbyHazards({
    required double latitude,
    required double longitude,
    int radiusMeters = 1000,
  }) async {
    final res = await client.get(
      '/api/hazards/nearby',
      query: {
        'lat': '$latitude',
        'lng': '$longitude',
        'radius': '$radiusMeters',
      },
    );
    final list = (res['hazards'] as List<dynamic>? ?? const []);
    return list
        .whereType<Map<String, dynamic>>()
        .map(_mapHazard)
        .toList();
  }

  Future<List<HazardModel>> fetchFavoriteHazards() async {
    final res = await client.get('/api/hazards/favorites');
    final list = (res['hazards'] as List<dynamic>? ?? const []);
    return list
        .whereType<Map<String, dynamic>>()
        .map(_mapHazard)
        .toList();
  }

  Future<void> toggleVerifyHazard(String hazardId) async {
    await client.post('/api/hazards/$hazardId/verify', body: {
      'choice': 'confirm',
    });
  }

  Future<void> toggleFavoriteHazard(String hazardId) async {
    await client.patch('/api/hazards/$hazardId/favorite');
  }

  Future<Map<String, dynamic>> submitHazardReport({
    required String hazardType,
    required String location,
    required String description,
    double latitude = 24.0889,
    double longitude = 32.8998,
    String? evidenceImageUrl,
  }) async {
    final body = <String, dynamic>{
      'reportedHazardType': _toBackendHazardType(hazardType),
      'severityLevel': hazardType.toLowerCase().contains('pothole')
          ? 'high'
          : 'medium',
      'description': description.trim(),
      'address': location.trim(),
      'latitude': latitude,
      'longitude': longitude,
    };
    if (evidenceImageUrl != null &&
        (evidenceImageUrl.startsWith('http') ||
            evidenceImageUrl.startsWith('data:image/'))) {
      body['evidenceImageUrl'] = evidenceImageUrl;
    }
    return client.post('/api/reports', body: body);
  }

  // ---------------- Detections ----------------

  Future<String?> startDetectionSession(String deviceName) async {
    try {
      final res = await client.post('/api/detection/sessions', body: {
        'deviceName': deviceName,
      });
      final session = res['session'] as Map<String, dynamic>?;
      return session?['_id']?.toString();
    } catch (_) {
      return null;
    }
  }

  Future<Map<String, dynamic>> logDetection({
    required String sessionId,
    required double latitude,
    required double longitude,
    required String detectedHazardType,
    required double confidenceScore,
    required String estimatedSeverity,
    required String modelName,
    double? distanceFromVehicle,
    String? imageUrl,
    bool createPost = false,
    String? postContent,
    String? postLocation,
    String? hazardTag,
  }) async {
    return client.post('/api/detection/sessions/$sessionId/detections', body: {
      'latitude': latitude,
      'longitude': longitude,
      'detectedHazardType': detectedHazardType,
      'confidenceScore': confidenceScore,
      'estimatedSeverity': estimatedSeverity,
      'modelName': modelName,
      'distanceFromVehicle': ?distanceFromVehicle,
      if (createPost) 'createPost': true,
      if (postContent != null && postContent.trim().isNotEmpty)
        'postContent': postContent.trim(),
      if (postLocation != null && postLocation.trim().isNotEmpty)
        'postLocation': postLocation.trim(),
      if (hazardTag != null && hazardTag.trim().isNotEmpty)
        'hazardTag': hazardTag.trim(),
      if (imageUrl != null &&
          (imageUrl.startsWith('http') || imageUrl.startsWith('data:image/')))
        'imageUrl': imageUrl,
    });
  }

  HazardModel? tryMapHazard(dynamic raw) =>
      raw is Map<String, dynamic> ? _mapHazard(raw) : null;

  CommunityPostModel? tryMapPost(dynamic raw) =>
      raw is Map<String, dynamic> ? _mapPost(raw) : null;

  Future<void> endDetectionSession(String sessionId) async {
    try {
      await client.patch('/api/detection/sessions/$sessionId/end', body: {});
    } catch (_) {}
  }

  Future<List<HazardModel>> fetchRecentDetections() async {
    final res = await client.get('/api/detection/recent');
    final list = (res['detections'] as List<dynamic>? ?? const []);
    return list
        .whereType<Map<String, dynamic>>()
        .map(_mapDetection)
        .toList();
  }

  Future<void> deleteDetection(String detectionId) async {
    await client.delete('/api/detection/$detectionId');
  }

  // ---------------- Community Posts & Reactions ----------------

  Future<List<CommunityPostModel>> fetchPosts() async {
    final res = await client.get('/api/posts');
    final list = (res['posts'] as List<dynamic>? ?? const []);
    return list
        .whereType<Map<String, dynamic>>()
        .map(_mapPost)
        .toList();
  }

  Future<CommunityPostModel> createPost({
    required String content,
    required String topic,
    required String location,
    String? mediaUrl,
    bool isAiVerified = false,
    bool pendingApproval = false,
    String? hazardId,
    double? latitude,
    double? longitude,
  }) async {
    final tag = topic == 'Pothole Alert'
        ? 'Pothole'
        : topic == 'Speed Bump'
            ? 'Speed bump'
            : 'Others';
    final body = <String, dynamic>{
      'content': content.trim(),
      'postType': topic == 'Pothole Alert' || topic == 'Speed Bump'
          ? 'hazard_alert'
          : 'general',
      'location': location.trim(),
      'hazardTag': tag,
      'visibility': 'public',
      if (isAiVerified) 'isAiVerified': true,
      if (pendingApproval) 'pendingApproval': true,
      if (hazardId != null && hazardId.isNotEmpty) 'hazard': hazardId,
      'latitude': ?latitude,
      'longitude': ?longitude,
    };
    if (mediaUrl != null &&
        (mediaUrl.startsWith('http') || mediaUrl.startsWith('data:image/'))) {
      body['mediaUrl'] = mediaUrl;
      body['mediaType'] = 'image';
    }
    final res = await client.post('/api/posts', body: body);
    return _mapPost(res['post'] as Map<String, dynamic>);
  }

  Future<({int? reputationScore, int? authorReputationScore})> setPostReaction({
    required String postId,
    required String reactionType,
    required bool active,
  }) async {
    final Map<String, dynamic> res;
    if (active) {
      res = await client.put('/api/posts/$postId/reaction', body: {
        'reactionType': reactionType,
      });
    } else {
      res = await client.delete(
        '/api/posts/$postId/reaction',
        query: {'reactionType': reactionType},
      );
    }
    return (
      reputationScore: (res['reputationScore'] as num?)?.toInt(),
      authorReputationScore: (res['authorReputationScore'] as num?)?.toInt(),
    );
  }

  Future<void> sharePost(String postId) async {
    await client.post('/api/posts/$postId/share');
  }

  Future<CommunityPostModel> updatePost({
    required String postId,
    required String content,
    String? hazardTag,
    String? location,
    String? mediaUrl,
    bool clearImage = false,
  }) async {
    final body = <String, dynamic>{
      'content': content.trim(),
      'hazardTag': ?hazardTag,
      'location': ?location,
    };
    if (clearImage) {
      body['mediaUrl'] = null;
      body['mediaType'] = 'none';
    } else if (mediaUrl != null &&
        (mediaUrl.startsWith('http') || mediaUrl.startsWith('data:image/'))) {
      body['mediaUrl'] = mediaUrl;
      body['mediaType'] = 'image';
    }
    final res = await client.patch('/api/posts/$postId', body: body);
    return _mapPost(res['post'] as Map<String, dynamic>);
  }

  Future<void> deletePost(String postId) async {
    await client.delete('/api/posts/$postId');
  }

  // ---------------- Notifications ----------------

  Future<List<NotificationModel>> fetchNotifications() async {
    final res = await client.get('/api/notifications');
    final list = (res['notifications'] as List<dynamic>? ?? const []);
    return list
        .whereType<Map<String, dynamic>>()
        .map(_mapNotification)
        .toList();
  }

  Future<void> markNotificationRead(String notificationId) async {
    await client.patch('/api/notifications/$notificationId/read');
  }

  Future<void> markAllNotificationsRead() async {
    await client.patch('/api/notifications/read-all');
  }

  // ---------------- Routes & FAQs ----------------

  Future<List<RoutePlaceModel>> fetchRecentRoutes() async {
    final res = await client.get('/api/user-routes/mine');
    final list = (res['routes'] as List<dynamic>? ?? const []);
    return list
        .whereType<Map<String, dynamic>>()
        .map(_mapRoutePlace)
        .toList();
  }

  Future<RoutePlaceModel> saveUserRoute({
    required double originLatitude,
    required double originLongitude,
    required double destinationLatitude,
    required double destinationLongitude,
    required int routeDistanceMeters,
    required int estimatedDurationSeconds,
    required String originLabel,
    required String destinationLabel,
    required String statusNote,
    List<String> hazardIds = const [],
  }) async {
    final validHazardIds = hazardIds
        .where((id) => RegExp(r'^[a-fA-F0-9]{24}$').hasMatch(id))
        .toSet()
        .take(100)
        .toList();
    final res = await client.post('/api/user-routes', body: {
      'originLatitude': originLatitude,
      'originLongitude': originLongitude,
      'destinationLatitude': destinationLatitude,
      'destinationLongitude': destinationLongitude,
      'routeDistance': routeDistanceMeters,
      'estimatedDuration': estimatedDurationSeconds,
      'originLabel': originLabel.trim(),
      'destinationLabel': destinationLabel.trim(),
      'statusNote': statusNote.trim(),
      if (validHazardIds.isNotEmpty) 'hazards': validHazardIds,
    });
    return _mapRoutePlace(res['route'] as Map<String, dynamic>);
  }

  Future<void> deleteUserRoute(String routeId) async {
    await client.delete('/api/user-routes/$routeId');
  }

  Future<List<FaqItemModel>> fetchFaqs() async {
    final res = await client.get('/api/faqs');
    final list = (res['faqs'] as List<dynamic>? ?? const []);
    return list
        .whereType<Map<String, dynamic>>()
        .map((f) => FaqItemModel(
              question: (f['question'] ?? '').toString(),
              answer: (f['answer'] ?? '').toString(),
            ))
        .toList();
  }

  // ---------------- Mappers ----------------

  UserModel _mapUser(Map<String, dynamic> j, {String password = ''}) {
    final dobRaw = j['dateOfBirth']?.toString();
    final dobFormatted = dobRaw != null && dobRaw.length >= 10
        ? '${dobRaw.substring(8, 10)} / ${dobRaw.substring(5, 7)} / ${dobRaw.substring(0, 4)}'
        : '';
    final settingsRaw = j['settings'];
    if (settingsRaw is Map<String, dynamic>) {
      lastUserSettings = {
        for (final e in settingsRaw.entries)
          if (e.value is bool) e.key: e.value as bool,
      };
    }
    return UserModel(
      id: (j['_id'] ?? j['id'] ?? '').toString(),
      fullName: (j['fullName'] ?? 'Your Name').toString(),
      email: (j['email'] ?? '').toString(),
      phoneNumber: (j['phoneNumber'] ?? '').toString(),
      dateOfBirth: dobFormatted,
      city: (j['city'] ?? 'Aswan').toString(),
      password: password,
      avatarAssetPath: j['profileImage']?.toString(),
      score: (j['reputationScore'] as num?)?.toInt() ?? 0,
      hasPassword: j['hasPassword'] is bool ? j['hasPassword'] as bool : true,
    );
  }

  HazardModel _mapHazard(Map<String, dynamic> j) {
    final typeRaw = (j['hazardType'] ?? 'other').toString();
    final severityRaw = (j['severityLevel'] ?? 'medium').toString();
    final statusRaw = (j['hazardStatus'] ?? 'pending').toString();
    final isHigh = severityRaw == 'high' || severityRaw == 'critical';
    final conf = (j['confidencePercent'] as num?)?.toInt() ??
        (((j['verificationScore'] as num?)?.toDouble() ?? 0.85) * 100).round();
    final lat = (j['latitude'] as num?)?.toDouble() ?? 24.0889;
    final lng = (j['longitude'] as num?)?.toDouble() ?? 32.8998;
    final lastDetection = j['lastDetection'] is Map<String, dynamic>
        ? j['lastDetection'] as Map<String, dynamic>
        : null;
    final modelName = (j['modelName'] ?? lastDetection?['modelName'])?.toString();
    return HazardModel(
      id: (j['_id'] ?? j['recordCode'] ?? '').toString(),
      type: _displayHazardType(typeRaw),
      severityLabel: isHigh ? 'HIGH SEVERITY' : 'MODERATE',
      distanceText: '180 m',
      location: (j['address'] ?? 'Aswan').toString(),
      confidencePercent: conf.clamp(0, 100),
      verificationSource:
          (j['verificationSource'] ?? 'Community report').toString(),
      resolutionStatus: _displayStatus(statusRaw),
      mapPosition: _latLngToOverlay(lat, lng),
      isHighSeverity: isHigh,
      isConfirmed: statusRaw == 'active' || (j['isConfirmedByMe'] == true),
      isFavorite: j['isFavorite'] == true,
      description: (j['description'] ?? '').toString(),
      imageAssetPath: j['imageUrl']?.toString(),
      latitude: lat,
      longitude: lng,
      modelName: modelName,
      postId: j['postId']?.toString() ?? j['post']?.toString(),
    );
  }

  HazardModel _mapDetection(Map<String, dynamic> j) {
    final typeRaw = (j['detectedHazardType'] ?? 'other').toString();
    final severityRaw = (j['estimatedSeverity'] ?? 'medium').toString();
    final isHigh = severityRaw == 'high' || severityRaw == 'critical';
    final dist = (j['distanceFromVehicle'] as num?)?.round();
    final conf =
        (((j['confidenceScore'] as num?)?.toDouble() ?? 0.9) * 100).round();
    final hazard = j['hazard'] is Map<String, dynamic>
        ? j['hazard'] as Map<String, dynamic>
        : null;
    final lat = (j['latitude'] as num?)?.toDouble() ?? 24.0889;
    final lng = (j['longitude'] as num?)?.toDouble() ?? 32.8998;
    final modelName = j['modelName']?.toString();
    return HazardModel(
      id: (j['_id'] ?? '').toString(),
      type: _displayHazardType(typeRaw),
      severityLabel: isHigh ? 'HIGH SEVERITY' : 'MODERATE',
      distanceText: dist != null ? '$dist m' : '120 m',
      location: (hazard?['address'] ?? 'Aswan').toString(),
      confidencePercent: conf.clamp(0, 100),
      verificationSource: modelName != null && modelName.isNotEmpty
          ? 'AI Model ($modelName)'
          : 'CNN + motion verified',
      resolutionStatus:
          j['status'] == 'confirmed' ? 'Approved' : 'Pending',
      mapPosition: _latLngToOverlay(lat, lng),
      isHighSeverity: isHigh,
      isConfirmed: j['status'] == 'confirmed',
      imageAssetPath: j['imageUrl']?.toString(),
      latitude: lat,
      longitude: lng,
      modelName: modelName,
      postId: j['postId']?.toString() ?? j['post']?.toString(),
    );
  }

  CommunityPostModel _mapPost(Map<String, dynamic> j) {
    final author = j['user'] is Map<String, dynamic>
        ? j['user'] as Map<String, dynamic>
        : null;
    final authorId = author?['_id']?.toString() ??
        (j['user'] is String ? j['user'] as String : null);
    final authorName = (author?['fullName'] ?? 'Driver User').toString();
    final authorAvatarUrl = author?['profileImage']?.toString();
    final reactions = j['reactions'] is Map<String, dynamic>
        ? j['reactions'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final hazardMap = j['hazard'] is Map<String, dynamic>
        ? j['hazard'] as Map<String, dynamic>
        : null;
    final hazardId = hazardMap?['_id']?.toString() ??
        (j['hazard'] is String ? j['hazard'] as String : null);
    return CommunityPostModel(
      id: (j['_id'] ?? '').toString(),
      authorId: authorId,
      authorAvatarUrl: authorAvatarUrl,
      status: (j['status'] ?? 'approved').toString(),
      authorInitials: _initials(authorName),
      authorName: authorName,
      timeAgo: _relativeTime(j['createdAt']?.toString()),
      location: (j['location'] ?? 'Aswan').toString(),
      tag: (j['hazardTag'] ?? 'Others').toString(),
      description: (j['content'] ?? '').toString(),
      imageAssetPath: j['mediaUrl']?.toString(),
      likesCount: (reactions['like'] as num?)?.toInt() ?? 0,
      approvesCount: (reactions['helpful'] as num?)?.toInt() ?? 0,
      sharesCount: (j['sharesCount'] as num?)?.toInt() ?? 0,
      isLiked: j['isLiked'] == true,
      isApproved: j['isApproved'] == true,
      isAiVerified: j['isAiVerified'] == true,
      createdAt: DateTime.tryParse(j['createdAt']?.toString() ?? ''),
      hazardId: hazardId,
      hazardType: hazardMap?['hazardType'] != null
          ? _displayHazardType(hazardMap!['hazardType'].toString())
          : null,
      hazardSeverity: hazardMap?['severityLevel']?.toString(),
      hazardConfidence: (hazardMap?['confidencePercent'] as num?)?.toInt(),
      hazardStatus: hazardMap?['hazardStatus'] != null
          ? _displayStatus(hazardMap!['hazardStatus'].toString())
          : null,
      hazardModelName: hazardMap?['modelName']?.toString(),
      latitude: (j['latitude'] as num?)?.toDouble() ??
          (hazardMap?['latitude'] as num?)?.toDouble(),
      longitude: (j['longitude'] as num?)?.toDouble() ??
          (hazardMap?['longitude'] as num?)?.toDouble(),
    );
  }

  NotificationModel _mapNotification(Map<String, dynamic> j) {
    final type = (j['type'] ?? 'system').toString();
    final category = switch (type) {
      'report_approved' || 'hazard_resolved' => NotificationCategory.approved,
      'milestone' => NotificationCategory.milestone,
      _ => NotificationCategory.routeAlert,
    };
    return NotificationModel(
      id: (j['id'] ?? j['_id'] ?? '').toString(),
      title: (j['title'] ?? '').toString(),
      summary: (j['message'] ?? '').toString(),
      timeAgo: _relativeTime(j['createdAt']?.toString()),
      category: category,
      detailedBody: j['detailedBody']?.toString(),
      severityLabel: j['severityLabel']?.toString(),
      relatedHazardTitle: j['relatedHazardTitle']?.toString(),
      relatedHazardMeta: j['relatedHazardMeta']?.toString(),
      hazardId: j['hazardId']?.toString(),
      postId: j['postId']?.toString(),
      isRead: j['isRead'] == true,
    );
  }

  RoutePlaceModel _mapRoutePlace(Map<String, dynamic> j) {
    return RoutePlaceModel(
      id: (j['_id'] ?? '').toString(),
      title: (j['destinationLabel'] ?? 'Saved Route').toString(),
      subtitle: (j['originLabel'] ?? 'Aswan').toString(),
      statusNote: j['statusNote']?.toString(),
      originLatitude: (j['originLatitude'] as num?)?.toDouble(),
      originLongitude: (j['originLongitude'] as num?)?.toDouble(),
      destinationLatitude: (j['destinationLatitude'] as num?)?.toDouble(),
      destinationLongitude: (j['destinationLongitude'] as num?)?.toDouble(),
      distanceMeters: (j['routeDistance'] as num?)?.toInt(),
      durationSeconds: (j['estimatedDuration'] as num?)?.toInt(),
    );
  }

  // ---------------- Utilities ----------------

  String _toBackendHazardType(String uiType) {
    final lower = uiType.toLowerCase();
    if (lower.contains('pothole')) return 'pothole';
    if (lower.contains('speed')) return 'speed_bump';
    if (lower.contains('crack')) return 'crack';
    if (lower.contains('debris')) return 'debris';
    if (lower.contains('flood')) return 'flooding';
    if (lower.contains('accident')) return 'accident';
    return 'other';
  }

  String _displayHazardType(String raw) {
    switch (raw) {
      case 'pothole':
        return 'Pothole';
      case 'speed_bump':
        return 'Speed Bump';
      case 'crack':
        return 'Crack';
      case 'debris':
        return 'Debris';
      case 'flooding':
        return 'Flooding';
      case 'accident':
        return 'Accident';
      default:
        return 'Hazard';
    }
  }

  String _displayStatus(String raw) {
    switch (raw) {
      case 'active':
        return 'Active · Unresolved';
      case 'resolved':
        return 'Resolved';
      case 'rejected':
        return 'Rejected';
      default:
        return 'Pending review';
    }
  }

  Offset _latLngToOverlay(double lat, double lng) {
    // Projects Aswan coordinates softly into the static map overlay viewport [0.25..0.75]
    final dx = ((lng - 32.88) / 0.04).clamp(0.22, 0.78);
    final dy = (1.0 - (lat - 24.07) / 0.04).clamp(0.22, 0.78);
    return Offset(dx, dy);
  }

  String _buildUsername(String fullName, String email) {
    final base = (email.contains('@') ? email.split('@').first : fullName)
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9_.]'), '');
    if (base.length >= 3) return base.substring(0, base.length.clamp(3, 28));
    return 'rs_${DateTime.now().millisecondsSinceEpoch % 100000}';
  }

  String _parseDobIso(String dob) {
    final digits = RegExp(r'\d+').allMatches(dob).map((m) => m.group(0)!).toList();
    if (digits.length == 3 && digits[2].length == 4) {
      return '${digits[2]}-${digits[1].padLeft(2, '0')}-${digits[0].padLeft(2, '0')}';
    }
    return '2000-01-01';
  }

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'RS';
    if (parts.length == 1) {
      return parts.first
          .substring(0, parts.first.length >= 2 ? 2 : 1)
          .toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  String _relativeTime(String? iso) {
    if (iso == null) return 'Just now';
    final dt = DateTime.tryParse(iso);
    if (dt == null) return 'Just now';
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
    if (diff.inHours < 24) return '${diff.inHours} hr ago';
    return '${diff.inDays} day ago';
  }
}

