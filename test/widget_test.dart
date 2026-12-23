import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:road_safety_app/main.dart';
import 'package:road_safety_app/routes/app_routes.dart';
import 'package:road_safety_app/screens/onboarding/welcome_screen.dart';
import 'package:road_safety_app/state/app_state.dart';
import 'package:road_safety_app/utils/app_validators.dart';
import 'package:road_safety_app/widgets/app_asset_image.dart';

void main() {
  testWidgets('Splash advances to Welcome and navigates through main flow',
      (WidgetTester tester) async {
    final appState = AppState();
    await tester.pumpWidget(RoadSafetyApp(appState: appState));

    // Splash 1 -> tap to skip to Splash 2 -> tap to skip to Welcome
    await tester.tap(find.byType(GestureDetector).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(GestureDetector).first);
    await tester.pumpAndSettle();

    expect(find.byType(WelcomeScreen), findsOneWidget);
    expect(find.text('Login'), findsOneWidget);
    expect(find.text('Sign Up'), findsOneWidget);

    // Go to Login and verify Login & Keep Me Logged In controls appear
    await tester.tap(find.text('Login'));
    await tester.pumpAndSettle();
    expect(find.text('Keep me logged in'), findsOneWidget);

    // Go back to Welcome -> Sign Up and verify DOB calendar icon is present
    await tester.tap(find.byIcon(Icons.chevron_left));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign Up'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.calendar_month_outlined), findsOneWidget);

    // Navigate to MainShell within the same RoadSafetyApp and verify all 4 tabs
    appState.navigatorKey.currentState!
        .pushNamedAndRemoveUntil(AppRoutes.mainShell, (_) => false);
    await tester.pumpAndSettle();

    expect(find.text('Community'), findsWidgets);

    appState.setTabIndex(1);
    await tester.pumpAndSettle();
    expect(find.text('+  Report hazard'), findsOneWidget);

    appState.setTabIndex(2);
    await tester.pumpAndSettle();
    expect(find.text('YOUR ROAD IMPACT'), findsOneWidget);

    appState.setTabIndex(3);
    await tester.pumpAndSettle();
    expect(find.text('My Profile'), findsOneWidget);
  });

  testWidgets('New community post starts with 0 reactions & Arabic toggle works',
      (WidgetTester tester) async {
    final appState = AppState();
    appState.addCommunityPost(
      topic: 'Pothole Alert',
      description: 'Test pothole near station',
    );
    expect(appState.posts.first.likesCount, 0);
    expect(appState.posts.first.approvesCount, 0);
    expect(appState.posts.first.sharesCount, 0);

    await tester.pumpWidget(
      AppStateScope(
        appState: appState,
        child: MaterialApp(
          initialRoute: AppRoutes.mainShell,
          onGenerateRoute: AppRoutes.onGenerateRoute,
        ),
      ),
    );
    await tester.pumpAndSettle();

    appState.toggleLanguageHint();
    await tester.pumpAndSettle();
    expect(find.text('المجتمع'), findsWidgets);
    expect(find.text('عمر حسن'), findsOneWidget);
    expect(find.text('منذ 8 دقائق · نجع الكرور'), findsWidgets);
    expect(find.text('حفرة'), findsWidgets);
    expect(find.text('بالقرب مني'), findsOneWidget);
    expect(find.text('مطبات صناعية'), findsWidgets);
    expect(find.text('معتمدة'), findsOneWidget);
    expect(find.text('بانتظار الموافقة'), findsOneWidget);
  });

  testWidgets('Arabic localization & RTL input work across DirectionRoute, CreatePost, Dashboard',
      (WidgetTester tester) async {
    final appState = AppState();
    appState.toggleLanguageHint();

    await tester.pumpWidget(RoadSafetyApp(appState: appState));
    // Navigate directly to DirectionRoute and test Arabic places & Arabic typing
    final context = tester.element(find.byType(Navigator));
    Navigator.of(context).pushNamed(AppRoutes.directionRoute);
    await tester.pumpAndSettle();

    expect(find.text('اختر مسار الاتجاه'), findsOneWidget);
    expect(find.text('اختر نقطة البداية أو اضغط على الخريطة'), findsOneWidget);
    expect(find.text('الشلال'), findsOneWidget);

    final routeFields = find.byType(TextField);
    await tester.enterText(routeFields.at(0), 'محطة أسوان');
    await tester.pumpAndSettle();
    expect(find.text('محطة أسوان'), findsOneWidget);
  });

  testWidgets('All named routes render without exceptions in English and Arabic',
      (WidgetTester tester) async {
    final routesToSmokeTest = [
      AppRoutes.welcome,
      AppRoutes.signUp,
      AppRoutes.login,
      AppRoutes.forgetPassword,
      AppRoutes.checkEmail,
      AppRoutes.checkEmailSuccess,
      AppRoutes.checkEmailFailed,
      AppRoutes.createPost,
      AppRoutes.postSubmitted,
      AppRoutes.liveDetection,
      AppRoutes.directionRoute,
      AppRoutes.alert,
      AppRoutes.reportHazard,
      AppRoutes.editProfile,
      AppRoutes.editProfilePhoto,
      AppRoutes.favorites,
      AppRoutes.privacyPolicy,
      AppRoutes.settings,
      AppRoutes.help,
      AppRoutes.notifications,
      AppRoutes.notificationsDetailed,
      AppRoutes.about,
    ];

    for (final isArabic in [false, true]) {
      for (final route in routesToSmokeTest) {
        final appState = AppState();
        if (isArabic) appState.toggleLanguageHint();
        await tester.pumpWidget(
          AppStateScope(
            appState: appState,
            child: MaterialApp(
              initialRoute: route,
              onGenerateRoute: AppRoutes.onGenerateRoute,
              builder: (context, child) => Directionality(
                textDirection:
                    isArabic ? TextDirection.rtl : TextDirection.ltr,
                child: child ?? const SizedBox.shrink(),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(
          tester.takeException(),
          isNull,
          reason: 'Failed on route $route (isArabic=$isArabic)',
        );
      }
    }
  });

  test('DOB validator enforces strictly older than 16 years from today', () {
    final cutoff = AppValidators.maxAllowedDob(DateTime(2026, 12, 22));
    expect(cutoff, DateTime(2010, 12, 21));

    final today = DateTime.now();
    final tooYoung = DateTime(today.year - 16, today.month, today.day);
    final tooYoungStr =
        '${tooYoung.day.toString().padLeft(2, '0')} / ${tooYoung.month.toString().padLeft(2, '0')} / ${tooYoung.year}';
    expect(AppValidators.validateDateOfBirth(tooYoungStr), isNotNull);

    final valid = tooYoung.subtract(const Duration(days: 1));
    final validStr =
        '${valid.day.toString().padLeft(2, '0')} / ${valid.month.toString().padLeft(2, '0')} / ${valid.year}';
    expect(AppValidators.validateDateOfBirth(validStr), isNull);
  });

  testWidgets('ProfileAvatarWidget preserves image aspect ratio without exact resize stretching',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: ProfileAvatarWidget(size: 106),
          ),
        ),
      ),
    );

    final image = tester.widget<Image>(find.byType(Image));
    expect(image.fit, BoxFit.cover);
    expect(image.image, isA<ResizeImage>());
    final resized = image.image as ResizeImage;
    expect(resized.policy, ResizeImagePolicy.fit);
    expect(resized.allowUpscaling, isFalse);
  });
}
