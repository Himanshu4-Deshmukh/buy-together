import 'package:ecom/Screens/bookings_screen.dart';
import 'package:ecom/core/utils/deadline_format.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

Future<void> pumpBookings(WidgetTester tester, Map<String, dynamic> row) async {
  tester.view.physicalSize = const Size(900, 1100);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(MaterialApp(
    home: BookingsScreen(fetchBookings: () async => [row]),
  ));
  await tester.pumpAndSettle();
}

Map<String, dynamic> booking({required bool visible}) => {
      'productName': 'Sample product',
      'categoryId': {'name': 'Electronics'},
      'quantityPerUser': 1,
      'discountStatus': visible ? 'READY' : 'BEING_FINALISED',
      'discountRevealAt': '2026-12-01T18:30:00.000Z',
      'discountVisible': visible,
      'lockedDiscountPercent': 1.5,
      'finalPrice': 98.5,
    };

void main() {
  setUpAll(() async {
    await initializeDateFormatting('en_IN');
  });

  testWidgets('shows only the reveal date before the final discount is ready',
      (tester) async {
    await pumpBookings(tester, booking(visible: false));
    final revealDate = formatIstInstantDate('2026-12-01T18:30:00.000Z');
    expect(
        find.textContaining(
            'Final discount is being finalised (by $revealDate)'),
        findsOneWidget);
    expect(find.textContaining('1.50%'), findsNothing);
    expect(find.textContaining('98.5'), findsNothing);
  });

  testWidgets('shows final discount and price after reveal', (tester) async {
    await pumpBookings(tester, booking(visible: true));
    expect(find.textContaining('Final discount: 1.50%'), findsOneWidget);
    expect(find.textContaining('Final price:'), findsOneWidget);
  });

  testWidgets('non-automobile booking retains its normal details and status',
      (tester) async {
    final row = booking(visible: true)
      ..addAll({
        '_id': 'booking-electronics',
        'fulfillmentStatus': 'DISPATCHED',
        'createdAt': '2026-11-20T18:30:00.000Z',
        'slotDeadline': '2026-12-01T18:30:00.000Z',
        'categoryId': {'name': 'Electronics', 'slug': 'electronics'},
      });
    await pumpBookings(tester, row);

    expect(find.textContaining('Final discount: 1.50%'), findsOneWidget);
    expect(find.textContaining('13-step buying journey'), findsNothing);
    await tester.tap(find.text('Sample product'));
    await tester.pumpAndSettle();
    expect(find.text('DISPATCHED'), findsOneWidget);
    expect(find.text('Your automobile journey'), findsNothing);
  });

  testWidgets('automobile booking displays its 13-step status',
      (tester) async {
    final row = booking(visible: true)
      ..addAll({
        '_id': 'booking-automobile',
        'categoryId': {'name': 'Automobile', 'slug': 'automobile'},
        'automobile': {
          'flowKey': 'automobile_buying_v1',
          'status': 'TOKEN_CONFIRMED',
        },
      });
    await pumpBookings(tester, row);

    expect(find.text('Automobile · 13-step buying journey'), findsOneWidget);
    expect(find.text('Step 8 of 13 · Token confirmation'), findsOneWidget);
  });

  testWidgets('opens booking details with final discount and joining details',
      (tester) async {
    final row = booking(visible: true)
      ..addAll({
        '_id': 'booking-1',
        'createdAt': '2026-11-20T18:30:00.000Z',
        'slotDeadline': '2026-12-01T18:30:00.000Z',
        'slotId': {'participantCount': 12},
      });
    await pumpBookings(tester, row);

    await tester.tap(find.text('Sample product'));
    await tester.pumpAndSettle();

    expect(find.text('Booking details'), findsOneWidget);
    expect(find.text('Final discount'), findsOneWidget);
    expect(find.text('1.50% confirmed'), findsOneWidget);
    expect(find.text('Joining details'), findsOneWidget);
    expect(find.text('Group members'), findsOneWidget);
    expect(find.text('Token payment'), findsOneWidget);
  });
}
