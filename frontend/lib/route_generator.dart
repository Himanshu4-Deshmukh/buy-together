import 'package:flutter/material.dart';
import 'Screens/Auth/login_screen.dart';
import 'Screens/bookings_screen.dart';
import 'Screens/error_screen.dart';
import 'Screens/help_support_screen.dart';
import 'Screens/home_screen.dart';
import 'Screens/notifications_screen.dart';
import 'Screens/slot_create_screen.dart';
import 'Screens/slot_detail_screen.dart';
import 'Screens/slots_screen.dart';
import 'Screens/profile_screen.dart';
import 'Screens/user_address_screen.dart';
import 'Screens/my_slots_screen.dart';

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
    }
  }
}
