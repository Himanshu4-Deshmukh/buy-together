import 'package:flutter/material.dart';

import '../app_colors.dart';
import '../core/network/api_client.dart';

class ProductsScreen extends StatefulWidget {
  const ProductsScreen(
      {super.key, required this.categoryName, this.initialSearch = ''});
  final String categoryName;
  final String initialSearch;
  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends State<ProductsScreen> {
  final _search = TextEditingController();
  List<Map<String, dynamic>> _products = [];
  bool _loading = true;
  String? _error;
  @override
  void initState() {
    super.initState();
    _search.text = widget.initialSearch;
    _load(search: widget.initialSearch);
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load({String? search}) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      Map<String, dynamic>? query;
      if (widget.categoryName.isNotEmpty) {
        final categories = await ApiClient.instance.list('/categories');
        final matches = categories
            .whereType<Map>()
            .where((item) =>
                item['name']?.toString().toLowerCase() ==
                widget.categoryName.toLowerCase())
            .toList();
        final match = matches.isEmpty ? null : matches.first;
        if (match != null) query = {'categoryId': match['_id']};
      }
      if (search != null && search.trim().isNotEmpty)
        query = {...?query, 'search': search.trim()};
      final result = await ApiClient.instance.list('/products', query: query);
      if (!mounted) return;
      setState(() {
        _products = result
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        _loading = false;
      });
    } catch (_) {
      if (mounted)
        setState(() {
          _loading = false;
          _error =
              'Could not load products. Check your connection and try again.';
        });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xffF6F7F5),
        appBar: AppBar(
            title: Text(widget.categoryName.isEmpty
                ? 'Explore products'
                : widget.categoryName),
            backgroundColor: const Color(0xffF6F7F5)),
        body: Column(children: [
          Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: TextField(
                  controller: _search,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (value) => _load(search: value),
                  decoration: InputDecoration(
                      hintText: 'Search products and brands',
                      prefixIcon: const Icon(Icons.search,
                          color: AppColors.primaryGreenColor),
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none)))),
          Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null
                      ? Center(
                          child:
                              Column(mainAxisSize: MainAxisSize.min, children: [
                          Text(_error!),
                          TextButton(
                              onPressed: () => _load(search: _search.text),
                              child: const Text('Try again'))
                        ]))
                      : _products.isEmpty
                          ? const Center(child: Text('No products found.'))
                          : GridView.builder(
                              padding: const EdgeInsets.fromLTRB(14, 4, 14, 20),
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                      crossAxisCount: 2,
                                      crossAxisSpacing: 12,
                                      mainAxisSpacing: 12,
                                      childAspectRatio: .72),
                              itemCount: _products.length,
                              itemBuilder: (_, i) =>
                                  _productCard(_products[i]))),
        ]),
      );
  Widget _productCard(Map<String, dynamic> product) {
    final images =
        product['images'] is List ? product['images'] as List : const [];
    final seller =
        product['sellerId'] is Map ? product['sellerId']['businessName'] : null;
    return InkWell(
        onTap: () => Navigator.pushNamed(context, '/products/detail',
            arguments: product['_id']),
        borderRadius: BorderRadius.circular(16),
        child: Container(
            decoration: BoxDecoration(
                color: Colors.white, borderRadius: BorderRadius.circular(16)),
            clipBehavior: Clip.antiAlias,
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                  child: SizedBox(
                      width: double.infinity,
                      child: images.isEmpty
                          ? const Icon(Icons.inventory_2_outlined,
                              color: Color(0xff87958A), size: 48)
                          : Image.network(images.first.toString(),
                              fit: BoxFit.contain,
                              errorBuilder: (_, __, ___) => const Icon(
                                  Icons.inventory_2_outlined,
                                  color: Color(0xff87958A),
                                  size: 48)))),
              Padding(
                  padding: const EdgeInsets.fromLTRB(11, 7, 11, 12),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(product['name']?.toString() ?? '',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 13)),
                        if (seller != null)
                          Text(seller.toString(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  color: Color(0xff7D867F), fontSize: 11)),
                        const SizedBox(height: 3),
                        Text(
                            '₹${(product['regularPrice'] as num?)?.toStringAsFixed(0) ?? '—'}',
                            style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                color: AppColors.primaryGreenColor))
                      ])),
            ])));
  }
}
