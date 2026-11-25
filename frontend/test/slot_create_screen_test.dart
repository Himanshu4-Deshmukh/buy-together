import 'package:ecom/Screens/slot_create_screen.dart';
import 'package:ecom/core/utils/deadline_format.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> pumpCreate(WidgetTester tester,
    {String category = 'Electronics'}) async {
  tester.view.physicalSize = const Size(900, 1500);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(MaterialApp(
    home: SlotCreateScreen(
      categoryId: 'category-1',
      categoryName: category,
      fetchDiscountConfig: () async => {
        'discountStartsPercent': 1.0,
      },
    ),
  ));
  await tester.pumpAndSettle();
}

String dateAfterIstDays(int days) {
  final ist = DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));
  return formatBuyingPeriodEndDate(
    lastJoinDate: DateTime(ist.year, ist.month, ist.day + days)
        .toIso8601String()
        .substring(0, 10),
  );
}

void main() {
  testWidgets('defaults to 7 days and shows the corresponding period end',
      (tester) async {
    await pumpCreate(tester);
    expect(find.text('7 days'), findsOneWidget);
    expect(find.text('Buying period ends on ${dateAfterIstDays(7)} · 7 days'),
        findsOneWidget);
    expect(
        find.text(
            'Discount starts at 1% and grows every day during the buying period'),
        findsOneWidget);
    expect(find.byType(TimePickerDialog), findsNothing);
  });

  testWidgets('each preset updates the last date row', (tester) async {
    await pumpCreate(tester);
    for (final days in [7, 15, 30]) {
      final chip = find.text('$days days');
      await tester.tap(chip);
      await tester.pumpAndSettle();
      expect(
          find.text(
              'Buying period ends on ${dateAfterIstDays(days)} · $days days'),
          findsOneWidget);
    }
  });

  testWidgets('Pick end date opens a date picker only', (tester) async {
    await pumpCreate(tester);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Pick end date'));
    await tester.pumpAndSettle();
    expect(find.byType(DatePickerDialog), findsOneWidget);
    expect(find.byType(TimePickerDialog), findsNothing);
  });

  testWidgets('one-word product name shows guidance and keeps Create disabled',
      (tester) async {
    await pumpCreate(tester);
    await tester.enterText(find.byType(TextFormField).first, 'Asus');
    await tester.pumpAndSettle();
    expect(find.text('Please write brand and model, e.g. Asus TUF F15'),
        findsOneWidget);
    final button = tester
        .widget<FilledButton>(find.widgetWithText(FilledButton, 'Create slot'));
    expect(button.onPressed, isNull);
  });

  testWidgets('placeholder follows category and there is no brand/model field',
      (tester) async {
    await pumpCreate(tester, category: 'Vehicles');
    expect(find.text('e.g. Honda Activa 6G'), findsOneWidget);
    expect(find.textContaining('Brand / model'), findsNothing);
    expect(find.textContaining('Quantity per user'), findsNothing);
  });

  testWidgets('no rendered text contains a clock time', (tester) async {
    await pumpCreate(tester);
    final texts = tester
        .widgetList<Text>(find.byType(Text))
        .map((text) => text.data ?? '')
        .join(' ');
    expect(RegExp(r'\b(?:AM|PM)\b|\b\d{1,2}:\d{2}\b').hasMatch(texts), isFalse);
  });
}
