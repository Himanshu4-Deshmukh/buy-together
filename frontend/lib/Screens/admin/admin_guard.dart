import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../Services/Providers/auth.provider.dart';
import 'access_screen.dart';

class AdminGuard extends StatelessWidget {
  const AdminGuard({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    if (auth.isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (!auth.isAdmin) return const AccessDeniedScreen();
    return child;
  }
}
