import 'package:dio/dio.dart';
import 'package:ecom/Services/Providers/auth.provider.dart';
import 'package:ecom/Screens/home_screen.dart';
import 'package:ecom/app_theme.dart';
import 'package:ecom/core/network/api_client.dart';
import 'package:ecom/core/network/workflow_realtime_client.dart';
import 'package:ecom/ui/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('home header, hero, and four categories fit phone widths',
      (tester) async {
    FlutterSecureStorage.setMockInitialValues({});
    final auth = AuthProvider(authToken: 'widget-test-token');
    final api = ApiClient.instance.dio;
    final mockApi = InterceptorsWrapper(
      onRequest: (options, handler) {
        final data = switch (options.path) {
          '/api/v1/categories' => [
              {'_id': 'auto', 'name': 'Automobile', 'slug': 'automobile'},
              {
                '_id': 'property',
                'name': 'Property',
                'slug': 'property-buying',
              },
              {
                '_id': 'electronics',
                'name': 'Electronics & Gadgets',
                'slug': 'electronics-gadgets',
              },
              {
                '_id': 'construction',
                'name': 'Construction Material',
                'slug': 'construction-material',
              },
              {'_id': 'fashion', 'name': 'Fashion', 'slug': 'fashion'},
              {
                '_id': 'home',
                'name': 'Home & Furniture',
                'slug': 'home-furniture',
              },
              {'_id': 'machinery', 'name': 'Machinery', 'slug': 'machinery'},
            ],
          '/api/v1/properties' => {
              'items': [
                {
                  '_id': 'property-1',
                  'type': 'flat',
                  'title': 'First property',
                  'locality': 'Nagpur',
                  'city': 'Nagpur',
                  'areaSqFt': 1200,
                  'description': 'A bright apartment near the city center.',
                  'images': [],
                },
                {
                  '_id': 'property-2',
                  'type': 'flat',
                  'title': 'Second property',
                  'locality': 'Nagpur',
                  'city': 'Nagpur',
                  'areaSqFt': 1450,
                  'description': 'A spacious apartment in a quiet area.',
                  'images': [],
                },
              ],
            },
          '/api/v1/slots/mine' => {
              'items': [
                {
                  '_id': 'slot-1',
                  'productName': 'Phone group',
                  'city': 'Nagpur',
                  'currentDiscountPercent': 2.5,
                  'deadline': DateTime.now()
                      .add(const Duration(days: 1))
                      .toIso8601String(),
                  'status': 'OPEN',
                },
                {
                  '_id': 'slot-2',
                  'productName': 'Bike group',
                  'city': 'Nagpur',
                  'currentDiscountPercent': 1.5,
                  'deadline': DateTime.now()
                      .add(const Duration(days: 2))
                      .toIso8601String(),
                  'status': 'OPEN',
                },
              ],
            },
          _ => <dynamic>[],
        };
        handler.resolve(Response(requestOptions: options, data: data));
      },
    );
    api.interceptors.add(mockApi);
    addTearDown(() {
      api.interceptors.remove(mockApi);
      auth.dispose();
      WorkflowRealtimeClient.instance.disconnect();
      tester.binding.setSurfaceSize(null);
    });

    for (final width in [320.0, 360.0, 390.0, 430.0]) {
      await tester.binding.setSurfaceSize(Size(width, 800));
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: auth,
          child: MaterialApp(
            theme: AppTheme.appTHeme,
            home: const HomeScreen(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      final layoutException = tester.takeException();
      expect(
        layoutException,
        isNull,
        reason: 'width: $width, error: $layoutException',
      );
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is RichText && widget.text.toPlainText() == 'BuyTogether',
        ),
        findsOneWidget,
        reason: 'Brand name stays on one line at width: $width',
      );
      expect(find.text('Big buys. Better prices.'), findsOneWidget);
      expect(
        find.text(
          'Join a slot and unlock a better discount with\nevery passing day.',
        ),
        findsOneWidget,
      );
      expect(find.text('Explore slots'), findsNothing);
      expect(find.byType(TextField), findsOneWidget);
      expect(tester.widget<TextField>(find.byType(TextField)).maxLines, 1);
      final sharedCardHeight = AppDimensions.homeFeatureCardHeight;
      expect(
        tester.getSize(find.byKey(const ValueKey('home-hero-banner'))).height,
        sharedCardHeight,
      );
      expect(
        tester
            .getSize(find.byKey(const ValueKey('featured-property-property-1')))
            .height,
        sharedCardHeight,
        reason: 'Featured property card matches the shared mobile height',
      );
      final categoryCardSize = tester
          .getSize(find.byKey(const ValueKey('home-category-automobile')));
      expect(categoryCardSize.height, categoryCardSize.width);
      expect(
        tester.getSize(find.byKey(const ValueKey('my-slot-slot-1'))).height,
        100,
      );
      expect(
        tester
            .getSize(find.byKey(const ValueKey('featured-property-property-1')))
            .width,
        width < 360 ? width - 119 : 241,
      );
      final secondImageRect = tester.getRect(
        find.byKey(const ValueKey('featured-property-image-property-2')),
      );
      expect(secondImageRect.left, lessThan(width));
      expect(
        secondImageRect.right,
        lessThanOrEqualTo(width - 8),
        reason:
            'The full second property image has an 8dp edge margin at $width dp',
      );
      expect(
        secondImageRect.right.clamp(0, width) - secondImageRect.left,
        greaterThan(40),
        reason: 'The next property image peeks into view at $width dp',
      );
      expect(find.byType(BottomNavigationBar), findsOneWidget);
      expect(
        tester
            .getSize(
              find.descendant(
                of: find.byKey(const ValueKey('home-search-control')),
                matching: find.byType(InputDecorator),
              ),
            )
            .height,
        tester.getSize(find.byKey(const ValueKey('home-city-control'))).height,
        reason:
            'Visible search field and city controls have matching heights at $width dp',
      );
      expect(find.text('Shop by category'), findsOneWidget);
      expect(find.text('My slots'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Shop by category')).dy,
        lessThan(tester.getTopLeft(find.text('My slots')).dy),
        reason: 'Categories appear before My Slots at $width dp',
      );
      final firstSlot = find.text('Phone group');
      final secondSlot = find.text('Bike group');
      expect(firstSlot, findsOneWidget);
      expect(secondSlot, findsOneWidget);
      expect(
        tester.getTopLeft(firstSlot).dy,
        closeTo(tester.getTopLeft(secondSlot).dy, 1),
        reason: 'Two slot cards share a row at $width dp',
      );
      final slotCardBottom =
          tester.getRect(find.byKey(const ValueKey('my-slot-slot-1'))).bottom;
      final bottomNavigationTop =
          tester.getRect(find.byType(BottomNavigationBar)).top;
      expect(
        slotCardBottom + 4,
        lessThanOrEqualTo(bottomNavigationTop),
        reason:
            'My Slots cards keep their bottom corners and shadow above navigation at $width dp',
      );

      final categoryGrid = find.byType(GridView);
      expect(categoryGrid, findsOneWidget, reason: 'width: $width');
      for (final name in [
        'Automobile',
        'Properties',
        'Electronics',
        'Construction Material',
      ]) {
        expect(
          find.descendant(of: categoryGrid, matching: find.text(name)),
          findsOneWidget,
          reason: 'Category $name is visible at width: $width',
        );
      }
      const categoryImages = {
        'automobile': 'Assets/category/automobile.png',
        'property-buying': 'Assets/category/properties.png',
        'electronics-gadgets': 'Assets/category/electronics.png',
        'construction-material': 'Assets/category/construction_material.png',
      };
      const categoryLabels = {
        'automobile': 'Automobile',
        'property-buying': 'Properties',
        'electronics-gadgets': 'Electronics',
        'construction-material': 'Construction Material',
      };
      for (final entry in categoryImages.entries) {
        final card = find.byKey(ValueKey('home-category-${entry.key}'));
        final cardRect = tester.getRect(card);
        expect(cardRect.height, cardRect.width);
        expect(
          tester
              .widget<AppCard>(find.descendant(
                of: card,
                matching: find.byType(AppCard),
              ))
              .color,
          AppColors.emerald,
        );
        final label = find.descendant(
          of: categoryGrid,
          matching: find.text(categoryLabels[entry.key]!),
        );
        expect(tester.getTopLeft(label).dy, greaterThan(cardRect.bottom));
        final image = tester.widget<Image>(
          find.byKey(ValueKey('home-category-image-${entry.key}')),
        );
        expect((image.image as AssetImage).assetName, entry.value);
        expect(image.fit, BoxFit.contain);
        expect(image.alignment, Alignment.center);
      }

      final categoryTops = [
        'Automobile',
        'Properties',
        'Electronics',
        'Construction Material',
      ].map((name) {
        return tester
            .getTopLeft(
              find.descendant(of: categoryGrid, matching: find.text(name)),
            )
            .dy;
      });
      expect(
          categoryTops.reduce((a, b) => a > b ? a : b) -
              categoryTops.reduce((a, b) => a < b ? a : b),
          lessThan(1));
    }

    final createButton = find.text('Create');
    await tester.scrollUntilVisible(
      createButton,
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(createButton);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(ListTile), findsNWidgets(4));
    for (final name in [
      'Automobile',
      'Properties',
      'Electronics & Gadgets',
      'Construction Material',
    ]) {
      expect(find.text(name), findsOneWidget);
    }
    expect(find.text('Fashion'), findsNothing);
    expect(find.text('Home & Furniture'), findsNothing);
    expect(find.text('Machinery'), findsNothing);
  });
}
