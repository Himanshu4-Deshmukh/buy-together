import 'package:flutter/material.dart';

import '../app_colors.dart';
import '../core/network/api_client.dart';

class ProductDetailsScreen extends StatefulWidget {
  const ProductDetailsScreen({super.key, required this.productId});
  final String productId;
  @override
  State<ProductDetailsScreen> createState() => _ProductDetailsScreenState();
}

class _ProductDetailsScreenState extends State<ProductDetailsScreen> {
  Map<String, dynamic>? _product;
  List<Map<String, dynamic>> _campaigns = [];
  List<Map<String, dynamic>> _reviews = [];
  List<Map<String, dynamic>> _reviewableOrders = [];
  bool _loading = true;
  bool _saved = false;
  bool _savingWishlist = false;
  String? _error;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final result = await Future.wait([
        ApiClient.instance
            .get<Map<String, dynamic>>('/products/${widget.productId}'),
        ApiClient.instance
            .list('/campaigns', query: {'productId': widget.productId}),
        ApiClient.instance.list('/users/me/wishlist'),
        ApiClient.instance
            .get<Map<String, dynamic>>('/products/${widget.productId}/reviews'),
        ApiClient.instance.list('/orders'),
      ]);
      if (!mounted) return;
      setState(() {
        _product =
            Map<String, dynamic>.from((result[0] as dynamic).data as Map);
        _campaigns = (result[1] as List)
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        _saved = (result[2] as List)
            .whereType<Map>()
            .any((item) => item['_id']?.toString() == widget.productId);
        final reviewResult = (result[3] as dynamic).data as Map;
        _reviews = (reviewResult['items'] as List? ?? const [])
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList();
        _reviewableOrders = (result[4] as List)
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .where((order) {
          final campaign = order['campaignId'];
          final boughtProduct = campaign is Map ? campaign['productId'] : null;
          return order['orderStatus'] == 'COMPLETED' &&
              boughtProduct is Map &&
              boughtProduct['_id']?.toString() == widget.productId;
        }).toList();
        _loading = false;
      });
    } catch (_) {
      if (mounted)
        setState(() {
          _loading = false;
          _error = 'Could not load this product.';
        });
    }
  }

  Future<void> _writeReview() async {
    if (_reviewableOrders.isEmpty) return;
    var rating = 5;
    final comment = TextEditingController();
    final submit = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Review this product'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            DropdownButtonFormField<int>(
                value: rating,
                decoration: const InputDecoration(labelText: 'Rating'),
                items: [1, 2, 3, 4, 5]
                    .map((value) => DropdownMenuItem(
                        value: value, child: Text('$value stars')))
                    .toList(),
                onChanged: (value) =>
                    setDialogState(() => rating = value ?? 5)),
            TextField(
                controller: comment,
                maxLines: 3,
                maxLength: 2000,
                decoration: const InputDecoration(labelText: 'Comment')),
          ]),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Cancel')),
            FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Submit')),
          ],
        ),
      ),
    );
    if (submit == true && mounted) {
      try {
        await ApiClient.instance
            .post('/products/${widget.productId}/reviews', data: {
          'orderId': _reviewableOrders.first['_id'],
          'rating': rating,
          'comment': comment.text.trim(),
        });
        await _load();
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Could not submit the review.')));
        }
      }
    }
    comment.dispose();
  }

  Future<void> _toggleWishlist() async {
    if (_savingWishlist) return;
    setState(() => _savingWishlist = true);
    try {
      if (_saved) {
        await ApiClient.instance
            .delete('/users/me/wishlist/${widget.productId}');
      } else {
        await ApiClient.instance.post('/users/me/wishlist/${widget.productId}');
      }
      if (mounted) setState(() => _saved = !_saved);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Sign in to save products to your wishlist.')));
      }
    } finally {
      if (mounted) setState(() => _savingWishlist = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final product = _product;
    return Scaffold(
        backgroundColor: const Color(0xffF6F7F5),
        appBar: AppBar(
            title: const Text('Product details'),
            backgroundColor: const Color(0xffF6F7F5),
            actions: [
              IconButton(
                  tooltip: _saved ? 'Remove from wishlist' : 'Save to wishlist',
                  onPressed: _savingWishlist ? null : _toggleWishlist,
                  icon: Icon(_saved ? Icons.favorite : Icons.favorite_border))
            ]),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null || product == null
                ? Center(child: Text(_error ?? 'Product not found'))
                : _body(product));
  }

  Widget _body(Map<String, dynamic> product) {
    final images =
        product['images'] is List ? product['images'] as List : const [];
    final seller = product['sellerId'] is Map
        ? Map<String, dynamic>.from(product['sellerId'] as Map)
        : <String, dynamic>{};
    final specs = product['specifications'] is Map
        ? Map<String, dynamic>.from(product['specifications'] as Map)
        : <String, dynamic>{};
    return ListView(padding: const EdgeInsets.all(16), children: [
      Container(
          height: 260,
          decoration: BoxDecoration(
              color: Colors.white, borderRadius: BorderRadius.circular(20)),
          clipBehavior: Clip.antiAlias,
          child: images.isEmpty
              ? const Icon(Icons.inventory_2_outlined,
                  size: 72, color: Color(0xff87958A))
              : PageView(
                  children: images
                      .map((image) => Image.network(image.toString(),
                          fit: BoxFit.contain,
                          errorBuilder: (_, __, ___) =>
                              const Icon(Icons.inventory_2_outlined, size: 72)))
                      .toList())),
      const SizedBox(height: 16),
      Text(product['name']?.toString() ?? '',
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 23)),
      if ((product['brand']?.toString() ?? '').isNotEmpty)
        Text(product['brand'].toString(),
            style: const TextStyle(color: Color(0xff68736B))),
      const SizedBox(height: 8),
      Text('₹${(product['regularPrice'] as num?)?.toStringAsFixed(0) ?? '—'}',
          style: const TextStyle(
              color: AppColors.primaryGreenColor,
              fontSize: 21,
              fontWeight: FontWeight.w800)),
      const SizedBox(height: 10),
      Text(product['description']?.toString() ?? '',
          style: const TextStyle(color: Color(0xff59645C))),
      const SizedBox(height: 15),
      _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Seller',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        const SizedBox(height: 7),
        Text(seller['businessName']?.toString() ?? 'Verified showroom'),
        Text(seller['city']?.toString() ?? '',
            style: const TextStyle(color: Color(0xff68736B)))
      ])),
      if (specs.isNotEmpty) ...[
        const SizedBox(height: 12),
        _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Specifications',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 5),
          ...specs.entries.map((e) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(children: [
                Expanded(
                    child: Text(e.key,
                        style: const TextStyle(color: Color(0xff68736B)))),
                Text(e.value.toString(),
                    style: const TextStyle(fontWeight: FontWeight.w600))
              ])))
        ]))
      ],
      const SizedBox(height: 14),
      const Text('Group deals for this product',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
      if (_campaigns.isEmpty)
        const Padding(
            padding: EdgeInsets.symmetric(vertical: 14),
            child: Text('No active group deals right now.',
                style: TextStyle(color: Color(0xff68736B))))
      else
        ..._campaigns.map((campaign) => _card(ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(campaign['title']?.toString() ?? ''),
            subtitle: Text(
                '${campaign['currentEligibleBuyers'] ?? 0} / ${campaign['minimumBuyers'] ?? 0} joined · ${campaign['status']}'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.pushNamed(context, '/campaigns/detail',
                arguments: campaign['_id'])))),
      const SizedBox(height: 14),
      Row(children: [
        const Expanded(
            child: Text('Customer reviews',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18))),
        if (_reviewableOrders.isNotEmpty)
          TextButton(
              onPressed: _writeReview, child: const Text('Write review')),
      ]),
      if (_reviews.isEmpty)
        const Padding(
            padding: EdgeInsets.symmetric(vertical: 10),
            child: Text('No reviews yet.'))
      else
        ..._reviews.map((review) {
          final customer = review['userId'] is Map
              ? (review['userId'] as Map)['fullName']?.toString()
              : null;
          return _card(
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${review['rating'] ?? 0} ★  ${customer ?? 'Buyer'}',
                style: const TextStyle(fontWeight: FontWeight.w700)),
            if ((review['comment']?.toString() ?? '').isNotEmpty) ...[
              const SizedBox(height: 5),
              Text(review['comment'].toString()),
            ]
          ]));
        }),
    ]);
  }

  Widget _card(Widget child) => Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
          color: Colors.white, borderRadius: BorderRadius.circular(17)),
      child: child);
}
