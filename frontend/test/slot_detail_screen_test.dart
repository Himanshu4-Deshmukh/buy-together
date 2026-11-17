import 'package:ecom/Screens/slot_detail_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> slotData({
  String status = 'OPEN',
  bool isMember = false,
  String? myBookingId,
  int minParticipants = 1,
  int quantity = 1,
  String? cancelReason,
}) {
  final now = DateTime.now();
  return {
    '_id': 'slot-1',
    'status': status,
    'productName': 'Sample item',
    'linkedProductName': null,
    'linkedProductDescription': null,
    'categoryId': {'name': 'Electronics'},
    'city': 'Pune',
    'createdAt': now.subtract(const Duration(hours: 2)).toIso8601String(),
    'deadline': now.add(const Duration(hours: 10)).toIso8601String(),
    'serverTime': now.toIso8601String(),
    'baseDiscountPercent': 1.0,
    'currentDiscountPercent': 1.1,
    'finalDiscountPercent': 1.5,
    'participantCount': 1,
    'minParticipants': minParticipants,
    'quantityPerUser': quantity,
    'stockQuantity': null,
    'isMember': isMember,
    'myBookingId': myBookingId,
    'cancelReason': cancelReason,
  };
}

Future<void> pumpSlot(WidgetTester tester, Map<String, dynamic> slot,
    {SlotShare? shareText}) async {
  tester.view.physicalSize = const Size(900, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(MaterialApp(
    home: SlotDetailScreen(
      slotId: 'slot-1',
      fetchSlot: (_) async => slot,
      joinSlot: (_) async => {
        'slot': slot,
        'congratulation': {'message': 'Congrats'}
      },
      leaveSlot: (_) async => {'slot': slot},
      shareText: shareText,
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('not joined open slot shows Join slot', (tester) async {
    await pumpSlot(tester, slotData());
    expect(find.text('Join slot'), findsOneWidget);
    expect(find.text("You're in ✓"), findsNothing);
  });

  testWidgets('joined open slot shows membership and leave action',
      (tester) async {
    await pumpSlot(tester, slotData(isMember: true));
    expect(find.text("You're in ✓"), findsOneWidget);
    expect(find.text('Leave slot'), findsOneWidget);
    expect(find.textContaining('Your discount: 1.10% now'), findsOneWidget);
  });

  testWidgets('closed slot with a booking offers View my booking',
      (tester) async {
    await pumpSlot(tester,
        slotData(status: 'CLOSED', isMember: false, myBookingId: 'booking-1'));
    expect(find.text('View my booking'), findsOneWidget);
    expect(find.text('Join slot'), findsNothing);
  });

  testWidgets('cancelled slot shows its reason and no join action',
      (tester) async {
    await pumpSlot(
        tester,
        slotData(
          status: 'CANCELLED',
          cancelReason: 'Minimum was not reached.',
        ));
    expect(find.text('This slot was cancelled: Minimum was not reached.'),
        findsOneWidget);
    expect(find.text('Join slot'), findsNothing);
  });

  testWidgets('minimum of one and quantity one are hidden', (tester) async {
    await pumpSlot(tester, slotData(minParticipants: 1, quantity: 1));
    expect(find.textContaining('Minimum '), findsNothing);
    expect(find.textContaining('If the minimum is not reached'), findsNothing);
    expect(find.textContaining('Quantity per user'), findsNothing);
  });

  testWidgets('minimum progress appears when the minimum exceeds one',
      (tester) async {
    await pumpSlot(tester, slotData(minParticipants: 2));
    expect(find.text('Minimum 2 needed: 1/2'), findsOneWidget);
    expect(
        find.textContaining('If the minimum is not reached'), findsOneWidget);
  });

  testWidgets(
      'share action includes title, final discount, deadline, and slot id',
      (tester) async {
    String? sharedText;
    await pumpSlot(
      tester,
      slotData(),
      shareText: (text) async {
        sharedText = text;
      },
    );
    await tester.tap(find.byTooltip('Share slot'));
    await tester.pumpAndSettle();
    expect(
        sharedText, contains('Join my slot for Sample item on BuyTogether.'));
    expect(sharedText, contains('Discount grows up to 1.50% by '));
    expect(sharedText, contains('Slot ID: slot-1'));
  });

  test('countdown formatting and zero state', () {
    expect(
      SlotCountdown.formatRemaining(
          const Duration(days: 4, hours: 11, minutes: 20, seconds: 5)),
      '4d 11h 20m 05s left',
    );
    expect(SlotCountdown.formatRemaining(Duration.zero), 'Closing…');
  });

  testWidgets('countdown stops and calls its callback once at zero',
      (tester) async {
    var reachedZero = 0;
    var fakeNow = DateTime.now();
    final deadline = fakeNow.add(const Duration(milliseconds: 500));
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SlotCountdown(
          deadline: deadline,
          clockOffset: Duration.zero,
          onReachedZero: () => reachedZero++,
          now: () => fakeNow,
        ),
      ),
    ));
    fakeNow = deadline;
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Closing…'), findsOneWidget);
    expect(reachedZero, 1);
    await tester.pump(const Duration(seconds: 5));
    expect(reachedZero, 1);
  });
}
