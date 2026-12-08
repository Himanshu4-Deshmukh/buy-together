import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../core/construction_materials.dart';
import '../core/construction_order_totals.dart';
import '../core/network/api_client.dart';
import '../ui/design_system.dart';

class ConstructionOrderBookScreen extends StatefulWidget {
  const ConstructionOrderBookScreen({
    super.key,
    required this.materialKey,
    required this.brand,
    this.unitPrice,
  });

  final String materialKey;
  final String brand;
  final double? unitPrice;

  @override
  State<ConstructionOrderBookScreen> createState() =>
      _ConstructionOrderBookScreenState();
}

class _ConstructionOrderBookScreenState
    extends State<ConstructionOrderBookScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _mobile = TextEditingController();
  late final ConstructionMaterial _material;
  late final TextEditingController _quantity;
  bool _submitting = false;
  String? _error;

  int get _minimum =>
      _material.orderMinimumQuantity ?? _material.minimumQuantity;
  String get _quantityUnit => _material.orderUnit ?? _material.unit;

  double? get _bookingTotal {
    final quantity = int.tryParse(_quantity.text.trim());
    if (widget.unitPrice == null || quantity == null || quantity < _minimum) {
      return null;
    }
    return calculateConstructionOrderTotals(
      quantity: quantity.toDouble(),
      unitPrice: widget.unitPrice!,
      discountPercent: 0,
    ).total;
  }

  @override
  void initState() {
    super.initState();
    _material = ConstructionMaterial.byKey(widget.materialKey) ??
        ConstructionMaterial.all.first;
    _quantity = TextEditingController(text: '$_minimum');
  }

  @override
  void dispose() {
    _name.dispose();
    _mobile.dispose();
    _quantity.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final response = await ApiClient.instance.post<Map<String, dynamic>>(
        '/construction-orders',
        data: {
          'materialKey': _material.key,
          'brand': widget.brand,
          'fullName': _name.text.trim(),
          'mobile': _mobile.text.trim(),
          'quantity': int.parse(_quantity.text.trim()),
        },
      );
      final orderId = response.data?['_id']?.toString();
      if (!mounted) return;
      if (orderId == null || orderId.isEmpty) {
        setState(() => _error =
            'The order was saved, but its status could not be opened. Check My orders.');
        return;
      }
      Navigator.pushReplacementNamed(
        context,
        '/construction/order-status',
        arguments: orderId,
      );
    } on DioException catch (error) {
      final body = error.response?.data;
      if (mounted) {
        setState(() => _error = body is Map
            ? body['message']?.toString() ?? 'Could not place order.'
            : 'Sign in and try again.');
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not place order. Try again.');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  InputDecoration _decoration(String label) => InputDecoration(
        labelText: label,
        filled: true,
        fillColor: AppColors.surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide(color: AppColors.stone),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide(color: AppColors.stone),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.ivory,
        appBar: AppBar(
          title: Text(
            'Book ${_material.name}',
            style: const TextStyle(
              color: AppColors.emerald,
              fontWeight: FontWeight.w800,
            ),
          ),
          backgroundColor: AppColors.ivory,
          foregroundColor: AppColors.emerald,
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Form(
              key: _form,
              child: ListView(
                padding: const EdgeInsets.all(AppSpacing.lg),
                children: [
                  AppCard(
                    color: AppColors.goldSoft,
                    borderColor: AppColors.stone,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(widget.brand,
                            style: const TextStyle(
                              color: AppColors.emerald,
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            )),
                        const SizedBox(height: AppSpacing.xs),
                        Text(_material.minimumLabel),
                        const SizedBox(height: AppSpacing.xs),
                        Text(widget.unitPrice == null
                            ? 'Price per ${_material.unit}: set by admin for this group'
                            : '₹${widget.unitPrice!.toStringAsFixed(2)} per ${_material.unit}'),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TextFormField(
                    controller: _name,
                    textCapitalization: TextCapitalization.words,
                    decoration: _decoration('Full name'),
                    validator: (value) => (value?.trim().length ?? 0) < 2
                        ? 'Enter your full name'
                        : null,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TextFormField(
                    controller: _mobile,
                    keyboardType: TextInputType.phone,
                    maxLength: 10,
                    decoration: _decoration('Mobile number (10 digits)'),
                    validator: (value) =>
                        RegExp(r'^\d{10}$').hasMatch(value?.trim() ?? '')
                            ? null
                            : 'Enter a 10-digit mobile number',
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  TextFormField(
                    controller: _quantity,
                    keyboardType: TextInputType.number,
                    decoration: _decoration('Quantity ($_quantityUnit)'),
                    onChanged: (_) => setState(() {}),
                    validator: (value) {
                      final quantity = int.tryParse(value?.trim() ?? '');
                      if (quantity == null || quantity < _minimum) {
                        return 'Minimum order is $_minimum $_quantityUnit';
                      }
                      return null;
                    },
                  ),
                  if (widget.unitPrice != null) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      _bookingTotal == null
                          ? 'Booking total appears when quantity is at least $_minimum.'
                          : 'Booking total: ₹${_bookingTotal!.toStringAsFixed(2)}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        color: AppColors.emerald,
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.md),
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: AppColors.sand,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      border: Border.all(color: AppColors.stone),
                    ),
                    child: Text(
                      'After you confirm, you join the ${_material.name} group. The final discount comes in a few days.',
                      style: const TextStyle(
                        color: AppColors.emerald,
                        height: 1.45,
                      ),
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: AppSpacing.md),
                    Text(_error!,
                        style: TextStyle(
                            color: Theme.of(context).colorScheme.error)),
                  ],
                  const SizedBox(height: AppSpacing.lg),
                  FilledButton(
                    onPressed: _submitting ? null : _submit,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.emerald,
                      foregroundColor: AppColors.surface,
                      padding: const EdgeInsets.all(AppSpacing.md),
                    ),
                    child: _submitting
                        ? const SizedBox.square(
                            dimension: 20,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2,
                            ),
                          )
                        : const Text('Confirm order'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}
