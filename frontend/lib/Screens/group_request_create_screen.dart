import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../app_colors.dart';
import '../core/network/api_client.dart';

class GroupRequestCreateScreen extends StatefulWidget {
  const GroupRequestCreateScreen({super.key});
  @override
  State<GroupRequestCreateScreen> createState() =>
      _GroupRequestCreateScreenState();
}

class _GroupRequestCreateScreenState extends State<GroupRequestCreateScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _description = TextEditingController();
  final _brand = TextEditingController();
  final _quantity = TextEditingController(text: '5');
  final _price = TextEditingController();
  final _location = TextEditingController();
  List<Map<String, dynamic>> _categories = [];
  String? _category;
  bool _loading = true;
  bool _saving = false;
  DateTime _deadline = DateTime.now().add(const Duration(days: 7));
  @override
  void initState() {
    super.initState();
    _loadCategories();
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _brand.dispose();
    _quantity.dispose();
    _price.dispose();
    _location.dispose();
    super.dispose();
  }

  Future<void> _loadCategories() async {
    try {
      final rows = await ApiClient.instance.list('/categories');
      if (mounted)
        setState(() {
          _categories = rows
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

  Future<void> _submit() async {
    if (!_form.currentState!.validate() || _category == null) return;
    setState(() => _saving = true);
    try {
      await ApiClient.instance.post('/group-requests', data: {
        'categoryId': _category,
        'productName': _name.text.trim(),
        'brand': _brand.text.trim(),
        'quantity': int.parse(_quantity.text),
        'targetPrice': double.parse(_price.text),
        'location': _location.text.trim(),
        'deadline': _deadline.toUtc().toIso8601String(),
        'description': _description.text.trim()
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Your group request is live.')));
        Navigator.pop(context, true);
      }
    } on DioException catch (error) {
      if (mounted) {
        final body = error.response?.data;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(body is Map
                ? body['message']?.toString() ?? 'Please log in and try again.'
                : 'Please log in and try again.')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xffF6F7F5),
        appBar: AppBar(
            title: const Text('Create a group request'),
            backgroundColor: const Color(0xffF6F7F5)),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : Form(
                key: _form,
                child: ListView(padding: const EdgeInsets.all(18), children: [
                  const Text(
                      'Tell the community what you want to buy. Sellers can respond with offers.',
                      style: TextStyle(color: Color(0xff68736B))),
                  const SizedBox(height: 18),
                  DropdownButtonFormField<String>(
                      value: _category,
                      items: _categories
                          .map((e) => DropdownMenuItem(
                              value: e['_id']?.toString(),
                              child: Text(e['name']?.toString() ?? 'Category')))
                          .toList(),
                      onChanged: (v) => setState(() => _category = v),
                      decoration: _decoration('Category')),
                  const SizedBox(height: 12),
                  _input(_name, 'Product name', required: true),
                  const SizedBox(height: 12),
                  _input(_description, 'What are you looking for?'),
                  const SizedBox(height: 12),
                  _input(_brand, 'Preferred brand'),
                  const SizedBox(height: 12),
                  Row(children: [
                    Expanded(
                        child: _input(_quantity, 'Units wanted',
                            required: true, numeric: true, integer: true)),
                    const SizedBox(width: 10),
                    Expanded(
                        child: _input(_price, 'Target price / unit',
                            required: true, numeric: true))
                  ]),
                  const SizedBox(height: 12),
                  _input(_location, 'City or area', required: true),
                  const SizedBox(height: 12),
                  ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Purchase deadline'),
                      subtitle: Text(
                          '${_deadline.day}/${_deadline.month}/${_deadline.year}'),
                      trailing: const Icon(Icons.calendar_month_outlined),
                      onTap: () async {
                        final chosen = await showDatePicker(
                            context: context,
                            initialDate: _deadline,
                            firstDate:
                                DateTime.now().add(const Duration(days: 1)),
                            lastDate:
                                DateTime.now().add(const Duration(days: 90)));
                        if (chosen != null) setState(() => _deadline = chosen);
                      }),
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 50,
                    child: FilledButton(
                      onPressed: _saving ? null : _submit,
                      style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primaryGreenColor),
                      child: _saving
                          ? const CircularProgressIndicator(color: Colors.white)
                          : const Text('Post group request'),
                    ),
                  ),
                ])),
      );
  InputDecoration _decoration(String label) => InputDecoration(
      labelText: label,
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: BorderSide.none));
  Widget _input(TextEditingController controller, String label,
          {bool required = false,
          bool numeric = false,
          bool integer = false}) =>
      TextFormField(
          controller: controller,
          keyboardType: numeric
              ? const TextInputType.numberWithOptions(decimal: true)
              : TextInputType.text,
          decoration: _decoration(label),
          validator: (value) {
            if (required && (value == null || value.trim().isEmpty))
              return 'Required';
            if (numeric && value != null && value.isNotEmpty) {
              final parsed =
                  integer ? int.tryParse(value) : double.tryParse(value);
              if (parsed == null || parsed <= 0) return 'Enter a valid amount';
            }
            return null;
          });
}
