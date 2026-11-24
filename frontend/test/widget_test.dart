import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ecom/Screens/home_screen.dart';
import 'package:ecom/app_theme.dart';
import 'package:ecom/app_colors.dart';
import 'package:ecom/ui/design_system.dart';

void main() {
  test('BuyTogether uses the Material 3 emerald and gold brand theme', () {
    expect(AppTheme.appTHeme.useMaterial3, isTrue);
    expect(AppTheme.appTHeme.colorScheme.primary, AppColors.emerald);
  });

  test('BuyTogether uses the bundled project font', () {
    expect(AppTheme.fontFamily, 'Catamaran');
    expect(AppTheme.appTHeme.textTheme.bodyMedium?.fontFamily, 'Catamaran');
  });

  test('web boot loader uses the branded loading screen', () {
    final html = File('web/index.html').readAsStringSync();
    expect(html, isNot(contains('#FFE141')));
    expect(html, contains('--bt-emerald: #0F3D2E'));
    expect(html, contains('--bt-gold: #C9A24D'));
    expect(html, contains('boot-card'));
  });

  testWidgets('project loading widgets render without overflow',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.appTHeme,
        home: const Scaffold(
          body: Column(
            children: [
              SizedBox(height: 180, child: AppLoadingState(message: 'Loading')),
              SizedBox(height: 120, child: AppCategorySkeletonList()),
              Expanded(
                child: AppSkeletonList(count: 2, itemHeight: 92),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(AppLoadingState), findsOneWidget);
    expect(find.byType(AppCategorySkeletonList), findsOneWidget);
    expect(find.byType(AppSkeletonList), findsOneWidget);
  });

  test('home search suggestions are grouped and ordered by spelling', () {
    final slots = [
      {
        '_id': 'slot-1',
        'productName': 'boAt Airdopes',
        'brandModel': 'boAt',
        'city': 'New Delhi',
      },
      {
        '_id': 'slot-2',
        'productName': 'Apple AirPods',
        'brandModel': 'Apple',
        'city': 'New Delhi',
      },
      {
        '_id': 'slot-3',
        'productName': 'Acer Laptop',
        'brandModel': 'Acer',
        'city': 'New Delhi',
      },
      {
        '_id': 'slot-4',
        'productName': 'Samsung Galaxy',
        'brandModel': 'Samsung',
        'city': 'New Delhi',
      },
    ];

    final suggestions = buildHomeSearchSuggestions(slots, 'a');

    List<String> labelsFor(AppSearchSuggestionKind kind) => suggestions
        .where((suggestion) => suggestion.kind == kind)
        .map((suggestion) => suggestion.label)
        .toList();

    expect(
      suggestions.map((suggestion) => suggestion.kind).toList(),
      [
        ...List.filled(4, AppSearchSuggestionKind.group),
        ...List.filled(4, AppSearchSuggestionKind.brand),
        ...List.filled(4, AppSearchSuggestionKind.product),
      ],
    );
    expect(labelsFor(AppSearchSuggestionKind.group), [
      'Acer Laptop',
      'Apple AirPods',
      'boAt Airdopes',
      'Samsung Galaxy',
    ]);
    expect(labelsFor(AppSearchSuggestionKind.brand), [
      'Acer',
      'Apple',
      'boAt',
      'Samsung',
    ]);
    expect(buildHomeSearchSuggestions(slots, '  '), isEmpty);
  });

  testWidgets('home search autocomplete shows grouped suggestions and selects',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    final selected = <AppSearchSuggestion>[];
    final controller = TextEditingController();
    final focusNode = FocusNode();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.appTHeme,
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: AppSearchAutocomplete(
              controller: controller,
              focusNode: focusNode,
              optionsBuilder: (value) => value.text.isEmpty
                  ? const <AppSearchSuggestion>[]
                  : [
                      const AppSearchSuggestion(
                        kind: AppSearchSuggestionKind.group,
                        label: 'Boat Airdopes',
                        subtitle: 'Group booking · boAt · New Delhi',
                        value: 'slot-1',
                      ),
                      const AppSearchSuggestion(
                        kind: AppSearchSuggestionKind.brand,
                        label: 'boAt',
                        subtitle: 'Boat Airdopes · New Delhi',
                        value: 'boAt',
                      ),
                    ],
              onSubmitted: (_) {},
              onSuggestionSelected: selected.add,
            ),
          ),
        ),
      ),
    );

    await tester.enterText(find.byType(TextField), 'bo');
    await tester.pump();

    expect(find.text('GROUPS'), findsOneWidget);
    expect(find.text('BRANDS'), findsOneWidget);
    final boatTile = find.ancestor(
      of: find.byWidgetPredicate(
        (widget) =>
            widget is RichText && widget.text.toPlainText() == 'Boat Airdopes',
      ),
      matching: find.byType(ListTile),
    );
    expect(boatTile, findsOneWidget);

    await tester.tap(boatTile);
    await tester.pump();

    expect(selected, hasLength(1));
    expect(selected.single.value, 'slot-1');
    controller.dispose();
    focusNode.dispose();
  });
}
