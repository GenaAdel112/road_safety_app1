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
import 'package:road_safety_app/routes/app_routes.dart';
import 'package:road_safety_app/services/fcm_service.dart';
import 'package:road_safety_app/services/local_storage_service.dart';
import 'package:road_safety_app/utils/app_feedback.dart';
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
    _api?.client.onSessionInvalidated = _handleSessionInvalidated;
    _loadPublicFaqs();
  }

  final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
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
  String? _lastActionError;
  String? _forcedLogoutMessage;
  String? _focusedCommunityPostId;

  bool _keepLoggedIn = true;
  String _savedLoginIdentifier = '';
  String _savedLoginPassword = '';
  String? _restorableSubRoute;
  bool _storageInitialized = false;

  DateTime? _lastFeedFetchAt;
  DateTime? _lastHazardsFetchAt;
  DateTime? _lastDashboardFetchAt;

  // Coalesce concurrent requests so rapid tab switches never duplicate API calls.
  Future<void>? _inFlightFeed;
  Future<void>? _inFlightHazards;
  Future<void>? _inFlightNotifications;
  Future<void>? _inFlightDashboard;

  /// Lightweight notifier that fires ONLY when theme or language changes,
  /// preventing the entire MaterialApp tree from rebuilding on every update.
  final ValueNotifier<int> appShellConfigRevision = ValueNotifier<int>(0);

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
  String? get lastActionError => _lastActionError;
  String? get focusedCommunityPostId => _focusedCommunityPostId;
  bool get keepLoggedIn => _keepLoggedIn;
  String get savedLoginIdentifier => _savedLoginIdentifier;
  String get savedLoginPassword => _savedLoginPassword;
  String? get restorableSubRoute => _restorableSubRoute;
  bool get hasRestorableSession =>
      _keepLoggedIn && (_api?.client.hasToken ?? false);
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

  /// Restores saved session, login autofill, theme/language, and last visited page.
  Future<void> initFromStorage() async {
    if (_storageInitialized) return;
    _storageInitialized = true;
    final data = await LocalStorageService.load();

    _isDarkMode = data['isDarkMode'] == true;
    _isArabicHint = data['isArabicHint'] == true;
    appShellConfigRevision.value++;
    _keepLoggedIn = data['keepLoggedIn'] != false;
    _savedLoginIdentifier = (data['lastLoginIdentifier'] ?? '').toString();
    _savedLoginPassword = (data['lastLoginPassword'] ?? '').toString();

    final savedTab = data['lastTabIndex'];
    if (savedTab is int && savedTab >= 0 && savedTab <= 3) {
      _currentTabIndex = savedTab;
    }

    final savedRoute = data['lastRoute']?.toString();
    if (savedRoute != null && AppRoutes.isRestorableSubRoute(savedRoute)) {
      _restorableSubRoute = savedRoute;
    }

    final savedToken = data['token']?.toString();
    final savedUser = data['cachedUser'];
    if (_keepLoggedIn && savedToken != null && savedToken.isNotEmpty) {
      _api?.client.setToken(savedToken);
      if (savedUser is Map<String, dynamic>) {
        _user = UserModel.fromJson(savedUser);
      }
      final savedSettings = data['settings'];
      if (savedSettings is Map<String, dynamic>) {
        _applyServerSettings({
          for (final e in savedSettings.entries)
            if (e.value is bool) e.key: e.value as bool,
        });
      }
      _posts = [];
      _hazards = [];
      _recentDetections = [];
      _notifications = [];
      _recentPlaces = [];
      _isSyncing = true;
      notifyListeners();
      unawaited(_validateAndHydrateRestoredSession());
    } else {
      notifyListeners();
    }
  }

  Future<void> _validateAndHydrateRestoredSession() async {
    final api = _api;
    if (api == null || !api.client.hasToken) return;
    try {
      final freshUser = await api.fetchMe();
      _user = freshUser;
      _applyServerSettings(api.lastUserSettings);
      await _persistSessionSnapshot();
      await _hydrateAuthenticatedData();
    } on ApiException catch (e) {
      if (e.statusCode == 401) {
        _handleSessionInvalidated(
          e.code ?? 'SESSION_ENDED',
          AppErrorMapper.friendlyMessage(e, isArabic: _isArabicHint),
        );
      } else {
        await _hydrateAuthenticatedData();
      }
    } catch (_) {
      await _hydrateAuthenticatedData();
    }
  }

  void _handleSessionInvalidated(String code, String message) {
    if (!isAuthenticated) return;
    _forcedLogoutMessage = AppErrorMapper.friendlyMessage(
      ApiException(401, message, code: code),
      isArabic: _isArabicHint,
    );
    resetForLogout(clearRemoteSession: false);
    final nav = navigatorKey.currentState;
    if (nav != null) {
      nav.pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
      final ctx = navigatorKey.currentContext;
      if (ctx != null && ctx.mounted && _forcedLogoutMessage != null) {
        final msg = _forcedLogoutMessage!;
        _forcedLogoutMessage = null;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (ctx.mounted) AppFeedback.showWarning(ctx, msg);
        });
      }
    }
  }

  String? consumeForcedLogoutMessage() {
    final msg = _forcedLogoutMessage;
    _forcedLogoutMessage = null;
    return msg;
  }

  Future<void> saveLoginDraft({
    required String identifier,
    required String password,
    required bool keepLoggedIn,
  }) async {
    _savedLoginIdentifier = identifier.trim();
    _savedLoginPassword = password;
    _keepLoggedIn = keepLoggedIn;
    await LocalStorageService.setValues({
      'lastLoginIdentifier': _savedLoginIdentifier,
      'lastLoginPassword': _savedLoginPassword,
      'keepLoggedIn': _keepLoggedIn,
    });
  }

  void setKeepLoggedIn(bool value) {
    _keepLoggedIn = value;
    unawaited(LocalStorageService.setValues({'keepLoggedIn': value}));
    notifyListeners();
  }

  void recordVisitedRoute(String? routeName) {
    if (routeName == null || !isAuthenticated) return;
    if (routeName == AppRoutes.mainShell) {
      _restorableSubRoute = null;
      unawaited(LocalStorageService.setValues({'lastRoute': null}));
    } else if (AppRoutes.isRestorableSubRoute(routeName)) {
      _restorableSubRoute = routeName;
      unawaited(LocalStorageService.setValues({'lastRoute': routeName}));
    }
  }

  void clearRestorableSubRoute() {
    _restorableSubRoute = null;
  }

  void focusCommunityPost(String postId) {
    _focusedCommunityPostId = postId;
    setTabIndex(0);
    notifyListeners();
  }

  void clearFocusedCommunityPost() {
    _focusedCommunityPostId = null;
  }

  void setTabIndex(int index) {
    if (_currentTabIndex == index) return;
    _currentTabIndex = index;
    if (isAuthenticated) {
      unawaited(LocalStorageService.setValues({
        'lastTabIndex': index,
        'lastRoute': null,
      }));
    }
    notifyListeners();
  }

  void toggleThemeMode() {
    _isDarkMode = !_isDarkMode;
    appShellConfigRevision.value++;
    unawaited(LocalStorageService.setValues({'isDarkMode': _isDarkMode}));
    notifyListeners();
  }

  void toggleLanguageHint() {
    _isArabicHint = !_isArabicHint;
    appShellConfigRevision.value++;
    unawaited(LocalStorageService.setValues({'isArabicHint': _isArabicHint}));
    notifyListeners();
  }

  Future<void> loginAsync({
    required String identifier,
    required String password,
    bool keepLoggedIn = true,
  }) async {
    _keepLoggedIn = keepLoggedIn;
    await saveLoginDraft(
      identifier: identifier,
      password: password,
      keepLoggedIn: keepLoggedIn,
    );
    final api = _api;
    if (api == null) {
      login(identifier: identifier, password: password);
      return;
    }
    _user = await api.login(identifier: identifier.trim(), password: password);
    _prepareLiveAuthenticatedSession(api);
    await _persistSessionSnapshot();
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
    await saveLoginDraft(
      identifier: email,
      password: password,
      keepLoggedIn: true,
    );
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
    await _persistSessionSnapshot();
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
    String? email,
    String? fullName,
    String? providerId,
    String? idToken,
    String? accessToken,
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
      idToken: idToken,
      accessToken: accessToken,
    );
    await saveLoginDraft(
      identifier: _user.email,
      password: '',
      keepLoggedIn: true,
    );
    _prepareLiveAuthenticatedSession(api);
    await _persistSessionSnapshot();
    await _hydrateAuthenticatedData();
  }

  Future<void> _persistSessionSnapshot() async {
    final api = _api;
    if (api == null) return;
    await LocalStorageService.setValues({
      'token': _keepLoggedIn ? api.client.token : null,
      'keepLoggedIn': _keepLoggedIn,
      'cachedUser': _user.toJson(),
      'lastTabIndex': _currentTabIndex,
      'settings': {
        'nearbyHazardAlerts': nearbyHazardAlerts,
        'visionDetection': visionDetection,
        'motionVerification': motionVerification,
        'lowDataMode': lowDataMode,
        'anonymizeHazardReports': anonymizeHazardReports,
        'showVerifiedBadge': showVerifiedBadge,
        'locationHistory': locationHistory,
      },
    });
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
      final updated = await api.updateProfile(
        fullName: fullName,
        password: password,
        email: email,
        phoneNumber: phoneNumber,
        city: city,
      );
      _user = updated.copyWith(
        score: updated.score != 0 ? updated.score : previous.score,
        postsCount: previous.postsCount,
        likesLabel: previous.likesLabel,
        approvedCount: previous.approvedCount,
        monthlyVerified: previous.monthlyVerified,
        monthlyProgress: previous.monthlyProgress,
      );
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('updateProfileAsync failed: $e');
      _lastActionError = AppErrorMapper.friendlyMessage(e, isArabic: _isArabicHint);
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
      final updated = await api.updateProfileImage(uploadable);
      _user = updated.copyWith(
        score: updated.score != 0 ? updated.score : previous.score,
        postsCount: previous.postsCount,
        likesLabel: previous.likesLabel,
        approvedCount: previous.approvedCount,
        monthlyVerified: previous.monthlyVerified,
        monthlyProgress: previous.monthlyProgress,
      );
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
    _user = _user.copyWith(password: newPassword, hasPassword: true);
    notifyListeners();
  }

  Future<({String maskedEmail, int expiresInMinutes})> requestForgotOtpAsync(
    String identifier,
  ) async {
    final api = _api;
    if (api == null) {
      return (maskedEmail: identifier, expiresInMinutes: 15);
    }
    return api.requestForgotOtp(identifier);
  }

  Future<({String resetToken, String fullName})> verifyForgotOtpAsync({
    required String identifier,
    required String otp,
  }) async {
    final api = _api;
    if (api == null) {
      return (resetToken: 'mock_token', fullName: _user.fullName);
    }
    return api.verifyForgotOtp(identifier: identifier, otp: otp);
  }

  Future<void> resetForgotPasswordAsync({
    required String identifier,
    required String resetToken,
    required String newPassword,
  }) async {
    final api = _api;
    if (api == null) return;
    await api.resetForgotPassword(
      identifier: identifier,
      resetToken: resetToken,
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
    bool pendingApproval = false,
    String? hazardId,
    double? latitude,
    double? longitude,
  }) async {
    _lastActionError = null;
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
    final initialStatus =
        (isAiVerified || pendingApproval) ? 'pending' : 'approved';
    final newPost = CommunityPostModel(
      id: 'post_${now.millisecondsSinceEpoch}',
      authorId: _user.id,
      authorAvatarUrl: _user.avatarAssetPath,
      status: initialStatus,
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
      hazardId: hazardId,
      latitude: latitude,
      longitude: longitude,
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
        pendingApproval: pendingApproval,
        hazardId: hazardId,
        latitude: latitude,
        longitude: longitude,
      );
      _posts = [created, ..._posts.where((p) => p.id != newPost.id)];
      notifyListeners();
      unawaited(refreshDashboardStats().catchError((_) {}));
      return true;
    } catch (e) {
      debugPrint('addCommunityPostAsync failed: $e');
      _lastActionError = AppErrorMapper.friendlyMessage(
        e,
        isArabic: _isArabicHint,
      );
      _posts = _posts.where((p) => p.id != newPost.id).toList();
      _user = _user.copyWith(
        postsCount: (_user.postsCount - 1).clamp(0, 999999),
      );
      notifyListeners();
      return false;
    }
  }

  /// Inserts an atomically-created AI hazard + pending community post returned
  /// by the backend `/api/detection/sessions/:id/detections` endpoint.
  void addAtomicAiDetectionResult({
    HazardModel? hazard,
    CommunityPostModel? post,
  }) {
    if (hazard == null && post == null) return;
    if (hazard != null) {
      _hazards = [hazard, ..._hazards.where((h) => h.id != hazard.id)];
      _recentDetections = [
        hazard,
        ..._recentDetections.where((d) => d.id != hazard.id),
      ];
      lastSubmittedType = hazard.type;
      lastSubmittedLocation = hazard.location;
    }
    if (post != null) {
      _posts = [post, ..._posts.where((p) => p.id != post.id)];
      _user = _user.copyWith(postsCount: _user.postsCount + 1);
    }
    notifyListeners();
  }

  /// Deletes a recent AI detection locally and from MongoDB (when authenticated).
  Future<bool> deleteRecentDetectionAsync(String detectionId) async {
    final prevDetections = _recentDetections;
    _recentDetections =
        _recentDetections.where((d) => d.id != detectionId).toList();
    notifyListeners();

    final api = _api;
    if (api == null || !api.client.hasToken || !_isMongoId(detectionId)) {
      return true;
    }
    try {
      await api.deleteDetection(detectionId);
      await refreshDashboardStats().catchError((_) {});
      return true;
    } catch (e) {
      debugPrint('deleteRecentDetectionAsync failed: $e');
      _recentDetections = prevDetections;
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
      _lastActionError = AppErrorMapper.friendlyMessage(e, isArabic: _isArabicHint);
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

  Future<void> markAllNotificationsRead() async {
    _notifications =
        _notifications.map((n) => n.copyWith(isRead: true)).toList();
    notifyListeners();
    final api = _api;
    if (api == null || !api.client.hasToken) return;
    try {
      await api.markAllNotificationsRead();
    } catch (e) {
      debugPrint('markAllNotificationsRead failed: $e');
    }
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
      await _persistSessionSnapshot();
      final api = _api;
      if (api == null || !api.client.hasToken) return;
      await api.updateSettings({key: value});
    });
  }

  void resetForLogout({bool clearRemoteSession = true}) {
    final api = _api;
    if (clearRemoteSession && api != null && api.client.hasToken) {
      unawaited(api.logout().catchError((_) {}));
    }
    unawaited(FcmService.unregister(api));
    api?.client.clearToken();
    unawaited(LocalStorageService.clearAuthSession(keepSavedCredentials: true));
    _user = _repository.getInitialUser();
    _posts = _repository.getCommunityPosts();
    _hazards = _repository.getHazards();
    _recentDetections = _repository.getDashboardRecentDetections();
    _notifications = [];
    _recentPlaces = _repository.getRecentPlaces();
    _isSyncing = false;
    _lastSyncError = null;
    _lastActionError = null;
    _restorableSubRoute = null;
    _focusedCommunityPostId = null;
    _currentTabIndex = 0;
    notifyListeners();
  }

  Future<void> refreshCommunityFeed({bool force = false}) {
    final api = _api;
    if (api == null || !api.client.hasToken) return Future.value();
    if (!force &&
        _lastFeedFetchAt != null &&
        DateTime.now().difference(_lastFeedFetchAt!) <
            const Duration(seconds: 10) &&
        _posts.isNotEmpty) {
      return Future.value();
    }
    final active = _inFlightFeed;
    if (active != null) return active;
    final task = () async {
      try {
        _posts = await api.fetchPosts();
        _lastFeedFetchAt = DateTime.now();
        _lastSyncError = null;
        notifyListeners();
      } catch (e) {
        _lastSyncError =
            AppErrorMapper.friendlyMessage(e, isArabic: _isArabicHint);
        debugPrint('refreshCommunityFeed failed: $e');
      } finally {
        _inFlightFeed = null;
      }
    }();
    _inFlightFeed = task;
    return task;
  }

  Future<void> refreshHazards({double? lat, double? lng, bool force = false}) {
    final api = _api;
    if (api == null || !api.client.hasToken) return Future.value();
    if (!force &&
        _lastHazardsFetchAt != null &&
        DateTime.now().difference(_lastHazardsFetchAt!) <
            const Duration(seconds: 10) &&
        _hazards.isNotEmpty) {
      return Future.value();
    }
    final active = _inFlightHazards;
    if (active != null) return active;
    final task = () async {
      try {
        final fetched = await api.fetchHazards();
        _hazards = fetched;
        _lastHazardsFetchAt = DateTime.now();
        _lastSyncError = null;
        notifyListeners();
      } catch (e) {
        _lastSyncError =
            AppErrorMapper.friendlyMessage(e, isArabic: _isArabicHint);
        debugPrint('refreshHazards failed: $e');
      } finally {
        _inFlightHazards = null;
      }
    }();
    _inFlightHazards = task;
    return task;
  }

  Future<void> refreshFavorites() async {
    final api = _api;
    if (api == null || !api.client.hasToken) return;
    await Future.wait([
      refreshCommunityFeed(force: true),
      refreshHazards(force: true),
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

  Future<void> refreshNotifications() {
    final api = _api;
    if (api == null || !api.client.hasToken) return Future.value();
    final active = _inFlightNotifications;
    if (active != null) return active;
    final task = () async {
      try {
        _notifications = await api.fetchNotifications();
        notifyListeners();
      } catch (e) {
        debugPrint('refreshNotifications failed: $e');
      } finally {
        _inFlightNotifications = null;
      }
    }();
    _inFlightNotifications = task;
    return task;
  }

  Future<void> refreshDashboardData({bool force = false}) {
    final api = _api;
    if (api == null || !api.client.hasToken) return Future.value();
    if (!force &&
        _lastDashboardFetchAt != null &&
        DateTime.now().difference(_lastDashboardFetchAt!) <
            const Duration(seconds: 10) &&
        _recentDetections.isNotEmpty) {
      return Future.value();
    }
    final active = _inFlightDashboard;
    if (active != null) return active;
    _lastDashboardFetchAt = DateTime.now();
    final task = () async {
      try {
        await Future.wait([
          refreshDashboardStats().catchError((_) {}),
          api.fetchRecentDetections().then((list) {
            _recentDetections = list;
            notifyListeners();
          }).catchError((_) {}),
        ]);
      } finally {
        _inFlightDashboard = null;
      }
    }();
    _inFlightDashboard = task;
    return task;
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
    _lastSyncError = errors.isEmpty
        ? null
        : AppErrorMapper.friendlyMessage(errors.first, isArabic: _isArabicHint);
    notifyListeners();
  }

  void _runSilently(Future<void> Function() task) {
    unawaited(task().catchError((Object e) {
      debugPrint('RoadSafety API sync skipped: $e');
    }));
  }

  @override
  void dispose() {
    appShellConfigRevision.dispose();
    super.dispose();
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


