import 'package:flutter/material.dart';
import 'package:road_safety_app/l10n/app_strings.dart';
import 'package:road_safety_app/routes/app_routes.dart';
import 'package:road_safety_app/state/app_state.dart';
import 'package:road_safety_app/theme/app_colors.dart';
import 'package:road_safety_app/widgets/notification_card.dart';
import 'package:road_safety_app/widgets/road_safety_app_bar.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  bool _fetched = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_fetched) {
      _fetched = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          AppStateScope.of(context).refreshNotifications();
        }
      });
    }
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
            if (appState.unreadNotificationsCount > 0)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: TextButton.icon(
                    onPressed: () => appState.markAllNotificationsRead(),
                    icon: const Icon(Icons.done_all_rounded, size: 18),
                    label: Text(
                      AppStrings.byBool(
                        ar,
                        'Mark all as read',
                        'تحديد الكل كمقروء',
                      ),
                    ),
                  ),
                ),
              ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () => appState.refreshNotifications(),
                child: items.isEmpty
                    ? ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: [
                          SizedBox(
                            height: MediaQuery.of(context).size.height * 0.45,
                            child: Center(
                              child: Text(
                                AppStrings.byBool(
                                  ar,
                                  'No notifications yet',
                                  'لا توجد إشعارات بعد',
                                ),
                              ),
                            ),
                          ),
                        ],
                      )
                    : ListView.separated(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                        itemCount: items.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 18),
                        itemBuilder: (context, index) {
                          final item = items[index];
                          return NotificationCard(
                            item: item,
                            isArabic: ar,
                            onTap: () {
                              appState.markNotificationRead(item.id);
                              Navigator.pushNamed(
                                context,
                                AppRoutes.notificationsDetailed,
                                arguments: item.id,
                              );
                            },
                          );
                        },
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

