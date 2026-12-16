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

  // Settings toggles matching Settings screen
  bool nearbyHazardAlerts = true;
  bool visionDetection = true;
  bool motionVerification = true;
  bool lowDataMode = false;
  bool anonymizeHazardReports = true;
  bool showVerifiedBadge = true;
  bool locationHistory = false;

  // Last submitted record info for Post Submitted screen
  String lastSubmittedRecordId = '#RS-4821';
  String lastSubmittedType = 'Pothole';
  String lastSubmittedLocation = 'Abbas Fareed St, Aswan';

  UserModel get user => _user;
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
    _currentTabIndex = 0;
    notifyListeners();
    await _hydrateAuthenticatedData().catchError((Object e) {
      debugPrint('Hydration warning after login: $e');
    });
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
    _currentTabIndex = 0;
    notifyListeners();
    await _hydrateAuthenticatedData().catchError((Object e) {
      debugPrint('Hydration warning after signUp: $e');
    });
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
    _currentTabIndex = 0;
    notifyListeners();
    await _hydrateAuthenticatedData().catchError((Object e) {
      debugPrint('Hydration warning after social login: $e');
    });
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

  void updateProfile({
    required String fullName,
    required String password,
    required String email,
    required String phoneNumber,
    required String city,
  }) {
    _user = _user.copyWith(
      fullName: fullName.trim(),
      password: password,
      email: email.trim(),
      phoneNumber: phoneNumber.trim(),
      city: city.trim(),
    );
    notifyListeners();
    _runSilently(() async {
      final api = _api;
      if (api == null || !api.client.hasToken) return;
      _user = await api.updateProfile(
        fullName: fullName,
        password: password,
        email: email,
        phoneNumber: phoneNumber,
        city: city,
      );
      notifyListeners();
    });
  }

  void updateProfilePhoto(String? assetPath) {
    if (assetPath == null) {
      _user = _user.copyWith(clearAvatar: true);
    } else {
      _user = _user.copyWith(avatarAssetPath: assetPath);
    }
    notifyListeners();
    _runSilently(() async {
      final api = _api;
      if (api == null || !api.client.hasToken) return;
      final uploadable = assetPath == null
          ? null
          : await MediaPickerHelper.toUploadableUrl(assetPath);
      if (assetPath == null || uploadable != null) {
        await api.updateProfileImage(uploadable);
      }
    });
  }

  void toggleLikePost(String postId) {
    bool nextLiked = false;
    _posts = _posts.map((post) {
      if (post.id != postId) return post;
      nextLiked = !post.isLiked;
      return post.copyWith(
        isLiked: nextLiked,
        likesCount: post.likesCount + (nextLiked ? 1 : -1),
      );
    }).toList();
    notifyListeners();
    _runSilently(() async {
      final api = _api;
      if (api == null || !api.client.hasToken || !_isMongoId(postId)) return;
      await api.setPostReaction(
        postId: postId,
        reactionType: 'like',
        active: nextLiked,
      );
    });
  }

  void toggleApprovePost(String postId) {
    bool nextApproved = false;
    _posts = _posts.map((post) {
      if (post.id != postId) return post;
      nextApproved = !post.isApproved;
      return post.copyWith(
        isApproved: nextApproved,
        approvesCount: post.approvesCount + (nextApproved ? 1 : -1),
      );
    }).toList();
    final nextScore =
        (_user.score + (nextApproved ? 1 : -1)).clamp(0, 999999);
    _user = _user.copyWith(score: nextScore);
    notifyListeners();
    _runSilently(() async {
      final api = _api;
      if (api == null || !api.client.hasToken || !_isMongoId(postId)) return;
      final serverScore = await api.setPostReaction(
        postId: postId,
        reactionType: 'helpful',
        active: nextApproved,
      );
      if (serverScore != null) {
        _user = _user.copyWith(score: serverScore);
        notifyListeners();
      }
      await refreshDashboardStats();
    });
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
    String? newImagePath,
  }) {
    _posts = _posts.map((post) {
      if (post.id != postId) return post;
      return CommunityPostModel(
        id: post.id,
        authorInitials: post.authorInitials,
        authorName: post.authorName,
        timeAgo: post.timeAgo,
        location: post.location,
        tag: newTag ?? post.tag,
        description: newDescription.trim(),
        imageAssetPath: newImagePath ?? post.imageAssetPath,
        likesCount: post.likesCount,
        approvesCount: post.approvesCount,
        sharesCount: post.sharesCount,
        isLiked: post.isLiked,
        isApproved: post.isApproved,
        isAiVerified: post.isAiVerified,
        createdAt: post.createdAt,
      );
    }).toList();
    notifyListeners();
    _runSilently(() async {
      final api = _api;
      if (api == null || !api.client.hasToken || !_isMongoId(postId)) return;
      final uploadable = newImagePath == null
          ? null
          : await MediaPickerHelper.toUploadableUrl(newImagePath);
      await api.updatePost(
        postId: postId,
        content: newDescription,
        hazardTag: newTag,
        mediaUrl: uploadable,
      );
    });
  }

  void deleteCommunityPost(String postId) {
    _posts = _posts.where((p) => p.id != postId).toList();
    _user = _user.copyWith(
      postsCount: (_user.postsCount - 1).clamp(0, 999999),
    );
    notifyListeners();
    _runSilently(() async {
      final api = _api;
      if (api == null || !api.client.hasToken || !_isMongoId(postId)) return;
      await api.deletePost(postId);
      await refreshDashboardStats();
    });
  }

  void addCommunityPost({
    required String topic,
    required String description,
    String? imageAssetPath,
  }) {
    final normalizedTag = topic == 'Pothole Alert'
        ? 'Pothole'
        : topic == 'Speed Bump'
            ? 'Speed bump'
            : 'Others';
    final initials = _computeInitials(_user.fullName);
    final isDefaultName = _user.fullName == 'Your Name';
    final cityName = _user.city.isEmpty ? 'Aswan' : _user.city;
    final now = DateTime.now();
    final newPost = CommunityPostModel(
      id: 'post_${now.millisecondsSinceEpoch}',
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
      createdAt: now,
    );
    _posts = [newPost, ..._posts];
    _user = _user.copyWith(postsCount: _user.postsCount + 1);
    lastSubmittedRecordId = '#RS-${4821 + _posts.length}';
    lastSubmittedType = normalizedTag;
    lastSubmittedLocation = 'Abbas Fareed St, Aswan';
    notifyListeners();
    _runSilently(() async {
      final api = _api;
      if (api == null || !api.client.hasToken) return;
      final uploadable = await MediaPickerHelper.toUploadableUrl(imageAssetPath);
      final created = await api.createPost(
        content: description,
        topic: topic,
        location: cityName,
        mediaUrl: uploadable,
      );
      final merged = (created.imageAssetPath == null ||
              created.imageAssetPath!.isEmpty) &&
          imageAssetPath != null
          ? CommunityPostModel(
              id: created.id,
              authorInitials: created.authorInitials,
              authorName: created.authorName,
              timeAgo: created.timeAgo,
              location: created.location,
              tag: created.tag,
              description: created.description,
              imageAssetPath: imageAssetPath,
              likesCount: created.likesCount,
              approvesCount: created.approvesCount,
              sharesCount: created.sharesCount,
              isLiked: created.isLiked,
              isApproved: created.isApproved,
              isAiVerified: created.isAiVerified,
              createdAt: created.createdAt ?? now,
            )
          : created;
      _posts = [merged, ..._posts.where((p) => p.id != newPost.id)];
      notifyListeners();
      await refreshDashboardStats();
    });
  }

  void submitHazardReport({
    required String hazardType,
    required String location,
    required String description,
    String? imageAssetPath,
    double latitude = 24.0889,
    double longitude = 32.8998,
  }) {
    final nextNumber = 4821 + _hazards.length;
    final newHazard = HazardModel(
      id: 'RS-$nextNumber',
      type: hazardType,
      severityLabel: hazardType == 'Pothole' ? 'HIGH SEVERITY' : 'MODERATE',
      distanceText: '95 m',
      distanceTextAr: '95 م',
      location: location.trim(),
      confidencePercent: 92,
      verificationSource: 'Community report · Pending review',
      verificationSourceAr: 'بلاغ مجتمعي · قيد المراجعة',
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
    _runSilently(() async {
      final api = _api;
      if (api == null || !api.client.hasToken) return;
      final uploadable = await MediaPickerHelper.toUploadableUrl(imageAssetPath);
      await api.submitHazardReport(
        hazardType: hazardType,
        location: location,
        description: description,
        latitude: latitude,
        longitude: longitude,
        evidenceImageUrl: uploadable,
      );
      final refreshed = await api.fetchHazards();
      if (refreshed.isNotEmpty) {
        _hazards = refreshed;
        notifyListeners();
      }
    });
  }

  void addLiveDetectedHazard(HazardModel hazard) {
    _hazards = [hazard, ..._hazards];
    _recentDetections = [hazard, ..._recentDetections];
    notifyListeners();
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
    _notifications = [];
    _currentTabIndex = 0;
    notifyListeners();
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
    unawaited(
      FcmService.initAndRegister(
        api: api,
        onNotificationReceived: () {
          _runSilently(() async {
            _notifications = await api.fetchNotifications();
            notifyListeners();
          });
        },
      ),
    );
    final results = await Future.wait([
      api.fetchHazards(),
      api.fetchPosts(),
      api.fetchNotifications(),
      api.fetchRecentDetections(),
      api.fetchRecentRoutes(),
      api.fetchProfileStats(),
    ]);
    final hazards = results[0] as List<HazardModel>;
    final posts = results[1] as List<CommunityPostModel>;
    final notifications = results[2] as List<NotificationModel>;
    final detections = results[3] as List<HazardModel>;
    final routes = results[4] as List<RoutePlaceModel>;
    final stats = results[5] as Map<String, dynamic>;

    if (hazards.isNotEmpty) _hazards = hazards;
    if (posts.isNotEmpty) _posts = posts;
    // Always bind notifications & recent detections strictly to MongoDB (no mock leaks).
    _notifications = notifications;
    _recentDetections = detections;
    if (routes.isNotEmpty) _recentPlaces = routes;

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
