import 'dart:async';

import 'package:flutter/material.dart';
import 'package:road_safety_app/constants/app_assets.dart';
import 'package:road_safety_app/routes/app_routes.dart';
import 'package:road_safety_app/state/app_state.dart';
import 'package:road_safety_app/theme/app_colors.dart';
import 'package:road_safety_app/widgets/brand_title_widget.dart';

class SplashTwoScreen extends StatefulWidget {
  const SplashTwoScreen({super.key, this.autoNavigate = true});

  final bool autoNavigate;

  @override
  State<SplashTwoScreen> createState() => _SplashTwoScreenState();
}

class _SplashTwoScreenState extends State<SplashTwoScreen> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    if (widget.autoNavigate) {
      _timer = Timer(const Duration(milliseconds: 2100), _goNext);
    }
  }

  void _goNext() {
    if (!mounted) return;
    final appState = AppStateScope.of(context);
    if (appState.hasRestorableSession) {
      final savedTab = appState.currentTabIndex;
      final savedSubRoute = appState.restorableSubRoute;
      Navigator.pushNamedAndRemoveUntil(
        context,
        AppRoutes.mainShell,
        (_) => false,
        arguments: savedTab,
      );
      if (savedSubRoute != null &&
          AppRoutes.isRestorableSubRoute(savedSubRoute)) {
        appState.clearRestorableSubRoute();
        Navigator.pushNamed(context, savedSubRoute);
      }
      return;
    }
    Navigator.pushReplacementNamed(context, AppRoutes.welcome);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.primary,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _goNext,
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              const Spacer(flex: 2),
              Hero(
                tag: 'road_safety_logo',
                child: Image.asset(
                  AppAssets.logoYellowBg,
                  width: 212,
                  fit: BoxFit.contain,
                ),
              ),
              const SizedBox(height: 12),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 20),
                child: Center(
                  child: BrandHeroTitle(
                    roadColor: AppColors.white,
                    safetyColor: AppColors.secondary,
                  ),
                ),
              ),
              const SizedBox(height: 28),
              TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0.25, end: 1.0),
                duration: const Duration(milliseconds: 1800),
                builder: (context, value, _) {
                  return Container(
                    width: 184,
                    height: 11,
                    decoration: BoxDecoration(
                      color: AppColors.goldMuted.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.secondary, width: 1),
                    ),
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: value,
                      child: Container(
                        decoration: BoxDecoration(
                          color: AppColors.otpGreyBg,
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  );
                },
              ),
              const Spacer(),
              Image.asset(
                AppAssets.splashHighway,
                width: double.infinity,
                height: 280,
                fit: BoxFit.cover,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

