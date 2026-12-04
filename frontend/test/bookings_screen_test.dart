import 'package:ecom/Screens/bookings_screen.dart';
import 'package:ecom/core/utils/deadline_format.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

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
}
