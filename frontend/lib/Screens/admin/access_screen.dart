import 'package:flutter/material.dart';

import '../../ui/design_system.dart';

class AccessDeniedScreen extends StatelessWidget {
  const AccessDeniedScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Access Denied'),
      leading: IconButton(
        icon: const Icon(Icons.arrow_back),
        onPressed: () => Navigator.pop(context),
      ),
    ),
    body: Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            AppIcons.alert,
            size: 80,
            color: AppColors.error,
          ),
          const SizedBox(height: AppSpacing.md),
          const Text(
            'Access Denied',
            style: TextStyle(
              color: AppColors.error,
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          const Text(
            'You do not have administrator privileges to access this page.',
            style: TextStyle(color: AppColors.bodyColor, fontSize: 16),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.md),
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Go Back'),
          ),
        ],
      ),
    ),
  );
}