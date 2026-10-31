import 'package:flutter/material.dart';

import '../app_colors.dart';
import '../core/network/api_client.dart';

class WishlistScreen extends StatefulWidget {
  const WishlistScreen({super.key});

  @override
  State<WishlistScreen> createState() => _WishlistScreenState();
}

class _WishlistScreenState extends State<WishlistScreen> {
  List<Map<String, dynamic>> _products = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final rows = await ApiClient.instance.list('/users/me/wishlist');
      if (!mounted) return;
      setState(() {
        _products = rows
            .whereType<Map>()
            .map((row) => Map<String, dynamic>.from(row))
            .toList();
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _remove(String id) async {
    await ApiClient.instance.delete('/users/me/wishlist/$id');
    if (mounted) setState(() => _products.removeWhere((p) => p['_id'] == id));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xffF6F7F5),
        appBar: AppBar(
            title: const Text('Wishlist'),
            backgroundColor: const Color(0xffF6F7F5)),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _products.isEmpty
                ? const Center(
                    child: Text('Products you save will appear here.'))
                : ListView.builder(
                    padding: const EdgeInsets.all(14),
                    itemCount: _products.length,
                    itemBuilder: (context, index) {
                      final product = _products[index];
                      final images = product['images'] is List
                          ? product['images'] as List
                          : const [];
                      final id = product['_id'].toString();
                      return Card(
                        color: Colors.white,
                        child: ListTile(
                          leading: images.isEmpty
                              ? const Icon(Icons.inventory_2_outlined)
                              : Image.network(images.first.toString(),
                                  width: 48,
                                  errorBuilder: (_, __, ___) =>
                                      const Icon(Icons.inventory_2_outlined)),
                          title: Text(product['name']?.toString() ?? ''),
                          subtitle: Text(
                              '₹${product['regularPrice'] ?? '—'} · ${product['city'] ?? ''}'),
                          onTap: () => Navigator.pushNamed(
                              context, '/products/detail',
                              arguments: id),
                          trailing: IconButton(
                              tooltip: 'Remove from wishlist',
                              color: AppColors.primaryGreenColor,
                              onPressed: () => _remove(id),
                              icon: const Icon(Icons.favorite)),
                        ),
                      );
                    }),
      );
}
