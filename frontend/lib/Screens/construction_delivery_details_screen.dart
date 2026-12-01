import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../core/network/api_client.dart';
import '../ui/design_system.dart';

class ConstructionDeliveryDetailsScreen extends StatefulWidget {
  const ConstructionDeliveryDetailsScreen({
    super.key,
    required this.orderId,
  });

  final String orderId;

  @override
  State<ConstructionDeliveryDetailsScreen> createState() =>
      _ConstructionDeliveryDetailsScreenState();
}

class _ConstructionDeliveryDetailsScreenState
    extends State<ConstructionDeliveryDetailsScreen> {
  final _form = GlobalKey<FormState>();
  final _siteAddress = TextEditingController();
  final _city = TextEditingController();
  final _pincode = TextEditingController();
  final _contact = TextEditingController();
  DateTime _preferredDate = DateTime.now().add(const Duration(days: 1));
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _siteAddress.dispose();
    _city.dispose();
    _pincode.dispose();
    _contact.dispose();
    super.dispose();
  }

  String get _dateIso =>
      '${_preferredDate.year.toString().padLeft(4, '0')}-${_preferredDate.month.toString().padLeft(2, '0')}-${_preferredDate.day.toString().padLeft(2, '0')}';

  Future<void> _pickDate() async {
    final today = DateTime.now();
    final value = await showDatePicker(
      context: context,
      initialDate: _preferredDate.isBefore(today) ? today : _preferredDate,
      firstDate: DateTime(today.year, today.month, today.day),
      lastDate: DateTime(today.year + 2, today.month, today.day),
    );
    if (value != null && mounted) setState(() => _preferredDate = value);
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ApiClient.instance.patch<Map<String, dynamic>>(
        '/construction-orders/${widget.orderId}/delivery-details',
        data: {
          'siteAddress': _siteAddress.text.trim(),
          'city': _city.text.trim(),
          'pincode': _pincode.text.trim(),
          'preferredDeliveryDate': _dateIso,
          'contactAtSite': _contact.text.trim(),
        },
      );
      if (mounted) Navigator.pop(context, true);
    } on DioException catch (error) {
      final body = error.response?.data;
      if (mounted) {
        setState(() => _error = body is Map
            ? body['message']?.toString() ?? 'Could not save delivery details.'
            : 'Could not save delivery details. Try again.');
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not save delivery details. Try again.');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  InputDecoration _decoration(String label) => InputDecoration(
        labelText: label,
        filled: true,
        fillColor: AppColors.surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: const BorderSide(color: AppColors.stone),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.ivory,
        appBar: AppBar(
          title: const Text('Delivery details'),
          backgroundColor: AppColors.surface,
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Form(
              key: _form,
              child: ListView(
                padding: const EdgeInsets.all(AppSpacing.lg),
                children: [
                  TextFormField(
                    controller: _siteAddress,
                    maxLength: 300,
                    maxLines: 2,
                    decoration: _decoration('Site address'),
                    validator: (value) => (value?.trim().length ?? 0) < 5
                        ? 'Enter the complete site address'
                        : null,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TextFormField(
                    controller: _city,
                    textCapitalization: TextCapitalization.words,
                    decoration: _decoration('City'),
                    validator: (value) =>
                        (value?.trim().length ?? 0) < 2 ? 'Enter a city' : null,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TextFormField(
                    controller: _pincode,
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    decoration: _decoration('Pincode'),
                    validator: (value) =>
                        RegExp(r'^\d{6}$').hasMatch(value?.trim() ?? '')
                            ? null
                            : 'Enter a 6-digit pincode',
                  ),
                  const SizedBox(height: AppSpacing.md),
                  OutlinedButton.icon(
                    onPressed: _pickDate,
                    icon: const Icon(AppIcons.calendar),
                    label: Text('Preferred delivery date: $_dateIso'),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TextFormField(
                    controller: _contact,
                    textCapitalization: TextCapitalization.words,
                    decoration: _decoration('Contact at site'),
                    validator: (value) => (value?.trim().length ?? 0) < 2
                        ? 'Enter a site contact name'
                        : null,
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: AppSpacing.md),
                    Text(_error!,
                        style: TextStyle(
                            color: Theme.of(context).colorScheme.error)),
                  ],
                  const SizedBox(height: AppSpacing.lg),
                  FilledButton(
                    onPressed: _saving ? null : _submit,
                    style: FilledButton.styleFrom(
                        backgroundColor: AppColors.emerald),
                    child: _saving
                        ? const CircularProgressIndicator(color: Colors.white)
                        : const Text('Confirm delivery details'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}
