import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../app_colors.dart';
import '../core/network/api_client.dart';

class SellerScreen extends StatefulWidget {
  const SellerScreen({super.key});
  @override
  State<SellerScreen> createState() => _SellerScreenState();
}

class _SellerScreenState extends State<SellerScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _type = TextEditingController(text: 'SHOWROOM');
  final _address = TextEditingController();
  final _city = TextEditingController();
  final _state = TextEditingController();
  final _pin = TextEditingController();
  final _gst = TextEditingController();
  Map<String, dynamic>? _profile;
  bool _loading = true;
  bool _saving = false;
  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    _type.dispose();
    _address.dispose();
    _city.dispose();
    _state.dispose();
    _pin.dispose();
    _gst.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final response = await ApiClient.instance
          .get<Map<String, dynamic>>('/sellers/profile');
      if (mounted)
        setState(() {
          _profile = response.data;
          _loading = false;
        });
    } catch (_) {
      if (mounted)
        setState(() {
          _profile = null;
          _loading = false;
        });
    }
  }

  Future<void> _apply() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final response = await ApiClient.instance
          .post<Map<String, dynamic>>('/sellers/register', data: {
        'businessName': _name.text.trim(),
        'businessType': _type.text.trim(),
        'businessAddress': _address.text.trim(),
        'city': _city.text.trim(),
        'state': _state.text.trim(),
        'pincode': _pin.text.trim(),
        if (_gst.text.trim().isNotEmpty) 'gstNumber': _gst.text.trim()
      });
      if (mounted) setState(() => _profile = response.data);
    } on DioException catch (e) {
      if (mounted) {
        final body = e.response?.data;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(body is Map
                ? body['message']?.toString() ?? 'Please log in to apply.'
                : 'Please log in to apply.')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _editProfile() async {
    final name =
        TextEditingController(text: _profile?['businessName']?.toString());
    final address =
        TextEditingController(text: _profile?['businessAddress']?.toString());
    final city = TextEditingController(text: _profile?['city']?.toString());
    final state = TextEditingController(text: _profile?['state']?.toString());
    final pin = TextEditingController(text: _profile?['pincode']?.toString());
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Showroom details'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
                controller: name,
                decoration: const InputDecoration(labelText: 'Business name')),
            TextField(
                controller: address,
                decoration: const InputDecoration(labelText: 'Address')),
            TextField(
                controller: city,
                decoration: const InputDecoration(labelText: 'City')),
            TextField(
                controller: state,
                decoration: const InputDecoration(labelText: 'State')),
            TextField(
                controller: pin,
                decoration: const InputDecoration(labelText: 'PIN code')),
          ]),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Save')),
        ],
      ),
    );
    if (result == true && mounted) {
      try {
        await ApiClient.instance.patch('/sellers/profile', data: {
          'businessName': name.text.trim(),
          'businessAddress': address.text.trim(),
          'city': city.text.trim(),
          'state': state.text.trim(),
          'pincode': pin.text.trim(),
        });
        await _load();
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text('Could not update showroom details.')));
        }
      }
    }
    name.dispose();
    address.dispose();
    city.dispose();
    state.dispose();
    pin.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      backgroundColor: const Color(0xffF6F7F5),
      appBar: AppBar(
          title: const Text('Sell with BuyTogether'),
          backgroundColor: const Color(0xffF6F7F5)),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _profile != null
              ? _status()
              : _application());
  Widget _status() {
    final status = _profile?['verificationStatus']?.toString() ?? 'PENDING';
    final approved = status == 'APPROVED';
    return ListView(padding: const EdgeInsets.all(20), children: [
      Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
              color: Colors.white, borderRadius: BorderRadius.circular(18)),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_profile?['businessName']?.toString() ?? 'Seller application',
                style:
                    const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Text('Verification: $status',
                style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: approved
                        ? AppColors.primaryGreenColor
                        : const Color(0xff9A6B17))),
            const SizedBox(height: 8),
            Text(
                'Your seller privileges become active after verification and approval.',
                style: TextStyle(color: Colors.grey.shade700)),
            TextButton.icon(
                onPressed: _editProfile,
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Edit showroom details')),
            if (status == 'REJECTED')
              TextButton(
                  onPressed: () => setState(() => _profile = null),
                  child: const Text('Update and resubmit application'))
          ])),
      if (approved) ...[
        const SizedBox(height: 18),
        const Text('Seller tools',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        _tool('Products', Icons.inventory_2_outlined,
            () => Navigator.pushNamed(context, '/seller/products')),
        _tool('Campaigns', Icons.groups_outlined,
            () => Navigator.pushNamed(context, '/seller/campaigns')),
        _tool('Create campaign', Icons.add_circle_outline,
            () => Navigator.pushNamed(context, '/seller/campaigns/create')),
        _tool('Customer requests', Icons.question_answer_outlined,
            () => Navigator.pushNamed(context, '/seller/requests')),
        _tool('Orders', Icons.receipt_long_outlined,
            () => Navigator.pushNamed(context, '/seller/orders'))
      ]
    ]);
  }

  Widget _application() => Form(
      key: _form,
      child: ListView(padding: const EdgeInsets.all(18), children: [
        const Text(
            'Apply with your existing customer account. We’ll review your showroom details before enabling seller tools.',
            style: TextStyle(color: Color(0xff68736B))),
        const SizedBox(height: 18),
        _field(_name, 'Business name'),
        const SizedBox(height: 11),
        _field(_type, 'Business type'),
        const SizedBox(height: 11),
        _field(_address, 'Business address'),
        const SizedBox(height: 11),
        _field(_city, 'City'),
        const SizedBox(height: 11),
        _field(_state, 'State'),
        const SizedBox(height: 11),
        _field(_pin, 'PIN code'),
        const SizedBox(height: 11),
        _field(_gst, 'GST number (optional)', required: false),
        const SizedBox(height: 18),
        SizedBox(
            height: 50,
            child: FilledButton(
                onPressed: _saving ? null : _apply,
                style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primaryGreenColor),
                child: _saving
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text('Submit for verification')))
      ]));
  Widget _field(TextEditingController controller, String label,
          {bool required = true}) =>
      TextFormField(
          controller: controller,
          decoration: InputDecoration(
              labelText: label,
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(13),
                  borderSide: BorderSide.none)),
          validator: required
              ? (v) => v == null || v.trim().isEmpty ? 'Required' : null
              : null);
  Widget _tool(String title, IconData icon, VoidCallback action) => Card(
      color: Colors.white,
      child: ListTile(
          leading: Icon(icon, color: AppColors.primaryGreenColor),
          title: Text(title),
          trailing: const Icon(Icons.chevron_right),
          onTap: action));
}
