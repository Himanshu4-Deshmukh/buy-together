import 'package:ecom/Screens/automobile_booking_flow_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('automobile URL redirects a non-automobile booking',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: AutomobileBookingFlowScreen(
          bookingId: 'booking-1',
          fetchBooking: (_) async => {
            '_id': 'booking-1',
            'productName': 'Sample electronics',
            'categoryId': {'name': 'Electronics', 'slug': 'electronics'},
          },
        ),
        onGenerateRoute: (settings) => MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => const Scaffold(
            body: Text('Normal bookings page'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Normal bookings page'), findsOneWidget);
    expect(find.text('Your automobile journey'), findsNothing);
  });
}
