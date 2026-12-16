import 'dart:async';

import 'package:flutter/material.dart';
import 'package:road_safety_app/data/api_client.dart';
import 'package:road_safety_app/data/api_road_safety_repository.dart';
import 'package:road_safety_app/data/road_safety_repository.dart';
import 'package:road_safety_app/models/community_post_model.dart';
import 'package:road_safety_app/models/faq_item_model.dart';
import 'package:road_safety_app/models/hazard_model.dart';
import 'package:road_safety_app/models/notification_model.dart';
import 'package:road_safety_app/models/route_place_model.dart';
import 'package:road_safety_app/models/user_model.dart';
import 'package:road_safety_app/services/fcm_service.dart';
import 'package:road_safety_app/utils/media_picker_helper.dart';

class AppState extends ChangeNotifier {
  AppState({RoadSafetyRepository? repository})
      : _repository = repository ?? ApiRoadSafetyRepository() {
    _user = _repository.getInitialUser();
    _posts = _repository.getCommunityPosts();
    _hazards = _repository.getHazards();
    _recentDetections = _repository.getDashboardRecentDetections();
    _notifications = _repository.getNotifications();
    _recentPlaces = _repository.getRecentPlaces();
    _helpFaqs = _repository.getHelpFaqs();
    _loadPublicFaqs();
  }

  final RoadSafetyRepository _repository;
  ApiRoadSafetyRepository? get _api =>
      _repository is ApiRoadSafetyRepository ? _repository : null;
  ApiRoadSafetyRepository? get apiRepository => _api;

  late UserModel _user;
  late List<CommunityPostModel> _posts;
  late List<HazardModel> _hazards;
  late List<HazardModel> _recentDetections;
  late List<NotificationModel> _notifications;
  late List<RoutePlaceModel> _recentPlaces;
  late List<FaqItemModel> _helpFaqs;

  bool _isDarkMode = false;
  bool _isArabicHint = false;
  int _currentTabIndex = 0;
  bool _isSyncing = false;
  String? _lastSyncError;

  // Settings toggles matching Settings screen
  bool nearbyHazardAlerts = true;
  bool visionDetection = true;
  bool motionVerification = true;
  bool lowDataMode = false;
  bool anonymizeHazardReports = true;
  bool showVerifiedBadge = true;
  bool locationHistory = true;

  // Last submitted record info for Post Submitted screen
  String lastSubmittedRecordId = '#RS-4821';
  String lastSubmittedType = 'Pothole';
  String lastSubmittedLocation = 'Abbas Fareed St, Aswan';

  UserModel get user => _user;
  bool get isSyncing => _isSyncing;
  String? get lastSyncError => _lastSyncError;
  bool get isAuthenticated => _api?.client.hasToken ?? false;
  List<CommunityPostModel> get posts => List.unmodifiable(_posts);
  List<CommunityPostModel> get favoritePosts =>
      _posts.where((p) => p.isLiked).toList(growable: false);
  List<HazardModel> get hazards => List.unmodifiable(_hazards);
  List<HazardModel> get favoriteHazards =>
      _hazards.where((h) => h.isFavorite).toList(growable: false);
  List<HazardModel> get recentDetections =>
      List.unmodifiable(_recentDetections);
  List<NotificationModel> get notifications =>
      List.unmodifiable(_notifications);
  List<RoutePlaceModel> get recentPlaces => List.unmodifiable(_recentPlaces);
  List<FaqItemModel> get helpFaqs => List.unmodifiable(_helpFaqs);

  bool get isDarkMode => _isDarkMode;
  bool get isArabicHint => _isArabicHint;
  int get currentTabIndex => _currentTabIndex;
  int get unreadNotificationsCount =>
      _notifications.where((n) => !n.isRead).length;

  void setTabIndex(int index) {
    if (_currentTabIndex == index) return;
    _currentTabIndex = index;
    notifyListeners();
  }

  void toggleThemeMode() {
    _isDarkMode = !_isDarkMode;
    notifyListeners();
  }

  void toggleLanguageHint() {
    _isArabicHint = !_isArabicHint;
    notifyListeners();
  }

  Future<void> loginAsync({
    required String identifier,
    required String password,
  }) async {
    final api = _api;
    if (api == null) {
      login(identifier: identifier, password: password);
      return;
    }
    _user = await api.login(identifier: identifier.trim(), password: password);
    _prepareLiveAuthenticatedSession(api);
    await _hydrateAuthenticatedData();
  }

  Future<void> signUpAsync({
    required String fullName,
    required String password,
    required String email,
    required String phoneNumber,
    required String dateOfBirth,
    required String city,
  }) async {
    final api = _api;
    if (api == null) {
      signUp(
        fullName: fullName,
        password: password,
        email: email,
        phoneNumber: phoneNumber,
        dateOfBirth: dateOfBirth,
        city: city,
      );
      return;
    }
    _user = await api.register(
      fullName: fullName,
      password: password,
      email: email,
      phoneNumber: phoneNumber,
      dateOfBirth: dateOfBirth,
      city: city,
    );
    _prepareLiveAuthenticatedSession(api);
    await _hydrateAuthenticatedData();
  }

  Future<List<Map<String, dynamic>>> fetchSocialAccounts(
    String provider,
  ) async {
    final api = _api;
    if (api == null) return const [];
    return api.fetchSocialAccounts(provider);
  }

  Future<void> socialLoginAsync({
    required String provider,
    required String email,
    required String fullName,
    String? providerId,
  }) async {
    final api = _api;
    if (api == null) {
      throw const ApiException(503, 'API repository is not configured');
    }
    _user = await api.socialLogin(
      provider: provider,
      email: email,
      fullName: fullName,
      providerId: providerId,
    );
    _prepareLiveAuthenticatedSession(api);
    await _hydrateAuthenticatedData();
  }

  void _prepareLiveAuthenticatedSession(ApiRoadSafetyRepository api) {
    // Strip all starter MockData so only real MongoDB records appear.
    _posts = [];
    _hazards = [];
    _recentDetections = [];
    _notifications = [];
    _recentPlaces = [];
    _applyServerSettings(api.lastUserSettings);
    _currentTabIndex = 0;
    _isSyncing = true;
    _lastSyncError = null;
    notifyListeners();
  }

  void _applyServerSettings(Map<String, bool> s) {
    if (s.isEmpty) return;
    if (s.containsKey('nearbyHazardAlerts')) {
      nearbyHazardAlerts = s['nearbyHazardAlerts']!;
    }
    if (s.containsKey('visionDetection')) {
      visionDetection = s['visionDetection']!;
    }
    if (s.containsKey('motionVerification')) {
      motionVerification = s['motionVerification']!;
    }
    if (s.containsKey('lowDataMode')) lowDataMode = s['lowDataMode']!;
    if (s.containsKey('anonymizeHazardReports')) {
      anonymizeHazardReports = s['anonymizeHazardReports']!;
    }
    if (s.containsKey('showVerifiedBadge')) {
      showVerifiedBadge = s['showVerifiedBadge']!;
    }
    if (s.containsKey('locationHistory')) {
      locationHistory = s['locationHistory']!;
    }
  }

  void login({required String identifier, required String password}) {
    final trimmed = identifier.trim();
    if (trimmed.isNotEmpty) {
      _user = _user.copyWith(
        email: trimmed.contains('@') ? trimmed : _user.email,
        phoneNumber: trimmed.contains('@') ? _user.phoneNumber : trimmed,
        password: password,
      );
    }
    _currentTabIndex = 0;
    notifyListeners();
    _syncLogin(identifier: trimmed, password: password);
  }

  void signUp({
    required String fullName,
    required String password,
    required String email,
    required String phoneNumber,
    required String dateOfBirth,
    required String city,
  }) {
    _user = _user.copyWith(
      fullName: fullName.trim().isEmpty ? 'Your Name' : fullName.trim(),
      password: password,
      email: email.trim(),
      phoneNumber: phoneNumber.trim(),
      dateOfBirth: dateOfBirth.trim(),
      city: city.trim(),
    );
    _currentTabIndex = 0;
    notifyListeners();
    _syncSignUp(
      fullName: fullName,
      password: password,
      email: email,
      phoneNumber: phoneNumber,
      dateOfBirth: dateOfBirth,
      city: city,
    );
  }

  Future<bool> updateProfileAsync({
    required String fullName,
    required String password,
    required String email,
    required String phoneNumber,
    required String city,
  }) async {
    final previous = _user;
    _user = _user.copyWith(
      fullName: fullName.trim(),
      password: password,
      email: email.trim(),
      phoneNumber: phoneNumber.trim(),
      city: city.trim(),
    );
    notifyListeners();
    final api = _api;
    if (api == null || !api.client.hasToken) return true;
    try {
      _user = await api.updateProfile(
        fullName: fullName,
        password: password,
        email: email,
        phoneNumber: phoneNumber,
        city: city,
      );
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('updateProfileAsync failed: $e');
      _user = previous;
      notifyListeners();
      return false;
    }
  }

  void updateProfile({
    required String fullName,
    required String password,
    required String email,
    required String phoneNumber,
    required String city,
  }) {
    unawaited(
      updateProfileAsync(
        fullName: fullName,
        password: password,
        email: email,
        phoneNumber: phoneNumber,
        city: city,
      ),
    );
  }

  Future<bool> updateProfilePhotoAsync(String? assetPath) async {
    final previous = _user;
    if (assetPath == null) {
      _user = _user.copyWith(clearAvatar: true);
    } else {
      _user = _user.copyWith(avatarAssetPath: assetPath);
    }
    notifyListeners();
    final api = _api;
    if (api == null || !api.client.hasToken) return true;
    try {
      final uploadable = assetPath == null
          ? null
          : await MediaPickerHelper.toUploadableUrl(assetPath);
      if (assetPath != null && uploadable == null) return false;
      _user = await api.updateProfileImage(uploadable);
      // Update avatar on current user's posts already loaded in feed
      _posts = _posts
          .map((p) => p.authorId == _user.id
              ? p.copyWith(authorAvatarUrl: _user.avatarAssetPath)
              : p)
          .toList();
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('updateProfilePhotoAsync failed: $e');
      _user = previous;
      notifyListeners();
      return false;
    }
  }

  void updateProfilePhoto(String? assetPath) {
    unawaited(updateProfilePhotoAsync(assetPath));
  }

  Future<bool> deleteAccountAsync() async {
    final api = _api;
    if (api != null && api.client.hasToken) {
      try {
        await api.deleteAccount();
      } catch (e) {
        debugPrint('deleteAccountAsync failed: $e');
        return false;
      }
    }
    resetForLogout();
    return true;
  }

  Future<void> changePasswordAsync({
    required String oldPassword,
    required String newPassword,
  }) async {
    final api = _api;
    if (api == null || !api.client.hasToken) {
      _user = _user.copyWith(password: newPassword);
      notifyListeners();
      return;
    }
    await api.changePassword(
      oldPassword: oldPassword,
      newPassword: newPassword,
    );
    _user = _user.copyWith(password: newPassword);
    notifyListeners();
  }

  Future<String> verifyForgotPhoneAsync(String phoneNumber) async {
    final api = _api;
    if (api == null) return _user.fullName;
    return api.verifyForgotPhone(phoneNumber);
  }

  Future<void> resetForgotPasswordAsync({
    required String phoneNumber,
    required String newPassword,
  }) async {
    final api = _api;
    if (api == null) return;
    await api.resetForgotPassword(
      phoneNumber: phoneNumber,
      newPassword: newPassword,
    );
  }

  void toggleLikePost(String postId) {
    unawaited(toggleLikePostAsync(postId));
  }

  Future<bool> toggleLikePostAsync(String postId) async {
    final prevPosts = _posts;
    bool nextLiked = false;
    _posts = _posts.map((post) {
      if (post.id != postId) return post;
      nextLiked = !post.isLiked;
      return post.copyWith(
        isLiked: nextLiked,
        likesCount: (post.likesCount + (nextLiked ? 1 : -1)).clamp(0, 999999),
      );
    }).toList();
    notifyListeners();
    final api = _api;
    if (api == null || !api.client.hasToken || !_isMongoId(postId)) {
      return true;
    }
    try {
      await api.setPostReaction(
        postId: postId,
        reactionType: 'like',
        active: nextLiked,
      );
      await refreshDashboardStats().catchError((_) {});
      return true;
    } catch (e) {
      debugPrint('toggleLikePostAsync error: $e');
      _posts = prevPosts;
      notifyListeners();
      return false;
    }
  }

  void toggleApprovePost(String postId) {
    unawaited(toggleApprovePostAsync(postId));
  }

  Future<bool> toggleApprovePostAsync(String postId) async {
    final target = _posts.where((p) => p.id == postId).firstOrNull;
    if (target == null) return false;
    // User A cannot react a score to User A's own post
    if (isAuthenticated &&
        target.authorId != null &&
        target.authorId == _user.id) {
      return false;
    }

    final prevPosts = _posts;
    bool nextApproved = false;
    _posts = _posts.map((post) {
      if (post.id != postId) return post;
      nextApproved = !post.isApproved;
      return post.copyWith(
        isApproved: nextApproved,
        approvesCount:
            (post.approvesCount + (nextApproved ? 1 : -1)).clamp(0, 999999),
      );
    }).toList();
    notifyListeners();
    final api = _api;
    if (api == null || !api.client.hasToken || !_isMongoId(postId)) {
      return true;
    }
    try {
      final res = await api.setPostReaction(
        postId: postId,
        reactionType: 'helpful',
        active: nextApproved,
      );
      if (res.reputationScore != null) {
        _user = _user.copyWith(score: res.reputationScore);
        notifyListeners();
      }
      await refreshDashboardStats().catchError((_) {});
      return true;
    } catch (e) {
      debugPrint('toggleApprovePostAsync error: $e');
      _posts = prevPosts;
      notifyListeners();
      return false;
    }
  }

  void incrementSharePost(String postId) {
    _posts = _posts.map((post) {
      if (post.id != postId) return post;
      return post.copyWith(sharesCount: post.sharesCount + 1);
    }).toList();
    notifyListeners();
    _runSilently(() async {
      final api = _api;
      if (api == null || !api.client.hasToken || !_isMongoId(postId)) return;
      await api.sharePost(postId);
    });
  }

  void editCommunityPost({
    required String postId,
    required String newDescription,
    String? newTag,
    String? newLocation,
    String? newImagePath,
    bool clearImage = false,
  }) {
    unawaited(
      editCommunityPostAsync(
        postId: postId,
        newDescription: newDescription,
        newTag: newTag,
        newLocation: newLocation,
        newImagePath: newImagePath,
        clearImage: clearImage,
      ),
    );
  }

  Future<bool> editCommunityPostAsync({
    required String postId,
    required String newDescription,
    String? newTag,
    String? newLocation,
    String? newImagePath,
    bool clearImage = false,
  }) async {
    final prevPosts = _posts;
    _posts = _posts.map((post) {
      if (post.id != postId) return post;
      return post.copyWith(
        tag: newTag ?? post.tag,
        location: newLocation?.trim().isNotEmpty == true
            ? newLocation!.trim()
            : post.location,
        description: newDescription.trim(),
        imageAssetPath: newImagePath,
        clearImage: clearImage,
      );
    }).toList();
    notifyListeners();
    final api = _api;
    if (api == null || !api.client.hasToken || !_isMongoId(postId)) {
      return true;
    }
    try {
      final uploadable = clearImage || newImagePath == null
          ? null
          : await MediaPickerHelper.toUploadableUrl(newImagePath);
      final updated = await api.updatePost(
        postId: postId,
        content: newDescription,
        hazardTag: newTag,
        location: newLocation,
        mediaUrl: uploadable,
        clearImage: clearImage,
      );
      _posts = _posts.map((p) => p.id == postId ? updated : p).toList();
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('editCommunityPostAsync failed: $e');
      _posts = prevPosts;
      notifyListeners();
      return false;
    }
  }

  void deleteCommunityPost(String postId) {
    unawaited(deleteCommunityPostAsync(postId));
  }

  Future<bool> deleteCommunityPostAsync(String postId) async {
    final prevPosts = _posts;
    final prevUser = _user;
    _posts = _posts.where((p) => p.id != postId).toList();
    _user = _user.copyWith(
      postsCount: (_user.postsCount - 1).clamp(0, 999999),
    );
    notifyListeners();
    final api = _api;
    if (api == null || !api.client.hasToken || !_isMongoId(postId)) {
      return true;
    }
    try {
      await api.deletePost(postId);
      await refreshDashboardStats().catchError((_) {});
      return true;
    } catch (e) {
      debugPrint('deleteCommunityPostAsync failed: $e');
      _posts = prevPosts;
      _user = prevUser;
      notifyListeners();
      return false;
    }
  }

  void addCommunityPost({
    required String topic,
    required String description,
    String? imageAssetPath,
    String? locationOverride,
    bool isAiVerified = false,
  }) {
    unawaited(
      addCommunityPostAsync(
        topic: topic,
        description: description,
        imageAssetPath: imageAssetPath,
        locationOverride: locationOverride,
        isAiVerified: isAiVerified,
      ),
    );
  }

  Future<bool> addCommunityPostAsync({
    required String topic,
    required String description,
    String? imageAssetPath,
    String? locationOverride,
    bool isAiVerified = false,
  }) async {
    final normalizedTag = topic == 'Pothole Alert'
        ? 'Pothole'
        : topic == 'Speed Bump'
            ? 'Speed bump'
            : 'Others';
    final initials = _computeInitials(_user.fullName);
    final isDefaultName = _user.fullName == 'Your Name';
    final cityName = (locationOverride != null &&
            locationOverride.trim().isNotEmpty)
        ? locationOverride.trim()
        : (_user.city.isEmpty ? 'Aswan' : _user.city);
    final now = DateTime.now();
    final newPost = CommunityPostModel(
      id: 'post_${now.millisecondsSinceEpoch}',
      authorId: _user.id,
      authorAvatarUrl: _user.avatarAssetPath,
      authorInitials: initials,
      authorName: isDefaultName ? 'Driver User' : _user.fullName,
      authorNameAr: isDefaultName ? 'سائق سلامة الطريق' : _user.fullName,
      timeAgo: 'Just now',
      timeAgoAr: 'الآن',
      location: cityName,
      tag: normalizedTag,
      description: description.trim(),
      imageAssetPath: imageAssetPath,
      likesCount: 0,
      approvesCount: 0,
      sharesCount: 0,
      isAiVerified: isAiVerified,
      createdAt: now,
    );
    _posts = [newPost, ..._posts];
    _user = _user.copyWith(postsCount: _user.postsCount + 1);
    lastSubmittedRecordId = '#RS-${4821 + _posts.length}';
    lastSubmittedType = normalizedTag;
    lastSubmittedLocation = cityName;
    notifyListeners();

    final api = _api;
    if (api == null || !api.client.hasToken) return true;
    try {
      final uploadable = await MediaPickerHelper.toUploadableUrl(imageAssetPath);
      final created = await api.createPost(
        content: description,
        topic: topic,
        location: cityName,
        mediaUrl: uploadable,
        isAiVerified: isAiVerified,
      );
      _posts = [created, ..._posts.where((p) => p.id != newPost.id)];
      notifyListeners();
      await refreshDashboardStats().catchError((_) {});
      return true;
    } catch (e) {
      debugPrint('addCommunityPostAsync failed: $e');
      _posts = _posts.where((p) => p.id != newPost.id).toList();
      _user = _user.copyWith(
        postsCount: (_user.postsCount - 1).clamp(0, 999999),
      );
      notifyListeners();
      return false;
    }
  }

  void submitHazardReport({
    required String hazardType,
    required String location,
    required String description,
    String? imageAssetPath,
    double latitude = 24.0889,
    double longitude = 32.8998,
  }) {
    unawaited(
      submitHazardReportAsync(
        hazardType: hazardType,
        location: location,
        description: description,
        imageAssetPath: imageAssetPath,
        latitude: latitude,
        longitude: longitude,
      ),
    );
  }

  Future<bool> submitHazardReportAsync({
    required String hazardType,
    required String location,
    required String description,
    String? imageAssetPath,
    double latitude = 24.0889,
    double longitude = 32.8998,
  }) async {
    final nextNumber = 4821 + _hazards.length;
    final newHazard = HazardModel(
      id: 'RS-$nextNumber',
      type: hazardType,
      severityLabel: hazardType == 'Pothole' ? 'HIGH SEVERITY' : 'MODERATE',
      distanceText: '95 m',
      distanceTextAr: '95 م',
      location: location.trim(),
      confidencePercent: 92,
      verificationSource: 'Community report',
      verificationSourceAr: 'بلاغ مجتمعي',
      resolutionStatus: 'Active · Unresolved',
      resolutionStatusAr: 'نشط · غير محلول',
      mapPosition: const Offset(0.42, 0.34),
      isHighSeverity: hazardType == 'Pothole',
      isConfirmed: true,
      description: description.trim(),
      imageAssetPath: imageAssetPath,
      latitude: latitude,
      longitude: longitude,
    );
    _hazards = [newHazard, ..._hazards];
    _recentDetections = [newHazard, ..._recentDetections];
    lastSubmittedRecordId = '#RS-$nextNumber';
    lastSubmittedType = hazardType;
    lastSubmittedLocation = location.trim();
    notifyListeners();

    final api = _api;
    if (api == null || !api.client.hasToken) return true;
    try {
      final uploadable = await MediaPickerHelper.toUploadableUrl(imageAssetPath);
      await api.submitHazardReport(
        hazardType: hazardType,
        location: location,
        description: description,
        latitude: latitude,
        longitude: longitude,
        evidenceImageUrl: uploadable,
      );
      await refreshHazards();
      return true;
    } catch (e) {
      debugPrint('submitHazardReportAsync failed: $e');
      return false;
    }
  }

  void addLiveDetectedHazard(HazardModel hazard) {
    _hazards = [hazard, ..._hazards];
    _recentDetections = [hazard, ..._recentDetections];
    notifyListeners();
  }

  void toggleFavoriteHazard(String hazardId) {
    _hazards = _hazards.map((hazard) {
      if (hazard.id != hazardId) return hazard;
      return hazard.copyWith(isFavorite: !hazard.isFavorite);
    }).toList();
    notifyListeners();
    _runSilently(() async {
      final api = _api;
      if (api == null || !api.client.hasToken || !_isMongoId(hazardId)) return;
      await api.toggleFavoriteHazard(hazardId);
    });
  }

  Future<void> saveRouteToHistoryAsync({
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
    if (!locationHistory) return;
    final api = _api;
    if (api == null || !api.client.hasToken) return;
    try {
      final saved = await api.saveUserRoute(
        originLatitude: originLatitude,
        originLongitude: originLongitude,
        destinationLatitude: destinationLatitude,
        destinationLongitude: destinationLongitude,
        routeDistanceMeters: routeDistanceMeters,
        estimatedDurationSeconds: estimatedDurationSeconds,
        originLabel: originLabel,
        destinationLabel: destinationLabel,
        statusNote: statusNote,
        hazardIds: hazardIds,
      );
      _recentPlaces = [
        saved,
        ..._recentPlaces.where((r) => r.id != saved.id),
      ];
      notifyListeners();
    } catch (e) {
      debugPrint('saveRouteToHistoryAsync skipped: $e');
    }
  }

  Future<void> deleteRouteFromHistoryAsync(String routeId) async {
    final prev = _recentPlaces;
    _recentPlaces = _recentPlaces.where((r) => r.id != routeId).toList();
    notifyListeners();
    final api = _api;
    if (api == null || !api.client.hasToken || !_isMongoId(routeId)) return;
    try {
      await api.deleteUserRoute(routeId);
    } catch (e) {
      debugPrint('deleteRouteFromHistoryAsync failed: $e');
      _recentPlaces = prev;
      notifyListeners();
    }
  }

  void toggleConfirmHazard(String hazardId) {
    _hazards = _hazards.map((hazard) {
      if (hazard.id != hazardId) return hazard;
      return hazard.copyWith(isConfirmed: !hazard.isConfirmed);
    }).toList();
    notifyListeners();
    _runSilently(() async {
      final api = _api;
      if (api == null || !api.client.hasToken || !_isMongoId(hazardId)) return;
      await api.toggleVerifyHazard(hazardId);
    });
  }

  void markNotificationRead(String notificationId) {
    _notifications = _notifications.map((n) {
      if (n.id != notificationId) return n;
      return n.copyWith(isRead: true);
    }).toList();
    notifyListeners();
    _runSilently(() async {
      final api = _api;
      if (api == null || !api.client.hasToken || !_isMongoId(notificationId)) {
        return;
      }
      await api.markNotificationRead(notificationId);
    });
  }

  void toggleSetting(String key, bool value) {
    switch (key) {
      case 'nearbyHazardAlerts':
        nearbyHazardAlerts = value;
      case 'visionDetection':
        visionDetection = value;
      case 'motionVerification':
        motionVerification = value;
      case 'lowDataMode':
        lowDataMode = value;
      case 'anonymizeHazardReports':
        anonymizeHazardReports = value;
      case 'showVerifiedBadge':
        showVerifiedBadge = value;
      case 'locationHistory':
        locationHistory = value;
    }
    notifyListeners();
    _runSilently(() async {
      final api = _api;
      if (api == null || !api.client.hasToken) return;
      await api.updateSettings({key: value});
    });
  }

  void resetForLogout() {
    unawaited(FcmService.unregister(_api));
    _api?.client.clearToken();
    _user = _repository.getInitialUser();
    _posts = _repository.getCommunityPosts();
    _hazards = _repository.getHazards();
    _recentDetections = _repository.getDashboardRecentDetections();
    _notifications = [];
    _recentPlaces = _repository.getRecentPlaces();
    _isSyncing = false;
    _lastSyncError = null;
    _currentTabIndex = 0;
    notifyListeners();
  }

  Future<void> refreshCommunityFeed() async {
    final api = _api;
    if (api == null || !api.client.hasToken) return;
    try {
      _posts = await api.fetchPosts();
      _lastSyncError = null;
      notifyListeners();
    } catch (e) {
      _lastSyncError = e.toString();
      debugPrint('refreshCommunityFeed failed: $e');
    }
  }

  Future<void> refreshHazards({double? lat, double? lng}) async {
    final api = _api;
    if (api == null || !api.client.hasToken) return;
    try {
      final fetched = await api.fetchHazards();
      _hazards = fetched;
      _lastSyncError = null;
      notifyListeners();
    } catch (e) {
      _lastSyncError = e.toString();
      debugPrint('refreshHazards failed: $e');
    }
  }

  Future<void> refreshFavorites() async {
    final api = _api;
    if (api == null || !api.client.hasToken) return;
    await Future.wait([
      refreshCommunityFeed(),
      refreshHazards(),
    ]);
  }

  Future<void> refreshRecentRoutes() async {
    final api = _api;
    if (api == null || !api.client.hasToken) return;
    try {
      _recentPlaces = await api.fetchRecentRoutes();
      notifyListeners();
    } catch (e) {
      debugPrint('refreshRecentRoutes failed: $e');
    }
  }

  Future<void> refreshNotifications() async {
    final api = _api;
    if (api == null || !api.client.hasToken) return;
    try {
      _notifications = await api.fetchNotifications();
      notifyListeners();
    } catch (e) {
      debugPrint('refreshNotifications failed: $e');
    }
  }

  Future<void> refreshDashboardData() async {
    final api = _api;
    if (api == null || !api.client.hasToken) return;
    await Future.wait([
      refreshDashboardStats().catchError((_) {}),
      api.fetchRecentDetections().then((list) {
        _recentDetections = list;
        notifyListeners();
      }).catchError((_) {}),
    ]);
  }

  // ---------------- Background MongoDB sync helpers ----------------

  void _loadPublicFaqs() {
    _runSilently(() async {
      final api = _api;
      if (api == null) return;
      final faqs = await api.fetchFaqs();
      if (faqs.isNotEmpty) {
        _helpFaqs = faqs;
        notifyListeners();
      }
    });
  }

  void _syncLogin({required String identifier, required String password}) {
    _runSilently(() async {
      final api = _api;
      if (api == null || identifier.isEmpty || password.isEmpty) return;
      _user = await api.login(identifier: identifier, password: password);
      _prepareLiveAuthenticatedSession(api);
      await _hydrateAuthenticatedData();
    });
  }

  void _syncSignUp({
    required String fullName,
    required String password,
    required String email,
    required String phoneNumber,
    required String dateOfBirth,
    required String city,
  }) {
    _runSilently(() async {
      final api = _api;
      if (api == null) return;
      _user = await api.register(
        fullName: fullName,
        password: password,
        email: email,
        phoneNumber: phoneNumber,
        dateOfBirth: dateOfBirth,
        city: city,
      );
      _prepareLiveAuthenticatedSession(api);
      await _hydrateAuthenticatedData();
    });
  }

  Future<void> refreshDashboardStats() async {
    final api = _api;
    if (api == null || !api.client.hasToken) return;
    final stats = await api.fetchProfileStats();
    final likes = (stats['likesCount'] as num?)?.toInt() ?? 0;
    final likesLabel = likes >= 1000
        ? '${(likes / 1000).toStringAsFixed(1)}k'
        : '$likes';
    _user = _user.copyWith(
      score: (stats['reputationScore'] as num?)?.toInt() ?? _user.score,
      postsCount: (stats['postsCount'] as num?)?.toInt() ?? 0,
      likesLabel: likesLabel,
      approvedCount: (stats['approvedCount'] as num?)?.toInt() ?? 0,
      monthlyVerified: (stats['monthlyVerified'] as num?)?.toInt() ?? 0,
      monthlyProgress:
          (stats['monthlyProgress'] as num?)?.toDouble() ?? 0.0,
    );
    notifyListeners();
  }

  Future<void> _hydrateAuthenticatedData() async {
    final api = _api;
    if (api == null || !api.client.hasToken) return;
    _isSyncing = true;
    notifyListeners();

    unawaited(
      FcmService.initAndRegister(
        api: api,
        onNotificationReceived: () => unawaited(refreshNotifications()),
      ),
    );

    final errors = <String>[];
    await Future.wait([
      api.fetchHazards().then((v) => _hazards = v).catchError((Object e) {
        errors.add('hazards: $e');
        return <HazardModel>[];
      }),
      api.fetchPosts().then((v) => _posts = v).catchError((Object e) {
        errors.add('posts: $e');
        return <CommunityPostModel>[];
      }),
      api.fetchNotifications().then((v) => _notifications = v).catchError((Object e) {
        errors.add('notifications: $e');
        return <NotificationModel>[];
      }),
      api.fetchRecentDetections().then((v) => _recentDetections = v).catchError((Object e) {
        errors.add('detections: $e');
        return <HazardModel>[];
      }),
      api.fetchRecentRoutes().then((v) => _recentPlaces = v).catchError((Object e) {
        errors.add('routes: $e');
        return <RoutePlaceModel>[];
      }),
      refreshDashboardStats().catchError((Object e) {
        errors.add('stats: $e');
      }),
    ]);

    _isSyncing = false;
    _lastSyncError = errors.isEmpty ? null : errors.join(' | ');
    notifyListeners();
  }

  void _runSilently(Future<void> Function() task) {
    unawaited(task().catchError((Object e) {
      debugPrint('RoadSafety API sync skipped: $e');
    }));
  }

  bool _isMongoId(String id) => RegExp(r'^[a-fA-F0-9]{24}$').hasMatch(id);

  String _computeInitials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'RS';
    if (parts.length == 1) {
      return parts.first.substring(0, parts.first.length >= 2 ? 2 : 1).toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }
}

class AppStateScope extends InheritedNotifier<AppState> {
  const AppStateScope({
    super.key,
    required AppState appState,
    required super.child,
  }) : super(notifier: appState);

  static AppState of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppStateScope>();
    assert(scope != null, 'No AppStateScope found in context.');
    return scope!.notifier!;
  }
}
