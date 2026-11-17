import 'package:flutter/material.dart';

import '../app_colors.dart';
import '../core/network/api_client.dart';

class UserAddressScreen extends StatefulWidget {
  const UserAddressScreen({super.key});
  @override
  State<UserAddressScreen> createState() => _UserAddressScreenState();
}

class _UserAddressScreenState extends State<UserAddressScreen> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final rows = await ApiClient.instance.list('/addresses');
      if (mounted) {
        setState(() => _items = rows
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList());
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Sign in to manage addresses.')));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _edit() async {
    final result = await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (_) => const _AddressForm());
    if (result == true) _load();
  }

  Future<void> _action(String id, String action) async {
    try {
      if (action == 'default') {
        await ApiClient.instance.patch('/addresses/$id/default');
      } else {
        await ApiClient.instance.dio.delete('/api/v1/addresses/$id');
      }
      await _load();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Could not update this address.')));
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xffF6F7F5),
        appBar: AppBar(
            title: const Text('My addresses'),
            backgroundColor: const Color(0xffF6F7F5),
            actions: [
              IconButton(onPressed: _edit, icon: const Icon(Icons.add))
            ]),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _items.isEmpty
                ? Center(
                    child: FilledButton.icon(
                        onPressed: _edit,
                        icon: const Icon(Icons.add),
                        label: const Text('Add an address')))
                : ListView(
                    padding: const EdgeInsets.all(14),
                    children: _items
                        .map((address) => Card(
                              color: Colors.white,
                              child: ListTile(
                                leading: Icon(
                                    address['isDefault'] == true
                                        ? Icons.check_circle
                                        : Icons.location_on_outlined,
                                    color: AppColors.primaryGreenColor),
                                title: Text(
                                    '${address['label'] ?? 'Address'} · ${address['recipientName'] ?? ''}',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold)),
                                subtitle: Text(
                                    '${address['line1'] ?? ''}, ${address['city'] ?? ''}, ${address['state'] ?? ''} ${address['pincode'] ?? ''}'),
                                trailing: PopupMenuButton<String>(
                                  onSelected: (value) =>
                                      _action(address['_id'].toString(), value),
                                  itemBuilder: (_) => [
                                    if (address['isDefault'] != true)
                                      const PopupMenuItem(
                                          value: 'default',
                                          child: Text('Set as default')),
                                    const PopupMenuItem(
                                        value: 'delete', child: Text('Remove')),
                                  ],
                                ),
                              ),
                            ))
                        .toList(),
                  ),
      );
}

class _AddressForm extends StatefulWidget {
  const _AddressForm();
  @override
  State<_AddressForm> createState() => _AddressFormState();
}

class _AddressFormState extends State<_AddressForm> {
  final _form = GlobalKey<FormState>();
  final _label = TextEditingController(text: 'Home');
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _line = TextEditingController();
  final _line2 = TextEditingController();
  final _city = TextEditingController();
  final _state = TextEditingController();
  final _pin = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    for (final controller in [
      _label,
      _name,
      _phone,
      _line,
      _line2,
      _city,
      _state,
      _pin
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await ApiClient.instance.post('/addresses', data: {
        'label': _label.text.trim(),
        'recipientName': _name.text.trim(),
        'phone': _phone.text.trim(),
        'line1': _line.text.trim(),
        'line2': _line2.text.trim(),
        'city': _city.text.trim(),
        'state': _state.text.trim(),
        'pincode': _pin.text.trim(),
      });
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Sign in and try again.')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(
            18, 8, 18, MediaQuery.viewInsetsOf(context).bottom + 18),
        child: Form(
          key: _form,
          child: ListView(
            shrinkWrap: true,
            children: [
              const Text('Add address',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              _field(_label, 'Label'),
              _field(_name, 'Recipient name'),
              _field(_phone, 'Phone'),
              _field(_line, 'Address line 1'),
              _field(_line2, 'Address line 2', required: false),
              _field(_city, 'City'),
              _field(_state, 'State'),
              _field(_pin, 'PIN code'),
              SizedBox(
                height: 48,
                child: FilledButton(
                  onPressed: _saving ? null : _save,
                  style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primaryGreenColor),
                  child: _saving
                      ? const CircularProgressIndicator(color: Colors.white)
                      : const Text('Save address'),
                ),
              ),
            ],
          ),
        ),
      );

  Widget _field(TextEditingController controller, String label,
          {bool required = true}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 9),
        child: TextFormField(
          controller: controller,
          decoration: InputDecoration(
              labelText: label,
              filled: true,
              fillColor: const Color(0xffF6F7F5),
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none)),
          validator: required
              ? (value) =>
                  value == null || value.trim().isEmpty ? 'Required' : null
              : null,
        ),
      );
}
