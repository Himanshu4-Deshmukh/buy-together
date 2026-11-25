import 'package:flutter/material.dart';

import 'Screens/Auth/login_screen.dart';
import 'Screens/Auth/onboarding_screen.dart';
import 'Screens/bookings_screen.dart';
import 'Screens/error_screen.dart';
import 'Screens/groups_screen.dart';
import 'Screens/help_support_screen.dart';
import 'Screens/home_screen.dart';
import 'Screens/notifications_screen.dart';
import 'Screens/slot_create_screen.dart';
import 'Screens/slot_detail_screen.dart';
import 'Screens/slots_screen.dart';
import 'Screens/profile_screen.dart';
import 'Screens/user_address_screen.dart';
import 'Screens/my_slots_screen.dart';
import 'ui/design_system.dart';

class AppRouter {
  static Route<dynamic> generateRoute(RouteSettings settings) {
    final args = settings.arguments;
    switch (settings.name) {
      case '/': return MaterialPageRoute(builder: (_) => const LoginScreen());
      case '/login': return MaterialPageRoute(builder: (_) => LoginScreen(returnSlotId: args?.toString()));
      case '/home': return MaterialPageRoute(builder: (_) => const HomeScreen());
      case '/slots':
        final category = args is Map ? Map<String, dynamic>.from(args) : <String, dynamic>{};
        return MaterialPageRoute(builder: (_) => SlotsScreen(categoryId: category['categoryId']?.toString() ?? category['_id']?.toString() ?? '', categoryName: category['categoryName']?.toString() ?? category['name']?.toString() ?? 'Slots', searchQuery: category['search']?.toString() ?? ''));
      case '/slots/detail': return MaterialPageRoute(builder: (_) => SlotDetailScreen(slotId: args?.toString() ?? ''));
      case '/slots/mine': return MaterialPageRoute(builder: (_) => const MySlotsScreen());
      case '/slots/create':
        final values = args is Map ? Map<String, dynamic>.from(args) : <String, dynamic>{};
        return MaterialPageRoute(builder: (_) => SlotCreateScreen(categoryId: values['categoryId']?.toString(), categoryName: values['categoryName']?.toString()));
      case '/bookings': return MaterialPageRoute(builder: (_) => BookingsScreen(initialBookingId: args?.toString()));
      case '/notifications': return MaterialPageRoute(builder: (_) => const NotificationsScreen());
      case '/profile': return MaterialPageRoute(builder: (_) => const ProfileScreen());
      case '/user/address': return MaterialPageRoute(builder: (_) => const UserAddressScreen());
      case '/help': return MaterialPageRoute(builder: (_) => const HelpSupportScreen());
      default: return MaterialPageRoute(builder: (_) => const ErrorScreem());
      case '/onboarding':
        return _page(settings, const OnboardingScreen());
      case '/':
        return _page(settings, const LoginScreen());
      case '/home':
        return _page(settings, const HomeScreen());
      case '/slots':
        final category =
            args is Map ? Map<String, dynamic>.from(args) : <String, dynamic>{};
        return _page(
          settings,
          SlotsScreen(
            categoryId: category['categoryId']?.toString() ??
                category['_id']?.toString() ??
                '',
            categoryName: category['categoryName']?.toString() ??
                category['name']?.toString() ??
                'Slots',
            searchQuery: category['search']?.toString() ?? '',
          ),
        );
      case '/slots/detail':
        return _page(
          settings,
          SlotDetailScreen(slotId: args?.toString() ?? ''),
        );
      case '/slots/create':
        final values =
            args is Map ? Map<String, dynamic>.from(args) : <String, dynamic>{};
        return _page(
          settings,
          SlotCreateScreen(
            categoryId: values['categoryId']?.toString(),
            categoryName: values['categoryName']?.toString(),
          ),
        );
      case '/groups':
        return _page(settings, const GroupsScreen());
      case '/bookings':
        return _page(settings, const BookingsScreen());
      case '/notifications':
        return _page(settings, const NotificationsScreen());
      case '/profile':
        return _page(settings, const ProfileScreen());
      case '/user/address':
        return _page(settings, const UserAddressScreen());
      case '/help':
        return _page(settings, const HelpSupportScreen());
      default:
        return _page(settings, const ErrorScreem());
    }
  }

  static Route<dynamic> _page(RouteSettings settings, Widget child) {
    return PageRouteBuilder<dynamic>(
      settings: settings,
      transitionDuration: AppMotion.normal,
      reverseTransitionDuration: AppMotion.fast,
      pageBuilder: (context, animation, secondaryAnimation) => child,
      transitionsBuilder: (context, animation, secondaryAnimation, page) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: AppMotion.curve,
          reverseCurve: Curves.easeInCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.025),
              end: Offset.zero,
            ).animate(curved),
            child: page,
          ),
        );
      },
    );
  }
}
