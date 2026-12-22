import 'package:flutter/material.dart';
import 'package:road_safety_app/screens/auth/check_email_failed_screen.dart';
import 'package:road_safety_app/screens/auth/check_email_screen.dart';
import 'package:road_safety_app/screens/auth/check_email_success_screen.dart';
import 'package:road_safety_app/screens/auth/forget_password_screen.dart';
import 'package:road_safety_app/screens/auth/login_screen.dart';
import 'package:road_safety_app/screens/auth/sign_up_screen.dart';
import 'package:road_safety_app/screens/community/community_screen.dart';
import 'package:road_safety_app/screens/community/create_post_screen.dart';
import 'package:road_safety_app/screens/community/post_submitted_screen.dart';
import 'package:road_safety_app/screens/dashboard/dashboard_screen.dart';
import 'package:road_safety_app/screens/main/main_shell_screen.dart';
import 'package:road_safety_app/screens/map/alert_screen.dart';
import 'package:road_safety_app/screens/map/direction_route_screen.dart';
import 'package:road_safety_app/screens/map/live_detection_result_screen.dart';
import 'package:road_safety_app/screens/map/main_map_screen.dart';
import 'package:road_safety_app/screens/map/report_hazard_screen.dart';
import 'package:road_safety_app/screens/notifications/notifications_detailed_screen.dart';
import 'package:road_safety_app/screens/notifications/notifications_screen.dart';
import 'package:road_safety_app/screens/onboarding/splash_one_screen.dart';
import 'package:road_safety_app/screens/onboarding/splash_two_screen.dart';
import 'package:road_safety_app/screens/onboarding/welcome_screen.dart';
import 'package:road_safety_app/screens/profile/about_screen.dart';
import 'package:road_safety_app/screens/profile/edit_profile_photo_screen.dart';
import 'package:road_safety_app/screens/profile/edit_profile_screen.dart';
import 'package:road_safety_app/screens/profile/favorites_screen.dart';
import 'package:road_safety_app/screens/profile/help_screen.dart';
import 'package:road_safety_app/screens/profile/privacy_policy_screen.dart';
import 'package:road_safety_app/screens/profile/profile_screen.dart';
import 'package:road_safety_app/screens/profile/settings_screen.dart';


class AppRoutes {
  const AppRoutes._();

  // Onboarding & Auth
  static const String splashOne = '/';
  static const String splashTwo = '/splash-two';
  static const String welcome = '/welcome';
  static const String signUp = '/sign-up';
  static const String login = '/login';
  static const String forgetPassword = '/forget-password';
  static const String checkEmail = '/check-email';
  static const String checkEmailSuccess = '/check-email-success';
  static const String checkEmailFailed = '/check-email-failed';

  // Main Shell & Tabs
  static const String mainShell = '/main';
  static const String community = '/community';
  static const String mainMap = '/map';
  static const String dashboard = '/dashboard';
  static const String profile = '/profile';

  // Community Sub-screens
  static const String createPost = '/create-post';
  static const String postSubmitted = '/post-submitted';

  // Map Sub-screens
  static const String liveDetection = '/live-detection';
  static const String directionRoute = '/direction-route';
  static const String alert = '/alert';
  static const String reportHazard = '/report-hazard';

  // Profile & Utility Sub-screens
  static const String editProfile = '/edit-profile';
  static const String editProfilePhoto = '/edit-profile-photo';
  static const String favorites = '/favorites';
  static const String privacyPolicy = '/privacy-policy';
  static const String settings = '/settings';
  static const String help = '/help';
  static const String notifications = '/notifications';
  static const String notificationsDetailed = '/notifications-detailed';
  static const String about = '/about';

  static bool isRestorableSubRoute(String? routeName) {
    return const {
      createPost,
      directionRoute,
      reportHazard,
      editProfile,
      editProfilePhoto,
      favorites,
      privacyPolicy,
      settings,
      help,
      notifications,
      about,
    }.contains(routeName);
  }

  static Route<dynamic> onGenerateRoute(RouteSettings routeSettings) {
    final Widget page;
    switch (routeSettings.name) {
      case splashOne:
        page = const SplashOneScreen();
      case splashTwo:
        page = const SplashTwoScreen();
      case welcome:
        page = const WelcomeScreen();
      case signUp:
        page = const SignUpScreen();
      case login:
        page = const LoginScreen();
      case forgetPassword:
        page = const ForgetPasswordScreen();
      case checkEmail:
        page = const CheckEmailScreen();
      case checkEmailSuccess:
        page = const CheckEmailSuccessScreen();
      case checkEmailFailed:
        page = const CheckEmailFailedScreen();
      case mainShell:
        final initialTab = routeSettings.arguments is int
            ? routeSettings.arguments as int
            : 0;
        page = MainShellScreen(initialTabIndex: initialTab);
      case community:
        page = const CommunityScreen();
      case mainMap:
        page = const MainMapScreen();
      case dashboard:
        page = const DashboardScreen();
      case profile:
        page = const ProfileScreen();
      case createPost:
        page = const CreatePostScreen();
      case postSubmitted:
        page = const PostSubmittedScreen();
      case liveDetection:
        page = const LiveDetectionResultScreen();
      case directionRoute:
        page = const DirectionRouteScreen();
      case alert:
        page = const AlertScreen();
      case reportHazard:
        page = const ReportHazardScreen();
      case editProfile:
        page = const EditProfileScreen();
      case editProfilePhoto:
        page = const EditProfilePhotoScreen();
      case favorites:
        page = const FavoritesScreen();
      case privacyPolicy:
        page = const PrivacyPolicyScreen();
      case settings:
        page = const SettingsScreen();
      case help:
        page = const HelpScreen();
      case notifications:
        page = const NotificationsScreen();
      case notificationsDetailed:
        final selectedId = routeSettings.arguments is String
            ? routeSettings.arguments as String
            : null;
        page = NotificationsDetailedScreen(
          initialExpandedId: selectedId,
        );
      case about:
        page = const AboutScreen();
      default:
        page = const SplashOneScreen();
    }

    return PageRouteBuilder<dynamic>(
      settings: routeSettings,
      pageBuilder: (_, _, _) => page,
      transitionsBuilder: (_, animation, _, child) {
        return FadeTransition(opacity: animation, child: child);
      },
      transitionDuration: const Duration(milliseconds: 220),
    );
  }
}
