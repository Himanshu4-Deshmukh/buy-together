import 'package:ecom/Services/Providers/auth.provider.dart';
import 'package:ecom/Screens/admin/admin_navigation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets('admin menu hides automobile for users without its role',
      (tester) async {
    final auth = AuthProvider(
      profileLoader: () async => {'roles': ['ADMIN']},
    );
    addTearDown(auth.dispose);
    await auth.refreshProfile();

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: auth,
        child: const MaterialApp(
          home: Scaffold(
            bottomNavigationBar: AdminNavigation(currentIndex: 0),
          ),
        ),
      ),
    );

    expect(find.text('Bookings'), findsOneWidget);
    expect(find.text('Automobile'), findsNothing);
  });

  testWidgets('automobile staff role receives only the automobile menu',
      (tester) async {
    final auth = AuthProvider(
      profileLoader: () async => {'roles': ['AUTOMOBILE_DEALER']},
    );
    addTearDown(auth.dispose);
    await auth.refreshProfile();

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: auth,
        child: const MaterialApp(
          home: Scaffold(
            bottomNavigationBar: AdminNavigation(currentIndex: 7),
          ),
        ),
      ),
    );

    expect(find.text('Automobile'), findsOneWidget);
    expect(find.text('Bookings'), findsNothing);
  });
}
