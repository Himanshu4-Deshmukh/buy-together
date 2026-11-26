import 'package:flutter/material.dart';

import '../../core/network/api_client.dart';
import '../../Services/Providers/auth.provider.dart';
import '../../Screens/admin/access_screen.dart';
import '../../ui/design_system.dart';

class AdminCategoriesScreen extends StatefulWidget {
  const AdminCategoriesScreen({super.key});
  @override
  State<AdminCategoriesScreen> createState() => _AdminCategoriesScreenState();
}

class _AdminCategoriesScreenState extends State<AdminCategoriesScreen> {
  bool _loading = true;
  List<dynamic> _categories = [];
  bool _isAdmin = false;

  @override
  void initState() {
    super.initState();
    _checkAdminAndLoad();
  }

  Future<void> _checkAdminAndLoad() async {
    final auth = AuthProvider.of(context);
    if (auth.isAdmin) {
      setState(() => _isAdmin = true);
      await _loadCategories();
    } else {
      if (mounted) {
        Navigator.pushNamedAndRemoveUntil(
          context,
          '/access-denied',
          (_) => false,
        );
      }
    }
  }

  Future<void> _loadCategories() async {
    try {
      final response =
          await ApiClient.instance.get<Map<String, dynamic>>('/admin/categories');
      if (mounted) {
        setState(() => _categories = response.data?['categories'] ?? []);
        _loading = false;
      }
    } catch (_) {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _toggleCategoryActive(String categoryId, bool currentActive) async {
    try {
      await ApiClient.instance.patch(
        '/categories/$categoryId',
        data: {'isActive': !currentActive},
      );
      if (mounted) {
        await _loadCategories();
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to update category status')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Categories'),
      leading: IconButton(
        icon: const Icon(Icons.arrow_back),
        onPressed: () => Navigator.pop(context),
      ),
    ),
    body: _isAdmin
        ? _loading
            ? const Center(child: CircularProgressIndicator())
            : _categories.isEmpty
                ? const Center(child: Text('No categories found'))
                : ListView.builder(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    itemCount: _categories.length,
                    itemBuilder: (context, index) {
      final category = _categories[index];
      return Card(
        margin: const EdgeInsets.only(bottom: AppSpacing.md),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    backgroundColor:
                        AppColors.emerald.withValues(alpha: 0.2),
                    child: Icon(AppIcons.category, color: AppColors.emerald),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          category['name'] ?? 'Unknown',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          category['description'] ?? '',
                          style: TextStyle(
                            color: AppColors.bodyColor.withValues(alpha: 0.7),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (category['isActive'] != true)
                    OutlinedButton.icon(
                      icon: const Icon(Icons.check),
                      label: const Text('Activate'),
                      onPressed: () => _toggleCategoryActive(
                        (category['_id'] ?? category['id']).toString(),
                        false,
                      ),
                    ),
                  if (category['isActive'] == true)
                    OutlinedButton.icon(
                      icon: const Icon(Icons.remove),
                      label: const Text('Deactivate'),
                      onPressed: () => _toggleCategoryActive(
                        (category['_id'] ?? category['id']).toString(),
                        true,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  )
        : AccessDeniedScreen(),
  );
}
