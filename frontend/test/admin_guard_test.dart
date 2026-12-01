import 'package:ecom/Screens/admin/access_screen.dart';
import 'package:ecom/Screens/admin/admin_dashboard_screen.dart';
import 'package:ecom/Screens/admin/admin_guard.dart';
import 'package:ecom/Screens/profile_screen.dart';
import 'package:ecom/Services/Providers/auth.provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets('admin sees one console row and the dashboard loads', (
    tester,
  ) async {
    var dashboardLoads = 0;
    final auth = AuthProvider(
      authToken: 'test-token',
      profileLoader: () async => {
        'fullName': 'Admin User',
        'email': 'admin@example.com',
        'roles': ['ADMIN'],
      },
    );
    await auth.refreshProfile();

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: auth,
        child: MaterialApp(
          home: const ProfileScreen(),
          routes: {
            '/admin': (_) => AdminDashboardScreen(
              fetchDashboard: () async {
                dashboardLoads++;
                return {
                  'totals': {'users': 4, 'slots': 2},
                };
              },
            ),
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Admin console'), findsOneWidget);
    await tester.tap(find.text('Admin console'));
    await tester.pumpAndSettle();

    expect(dashboardLoads, 1);
    expect(find.text('Dashboard'), findsAtLeastNWidgets(1));
    expect(find.text('4'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
  });

  testWidgets('non-admin sees access denied in place', (tester) async {
    final auth = AuthProvider(
      authToken: 'test-token',
      profileLoader: () async => {
        'roles': ['CUSTOMER'],
      },
    );
    await auth.refreshProfile();

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: auth,
        child: const MaterialApp(
          home: AdminGuard(child: Text('Admin content')),
        ),
      ),
    );

    expect(find.byType(AccessDeniedScreen), findsOneWidget);
    expect(find.text('Admin content'), findsNothing);
  });

  testWidgets('guard shows a spinner while roles are loading', (tester) async {
    final auth = AuthProvider();

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: auth,
        child: const MaterialApp(
          home: AdminGuard(child: Text('Admin content')),
        ),
      ),
    );

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Admin content'), findsNothing);
    expect(find.byType(AccessDeniedScreen), findsNothing);
  });
}
