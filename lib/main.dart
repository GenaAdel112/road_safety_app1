import 'package:flutter/material.dart';
import 'package:road_safety_app/routes/app_routes.dart';
import 'package:road_safety_app/state/app_state.dart';
import 'package:road_safety_app/theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final appState = AppState();
  await appState.initFromStorage();
  runApp(RoadSafetyApp(appState: appState));
}

class RoadSafetyApp extends StatefulWidget {
  const RoadSafetyApp({super.key, required this.appState});

  final AppState appState;

  @override
  State<RoadSafetyApp> createState() => _RoadSafetyAppState();
}

class _RoadSafetyAppState extends State<RoadSafetyApp> {
  late final _AppRouteObserver _routeObserver;

  @override
  void initState() {
    super.initState();
    _routeObserver = _AppRouteObserver(widget.appState);
  }

  @override
  Widget build(BuildContext context) {
    final appState = widget.appState;
    return AppStateScope(
      appState: appState,
      // Only rebuild MaterialApp when theme or language changes,
      // not on every feed, notification, or tab update.
      child: ValueListenableBuilder<int>(
        valueListenable: appState.appShellConfigRevision,
        builder: (context, _, _) {
          return MaterialApp(
            title: 'RoadSafety',
            debugShowCheckedModeBanner: false,
            navigatorKey: appState.navigatorKey,
            navigatorObservers: [_routeObserver],
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode:
                appState.isDarkMode ? ThemeMode.dark : ThemeMode.light,
            builder: (context, child) {
              return Directionality(
                textDirection:
                    appState.isArabicHint ? TextDirection.rtl : TextDirection.ltr,
                child: child ?? const SizedBox.shrink(),
              );
            },
            initialRoute: AppRoutes.splashOne,
            onGenerateRoute: AppRoutes.onGenerateRoute,
          );
        },
      ),
    );
  }
}

class _AppRouteObserver extends NavigatorObserver {
  _AppRouteObserver(this.appState);

  final AppState appState;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPush(route, previousRoute);
    appState.recordVisitedRoute(route.settings.name);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPop(route, previousRoute);
    appState.recordVisitedRoute(previousRoute?.settings.name);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute);
    appState.recordVisitedRoute(newRoute?.settings.name);
  }
}
