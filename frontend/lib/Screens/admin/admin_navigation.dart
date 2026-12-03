import 'package:flutter/material.dart';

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
    final scheme = Theme.of(context).colorScheme;
    return SafeArea(
      top: false,
      child: SizedBox(
        height: 64,
        child: Material(
          color: scheme.surface,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (var index = 0; index < _items.length; index++)
                  SizedBox(
                    width: 96,
                    child: InkWell(
                      onTap: index == currentIndex
                          ? null
                          : () => Navigator.pushReplacementNamed(
                                context,
                                _routes[index],
                              ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            _items[index].$1,
                            color: index == currentIndex
                                ? scheme.primary
                                : scheme.onSurfaceVariant,
                          ),
                          const SizedBox(height: 3),
                          Text(
                            _items[index].$2,
                            maxLines: 1,
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(
                                  color: index == currentIndex
                                      ? scheme.primary
                                      : scheme.onSurfaceVariant,
                                ),
                          ),
                        ],
                      ),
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
