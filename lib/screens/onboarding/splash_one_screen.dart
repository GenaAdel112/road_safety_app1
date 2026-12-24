import 'dart:async';

import 'package:flutter/material.dart';
import 'package:road_safety_app/constants/app_assets.dart';
import 'package:road_safety_app/routes/app_routes.dart';
import 'package:road_safety_app/theme/app_colors.dart';

class SplashOneScreen extends StatefulWidget {
  const SplashOneScreen({super.key, this.autoNavigate = true});

  final bool autoNavigate;

  @override
  State<SplashOneScreen> createState() => _SplashOneScreenState();
}

class _SplashOneScreenState extends State<SplashOneScreen> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    if (widget.autoNavigate) {
      _timer = Timer(const Duration(milliseconds: 1600), _goNext);
    }
  }

  void _goNext() {
    if (!mounted) return;
    Navigator.pushReplacementNamed(context, AppRoutes.splashTwo);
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
          child: Center(
            child: Hero(
              tag: 'road_safety_logo',
              child: Image.asset(
                AppAssets.logoYellowBg,
                width: 222,
                fit: BoxFit.contain,
              ),
            ),
          ),
        ),
      ),
    );
  }
}


