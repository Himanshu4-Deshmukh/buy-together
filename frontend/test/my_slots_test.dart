import 'package:ecom/Widgets/my_slots_section.dart';
import 'package:ecom/Screens/slots_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> slot(String id, String status, {String? reason}) => {
      'id': id,
      'productName': 'Product $id',
      'city': 'Nagpur',
      'status': status,
      'currentDiscountPercent': 1.12,
      'deadline': DateTime.now()
          .add(const Duration(days: 2, hours: 12))
          .toIso8601String(),
      'cancelReason': reason,
      'myBookingId': status == 'CLOSED' ? 'booking-$id' : null,
      'serverTime': DateTime.now().toIso8601String(),
    };

Future<Map<String, dynamic>> page(List<Map<String, dynamic>> rows,
        {String? cursor, int? limit}) async =>
    {'items': rows, 'serverTime': DateTime.now().toIso8601String()};

Widget host(Widget child, {RouteFactory? onGenerateRoute}) => MaterialApp(
      onGenerateRoute: onGenerateRoute,
      home: Scaffold(body: SingleChildScrollView(child: child)),
    );

void main() {
  testWidgets('My slots is hidden when logged out or when there are no slots',
      (tester) async {
    await tester.pumpWidget(host(MySlotsSection(
      isLoggedIn: false,
      fetchSlots: ({cursor, limit}) async => throw StateError('must not call'),
    )));
    expect(find.text('My slots'), findsNothing);

    await tester.pumpWidget(host(MySlotsSection(
      isLoggedIn: true,
      fetchSlots: ({cursor, limit}) => page([]),
    )));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1));
    expect(find.text('My slots'), findsNothing);
  });

  testWidgets(
      'cards show open, closed and cancelled copy without secret or clock text',
      (tester) async {
    tester.view.physicalSize = const Size(320, 760);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(host(MySlotsSection(
      isLoggedIn: true,
      fetchSlots: ({cursor, limit}) => page([
        slot('open', 'OPEN'),
        slot('closed', 'CLOSED'),
        slot('cancelled', 'CANCELLED', reason: 'Stock unavailable'),
      ]),
    )));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1));
    expect(find.text('1.12% today'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.drag(find.byType(ListView), const Offset(-250, 0));
    await tester.pump();
    expect(find.text('Buying period ended'), findsOneWidget);
    expect(find.text('Final discount in My Bookings'), findsOneWidget);
    await tester.drag(find.byType(ListView), const Offset(-250, 0));
    await tester.pump();
    expect(find.text('Cancelled'), findsOneWidget);
    expect(find.text('Stock unavailable'), findsOneWidget);
    expect(find.textContaining('deadline'), findsNothing);
    expect(find.textContaining('Final discount:'), findsNothing);
    final renderedText = tester
        .widgetList<Text>(find.byType(Text))
        .map((text) => text.data ?? '')
        .join(' ');
    expect(renderedText, isNot(contains('finalDiscountPercent')));
    expect(renderedText, isNot(contains('lockedDiscountPercent')));
    expect(renderedText, isNot(contains('perDayIncreasePercent')));
    expect(renderedText, isNot(contains('baseDiscountPercent')));
    expect(find.textContaining('%', skipOffstage: false), findsOneWidget);
    expect(
      find.byWidgetPredicate((widget) =>
          widget is Text &&
          RegExp(r'\b\d{1,2}:\d{2}\b').hasMatch(widget.data ?? '')),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('open and closed cards route to slot details and the booking',
      (tester) async {
    final routed = <RouteSettings>[];
    await tester.pumpWidget(host(
      MySlotsSection(
        isLoggedIn: true,
        fetchSlots: ({cursor, limit}) => page([
          slot('open', 'OPEN'),
          slot('closed', 'CLOSED'),
          slot('cancelled', 'CANCELLED'),
        ]),
      ),
      onGenerateRoute: (settings) {
        routed.add(settings);
        return MaterialPageRoute<void>(
            settings: settings,
            builder: (_) => const Scaffold(body: Text('Target')));
      },
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1));
    await tester.tap(find.text('Product open'));
    await tester.pumpAndSettle();
    expect(routed.last.name, '/slots/detail');
    expect(routed.last.arguments, 'open');
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(-240, 0));
    await tester.pump();
    await tester.tap(find.text('Product closed'));
    await tester.pumpAndSettle();
    expect(routed.last.name, '/bookings');
    expect(routed.last.arguments, 'booking-closed');
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(-500, 0));
    await tester.pump();
    await tester.tap(find.text('Product cancelled'));
    await tester.pumpAndSettle();
    expect(routed.last.name, '/slots/detail');
    expect(routed.last.arguments, 'cancelled');
  });

  testWidgets('open slots list marks the current member as Joined',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: SlotsScreen(
        categoryId: '',
        categoryName: 'Slots',
        fetchSlots: () async => [
          {
            '_id': 'slot-member',
            'productName': 'Member product',
            'city': 'Nagpur',
            'currentDiscountPercent': 1.12,
            'lastJoinDate': '2026-11-26',
            'deadline': '2026-11-26T18:30:00Z',
            'timeLeftMs': 90000000,
            'participantCount': 2,
            'isMember': true,
          },
        ],
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1));
    expect(find.text('Joined'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
