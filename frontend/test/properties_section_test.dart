import 'package:ecom/Widgets/properties_section.dart';
import 'package:ecom/models/property_ad.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _host(Widget child, {TextScaler textScaler = TextScaler.noScaling}) =>
    MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(textScaler: textScaler),
        child: Scaffold(body: child),
      ),
    );

const _testProperties = <PropertyAd>[
  PropertyAd(
    id: 'test-flat',
    type: 'flat',
    title: '2 BHK Flat',
    locality: 'Dharampeth, Nagpur',
    priceInr: 4500000,
    areaSqFt: 1050,
    shortDescription: 'East-facing, 3rd floor, parking and lift.',
    description:
        'East-facing flat on the 3rd floor with covered parking, lift and 24x7 security. Close to schools and the market.',
    isSample: true,
  ),
  PropertyAd(
    id: 'test-plot',
    type: 'plot',
    title: 'Corner plot',
    locality: 'Wardha Road, Nagpur',
    priceInr: 1800000,
    areaSqFt: 1500,
    shortDescription: '30 ft road, clear title, water nearby.',
    description:
        'Corner residential plot with a clear title, a 30 ft road and a water connection nearby.',
  ),
];

void main() {
  testWidgets('shows two featured properties and the Sponsored tag', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(const PropertiesSection(properties: _testProperties)),
    );

    expect(find.text('Featured properties'), findsOneWidget);
    expect(find.text('Sponsored'), findsOneWidget);
    expect(find.text('2 BHK Flat'), findsOneWidget);
    expect(find.text('Corner plot'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('opens the full listing and sample note when a tile is tapped', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(const PropertiesSection(properties: _testProperties)),
    );

    await tester.tap(find.text('2 BHK Flat'));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'East-facing flat on the 3rd floor with covered parking, lift and 24x7 security. Close to schools and the market.',
      ),
      findsOneWidget,
    );
    expect(find.text('Sample listing'), findsOneWidget);
    expect(find.text('Create slot for this property'), findsOneWidget);
  });

  testWidgets('hides the section when the property list is empty', (
    tester,
  ) async {
    await tester.pumpWidget(_host(const PropertiesSection(properties: [])));

    expect(find.text('Featured properties'), findsNothing);
    expect(find.text('Sponsored'), findsNothing);
  });

  testWidgets('shows the flat placeholder when an image asset is missing', (
    tester,
  ) async {
    const property = PropertyAd(
      id: 'missing',
      type: 'flat',
      title: 'Test flat',
      locality: 'Nagpur',
      priceInr: 4500000,
      areaSqFt: 1050,
      shortDescription: 'A sample property.',
      description: 'A full sample description.',
      imageAsset: 'assets/images/properties/not_present.jpg',
      isSample: true,
    );
    await tester.pumpWidget(
      _host(const PropertiesSection(properties: [property])),
    );
    await tester.pump();

    expect(find.byIcon(Icons.apartment_outlined), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('fits a 320px viewport with large text scaling', (tester) async {
    tester.view.physicalSize = const Size(320, 760);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _host(
        const PropertiesSection(properties: _testProperties),
        textScaler: const TextScaler.linear(2),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.text('Sponsored'), findsOneWidget);
  });
}
