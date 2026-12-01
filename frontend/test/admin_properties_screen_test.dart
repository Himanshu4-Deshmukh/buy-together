import 'dart:async';
import 'dart:typed_data';

import 'package:ecom/Screens/admin/admin_properties_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:ecom/Services/Providers/auth.provider.dart';

class FakeAdminPropertiesRepository implements AdminPropertiesRepository {
  bool fail = false;
  int listCalls = 0;
  Completer<Map<String, dynamic>>? pendingList;
  List<Map<String, dynamic>> items = [];
  final Map<String, dynamic> saved = {'_id': 'property-1'};

  @override
  Future<Map<String, dynamic>> list({String? status}) {
    listCalls++;
    if (pendingList != null) return pendingList!.future;
    if (fail) return Future.error(StateError('network error'));
    final filtered = status == null || status.isEmpty
        ? items
        : items.where((item) => item['status'] == status).toList();
    return Future.value({'items': filtered});
  }

  @override
  Future<Map<String, dynamic>> save(
    Map<String, dynamic> data, {
    String? id,
  }) async =>
      saved;

  @override
  Future<void> delete(String id) async {}

  @override
  Future<void> uploadImage(String id, Uint8List bytes, String filename) async {}

  @override
  Future<void> removeImage(String id, String imageUrl) async {}
}

Future<Widget> _host(AdminPropertiesRepository repository) async {
  final auth = AuthProvider(
    authToken: 'test-token',
    profileLoader: () async => {
      'roles': ['ADMIN'],
    },
  );
  await auth.refreshProfile();
  return ChangeNotifierProvider.value(
    value: auth,
    child: MaterialApp(home: AdminPropertiesScreen(repository: repository)),
  );
}

void main() {
  testWidgets('shows loading while properties are being fetched', (
    tester,
  ) async {
    final repository = FakeAdminPropertiesRepository()
      ..pendingList = Completer<Map<String, dynamic>>();
    await tester.pumpWidget(await _host(repository));

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    repository.pendingList!.complete({'items': []});
    await tester.pumpAndSettle();
    expect(find.text('No properties found.'), findsOneWidget);
  });

  testWidgets('shows the empty state', (tester) async {
    await tester.pumpWidget(await _host(FakeAdminPropertiesRepository()));
    await tester.pumpAndSettle();
    expect(find.text('No properties found.'), findsOneWidget);
    expect(find.text('Add property'), findsOneWidget);
  });

  testWidgets('shows an error and retries loading', (tester) async {
    final repository = FakeAdminPropertiesRepository()..fail = true;
    await tester.pumpWidget(await _host(repository));
    await tester.pumpAndSettle();
    expect(
      find.text('Could not connect. Check your connection and try again.'),
      findsOneWidget,
    );
    expect(find.text('Retry'), findsOneWidget);

    repository.fail = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('No properties found.'), findsOneWidget);
  });

  testWidgets('shows listing data, status, type, featured badge, and price', (
    tester,
  ) async {
    final repository = FakeAdminPropertiesRepository()
      ..items = [
        {
          '_id': 'p-1',
          'type': 'FLAT',
          'title': '2 BHK Flat',
          'locality': 'Dharampeth, Nagpur',
          'priceInr': 4500000,
          'status': 'PUBLISHED',
          'isFeatured': true,
        },
      ];
    await tester.pumpWidget(await _host(repository));
    await tester.pumpAndSettle();

    expect(find.text('2 BHK Flat'), findsOneWidget);
    expect(find.text('Dharampeth, Nagpur'), findsOneWidget);
    expect(find.text('Published'), findsOneWidget);
    expect(find.text('Flat'), findsOneWidget);
    expect(find.text('Featured'), findsOneWidget);
    expect(find.text('₹45 L'), findsOneWidget);
  });

  testWidgets('validates required fields before saving', (tester) async {
    await tester.pumpWidget(await _host(FakeAdminPropertiesRepository()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add property'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Save property'));
    await tester.tap(find.text('Save property'));
    await tester.pumpAndSettle();

    expect(find.text('Title must be at least 3 characters.'), findsOneWidget);
    expect(
      find.text('Locality must be at least 2 characters.'),
      findsOneWidget,
    );
    expect(find.text('Enter a whole-number price.'), findsOneWidget);
    expect(
      find.text('Description must be at least 10 characters.'),
      findsOneWidget,
    );
  });

  testWidgets('hides bedrooms for Plot listings', (tester) async {
    await tester.pumpWidget(await _host(FakeAdminPropertiesRepository()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add property'));
    await tester.pumpAndSettle();
    expect(find.text('Bedrooms'), findsOneWidget);

    await tester.tap(find.text('Plot'));
    await tester.pumpAndSettle();
    expect(find.text('Bedrooms'), findsNothing);
  });
}
