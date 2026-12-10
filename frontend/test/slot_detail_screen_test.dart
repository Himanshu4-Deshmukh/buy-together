import 'package:ecom/Screens/slot_detail_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

Map<String, dynamic> slotData({
  String status = 'OPEN',
  bool isMember = false,
  String? myBookingId,
  int minParticipants = 1,
  int quantity = 1,
  String? cancelReason,
}) {
  final now = DateTime.now();
  final nowIst = now.toUtc().add(const Duration(hours: 5, minutes: 30));
  final lastJoinDate = DateTime(nowIst.year, nowIst.month, nowIst.day + 7);
  final endAt = now.add(const Duration(days: 7));
  return {
    '_id': 'slot-1',
    'status': status,
    'productName': 'Sample item',
    'linkedProductName': null,
    'linkedProductDescription': null,
    'categoryId': {'name': 'Electronics'},
    'city': 'Pune',
    'createdAt': now.toIso8601String(),
    'deadline': endAt.toIso8601String(),
    'lastJoinDate':
        '${lastJoinDate.year.toString().padLeft(4, '0')}-${lastJoinDate.month.toString().padLeft(2, '0')}-${lastJoinDate.day.toString().padLeft(2, '0')}',
    'serverTime': now.toIso8601String(),
    'discountRevealDelayDays': 7,
    'discountRevealAt': now.add(const Duration(days: 7)).toIso8601String(),
    'currentDiscountPercent': 1.1,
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
  setUpAll(() async {
    await initializeDateFormatting('en_IN');
  });

  testWidgets('not joined open slot shows Join slot', (tester) async {
    await pumpSlot(tester, slotData());
    expect(find.text('Join slot'), findsOneWidget);
    expect(find.text("You're in ✓"), findsNothing);
    expect(find.text('Your discount today'), findsOneWidget);
    expect(find.text('1.10%'), findsOneWidget);
    expect(find.text('Grows every day'), findsOneWidget);
    expect(find.textContaining('Day '), findsNothing);
    expect(find.textContaining('After the buying period ends'), findsOneWidget);
    expect(find.textContaining('1.50%'), findsNothing);
  });

  testWidgets('joined open slot shows membership and leave action',
      (tester) async {
    await pumpSlot(tester, slotData(isMember: true));
    expect(find.text("You're in ✓"), findsOneWidget);
    expect(find.text('Leave slot'), findsOneWidget);
    expect(find.text('Your discount today'), findsOneWidget);
  });

  testWidgets('closed slot with a booking offers View my booking',
      (tester) async {
    await pumpSlot(tester,
        slotData(status: 'CLOSED', isMember: false, myBookingId: 'booking-1'));
    expect(find.text('What happens next'), findsNothing);
    expect(find.text('View my booking'), findsOneWidget);
    expect(find.text('Join slot'), findsNothing);
    expect(
        find.textContaining(
            'Buying period ended. Your final discount will appear in My Bookings by'),
        findsOneWidget);
    expect(find.textContaining('1.50%'), findsNothing);
  });

  testWidgets('automobile slot shows the dedicated next-steps overview',
      (tester) async {
    final slot = slotData(status: 'CLOSED', myBookingId: 'booking-1')
      ..['categoryId'] = {'name': 'Automobile', 'slug': 'automobile'}
      ..['automobileFlowEnabled'] = true;
    await pumpSlot(tester, slot);

    expect(find.text('What happens next'), findsOneWidget);
    expect(find.text('Booking received'), findsOneWidget);
    expect(find.text('Delivery'), findsOneWidget);
    expect(find.text('Your discount today'), findsOneWidget);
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

  testWidgets('slot detail renders no clock time or deadline wording',
      (tester) async {
    await pumpSlot(tester, slotData());
    final renderedText = tester
        .widgetList<Text>(find.byType(Text))
        .map((text) => text.data ?? '')
        .join(' ');
    expect(renderedText.toLowerCase(), isNot(contains('deadline')));
    expect(RegExp(r'\b(?:AM|PM)\b|\b\d{1,2}:\d{2}\b').hasMatch(renderedText),
        isFalse);
  });

  testWidgets(
      'share action includes the product and direct slot link without discount',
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
    expect(sharedText, contains('Join my slot for Sample item on BuyTogether'));
    expect(sharedText, contains('buytogether://slots/slot-1'));
    expect(sharedText, isNot(contains('%')));
  });

  test('countdown formatting and zero state', () {
    expect(
      SlotCountdown.formatRemaining(
          const Duration(days: 4, hours: 11, minutes: 20, seconds: 5)),
      '4d 11h 20m 05s left',
    );
    expect(SlotCountdown.formatRemaining(Duration.zero), 'Buying period ended');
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
    expect(find.text('Buying period ended'), findsOneWidget);
    expect(reachedZero, 1);
    await tester.pump(const Duration(seconds: 5));
    expect(reachedZero, 1);
  });
}
