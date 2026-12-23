import 'package:flutter/material.dart';
import 'package:road_safety_app/screens/community/community_screen.dart';
import 'package:road_safety_app/screens/dashboard/dashboard_screen.dart';
import 'package:road_safety_app/screens/map/main_map_screen.dart';
import 'package:road_safety_app/screens/profile/profile_screen.dart';
import 'package:road_safety_app/state/app_state.dart';
import 'package:road_safety_app/widgets/road_safety_app_bar.dart';
import 'package:road_safety_app/widgets/road_safety_bottom_nav.dart';

class MainShellScreen extends StatefulWidget {
  const MainShellScreen({super.key, this.initialTabIndex = 0});

  final int initialTabIndex;

  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen> {
  bool _appliedInitialTab = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_appliedInitialTab) {
      _appliedInitialTab = true;
      if (widget.initialTabIndex != 0) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            AppStateScope.of(context).setTabIndex(widget.initialTabIndex);
          }
        });
      }
    }
  }

  void _onTabTap(int index) {
    final appState = AppStateScope.of(context);
    appState.setTabIndex(index);
    if (index == 0) {
      appState.refreshCommunityFeed();
    } else if (index == 1) {
      appState.refreshHazards();
    } else if (index == 2) {
      appState.refreshDashboardData(force: true);
    } else if (index == 3) {
      appState.refreshDashboardStats().catchError((_) {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final appState = AppStateScope.of(context);
    final currentIndex = appState.currentTabIndex;
    final tabs = [
      const CommunityScreen(),
      MainMapScreen(isActiveTab: currentIndex == 1),
      const DashboardScreen(),
      const ProfileScreen(),
    ];

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const RoadSafetyAppBar(),
            Expanded(
              child: IndexedStack(
                index: currentIndex,
                children: tabs,
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: RoadSafetyBottomNav(
          currentIndex: currentIndex,
          onTap: _onTabTap,
        ),
      ),
    );
  }
}
