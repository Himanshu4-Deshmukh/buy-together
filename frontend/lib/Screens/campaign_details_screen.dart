import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../app_colors.dart';
import '../core/network/api_client.dart';

class CampaignDetailsScreen extends StatefulWidget {
  const CampaignDetailsScreen({super.key, required this.campaignId});
  final String campaignId;
  @override
  State<CampaignDetailsScreen> createState() => _CampaignDetailsScreenState();
}

class _CampaignDetailsScreenState extends State<CampaignDetailsScreen> {
  Map<String, dynamic>? _campaign;
  bool _loading = true;
  bool _joining = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final response = await ApiClient.instance
          .get<Map<String, dynamic>>('/campaigns/${widget.campaignId}');
      if (!mounted) return;
      setState(() {
        _campaign = response.data;
        _loading = false;
        _error = null;
      });
    } catch (_) {
      if (mounted)
        setState(() {
          _loading = false;
          _error = 'Could not load this group deal.';
        });
    }
  }

  Future<void> _join() async {
    setState(() => _joining = true);
    try {
      final response = await ApiClient.instance.post<Map<String, dynamic>>(
          '/campaigns/${widget.campaignId}/join',
          data: {'quantity': 1});
      if (!mounted) return;
      final updated = response.data?['campaign'];
      if (updated is Map)
        setState(() => _campaign = Map<String, dynamic>.from(updated));
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('You joined this group deal.')));
    } on DioException catch (error) {
      if (!mounted) return;
      final body = error.response?.data;
      final message = body is Map ? body['message']?.toString() : null;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(message ??
              'Could not join this deal. Please log in and try again.')));
    } finally {
      if (mounted) setState(() => _joining = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final campaign = _campaign;
    return Scaffold(
      backgroundColor: const Color(0xffF6F7F5),
      appBar: AppBar(
          title: const Text('Group deal details'),
          backgroundColor: const Color(0xffF6F7F5)),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null || campaign == null
              ? Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(_error ?? 'Campaign not found'),
                  TextButton(onPressed: _load, child: const Text('Try again'))
                ]))
              : _details(campaign),
      bottomNavigationBar: campaign == null || _loading
          ? null
          : SafeArea(
              child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: SizedBox(
                      height: 50,
                      child: FilledButton(
                          onPressed: campaign['status'] == 'ACTIVE' && !_joining
                              ? _join
                              : null,
                          style: FilledButton.styleFrom(
                              backgroundColor: AppColors.primaryGreenColor),
                          child: _joining
                              ? const CircularProgressIndicator(
                                  color: Colors.white)
                              : Text(campaign['status'] == 'ACTIVE'
                                  ? 'Join group · ${_money(campaign['currentUnitPrice'])}'
                                  : campaign['status']?.toString() ??
                                      'Unavailable'))))),
    );
  }

  Widget _details(Map<String, dynamic> campaign) {
    final product = campaign['productId'] is Map
        ? Map<String, dynamic>.from(campaign['productId'] as Map)
        : <String, dynamic>{};
    final seller = campaign['sellerId'] is Map
        ? Map<String, dynamic>.from(campaign['sellerId'] as Map)
        : <String, dynamic>{};
    final joined = (campaign['currentEligibleBuyers'] as num?)?.toInt() ?? 0;
    final minimum = (campaign['minimumBuyers'] as num?)?.toInt() ?? 1;
    final maximum = (campaign['maximumBuyers'] as num?)?.toInt() ?? minimum;
    final tiers = campaign['priceTiers'] is List
        ? campaign['priceTiers'] as List
        : const [];
    final images =
        product['images'] is List ? product['images'] as List : const [];
    return ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          Container(
              height: 220,
              decoration: BoxDecoration(
                  color: Colors.white, borderRadius: BorderRadius.circular(20)),
              clipBehavior: Clip.antiAlias,
              child: images.isEmpty
                  ? const Icon(Icons.inventory_2_outlined,
                      size: 72, color: Color(0xff87958A))
                  : Image.network(images.first.toString(),
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => const Icon(
                          Icons.inventory_2_outlined,
                          size: 72,
                          color: Color(0xff87958A)))),
          const SizedBox(height: 17),
          Text(
              campaign['title']?.toString() ??
                  product['name']?.toString() ??
                  'Group deal',
              style:
                  const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(product['name']?.toString() ?? '',
              style: const TextStyle(fontSize: 14, color: Color(0xff68736B))),
          const SizedBox(height: 10),
          Text(
              'Seller: ${seller['businessName'] ?? 'Verified seller'} · ${seller['city'] ?? campaign['location'] ?? ''}',
              style: const TextStyle(fontSize: 13, color: Color(0xff68736B))),
          const SizedBox(height: 18),
          _card(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Group progress',
                          style: TextStyle(
                              fontSize: 16, fontWeight: FontWeight.bold)),
                      Text('$joined / $minimum needed',
                          style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              color: AppColors.primaryGreenColor))
                    ]),
                const SizedBox(height: 11),
                ClipRRect(
                    borderRadius: BorderRadius.circular(5),
                    child: LinearProgressIndicator(
                        value: (joined / minimum).clamp(0, 1).toDouble(),
                        minHeight: 9,
                        backgroundColor: const Color(0xffE9EEE9),
                        color: AppColors.primaryGreenColor)),
                const SizedBox(height: 8),
                Text(
                    joined >= minimum
                        ? 'This deal has reached its minimum.'
                        : '${minimum - joined} more ${minimum - joined == 1 ? 'buyer is' : 'buyers are'} needed to unlock the offer.',
                    style: const TextStyle(color: Color(0xff68736B))),
                const SizedBox(height: 5),
                Text('Maximum group size: $maximum',
                    style: const TextStyle(
                        fontSize: 12, color: Color(0xff68736B))),
              ])),
          const SizedBox(height: 12),
          _card(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                const Text('Bulk pricing',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                ...tiers.map((tier) {
                  final entry = Map<String, dynamic>.from(tier as Map);
                  return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      child: Row(children: [
                        Text('${entry['buyers']}+ buyers'),
                        const Spacer(),
                        Text('${_money(entry['unitPrice'])} / unit',
                            style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                color: AppColors.primaryGreenColor))
                      ]));
                })
              ])),
          const SizedBox(height: 12),
          _card(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                const Text('About this deal',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                const SizedBox(height: 7),
                Text(campaign['description']?.toString() ?? '',
                    style: const TextStyle(color: Color(0xff59645C))),
                const SizedBox(height: 12),
                Text('Deadline: ${campaign['deadline'] ?? '—'}',
                    style: const TextStyle(
                        fontSize: 12, color: Color(0xff68736B))),
                if ((campaign['termsAndConditions']?.toString() ?? '')
                    .isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(campaign['termsAndConditions'].toString(),
                      style: const TextStyle(
                          fontSize: 12, color: Color(0xff68736B)))
                ]
              ])),
        ]);
  }

  Widget _card({required Widget child}) => Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
          color: Colors.white, borderRadius: BorderRadius.circular(18)),
      child: child);
  String _money(dynamic value) =>
      value is num ? '₹${value.toStringAsFixed(0)}' : '—';
}
