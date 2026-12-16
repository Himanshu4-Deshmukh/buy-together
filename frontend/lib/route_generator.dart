import 'package:flutter/material.dart';

import 'Screens/Auth/login_screen.dart';
import 'Screens/Auth/onboarding_screen.dart';
import 'Screens/admin/admin_dashboard_screen.dart';
import 'Screens/admin/admin_profile_screen.dart';
import 'Screens/admin/admin_users_screen.dart';
import 'Screens/admin/admin_construction_orders_screen.dart';
import 'Screens/admin/admin_discounts_screen.dart';
import 'Screens/admin/admin_properties_screen.dart';
import 'Screens/admin/admin_slots_screen.dart';
import 'Screens/admin/admin_slot_detail_screen.dart';
import 'Screens/admin/admin_bookings_screen.dart';
import 'Screens/admin/admin_activity_screen.dart';
import 'Screens/admin/admin_token_payments_screen.dart';
import 'Screens/admin/access_screen.dart';
import 'Screens/bookings_screen.dart';
import 'Screens/booking_documents_screen.dart';
import 'Screens/vehicle_paperwork_screen.dart';
import 'Screens/token_payment_screen.dart';
import 'Screens/down_payment_screen.dart';
import 'Screens/down_payment_receipt_screen.dart';
import 'Screens/token_receipt_screen.dart';
import 'Screens/token_payments_screen.dart';
import 'Screens/construction_materials_screen.dart';
import 'Screens/construction_order_book_screen.dart';
import 'Screens/construction_order_status_screen.dart';
import 'Screens/construction_delivery_details_screen.dart';
import 'Screens/construction_orders_screen.dart';
import 'Screens/error_screen.dart';
import 'Screens/groups_screen.dart';
import 'Screens/help_support_screen.dart';
import 'Screens/home_screen.dart';
import 'Screens/notifications_screen.dart';
import 'Screens/order_tracking_screen.dart';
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
      case '/onboarding':
        return _page(settings, const OnboardingScreen());
      case '/login':
        return _page(settings, LoginScreen(returnSlotId: args?.toString()));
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
            materialKey: category['materialKey']?.toString(),
          ),
        );
      case '/construction/materials':
        final category =
            args is Map ? Map<String, dynamic>.from(args) : <String, dynamic>{};
        return _page(
          settings,
          ConstructionMaterialsScreen(
            categoryId: category['categoryId']?.toString() ??
                category['_id']?.toString() ??
                '',
          ),
        );
      case '/construction/book':
        final order =
            args is Map ? Map<String, dynamic>.from(args) : <String, dynamic>{};
        return _page(
          settings,
          ConstructionOrderBookScreen(
            materialKey: order['materialKey']?.toString() ?? '',
            brand: order['brand']?.toString() ?? '',
            unitPrice: (order['unitPrice'] as num?)?.toDouble(),
          ),
        );
      case '/construction/order-status':
        return _page(
          settings,
          ConstructionOrderStatusScreen(orderId: args?.toString() ?? ''),
        );
      case '/construction/delivery-details':
        return _page(
          settings,
          ConstructionDeliveryDetailsScreen(orderId: args?.toString() ?? ''),
        );
      case '/construction/orders':
        return _page(settings, const ConstructionOrdersScreen());
      case '/slots/detail':
        return _page(
          settings,
          SlotDetailScreen(slotId: args?.toString() ?? ''),
        );
      case '/slots/mine':
        return _page(settings, const MySlotsScreen());
      case '/slots/create':
        final values =
            args is Map ? Map<String, dynamic>.from(args) : <String, dynamic>{};
        return _page(
          settings,
          SlotCreateScreen(
            categoryId: values['categoryId']?.toString(),
            categoryName: values['categoryName']?.toString(),
            initialProductName: values['productName']?.toString(),
            initialDescription: values['description']?.toString(),
            initialCity: values['city']?.toString(),
            openCreatedSlot: values['openCreatedSlot'] == true,
            propertySummary: values['propertySummary'] is Map
                ? Map<String, dynamic>.from(values['propertySummary'] as Map)
                : null,
            materialKey: values['materialKey']?.toString(),
          ),
        );
      case '/groups':
        return _page(settings, const GroupsScreen());
      case '/bookings':
        return _page(
          settings,
          BookingsScreen(initialBookingId: args?.toString()),
        );
      case '/token-payments':
        return _page(
          settings,
          TokenPaymentsScreen(initialBookingId: args?.toString()),
        );
      case '/bookings/track-order':
        return _page(
          settings,
          OrderTrackingScreen(bookingId: _bookingId(args)),
        );
      case '/bookings/documents':
        return _page(
          settings,
          BookingDocumentsScreen(bookingId: _bookingId(args)),
        );
      case '/bookings/paperwork':
        return _page(
          settings,
          VehiclePaperworkScreen(bookingId: _bookingId(args)),
        );
      case '/bookings/token-payment':
        return _page(
          settings,
          TokenPaymentScreen(bookingId: _bookingId(args)),
        );
      case '/bookings/down-payment':
        return _page(
          settings,
          DownPaymentScreen(bookingId: _bookingId(args)),
        );
      case '/bookings/down-payment/receipt':
        return _page(
          settings,
          DownPaymentReceiptScreen(
            bookingId: _bookingId(args),
            paymentId: args is Map ? args['paymentId']?.toString() : null,
          ),
        );
      case '/bookings/receipt':
        return _page(
          settings,
          TokenReceiptScreen(bookingId: _bookingId(args)),
        );
      case '/bookings/automobile':
        return _page(
          settings,
          BookingsScreen(
            categoryKey: 'automobile',
            initialBookingId: args?.toString(),
          ),
        );
      case '/bookings/flat_plot':
        return _page(
          settings,
          BookingsScreen(
            categoryKey: 'flat_plot',
            initialBookingId: args?.toString(),
          ),
        );
      case '/bookings/electronics':
        return _page(
          settings,
          BookingsScreen(
            categoryKey: 'electronics',
            initialBookingId: args?.toString(),
          ),
        );
      case '/bookings/construction':
        return _page(
          settings,
          BookingsScreen(
            categoryKey: 'construction',
            initialBookingId: args?.toString(),
          ),
        );
      case '/notifications':
        return _page(settings, const NotificationsScreen());
      case '/profile':
        return _page(settings, const ProfileScreen());
      case '/user/address':
        return _page(settings, const UserAddressScreen());
      case '/admin':
        return _page(settings, const AdminDashboardScreen());
      case '/admin/profile':
        return _page(settings, const AdminProfileScreen());
      case '/admin/users':
        return _page(settings, const AdminUsersScreen());
      case '/admin/construction-orders':
        return _page(settings, const AdminConstructionOrdersScreen());
      case '/admin/discounts':
        return _page(settings, const AdminDiscountsScreen());
      case '/admin/properties':
        return _page(settings, const AdminPropertiesScreen());
      case '/admin/slots':
        return _page(settings, const AdminSlotsScreen());
      case '/admin/slots/detail':
        return _page(
          settings,
          AdminSlotDetailScreen(slotId: args?.toString() ?? ''),
        );
      case '/admin/bookings':
        return _page(settings, const AdminBookingsScreen());
      case '/admin/bookings/detail':
        return _page(
          settings,
          AdminBookingDetailScreen(bookingId: args?.toString() ?? ''),
        );
      case '/admin/token-payments':
        return _page(settings, const AdminTokenPaymentsScreen());
      case '/admin/activity':
        return _page(settings, const AdminActivityScreen());
      case '/access-denied':
        return _page(settings, const AccessDeniedScreen());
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

  static String _bookingId(Object? args) {
    if (args is Map) {
      return args['bookingId']?.toString() ??
          args['_id']?.toString() ??
          args['id']?.toString() ??
          '';
    }
    return args?.toString() ?? '';
  }
}
