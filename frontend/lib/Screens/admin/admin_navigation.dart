import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../Services/Providers/auth.provider.dart';
import '../../core/automobile_flow.dart';
import '../../ui/design_system.dart';

class AdminNavigation extends StatelessWidget {
  const AdminNavigation({super.key, required this.currentIndex});
  final int currentIndex;

  static const _routes = [
    '/admin',
    '/admin/slots',
    '/admin/users',
    '/admin/properties',
    '/admin/bookings',
    '/admin/discounts',
    '/admin/token-payments',
  ];
  static const _items = [
    (Icons.dashboard_outlined, 'Dashboard'),
    (Icons.groups_outlined, 'Slots'),
    (Icons.people_outline, 'Users'),
    (Icons.apartment_outlined, 'Properties'),
    (Icons.receipt_long_outlined, 'Bookings'),
    (Icons.local_offer_outlined, 'Discounts'),
    (Icons.payments_outlined, 'Token payments'),
  ];

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final entries = <(IconData, String, String, int)>[];
    if (auth.isAdmin) {
      for (var index = 0; index < _items.length; index++) {
        entries.add((_items[index].$1, _items[index].$2, _routes[index], index));
      }
    }
    if (automobileBuyingFlowEnabled && auth.canManageAutomobileBookings) {
      entries.add((
        Icons.directions_car_outlined,
        'Automobile',
        '/admin/automobile-bookings',
        7,
      ));
    }
    if (entries.isEmpty) return const SizedBox.shrink();
    return SafeArea(
      top: false,
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          border: const Border(top: BorderSide(color: AppColors.stone)),
          boxShadow: AppElevation.soft,
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.xs,
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth >= 720) {
              return Row(
                children: [
                  for (final entry in entries)
                    Expanded(child: _destination(context, entry)),
                ],
              );
            }
            return SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final entry in entries)
                    SizedBox(width: 94, child: _destination(context, entry)),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _destination(BuildContext context, (IconData, String, String, int) entry) {
    final selected = entry.$4 == currentIndex;
    return Semantics(
      button: true,
      selected: selected,
      label: entry.$2,
      child: Tooltip(
        message: entry.$2,
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.md),
          onTap: selected
              ? null
              : () => Navigator.pushReplacementNamed(context, entry.$3),
          child: AnimatedContainer(
            duration: AppMotion.fast,
            curve: AppMotion.curve,
            height: 54,
            margin: const EdgeInsets.symmetric(horizontal: 2),
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
            decoration: BoxDecoration(
              color: selected ? AppColors.emeraldSoft : Colors.transparent,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  entry.$1,
                  size: 20,
                  color: selected ? AppColors.emerald : AppColors.captionColor,
                ),
                const SizedBox(height: 3),
                Text(
                  entry.$2,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        fontSize: 10,
                        letterSpacing: 0,
                        fontWeight:
                            selected ? FontWeight.w800 : FontWeight.w600,
                        color:
                            selected ? AppColors.emerald : AppColors.bodyColor,
                      ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
