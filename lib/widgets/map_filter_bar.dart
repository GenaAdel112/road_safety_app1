import 'package:flutter/material.dart';
import 'package:road_safety_app/l10n/app_strings.dart';
import 'package:road_safety_app/state/app_state.dart';
import 'package:road_safety_app/widgets/app_buttons.dart';

/// Shared map filter chips bar matching the Community page filters.
class MapFilterBar extends StatelessWidget {
  const MapFilterBar({
    super.key,
    required this.selectedKey,
    required this.onSelected,
    this.padding = const EdgeInsets.symmetric(horizontal: 14),
  });

  final String selectedKey;
  final ValueChanged<String> onSelected;
  final EdgeInsetsGeometry padding;

  static const List<String> filterKeys = [
    'near_me',
    'all',
    'potholes',
    'speed_bumps',
    'approved',
    'pending',
  ];

  static String labelFor(String key, bool ar) {
    return switch (key) {
      'near_me' => AppStrings.byBool(ar, 'Near me', 'بالقرب مني'),
      'all' => AppStrings.byBool(ar, 'All', 'الكل'),
      'potholes' => AppStrings.byBool(ar, 'Potholes', 'حفر'),
      'speed_bumps' => AppStrings.byBool(ar, 'Speed bumps', 'مطبات صناعية'),
      'approved' => AppStrings.byBool(ar, 'Approved', 'معتمدة'),
      'pending' => AppStrings.byBool(ar, 'Pending approve', 'بانتظار الموافقة'),
      _ => AppStrings.byBool(ar, 'All', 'الكل'),
    };
  }

  @override
  Widget build(BuildContext context) {
    final ar = AppStateScope.of(context).isArabicHint;
    return SizedBox(
      height: 34,
      child: ListView.separated(
        padding: padding,
        scrollDirection: Axis.horizontal,
        itemCount: filterKeys.length,
        separatorBuilder: (_, _) => const SizedBox(width: 6),
        itemBuilder: (context, index) {
          final key = filterKeys[index];
          return AppFilterChip(
            label: labelFor(key, ar),
            isSelected: selectedKey == key,
            onTap: () => onSelected(key),
          );
        },
      ),
    );
  }
}

