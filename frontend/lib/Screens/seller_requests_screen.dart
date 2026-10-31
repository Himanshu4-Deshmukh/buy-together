import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../app_colors.dart';
import '../core/network/api_client.dart';

class SellerRequestsScreen extends StatefulWidget {
  const SellerRequestsScreen({super.key});
  @override
  State<SellerRequestsScreen> createState() => _SellerRequestsScreenState();
}

class _SellerRequestsScreenState extends State<SellerRequestsScreen> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final rows = await ApiClient.instance.list('/group-requests');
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

  Future<void> _offer(Map<String, dynamic> request) async {
    final price =
        TextEditingController(text: request['targetPrice']?.toString() ?? '');
    final minimum = TextEditingController(text: '1');
    final maximum =
        TextEditingController(text: request['quantity']?.toString() ?? '1');
    final description =
        TextEditingController(text: 'We can fulfill this group request.');
    final submit = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
                title: const Text('Send seller offer'),
                content: Column(mainAxisSize: MainAxisSize.min, children: [
                  TextField(
                      controller: price,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration:
                          const InputDecoration(labelText: 'Price per unit')),
                  TextField(
                      controller: minimum,
                      keyboardType: TextInputType.number,
                      decoration:
                          const InputDecoration(labelText: 'Minimum quantity')),
                  TextField(
                      controller: maximum,
                      keyboardType: TextInputType.number,
                      decoration:
                          const InputDecoration(labelText: 'Maximum quantity')),
                  TextField(
                      controller: description,
                      maxLines: 2,
                      decoration:
                          const InputDecoration(labelText: 'Offer details'))
                ]),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('Cancel')),
                  FilledButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Send offer'))
                ]));
    if (submit == true) {
      try {
        final deadline =
            DateTime.tryParse(request['deadline']?.toString() ?? '') ??
                DateTime.now().add(const Duration(days: 1));
        await ApiClient.instance
            .post('/group-requests/${request['_id']}/offers', data: {
          'unitPrice': double.parse(price.text),
          'minimumQuantity': int.parse(minimum.text),
          'maximumQuantity': int.parse(maximum.text),
          'description': description.text.trim(),
          'expiresAt': deadline.toUtc().toIso8601String()
        });
        if (mounted)
          ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Offer sent to the customer.')));
        await _load();
      } on DioException catch (e) {
        if (mounted) {
          final b = e.response?.data;
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text(b is Map
                  ? b['message']?.toString() ?? 'Could not send offer.'
                  : 'Could not send offer.')));
        }
      } catch (_) {
        if (mounted)
          ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Enter a valid unit price.')));
      }
    }
    price.dispose();
    minimum.dispose();
    maximum.dispose();
    description.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      backgroundColor: const Color(0xffF6F7F5),
      appBar: AppBar(
          title: const Text('Customer group requests'),
          backgroundColor: const Color(0xffF6F7F5)),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _items.isEmpty
              ? const Center(child: Text('No open group requests.'))
              : ListView.builder(
                  padding: const EdgeInsets.all(14),
                  itemCount: _items.length,
                  itemBuilder: (_, i) {
                    final r = _items[i];
                    return Card(
                        color: Colors.white,
                        child: ListTile(
                            title: Text(
                                '${r['productName'] ?? 'Product'} · ${r['brand'] ?? 'Any brand'}'),
                            subtitle: Text(
                                'Target ₹${r['targetPrice'] ?? '—'} · ${r['quantity'] ?? 1} units · ${r['location'] ?? ''}'),
                            trailing: TextButton(
                                onPressed: () => _offer(r),
                                child: const Text('Respond'))));
                  }));
}
