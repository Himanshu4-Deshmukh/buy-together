import 'package:flutter/material.dart';

import 'package:ecom/Screens/Auth/login_screen.dart';
import 'package:ecom/Screens/Auth/otp_verification_screen.dart';
import 'package:ecom/Screens/app_about_screen.dart';
import 'package:ecom/Screens/cart_gift_screen.dart';
import 'package:ecom/Screens/error_screen.dart';
import 'package:ecom/Screens/home_screen.dart';
import 'package:ecom/Screens/campaign_details_screen.dart';
import 'package:ecom/Screens/groups_screen.dart';
import 'package:ecom/Screens/group_request_create_screen.dart';
import 'package:ecom/Screens/product_details_screen.dart';
import 'package:ecom/Screens/seller_screen.dart';
import 'package:ecom/Screens/seller_products_screen.dart';
import 'package:ecom/Screens/seller_campaigns_screen.dart';
import 'package:ecom/Screens/notifications_screen.dart';
import 'package:ecom/Screens/seller_requests_screen.dart';
import 'package:ecom/Screens/admin_screen.dart';
import 'package:ecom/Screens/order_confirmation_screen.dart';
import 'package:ecom/Screens/order_summary_screen.dart';
import 'package:ecom/Screens/pdf_view_screen.dart';
import 'package:ecom/Screens/products_screen.dart';
import 'package:ecom/Screens/profile_screen.dart';
import 'package:ecom/Screens/user_address_screen.dart';
import 'package:ecom/Screens/user_cart_screen.dart';
import 'package:ecom/Screens/user_orders_screen.dart';
import 'package:ecom/Screens/wishlist_screen.dart';
import 'package:ecom/Screens/help_support_screen.dart';
import 'package:ecom/Screens/coupons_screeen.dart';

class AppRouter {
  static Route<dynamic>? generateRoute(RouteSettings settings) {
    switch (settings.name) {
      case '/':
        return ScalePageRoute(
          builder: (_) => const LoginScreen(),
        );
      case '/otp/verify':
        return ScalePageRoute(
          builder: (_) => OTPVerificationScreen(
            data: settings.arguments,
          ),
          animationDirection: AnimationDirection.rightToLeft,
        );
      case '/home':
        return ScalePageRoute(
          builder: (_) => const HomeScreen(),
        );
      case '/campaigns/detail':
        return ScalePageRoute(
          builder: (_) => CampaignDetailsScreen(
            campaignId: settings.arguments?.toString() ?? '',
          ),
          animationDirection: AnimationDirection.rightToLeft,
        );
      case '/groups':
        return ScalePageRoute(builder: (_) => const GroupsScreen());
      case '/group-requests/create':
        return ScalePageRoute(
          builder: (_) => const GroupRequestCreateScreen(),
          animationDirection: AnimationDirection.rightToLeft,
        );
      case '/seller':
        return ScalePageRoute(builder: (_) => const SellerScreen());
      case '/seller/products':
        return ScalePageRoute(builder: (_) => const SellerProductsScreen());
      case '/seller/products/create':
        return ScalePageRoute(
            builder: (_) => const SellerProductCreateScreen(),
            animationDirection: AnimationDirection.rightToLeft);
      case '/seller/campaigns':
        return ScalePageRoute(builder: (_) => const SellerCampaignsScreen());
      case '/seller/campaigns/create':
        return ScalePageRoute(
            builder: (_) => const SellerCampaignCreateScreen(),
            animationDirection: AnimationDirection.rightToLeft);
      case '/notifications':
        return ScalePageRoute(builder: (_) => const NotificationsScreen());
      case '/admin':
        return ScalePageRoute(builder: (_) => const AdminScreen());
      case '/products':
        final args = settings.arguments;
        return ScalePageRoute(
          builder: (_) => ProductsScreen(
            categoryName: args is Map
                ? (args['categoryName']?.toString() ?? '')
                : args?.toString() ?? '',
            initialSearch:
                args is Map ? (args['search']?.toString() ?? '') : '',
          ),
          animationDirection: AnimationDirection.rightToLeft,
        );
      case '/products/detail':
        return ScalePageRoute(
          builder: (_) => ProductDetailsScreen(
              productId: settings.arguments?.toString() ?? ''),
          animationDirection: AnimationDirection.rightToLeft,
        );
      case '/coupons':
        return ScalePageRoute(
          builder: (_) => const CouponsSelectionScreen(),
          animationDirection: AnimationDirection.rightToLeft,
        );

      case "/cart/gift":
        return ScalePageRoute(
          builder: (_) => const CartGiftScreen(),
        );
      case "/cart":
        return ScalePageRoute(
          builder: (_) => const CartScreen(),
        );
      case "/orders":
        return ScalePageRoute(
          builder: (_) => const OrdersScreen(),
          animationDirection: AnimationDirection.rightToLeft,
        );
      case '/seller/orders':
        return ScalePageRoute(
            builder: (_) => const OrdersScreen(sellerMode: true));
      case '/seller/requests':
        return ScalePageRoute(builder: (_) => const SellerRequestsScreen());
      case "/order":
        return ScalePageRoute(
          builder: (_) => const OrderSummaryScreen(),
          animationDirection: AnimationDirection.rightToLeft,
        );
      case "/order/invoice":
        return ScalePageRoute(
          builder: (_) => const ViewOrderInvoiceScreen(),
          animationDirection: AnimationDirection.rightToLeft,
        );
      case "/order/confirm":
        return ScalePageRoute(
          builder: (_) => const OrderConfirmationScreen(),
        );

      case '/profile':
        return ScalePageRoute(
          builder: (_) => const ProfileScreen(),
        );
      case '/wishlist':
        return ScalePageRoute(builder: (_) => const WishlistScreen());
      case '/help':
        return ScalePageRoute(builder: (_) => const HelpSupportScreen());
      case '/user/address':
        return ScalePageRoute(
          builder: (_) => const UserAddressScreen(),
          animationDirection: AnimationDirection.rightToLeft,
        );
      case '/app/about':
        return ScalePageRoute(
          builder: (_) => const AppAboutScreen(),
          animationDirection: AnimationDirection.rightToLeft,
        );
      default:
        return MaterialPageRoute(
          builder: (_) => const ErrorScreem(),
        );
    }
  }
}

enum AnimationDirection {
  leftToRight,
  rightToLeft,
  center,
}

class ScalePageRoute extends PageRouteBuilder {
  final WidgetBuilder builder;
  final AnimationDirection animationDirection;

  ScalePageRoute({
    required this.builder,
    this.animationDirection = AnimationDirection.center,
  }) : super(
          transitionDuration: const Duration(milliseconds: 300),
          pageBuilder: (BuildContext context, Animation<double> animation,
              Animation<double> secondaryAnimation) {
            return builder(context);
          },
          transitionsBuilder: (BuildContext context,
              Animation<double> animation,
              Animation<double> secondaryAnimation,
              Widget child) {
            switch (animationDirection) {
              case AnimationDirection.leftToRight:
                return SlideTransition(
                  position: Tween<Offset>(
                    begin: const Offset(-1.0, 0.0),
                    end: Offset.zero,
                  ).animate(animation),
                  child: child,
                );
              case AnimationDirection.rightToLeft:
                return SlideTransition(
                  position: Tween<Offset>(
                    begin: const Offset(1.0, 0.0),
                    end: Offset.zero,
                  ).animate(animation),
                  child: child,
                );
              case AnimationDirection.center:
              default:
                // Fade + a small scale (never from zero) reads as a smooth
                // zoom instead of a jarring pop, and both effects stay on the
                // compositor so the transition doesn't re-rasterise the page.
                final curved = CurvedAnimation(
                  parent: animation,
                  curve: Curves.easeOutCubic,
                  reverseCurve: Curves.easeInCubic,
                );
                return FadeTransition(
                  opacity: curved,
                  child: ScaleTransition(
                    scale: Tween<double>(begin: 0.94, end: 1.0).animate(curved),
                    child: child,
                  ),
                );
            }
          },
        );
}
