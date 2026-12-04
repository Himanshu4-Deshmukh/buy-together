import 'package:flutter/material.dart';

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
                  for (var index = 0; index < _items.length; index++)
                    Expanded(child: _destination(context, index)),
                ],
              );
            }
            return SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (var index = 0; index < _items.length; index++)
                    SizedBox(width: 94, child: _destination(context, index)),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _destination(BuildContext context, int index) {
    final selected = index == currentIndex;
    return Semantics(
      button: true,
      selected: selected,
      label: _items[index].$2,
      child: Tooltip(
        message: _items[index].$2,
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.md),
          onTap: selected
              ? null
              : () => Navigator.pushReplacementNamed(context, _routes[index]),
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
                  _items[index].$1,
                  size: 20,
                  color: selected ? AppColors.emerald : AppColors.captionColor,
                ),
                const SizedBox(height: 3),
                Text(
                  _items[index].$2,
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
