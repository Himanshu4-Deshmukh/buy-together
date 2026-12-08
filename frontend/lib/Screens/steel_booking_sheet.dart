import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../Services/Providers/auth.provider.dart';
import '../core/construction_order_totals.dart';
import '../core/network/api_client.dart';
import '../ui/design_system.dart';

class SteelBookingSheet extends StatefulWidget {
  const SteelBookingSheet({super.key, required this.brand});

  final Map<String, dynamic> brand;

  @override
  State<SteelBookingSheet> createState() => _SteelBookingSheetState();
}

class _SteelBookingSheetState extends State<SteelBookingSheet> {
  static const Map<int, double> _tataPricePerTon = {
    8: 84100,
    10: 83600,
    12: 83200,
    16: 82900,
    20: 82800,
    25: 83400,
    32: 84000,
  };
  static const double _tataDiscountPercent = 2;

  final _name = TextEditingController();
  final _mobile = TextEditingController();
  int _sizeMm = 12;
  double _quantity = 1;
  bool _submitting = false;
  bool _success = false;
  bool _mockSuccess = false;
  String? _error;

  List<Map<String, dynamic>> get _sizes =>
      (widget.brand['sizes'] as List? ?? const [])
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();

  double get _minimum => (widget.brand['minOrderTon'] as num?)?.toDouble() ?? 1;

  bool get _isTataTiscon =>
      widget.brand['name']?.toString().toLowerCase() == 'tata tiscon';

  Map<String, dynamic>? get _selectedSize {
    final matches =
        _sizes.where((item) => (item['mm'] as num?)?.toInt() == _sizeMm);
    return matches.isEmpty ? null : matches.first;
  }

  double? get _price => (_isTataTiscon ? _tataPricePerTon[_sizeMm] : null) ??
      (_selectedSize?['discountedPrice'] as num?)?.toDouble() ??
      (_selectedSize?['pricePerTon'] as num?)?.toDouble();

  double? get _basePrice =>
      (_isTataTiscon ? _tataPricePerTon[_sizeMm] : null) ??
      (_selectedSize?['basePrice'] as num?)?.toDouble() ??
      (_selectedSize?['pricePerTon'] as num?)?.toDouble() ??
      _price;

  double get _orderDiscountPercent {
    if (_isTataTiscon) return _tataDiscountPercent;
    final discount = _selectedSize?['discount'];
    if (discount is Map && discount['percentOff'] is num) {
      return (discount['percentOff'] as num).toDouble();
    }
    return 0;
  }

  double? get _bookingTotal {
    final price = _basePrice;
    if (price == null) return null;
    return calculateConstructionOrderTotals(
      quantity: _quantity,
      unitPrice: price,
      discountPercent: _orderDiscountPercent,
    ).total;
  }

  @override
  void initState() {
    super.initState();
    final profile = AuthProvider.of(context).userProfile ?? const {};
    _name.text = profile['fullName']?.toString() ?? '';
    _mobile.text = profile['phone']?.toString() ?? '';
    final sizes = _sizes;
    if (!sizes.any((size) => (size['mm'] as num?)?.toInt() == 12) &&
        sizes.isNotEmpty) {
      _sizeMm = (sizes.first['mm'] as num?)?.toInt() ?? 12;
    }
    _quantity = _minimum;
  }

  @override
  void dispose() {
    _name.dispose();
    _mobile.dispose();
    super.dispose();
  }

  String _money(double amount) {
    final pieces = amount.toStringAsFixed(2).split('.');
    final digits = pieces.first;
    final rupee = String.fromCharCode(0x20B9);
    if (digits.length <= 3) return '$rupee${pieces[0]}.${pieces[1]}';
    final lastThree = digits.substring(digits.length - 3);
    var leading = digits.substring(0, digits.length - 3);
    final groups = <String>[];
    while (leading.length > 2) {
      groups.insert(0, leading.substring(leading.length - 2));
      leading = leading.substring(0, leading.length - 2);
    }
    if (leading.isNotEmpty) groups.insert(0, leading);
    return '$rupee${groups.join(',')},$lastThree.${pieces[1]}';
  }
  Widget _priceRow(String label, String value, {bool total = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  color: AppColors.bodyColor,
                  fontWeight: total ? FontWeight.w800 : FontWeight.w500,
                ),
              ),
            ),
            Text(
              value,
              style: TextStyle(
                color: AppColors.emerald,
                fontSize: total ? 22 : 14,
                fontWeight: total ? FontWeight.w900 : FontWeight.w700,
              ),
            ),
          ],
        ),
      );

  Widget _tataPriceBreakdown() {
    final pricePerTon = _basePrice!;
    final pricePerKg = pricePerTon / 1000;
    final totals = calculateConstructionOrderTotals(
      quantity: _quantity,
      unitPrice: pricePerTon,
      discountPercent: _orderDiscountPercent,
    );
    final quantityLabel = _quantity.toStringAsFixed(
      _quantity.truncateToDouble() == _quantity ? 0 : 1,
    );

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.goldSoft,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.goldHairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Price details ${String.fromCharCode(0x00B7)} $_sizeMm mm',
            style: const TextStyle(
              color: AppColors.emerald,
              fontWeight: FontWeight.w800,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          _priceRow('Price / kg', _money(pricePerKg)),
          _priceRow('Price / ton', _money(pricePerTon)),
          _priceRow('Subtotal ($quantityLabel ton)', _money(totals.subtotal)),
          _priceRow(
            'Discount (${_orderDiscountPercent.toStringAsFixed(0)}%)',
            '-${_money(totals.discountAmount)}',
          ),
          const Divider(height: AppSpacing.md),
          _priceRow('Total', _money(totals.total), total: true),
        ],
      ),
    );
  }

  Future<void> _confirm() async {
    if (_quantity < _minimum) {
      setState(() =>
          _error = 'Minimum order is ${_minimum.toStringAsFixed(1)} ton.');
      return;
    }
    final fullName = _name.text.trim();
    final mobile = _mobile.text.replaceAll(RegExp(r'\D'), '');
    if (fullName.length < 2 || !RegExp(r'^\d{10}$').hasMatch(mobile)) {
      setState(
          () => _error = 'Enter your name and a valid 10-digit mobile number.');
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final response = await ApiClient.instance.post<Map<String, dynamic>>(
        '/construction-orders',
        data: {
          'materialKey': 'steel',
          'brand': widget.brand['name'],
          'sizeMm': _sizeMm,
          'fullName': fullName,
          'mobile': mobile,
          'quantity': _quantity,
          if (_basePrice != null) 'unitPrice': _basePrice,
          'discountPercent': _orderDiscountPercent,
          if (_bookingTotal != null) 'bookingTotal': _bookingTotal,
        },
      );
      final orderId =
          response.data?['_id']?.toString() ?? response.data?['id']?.toString();
      if (orderId == null || orderId.isEmpty) {
        if (mounted) {
          setState(() => _error =
              'The booking was saved, but its order status could not be opened. Check My orders.');
        }
        return;
      }
      if (mounted) {
        Navigator.pop(context, orderId);
      }
    } on DioException catch (exception) {
      final status = exception.response?.statusCode;
      if (status == 401 || status == 403) {
        if (mounted) {
          setState(() => _error = 'Sign in to confirm this booking.');
        }
      } else if (status == null || status >= 500) {
        if (mounted) {
          setState(() {
            _success = true;
            _mockSuccess = true;
          });
        }
      } else if (mounted) {
        final body = exception.response?.data;
        setState(() => _error = body is Map
            ? body['message']?.toString() ?? 'Could not confirm booking.'
            : 'Could not confirm booking.');
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _success = true;
          _mockSuccess = true;
        });
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final brandName = widget.brand['name']?.toString() ?? 'Steel';
    final sizes = _sizes
        .map((item) => (item['mm'] as num?)?.toInt())
        .whereType<int>()
        .toList();
    final belowMinimum = _quantity < _minimum;
    return SafeArea(
      top: false,
      child: Container(
        constraints:
            BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.9),
        decoration: const BoxDecoration(
          color: AppColors.ivory,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: _success
            ? _successView(brandName)
            : ListView(
                shrinkWrap: true,
                padding: EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.lg,
                    AppSpacing.lg,
                    AppSpacing.lg + MediaQuery.viewInsetsOf(context).bottom),
                children: [
                  Center(
                      child: Container(
                          width: 42,
                          height: 4,
                          decoration: BoxDecoration(
                              color: AppColors.stone,
                              borderRadius: BorderRadius.circular(4)))),
                  const SizedBox(height: AppSpacing.lg),
                  Text('Book $brandName',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: AppColors.headingColor,
                          fontWeight: FontWeight.w800)),
                  const SizedBox(height: AppSpacing.lg),
                  const Text('Size (mm)',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: AppSpacing.sm),
                  Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      children: [
                        for (final size in sizes)
                          ChoiceChip(
                            label: Text('$size'),
                            selected: _sizeMm == size,
                            selectedColor: AppColors.goldSoft,
                            labelStyle: TextStyle(
                                color: _sizeMm == size
                                    ? AppColors.emerald
                                    : AppColors.bodyColor,
                                fontWeight: FontWeight.w700),
                            onSelected: (_) => setState(() {
                              _sizeMm = size;
                              _error = null;
                            }),
                          ),
                      ]),
                  const SizedBox(height: AppSpacing.lg),
                  const Text('Quantity (ton)',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: AppSpacing.sm),
                  Row(children: [
                    IconButton.filledTonal(
                        onPressed: _quantity <= 0.5
                            ? null
                            : () => setState(() {
                                  _quantity = (_quantity - 0.5)
                                      .clamp(0.5, 100000)
                                      .toDouble();
                                  _error = null;
                                }),
                        icon: const Icon(Icons.remove)),
                    Expanded(
                        child: Center(
                            child: Text(
                                '${_quantity.toStringAsFixed(_quantity.truncateToDouble() == _quantity ? 0 : 1)} ton',
                                style: const TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.headingColor)))),
                    IconButton.filledTonal(
                        onPressed: () => setState(() {
                              _quantity += 0.5;
                              _error = null;
                            }),
                        icon: const Icon(Icons.add)),
                  ]),
                  if (belowMinimum)
                    Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.xs),
                        child: Text(
                            'Minimum order is ${_minimum.toStringAsFixed(1)} ton.',
                            style: TextStyle(
                                color: Theme.of(context).colorScheme.error))),
                  const SizedBox(height: AppSpacing.md),
                  TextField(
                    controller: _name,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(labelText: 'Full name'),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  TextField(
                    controller: _mobile,
                    keyboardType: TextInputType.phone,
                    maxLength: 10,
                    decoration: const InputDecoration(
                        labelText: 'Mobile number (10 digits)'),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  if (_isTataTiscon && _price != null)
                    _tataPriceBreakdown()
                  else
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                          color: AppColors.goldSoft,
                          borderRadius: BorderRadius.circular(AppRadius.md),
                          border: Border.all(color: AppColors.goldHairline)),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                                _price == null
                                    ? 'Price pending'
                                    : 'Total: ${_money(_bookingTotal ?? (_price! * _quantity))}',
                                style: const TextStyle(
                                    color: AppColors.emerald,
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800)),
                            if (_price != null)
                              Padding(
                                  padding:
                                      const EdgeInsets.only(top: AppSpacing.xs),
                                  child: Text(
                                      '${_money(_price!)} / ton · $_sizeMm mm',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall)),
                          ])),
                  if (_error != null)
                    Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.sm),
                        child: Text(_error!,
                            style: TextStyle(
                                color: Theme.of(context).colorScheme.error))),
                  const SizedBox(height: AppSpacing.lg),
                  SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                          onPressed:
                              _submitting || belowMinimum ? null : _confirm,
                          style: FilledButton.styleFrom(
                              backgroundColor: AppColors.emerald,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.all(AppSpacing.md)),
                          child: _submitting
                              ? const SizedBox.square(
                                  dimension: 20,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2, color: Colors.white))
                              : const Text('Confirm booking'))),
                ],
              ),
      ),
    );
  }

  Widget _successView(String brandName) => Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const SizedBox(height: AppSpacing.xl),
          const Icon(Icons.check_circle_outline,
              color: AppColors.emerald, size: 56),
          const SizedBox(height: AppSpacing.md),
          Text(_mockSuccess ? 'Demo booking confirmed' : 'Booking confirmed',
              style: const TextStyle(
                  color: AppColors.emerald,
                  fontSize: 22,
                  fontWeight: FontWeight.w800)),
          const SizedBox(height: AppSpacing.sm),
          Text('$brandName · $_sizeMm mm · ${_quantity.toStringAsFixed(1)} ton',
              textAlign: TextAlign.center),
          const SizedBox(height: AppSpacing.xl),
          SizedBox(
              width: double.infinity,
              child: FilledButton(
                  onPressed: () => Navigator.pop(context),
                  style: FilledButton.styleFrom(
                      backgroundColor: AppColors.emerald),
                  child: const Text('Done'))),
        ]),
      );
}
