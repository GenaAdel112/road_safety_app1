import 'package:flutter/material.dart';
import 'package:road_safety_app/l10n/app_strings.dart';
import 'package:road_safety_app/routes/app_routes.dart';
import 'package:road_safety_app/state/app_state.dart';
import 'package:road_safety_app/theme/app_colors.dart';
import 'package:road_safety_app/widgets/notification_card.dart';
import 'package:road_safety_app/widgets/road_safety_app_bar.dart';

class NotificationsDetailedScreen extends StatefulWidget {
  const NotificationsDetailedScreen({
    super.key,
    this.initialExpandedId,
  });

  final String? initialExpandedId;

  @override
  State<NotificationsDetailedScreen> createState() =>
      _NotificationsDetailedScreenState();
}

class _NotificationsDetailedScreenState
    extends State<NotificationsDetailedScreen> {
  late String? _expandedId;

  @override
  void initState() {
    super.initState();
    _expandedId = widget.initialExpandedId;
  }

  @override
  Widget build(BuildContext context) {
    final appState = AppStateScope.of(context);
    final ar = appState.isArabicHint;
    final items = appState.notifications;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const RoadSafetyAppBar(showNotificationBell: false),
            ScreenBackHeader(
              title: AppStrings.notifications(ar),
              titleColor: AppColors.titleGold,
            ),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(22, 16, 22, 24),
                itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(height: 16),
                itemBuilder: (context, index) {
                  final item = items[index];
                  final isExpanded = _expandedId == item.id;
                  return GestureDetector(
                    onTap: () {
                      appState.markNotificationRead(item.id);
                      setState(() {
                        _expandedId = isExpanded ? null : item.id;
                      });
                    },
                    child: NotificationCard(
                      item: item,
                      isArabic: ar,
                      isExpanded: isExpanded,
                      onTap: () {
                        appState.markNotificationRead(item.id);
                        setState(() {
                          _expandedId = isExpanded ? null : item.id;
                        });
                      },
                      onRelatedHazardTap: () {
                        if (item.hazardId != null) {
                          final matched = appState.hazards
                              .where((h) => h.id == item.hazardId)
                              .firstOrNull;
                          if (matched != null) {
                            Navigator.pushNamed(
                              context,
                              AppRoutes.liveDetection,
                              arguments: matched,
                            );
                            return;
                          }
                        }
                        if (item.postId != null) {
                          appState.focusCommunityPost(item.postId!);
                          Navigator.pushNamedAndRemoveUntil(
                            context,
                            AppRoutes.mainShell,
                            (_) => false,
                            arguments: 0,
                          );
                          return;
                        }
                        Navigator.pushNamed(context, AppRoutes.alert);
                      },
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

