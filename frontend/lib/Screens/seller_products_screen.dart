import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../app_colors.dart';
import '../core/network/api_client.dart';

class SellerProductsScreen extends StatefulWidget {
  const SellerProductsScreen({super.key});
  @override
  State<SellerProductsScreen> createState() => _SellerProductsScreenState();
}

class _SellerProductsScreenState extends State<SellerProductsScreen> {
  List<Map<String, dynamic>> _products = [];
  bool _loading = true;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final rows = await ApiClient.instance.list('/sellers/products');
      if (mounted)
        setState(() {
          _products = rows
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
          _loading = false;
        });
    } on DioException catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      final body = e.response?.data;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(body is Map
              ? body['message']?.toString() ?? 'Sign in again.'
              : 'Sign in again.')));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      backgroundColor: const Color(0xffF6F7F5),
      appBar: AppBar(
          title: const Text('My products'),
          backgroundColor: const Color(0xffF6F7F5),
          actions: [
            IconButton(
                onPressed: () =>
                    Navigator.pushNamed(context, '/seller/products/create')
                        .then((_) => _load()),
                icon: const Icon(Icons.add))
          ]),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _products.isEmpty
              ? Center(
                  child: FilledButton.icon(
                      onPressed: () => Navigator.pushNamed(
                              context, '/seller/products/create')
                          .then((_) => _load()),
                      icon: const Icon(Icons.add),
                      label: const Text('Add your first product')))
              : ListView.builder(
                  padding: const EdgeInsets.all(14),
                  itemCount: _products.length,
                  itemBuilder: (_, i) {
                    final p = _products[i];
                    final images =
                        p['images'] is List ? p['images'] as List : const [];
                    return Card(
                        color: Colors.white,
                        child: ListTile(
                            leading: images.isEmpty
                                ? const Icon(Icons.inventory_2_outlined)
                                : Image.network(images.first.toString(),
                                    width: 48,
                                    errorBuilder: (_, __, ___) =>
                                        const Icon(Icons.inventory_2_outlined)),
                            title: Text(p['name']?.toString() ?? ''),
                            subtitle: Text(
                                '₹${p['regularPrice'] ?? '—'} · ${p['status'] ?? ''}'),
                            trailing: IconButton(
                                onPressed: () async {
                                  try {
                                    await ApiClient.instance.patch(
                                        '/products/${p['_id']}/availability',
                                        data: {
                                          'active': p['status'] == 'INACTIVE'
                                        });
                                    _load();
                                  } catch (_) {}
                                },
                                icon: Icon(p['status'] == 'INACTIVE'
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined))));
                  }));
}

class SellerProductCreateScreen extends StatefulWidget {
  const SellerProductCreateScreen({super.key});
  @override
  State<SellerProductCreateScreen> createState() =>
      _SellerProductCreateScreenState();
}

class _SellerProductCreateScreenState extends State<SellerProductCreateScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController(),
      _brand = TextEditingController(),
      _description = TextEditingController(),
      _price = TextEditingController(),
      _stock = TextEditingController(text: '1'),
      _city = TextEditingController(),
      _images = TextEditingController();
  List<Map<String, dynamic>> _categories = [];
  String? _category;
  bool _loading = true, _saving = false;
  @override
  void initState() {
    super.initState();
    _loadCategories();
  }

  @override
  void dispose() {
    _name.dispose();
    _brand.dispose();
    _description.dispose();
    _price.dispose();
    _stock.dispose();
    _city.dispose();
    _images.dispose();
    super.dispose();
  }

  Future<void> _loadCategories() async {
    try {
      final list = await ApiClient.instance.list('/categories');
      if (mounted)
        setState(() {
          _categories = list
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
          _category =
              _categories.isEmpty ? null : _categories.first['_id']?.toString();
          _loading = false;
        });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate() || _category == null) return;
    setState(() => _saving = true);
    try {
      await ApiClient.instance.post('/products', data: {
        'categoryId': _category,
        'name': _name.text.trim(),
        'description': _description.text.trim(),
        'brand': _brand.text.trim(),
        'regularPrice': double.parse(_price.text),
        'stockQuantity': int.parse(_stock.text),
        'city': _city.text.trim(),
        'images': _images.text
            .split(',')
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList()
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Product sent for review.')));
        Navigator.pop(context, true);
      }
    } on DioException catch (e) {
      if (mounted) {
        final b = e.response?.data;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(b is Map
                ? b['message']?.toString() ?? 'Could not save product.'
                : 'Could not save product.')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      backgroundColor: const Color(0xffF6F7F5),
      appBar: AppBar(
          title: const Text('Add a product'),
          backgroundColor: const Color(0xffF6F7F5)),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Form(
              key: _form,
              child: ListView(padding: const EdgeInsets.all(18), children: [
                DropdownButtonFormField<String>(
                    value: _category,
                    items: _categories
                        .map((e) => DropdownMenuItem(
                            value: e['_id']?.toString(),
                            child: Text(e['name']?.toString() ?? '')))
                        .toList(),
                    onChanged: (v) => setState(() => _category = v),
                    decoration: _dec('Category')),
                const SizedBox(height: 10),
                _field(_name, 'Product name'),
                const SizedBox(height: 10),
                _field(_description, 'Description', maxLines: 3),
                const SizedBox(height: 10),
                _field(_brand, 'Brand', required: false),
                const SizedBox(height: 10),
                _field(_price, 'Regular price', numeric: true),
                const SizedBox(height: 10),
                _field(_stock, 'Stock quantity', numeric: true, integer: true),
                const SizedBox(height: 10),
                _field(_city, 'City'),
                const SizedBox(height: 10),
                _field(_images, 'Image URLs (comma separated)',
                    required: false),
                const SizedBox(height: 16),
                SizedBox(
                    height: 50,
                    child: FilledButton(
                        onPressed: _saving ? null : _save,
                        style: FilledButton.styleFrom(
                            backgroundColor: AppColors.primaryGreenColor),
                        child: _saving
                            ? const CircularProgressIndicator(
                                color: Colors.white)
                            : const Text('Submit product')))
              ])));
  InputDecoration _dec(String l) => InputDecoration(
      labelText: l,
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none));
  Widget _field(TextEditingController c, String l,
          {bool required = true,
          bool numeric = false,
          bool integer = false,
          int maxLines = 1}) =>
      TextFormField(
          controller: c,
          maxLines: maxLines,
          keyboardType: numeric
              ? const TextInputType.numberWithOptions(decimal: true)
              : TextInputType.text,
          decoration: _dec(l),
          validator: (v) {
            if (required && (v == null || v.trim().isEmpty)) return 'Required';
            if (numeric &&
                v != null &&
                v.isNotEmpty &&
                double.tryParse(v) == null) return 'Enter a number';
            if (integer && v != null && v.isNotEmpty && int.tryParse(v) == null)
              return 'Enter a whole number';
            return null;
          });
}
