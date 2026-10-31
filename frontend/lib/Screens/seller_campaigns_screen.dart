import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../app_colors.dart';
import '../core/network/api_client.dart';

class SellerCampaignsScreen extends StatefulWidget {
  const SellerCampaignsScreen({super.key});
  @override
  State<SellerCampaignsScreen> createState() => _SellerCampaignsScreenState();
}

class _SellerCampaignsScreenState extends State<SellerCampaignsScreen> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final rows = await ApiClient.instance.list('/sellers/campaigns');
      if (mounted)
        setState(() => _items = rows
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList());
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      backgroundColor: const Color(0xffF6F7F5),
      appBar: AppBar(
          title: const Text('My campaigns'),
          backgroundColor: const Color(0xffF6F7F5),
          actions: [
            IconButton(
                onPressed: () =>
                    Navigator.pushNamed(context, '/seller/campaigns/create')
                        .then((_) => _load()),
                icon: const Icon(Icons.add))
          ]),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _items.isEmpty
              ? Center(
                  child: FilledButton.icon(
                      onPressed: () => Navigator.pushNamed(
                              context, '/seller/campaigns/create')
                          .then((_) => _load()),
                      icon: const Icon(Icons.add),
                      label: const Text('Create a campaign')))
              : ListView.builder(
                  padding: const EdgeInsets.all(14),
                  itemCount: _items.length,
                  itemBuilder: (_, i) {
                    final c = _items[i];
                    final product = c['productId'] is Map
                        ? c['productId']['name']
                        : 'Product';
                    return Card(
                        color: Colors.white,
                        child: ListTile(
                            title: Text(
                                c['title']?.toString() ?? product.toString()),
                            subtitle: Text(
                                '$product · ${c['status']} · ${c['currentEligibleBuyers'] ?? 0}/${c['minimumBuyers'] ?? 0} joined'),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => Navigator.pushNamed(
                                context, '/campaigns/detail',
                                arguments: c['_id'])));
                  }));
}

class SellerCampaignCreateScreen extends StatefulWidget {
  const SellerCampaignCreateScreen({super.key});
  @override
  State<SellerCampaignCreateScreen> createState() =>
      _SellerCampaignCreateScreenState();
}

class _SellerCampaignCreateScreenState
    extends State<SellerCampaignCreateScreen> {
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController(),
      _description = TextEditingController(),
      _min = TextEditingController(text: '5'),
      _max = TextEditingController(text: '10'),
      _price = TextEditingController(),
      _tierBuyers = TextEditingController(),
      _tierPrice = TextEditingController(),
      _location = TextEditingController(),
      _terms = TextEditingController();
  List<Map<String, dynamic>> _products = [];
  String? _productId;
  bool _loading = true, _saving = false;
  DateTime _deadline = DateTime.now().add(const Duration(days: 7));
  @override
  void initState() {
    super.initState();
    _loadProducts();
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _min.dispose();
    _max.dispose();
    _price.dispose();
    _tierBuyers.dispose();
    _tierPrice.dispose();
    _location.dispose();
    _terms.dispose();
    super.dispose();
  }

  Future<void> _loadProducts() async {
    try {
      final rows = await ApiClient.instance.list('/sellers/products');
      final products = rows
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .where((e) => e['status'] == 'ACTIVE')
          .toList();
      if (mounted) setState(() => _products = products);
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate() || _productId == null) return;
    final min = int.parse(_min.text), max = int.parse(_max.text);
    if (max < min) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Maximum buyers must be at least the minimum.')));
      return;
    }
    final tiers = <Map<String, dynamic>>[
      {'buyers': min, 'unitPrice': double.parse(_price.text)}
    ];
    if (_tierBuyers.text.isNotEmpty || _tierPrice.text.isNotEmpty) {
      final n = int.tryParse(_tierBuyers.text),
          p = double.tryParse(_tierPrice.text);
      if (n == null || p == null) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Complete both fields for the second tier.')));
        return;
      }
      tiers.add({'buyers': n, 'unitPrice': p});
    }
    setState(() => _saving = true);
    try {
      await ApiClient.instance.post('/campaigns', data: {
        'productId': _productId,
        'title': _title.text.trim(),
        'description': _description.text.trim(),
        'minimumBuyers': min,
        'maximumBuyers': max,
        'priceTiers': tiers,
        'deadline': _deadline.toUtc().toIso8601String(),
        'location': _location.text.trim(),
        'termsAndConditions': _terms.text.trim()
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Campaign submitted for approval.')));
        Navigator.pop(context, true);
      }
    } on DioException catch (e) {
      if (mounted) {
        final b = e.response?.data;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(b is Map
                ? b['message']?.toString() ?? 'Could not submit campaign.'
                : 'Could not submit campaign.')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      backgroundColor: const Color(0xffF6F7F5),
      appBar: AppBar(
          title: const Text('Create a group campaign'),
          backgroundColor: const Color(0xffF6F7F5)),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _products.isEmpty
              ? const Center(
                  child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                          'Add and get approval for a product before creating a campaign.')))
              : Form(
                  key: _form,
                  child: ListView(padding: const EdgeInsets.all(18), children: [
                    DropdownButtonFormField<String>(
                        value: _productId,
                        items: _products
                            .map((e) => DropdownMenuItem(
                                value: e['_id']?.toString(),
                                child: Text(e['name']?.toString() ?? 'Product',
                                    overflow: TextOverflow.ellipsis)))
                            .toList(),
                        onChanged: (v) => setState(() => _productId = v),
                        decoration: _dec('Approved product')),
                    const SizedBox(height: 10),
                    _field(_title, 'Campaign title'),
                    const SizedBox(height: 10),
                    _field(_description, 'Description', maxLines: 3),
                    const SizedBox(height: 10),
                    Row(children: [
                      Expanded(
                          child: _field(_min, 'Minimum buyers',
                              number: true, integer: true)),
                      const SizedBox(width: 10),
                      Expanded(
                          child: _field(_max, 'Maximum buyers',
                              number: true, integer: true))
                    ]),
                    const SizedBox(height: 10),
                    _field(_price, 'Unit price at minimum buyers',
                        number: true),
                    const SizedBox(height: 8),
                    const Text('Optional additional price tier',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 6),
                    Row(children: [
                      Expanded(
                          child: _field(_tierBuyers, 'Buyers',
                              required: false, number: true, integer: true)),
                      const SizedBox(width: 10),
                      Expanded(
                          child: _field(_tierPrice, 'Unit price',
                              required: false, number: true))
                    ]),
                    const SizedBox(height: 10),
                    _field(_location, 'Campaign location'),
                    const SizedBox(height: 10),
                    _field(_terms, 'Terms and conditions',
                        required: false, maxLines: 3),
                    ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Deadline'),
                        subtitle: Text(
                            '${_deadline.day}/${_deadline.month}/${_deadline.year}'),
                        trailing: const Icon(Icons.calendar_month_outlined),
                        onTap: () async {
                          final date = await showDatePicker(
                              context: context,
                              initialDate: _deadline,
                              firstDate:
                                  DateTime.now().add(const Duration(days: 1)),
                              lastDate:
                                  DateTime.now().add(const Duration(days: 90)));
                          if (date != null) setState(() => _deadline = date);
                        }),
                    const SizedBox(height: 12),
                    SizedBox(
                        height: 50,
                        child: FilledButton(
                            onPressed: _saving ? null : _save,
                            style: FilledButton.styleFrom(
                                backgroundColor: AppColors.primaryGreenColor),
                            child: _saving
                                ? const CircularProgressIndicator(
                                    color: Colors.white)
                                : const Text('Submit for review')))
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
          bool number = false,
          bool integer = false,
          int maxLines = 1}) =>
      TextFormField(
          controller: c,
          maxLines: maxLines,
          keyboardType: number
              ? const TextInputType.numberWithOptions(decimal: true)
              : TextInputType.text,
          decoration: _dec(l),
          validator: (v) {
            if (required && (v == null || v.trim().isEmpty)) return 'Required';
            if (number && v != null && v.isNotEmpty) {
              final n = integer ? int.tryParse(v) : double.tryParse(v);
              if (n == null || n <= 0) return 'Enter a valid number';
            }
            return null;
          });
}
