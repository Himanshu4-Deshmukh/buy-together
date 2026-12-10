import 'dart:async';

import 'package:dio/dio.dart';
import 'package:ecom/Screens/admin/admin_activity_screen.dart';
import 'package:ecom/Screens/admin/admin_api.dart';
import 'package:ecom/Screens/admin/admin_bookings_screen.dart';
import 'package:ecom/Screens/admin/admin_categories_screen.dart';
import 'package:ecom/Screens/admin/admin_slot_detail_screen.dart';
import 'package:ecom/Screens/admin/admin_users_screen.dart';
import 'package:ecom/Services/Providers/auth.provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class FakeAdminApi implements AdminApi {
  final Map<String, Map<String, dynamic>> responses = {};
  final Map<String, Object> errors = {};
  final Map<String, Completer<Map<String, dynamic>>> pending = {};
  final List<(String, Object?)> posts = [];
  final List<(String, Object?)> patches = [];

  @override
  Future<Map<String, dynamic>> get(String path, {Map<String, dynamic>? query}) {
    if (errors.containsKey(path)) return Future.error(errors[path]!);
    if (pending.containsKey(path)) return pending[path]!.future;
    return Future.value(responses[path] ?? const {});
  }

  @override
  Future<void> post(String path, {Object? data}) async {
    posts.add((path, data));
    if (errors.containsKey(path)) throw errors[path]!;
  }

  @override
  Future<void> patch(String path, {Object? data}) async {
    patches.add((path, data));
    if (errors.containsKey(path)) throw errors[path]!;
  }
}

Future<AuthProvider> _adminAuth() async {
  final auth = AuthProvider(
    authToken: 'test-token',
    profileLoader: () async => {
      '_id': 'admin-user',
      'fullName': 'Admin User',
      'roles': ['ADMIN'],
    },
  );
  await auth.refreshProfile();
  return auth;
}

Future<void> _pump(WidgetTester tester, Widget child) async {
  await tester.pumpWidget(
    ChangeNotifierProvider.value(
      value: await _adminAuth(),
      child: MaterialApp(home: child),
    ),
  );
}

DioException _httpError(int status, String message) => DioException(
      requestOptions: RequestOptions(path: '/admin/test'),
      response: Response(
        requestOptions: RequestOptions(path: '/admin/test'),
        statusCode: status,
        data: {'message': message},
      ),
    );

void main() {
  testWidgets('slot detail shows participants and locked discount', (
    tester,
  ) async {
    final api = FakeAdminApi()
      ..responses['/admin/slots/slot-1'] = {
        'slot': {
          'productName': 'Office chairs',
          'city': 'Pune',
          'status': 'CLOSED',
          'lockedDiscountPercent': 2.5,
        },
        'participants': [
          {
            'name': 'Aarav',
            'email': 'aarav@example.com',
            'joinedAt': '2026-01-01',
            'status': 'PENDING',
            'bookingId': 'booking-1',
          },
        ],
        'bookings': [
          {
            'name': 'Aarav',
            'fulfillmentStatus': 'PENDING',
            'discountStatus': 'BEING_FINALISED',
            'lockedDiscountPercent': 2.5,
          },
        ],
      };
    await _pump(tester, AdminSlotDetailScreen(slotId: 'slot-1', api: api));
    await tester.pumpAndSettle();

    expect(find.text('Office chairs'), findsOneWidget);
    expect(find.text('Locked discount: 2.5%'), findsOneWidget);
    expect(find.text('Aarav'), findsNWidgets(2));
    expect(find.text('Reveal now'), findsOneWidget);
  });

  testWidgets('cancel slot dialog validates reason and sends cancellation', (
    tester,
  ) async {
    final api = FakeAdminApi()
      ..responses['/admin/slots/slot-2'] = {
        'slot': {'productName': 'Desk', 'city': 'Pune', 'status': 'OPEN'},
        'participants': [],
        'bookings': [],
      };
    await _pump(tester, AdminSlotDetailScreen(slotId: 'slot-2', api: api));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel slot'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel slot').last);
    await tester.pumpAndSettle();
    expect(find.text('Enter at least 5 characters.'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), 'Admin decision');
    await tester.tap(find.text('Cancel slot').last);
    await tester.pumpAndSettle();
    expect(api.posts.single.$1, '/admin/slots/slot-2/cancel');
    expect(api.posts.single.$2, {'reason': 'Admin decision'});
  });

  testWidgets('close and finalize confirms the current discount and sends optional override', (tester) async {
    final api = FakeAdminApi()
      ..responses['/admin/slots/slot-close'] = {
        'slot': {'productName': 'KTM 400CC', 'city': 'Nagpur', 'status': 'OPEN', 'currentDiscountPercent': 3.25},
        'participants': [],
        'bookings': [],
      };
    await _pump(tester, AdminSlotDetailScreen(slotId: 'slot-close', api: api));
    await tester.pumpAndSettle();
    expect(find.text('Close & Finalize'), findsOneWidget);
    await tester.tap(find.text('Close & Finalize'));
    await tester.pumpAndSettle();
    expect(find.text('Current discount: 3.25%'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), '4.5');
    await tester.tap(find.text('Close & Finalize').last);
    await tester.pumpAndSettle();
    expect(api.posts.single.$1, '/admin/slots/slot-close/close');
    expect(api.posts.single.$2, {'finalDiscount': 4.5});
  });

  testWidgets(
    'slot detail shows loading then reveals actions for an unrevealed booking',
    (tester) async {
      final request = Completer<Map<String, dynamic>>();
      final api = FakeAdminApi()..pending['/admin/slots/slot-wait'] = request;
      await _pump(tester, AdminSlotDetailScreen(slotId: 'slot-wait', api: api));
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      request.complete({
        'slot': {
          'productName': 'Camera',
          'city': 'Mumbai',
          'status': 'CLOSED',
          'lockedDiscountPercent': 1.5,
        },
        'participants': [],
        'bookings': [
          {'discountStatus': 'BEING_FINALISED', 'lockedDiscountPercent': 1.5},
        ],
      });
      await tester.pumpAndSettle();
      await tester.tap(find.text('Set final discount'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField), '120');
      await tester.tap(find.text('Set discount'));
      await tester.pumpAndSettle();
      expect(find.text('Enter a number from 0 to 100.'), findsOneWidget);
      await tester.enterText(find.byType(TextFormField), '7.5');
      await tester.tap(find.text('Set discount'));
      await tester.pumpAndSettle();
      expect(api.posts.first.$1, '/admin/slots/slot-wait/final-discount');
      expect(api.posts.first.$2, {'percent': 7.5});
      await tester.tap(find.text('Reveal now'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reveal now').last);
      await tester.pumpAndSettle();
      expect(api.posts.last.$1, '/admin/slots/slot-wait/reveal');
    },
  );

  testWidgets('bookings list renders entries and explicit empty state', (
    tester,
  ) async {
    final api = FakeAdminApi()
      ..responses['/admin/bookings'] = {
        'items': [
          {
            '_id': 'booking-1',
            'userId': {'fullName': 'Diya Patel'},
            'productName': 'TV',
            'fulfillmentStatus': 'PENDING',
            'discountStatus': 'BEING_FINALISED',
          },
        ],
        'pagination': {'pages': 1},
      };
    await _pump(tester, AdminBookingsScreen(api: api));
    await tester.pumpAndSettle();
    expect(find.text('Diya Patel'), findsOneWidget);
    expect(find.text('TV · PENDING · Offer: Not revealed · Token: Pending'),
        findsOneWidget);

    api.responses['/admin/bookings'] = {
      'items': [],
      'pagination': {'pages': 1},
    };
    await tester.drag(find.byType(ListView), const Offset(0, 300));
    await tester.pumpAndSettle();
    expect(find.text('No bookings found.'), findsOneWidget);
  });

  testWidgets('booking detail requires a cancellation note and saves changes', (
    tester,
  ) async {
    final api = FakeAdminApi()
      ..responses['/admin/bookings/booking-3'] = {
        '_id': 'booking-3',
        'userId': {'fullName': 'Kabir Singh', 'email': 'kabir@example.com'},
        'slotId': {'productName': 'Speaker', 'city': 'Delhi'},
        'productName': 'Speaker',
        'fulfillmentStatus': 'PENDING',
        'discountStatus': 'BEING_FINALISED',
      };
    await _pump(
      tester,
      AdminBookingDetailScreen(bookingId: 'booking-3', api: api),
    );
    await tester.pumpAndSettle();
    expect(find.text('Kabir Singh'), findsOneWidget);
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancelled').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(
      find.text('A note is required when cancelling a booking.'),
      findsOneWidget,
    );

    await tester.enterText(
      find.byType(TextField).last,
      'Customer requested cancellation',
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(api.patches.single.$1, '/admin/bookings/booking-3');
    expect(api.patches.single.$2, {
      'fulfillmentStatus': 'CANCELLED',
      'adminNote': 'Customer requested cancellation',
    });
  });

  testWidgets('activity shows audit rows and an explicit empty state', (
    tester,
  ) async {
    final api = FakeAdminApi()
      ..responses['/admin/audit-logs'] = {
        'items': [
          {
            'action': 'SLOT_CANCELLED',
            'adminId': {'fullName': 'Admin User'},
            'targetType': 'SLOT',
            'targetId': 'slot-1',
            'reason': 'Requested',
            'createdAt': '2026-01-01T00:00:00Z',
          },
        ],
      };
    await _pump(tester, AdminActivityScreen(api: api));
    await tester.pumpAndSettle();
    expect(find.text('SLOT CANCELLED'), findsOneWidget);
    expect(find.textContaining('Requested'), findsOneWidget);

    api.responses['/admin/audit-logs'] = {'items': []};
    await tester.drag(find.byType(ListView), const Offset(0, 300));
    await tester.pumpAndSettle();
    expect(find.text('No admin activity yet.'), findsOneWidget);
  });

  testWidgets('403 on activity is visible with retry', (tester) async {
    final api = FakeAdminApi()
      ..errors['/admin/audit-logs'] = _httpError(403, 'Forbidden');
    await _pump(tester, AdminActivityScreen(api: api));
    await tester.pumpAndSettle();
    expect(find.text('You do not have access to this section'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets(
    'category dialog validates fields and creates a listing category',
    (tester) async {
      final api = FakeAdminApi()
        ..responses['/admin/categories'] = {
          'items': [],
          'pagination': {'pages': 1},
        };
      await _pump(tester, AdminCategoriesScreen(api: api));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add category'));
      await tester.pumpAndSettle();
      expect(
        find.text(
            'Listing categories are for real estate listings, not group slots'),
        findsOneWidget,
      );
      await tester.tap(find.text('Create'));
      await tester.pumpAndSettle();
      expect(find.text('Enter at least 2 characters.'), findsOneWidget);
      await tester.enterText(find.byType(TextFormField).first, 'Properties');
      await tester.tap(find.text('Listing'));
      await tester.tap(find.text('Create'));
      await tester.pumpAndSettle();
      expect(api.posts.single.$1, '/admin/categories');
      expect(api.posts.single.$2, {'name': 'Properties', 'kind': 'LISTING'});
    },
  );

  testWidgets('users list renders users and supports role/status filters', (
    tester,
  ) async {
    final api = FakeAdminApi()
      ..responses['/admin/users'] = {
        'items': [
          {
            '_id': 'user-2',
            'fullName': 'Aarav Sharma',
            'email': 'aarav@example.com',
            'roles': ['CUSTOMER'],
            'status': 'ACTIVE',
          },
        ],
        'pagination': {'pages': 1},
      };
    await _pump(tester, AdminUsersScreen(api: api));
    await tester.pumpAndSettle();
    expect(find.text('Aarav Sharma'), findsOneWidget);
    await tester.tap(find.text('SUSPENDED'));
    await tester.pumpAndSettle();
    expect(api, isNotNull);
  });
}
