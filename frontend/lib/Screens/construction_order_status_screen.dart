import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';

import '../core/construction_materials.dart';
import '../core/construction_order_flow_store.dart';
import '../core/construction_order_theme.dart';
import '../core/network/api_client.dart';
import '../ui/design_system.dart';

class ConstructionOrderStatusScreen extends StatefulWidget {
  const ConstructionOrderStatusScreen(
      {super.key, required this.orderId, this.fetchOrder});
  final String orderId;
  final Future<Map<String, dynamic>> Function(String id)? fetchOrder;

  @override
  State<ConstructionOrderStatusScreen> createState() =>
      _ConstructionOrderStatusScreenState();
}

class _ConstructionOrderStatusScreenState
    extends State<ConstructionOrderStatusScreen> {
  Map<String, dynamic>? _order;
  late final ConstructionOrderFlowStore _store =
      ConstructionOrderFlowStore.instance;
  bool _loading = true;
  bool _addressPromptShown = false;
  String? _error;

  double? _number(dynamic value) => value is num ? value.toDouble() : null;

  double? get _discountPercent {
    final order = _order;
    if (order == null) return null;
    final finalDiscount = _number(order['finalDiscountPercent']);
    if (finalDiscount != null) return finalDiscount;
    final used = order['discountUsed'];
    if (used is Map) {
      final percentOff = _number(used['percentOff']);
      if (percentOff != null) return percentOff;
    }
    final basePrice = _number(order['baseUnitPrice']);
    final unitPrice = _number(order['unitPrice']);
    if (basePrice != null && basePrice > 0 && unitPrice != null) {
      return ((basePrice - unitPrice) / basePrice) * 100;
    }
    return null;
  }

  double? get _payableAmount {
    final order = _order;
    if (order == null) return null;
    final finalPrice = _number(order['finalPrice']);
    if (finalPrice != null) return finalPrice;
    final quantity = _number(order['quantity']);
    final unitsPerOrder = _number(order['unitsPerOrder']);
    final finalUnitPrice = _number(order['finalUnitPrice']);
    if (quantity != null && finalUnitPrice != null) {
      return finalUnitPrice * quantity * (unitsPerOrder ?? 1);
    }
    final unitPrice = _number(order['unitPrice']);
    final finalDiscount = _number(order['finalDiscountPercent']);
    if (quantity != null && unitPrice != null && finalDiscount != null) {
      return unitPrice *
          (1 - finalDiscount / 100) *
          quantity *
          (unitsPerOrder ?? 1);
    }
    final bookingTotal = _number(order['bookingTotal']);
    if (bookingTotal != null) return bookingTotal;
    if (quantity != null && unitPrice != null) {
      return unitPrice * quantity * (unitsPerOrder ?? 1);
    }
    return null;
  }

  bool get _hasAddress {
    if (_store.address(widget.orderId) != null) return true;
    final details = _order?['deliveryDetails'];
    return details is Map && details.isNotEmpty;
  }

  bool get _isPaid {
    final order = _order;
    final paymentStatus = order?['paymentStatus']?.toString().toUpperCase();
    return _store.isPaid(widget.orderId) ||
        order?['paid'] == true ||
        paymentStatus == 'PAID' ||
        paymentStatus == 'COMPLETED';
  }

  @override
  void initState() {
    super.initState();
    _store.addListener(_storeChanged);
    _load();
  }

  void _storeChanged() {
    if (!mounted) return;
    setState(() {});
  }

  @override
  void dispose() {
    _store.removeListener(_storeChanged);
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final order = widget.fetchOrder != null
          ? await widget.fetchOrder!(widget.orderId)
          : (await ApiClient.instance.get<Map<String, dynamic>>(
                  '/construction-orders/${widget.orderId}'))
              .data;
      if (order == null) throw StateError('Missing order');
      if (!mounted) return;
      _store.initializeOrder(widget.orderId, order);
      setState(() {
        _order = order;
        _loading = false;
      });
      if (!_addressPromptShown && _store.address(widget.orderId) == null) {
        _addressPromptShown = true;
        await Future<void>.delayed(const Duration(milliseconds: 900));
        if (mounted && _store.address(widget.orderId) == null) {
          await _addressSheet();
        }
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Could not load this order.';
      });
    }
  }

  void _snack(String message) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));

  void _toast(String message) {
    final colors = constructionOrderTheme(context).colorScheme;
    Fluttertoast.showToast(
      msg: message,
      gravity: ToastGravity.BOTTOM,
      backgroundColor: colors.inverseSurface,
      textColor: colors.onInverseSurface,
    );
  }

  Future<void> _addressSheet() async {
    final value = await showModalBottomSheet<Map<String, String>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: constructionOrderTheme(context).scaffoldBackgroundColor,
      builder: (_) => Theme(
        data: constructionOrderTheme(context),
        child: _AddressFlowSheet(
          initial: _store.address(widget.orderId),
          initialName: _store.contactName(widget.orderId),
          initialMobile: _store.contactMobile(widget.orderId),
        ),
      ),
    );
    if (value == null || !mounted) return;
    _store.setAddress(widget.orderId, value);
    _snack('Delivery address saved');
    await _paymentSheet();
  }

  Future<void> _paymentSheet() async {
    if (!_hasAddress) {
      _toast('Save your delivery address before continuing to payment.');
      return;
    }
    final amount = _payableAmount;
    if (amount == null) {
      _toast('The final amount is not available yet.');
      return;
    }
    final result = await showModalBottomSheet<_PaymentResult>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: constructionOrderTheme(context).scaffoldBackgroundColor,
      builder: (_) => Theme(
        data: constructionOrderTheme(context),
        child: _PaymentSheet(total: amount),
      ),
    );
    if (result == null || !mounted) return;
    _store.setPayment(widget.orderId, result.method,
        reference: result.reference);
    _snack('Payment complete');
    await Navigator.pushNamed(context, '/construction/delivery-details',
        arguments: widget.orderId);
  }

  Widget _badge(BuildContext context, String label,
          {required bool done, bool active = false}) =>
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: done
              ? Theme.of(context).colorScheme.primaryContainer
              : active
                  ? Theme.of(context).colorScheme.secondaryContainer
                  : Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(AppRadius.pill),
          border: Border.all(
              color: done || active
                  ? Theme.of(context).colorScheme.primary
                  : Theme.of(context).colorScheme.outline),
        ),
        child: Text(label,
            style: TextStyle(
                color: done || active
                    ? Theme.of(context).colorScheme.primary
                    : Theme.of(context).colorScheme.onSurfaceVariant,
                fontSize: 11,
                fontWeight: FontWeight.w800)),
      );

  Widget _timelineRow(BuildContext context, String title, String subtitle,
          String badge, bool done, VoidCallback? onTap,
          {bool active = false}) =>
      InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
            child: Row(children: [
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text(title,
                        style: TextStyle(
                            color: Theme.of(context).colorScheme.primary,
                            fontWeight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text(subtitle,
                        style: TextStyle(
                            color:
                                Theme.of(context).colorScheme.onSurfaceVariant,
                            fontSize: 12)),
                  ])),
              _badge(context, badge, done: done, active: active),
            ]),
          ));

  ThemeData _confirmationTheme(BuildContext context) {
    const background = Color(0xFFFAF8F2);
    const panel = Color(0xFFF5EBD6);
    const border = Color(0xFFE8DDC7);
    const green = Color(0xFF064E3B);
    const darkText = Color(0xFF26352F);
    final base = constructionOrderTheme(context);
    final scheme = base.colorScheme.copyWith(
      primary: green,
      onPrimary: Colors.white,
      primaryContainer: const Color(0xFFE3EEE7),
      onPrimaryContainer: green,
      secondary: green,
      secondaryContainer: const Color(0xFFEDE2CC),
      onSecondaryContainer: green,
      surface: background,
      onSurface: darkText,
      surfaceContainerHighest: panel,
      onSurfaceVariant: const Color(0xFF52615A),
      outline: border,
      outlineVariant: border,
    );
    return base.copyWith(
      colorScheme: scheme,
      primaryColor: green,
      scaffoldBackgroundColor: background,
      canvasColor: background,
      cardColor: panel,
      dividerColor: border,
      appBarTheme: base.appBarTheme.copyWith(
        backgroundColor: background,
        foregroundColor: green,
        iconTheme: const IconThemeData(color: green),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final order = _order;
    final material =
        ConstructionMaterial.byKey(order?['materialKey']?.toString());
    final categoryId = order?['categoryId'];
    final categoryName = order?['categoryName']?.toString() ??
        order?['materialName']?.toString() ??
        (categoryId is Map ? categoryId['name']?.toString() : null) ??
        material?.name ??
        order?['materialKey']?.toString() ??
        '';
    final hasAddress = _hasAddress;
    final paid = _isPaid;
    final deliveryDone = order?['status']?.toString() == 'DELIVERED';
    final amount = _payableAmount;
    final discount = _discountPercent;

    return Theme(
      data: _confirmationTheme(context),
      child: Builder(builder: (context) {
        final colors = Theme.of(context).colorScheme;
        return Scaffold(
          backgroundColor: const Color(0xFFFAF8F2),
          appBar: AppBar(
            title: const Text('Order status'),
            backgroundColor: const Color(0xFFFAF8F2),
            leading: BackButton(onPressed: () => Navigator.maybePop(context)),
            actions: [
              IconButton(
                tooltip: 'Refresh order',
                onPressed: _loading ? null : _load,
                icon: const Icon(AppIcons.refresh),
              ),
            ],
          ),
          body: _loading && order == null
              ? const Center(child: CircularProgressIndicator())
              : _error != null && order == null
                  ? Center(
                      child: AppStateView(
                        icon: AppIcons.alert,
                        title: 'Order unavailable',
                        description: _error,
                        actionLabel: 'Try again',
                        onAction: _load,
                        error: true,
                      ),
                    )
                  : Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 620),
                        child: ListView(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.lg,
                            vertical: AppSpacing.xl,
                          ),
                          children: [
                            Center(
                              child: Container(
                                width: 68,
                                height: 68,
                                decoration: const BoxDecoration(
                                  color: Color(0xFFE3EEE7),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  AppIcons.checkCircle,
                                  size: 38,
                                  color: Color(0xFF064E3B),
                                ),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            const Text(
                              'Order placed',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Color(0xFF064E3B),
                                fontSize: 24,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              'You joined the $categoryName group',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: colors.onSurfaceVariant,
                                fontSize: 14,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xl),
                            AppCard(
                              color: const Color(0xFFF5EBD6),
                              borderColor: const Color(0xFFE8DDC7),
                              child: Column(
                                children: [
                                  _timelineRow(
                                    context,
                                    'Order placed',
                                    'Your order is confirmed',
                                    order == null ? 'Pending' : 'Done',
                                    order != null,
                                    null,
                                  ),
                                  const Divider(height: 1),
                                  _timelineRow(
                                    context,
                                    'Delivery address & location',
                                    hasAddress
                                        ? 'Delivery address saved'
                                        : 'Next step: Add delivery address & location',
                                    hasAddress ? 'Done' : 'Pending',
                                    hasAddress,
                                    _addressSheet,
                                    active: !hasAddress,
                                  ),
                                  const Divider(height: 1),
                                  _timelineRow(
                                    context,
                                    'Payment',
                                    paid
                                        ? 'Payment completed'
                                        : hasAddress
                                            ? 'Payment is ready'
                                            : 'Save your address before payment',
                                    paid
                                        ? 'Done'
                                        : hasAddress
                                            ? 'Ready'
                                            : 'Pending',
                                    paid,
                                    paid ? null : _paymentSheet,
                                    active: hasAddress && !paid,
                                  ),
                                  const Divider(height: 1),
                                  _timelineRow(
                                    context,
                                    'Delivery',
                                    'Expected in 3 days after order',
                                    deliveryDone ? 'Done' : 'Pending',
                                    deliveryDone,
                                    () {
                                      if (!paid) {
                                        _toast(
                                          'Complete payment before viewing delivery.',
                                        );
                                        return;
                                      }
                                      Navigator.pushNamed(
                                        context,
                                        '/construction/delivery-details',
                                        arguments: widget.orderId,
                                      );
                                    },
                                    active: paid && !deliveryDone,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            AppCard(
                              color: const Color(0xFFF5EBD6),
                              borderColor: const Color(0xFFE8DDC7),
                              child: const Text(
                                'We will notify you as soon as the final discount is ready.',
                                style: TextStyle(
                                  color: Color(0xFF064E3B),
                                  height: 1.45,
                                ),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            AppCard(
                              color: const Color(0xFFF5EBD6),
                              borderColor: const Color(0xFFE8DDC7),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Final price',
                                    style: TextStyle(
                                      color: Color(0xFF064E3B),
                                      fontSize: 17,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: AppSpacing.sm),
                                  Text(
                                    'Discount: ${discount == null ? '—' : '${discount.toStringAsFixed(2)}%'}',
                                    style: TextStyle(
                                      color: colors.onSurfaceVariant,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: AppSpacing.xs),
                                  Text(
                                    amount == null
                                        ? 'Final payable amount unavailable'
                                        : '₹${amount.toStringAsFixed(2)} total',
                                    style: const TextStyle(
                                      color: Color(0xFF064E3B),
                                      fontSize: 20,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: AppSpacing.md),
                                  SizedBox(
                                    width: double.infinity,
                                    child: FilledButton(
                                      onPressed:
                                          paid || !hasAddress || amount == null
                                              ? null
                                              : _paymentSheet,
                                      style: FilledButton.styleFrom(
                                        backgroundColor:
                                            const Color(0xFF064E3B),
                                        foregroundColor: Colors.white,
                                        disabledBackgroundColor:
                                            const Color(0xFFCBD5CE),
                                        disabledForegroundColor:
                                            const Color(0xFF52615A),
                                        padding: const EdgeInsets.symmetric(
                                          vertical: AppSpacing.md,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            AppRadius.md,
                                          ),
                                        ),
                                      ),
                                      child: Text(
                                        paid
                                            ? 'Paid ✓'
                                            : amount == null
                                                ? 'Pay unavailable'
                                                : 'Pay ₹${amount.toStringAsFixed(2)}',
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (_error != null) ...[
                              const SizedBox(height: AppSpacing.md),
                              Text(
                                _error!,
                                style: TextStyle(color: colors.error),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
        );
      }),
    );
  }
}

class _PaymentResult {
  const _PaymentResult(this.method, this.reference);
  final String method;
  final String? reference;
}

class _PaymentSheet extends StatefulWidget {
  const _PaymentSheet({required this.total});
  final double total;
  @override
  State<_PaymentSheet> createState() => _PaymentSheetState();
}

class _PaymentSheetState extends State<_PaymentSheet> {
  final _upi = TextEditingController();
  String _method = 'UPI';
  bool _processing = false;
  String? _error;
  @override
  void dispose() {
    _upi.dispose();
    super.dispose();
  }

  Future<void> _pay() async {
    if (_method == 'UPI' &&
        !RegExp(r'^[\w.\-]{2,256}@[\w]{2,64}$').hasMatch(_upi.text.trim())) {
      setState(() => _error = 'Enter a valid UPI ID');
      return;
    }
    setState(() {
      _processing = true;
      _error = null;
    });
    await Future<void>.delayed(const Duration(milliseconds: 900));
    if (mounted) {
      Navigator.pop(context,
          _PaymentResult(_method, _method == 'UPI' ? _upi.text.trim() : null));
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
      padding: EdgeInsets.fromLTRB(
          20, 20, 20, MediaQuery.of(context).viewInsets.bottom + 20),
      child: SingleChildScrollView(
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
            Text(
              'Payment',
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(color: Theme.of(context).colorScheme.primary),
            ),
            const SizedBox(height: 8),
            Text('Amount due · ₹${widget.total.toStringAsFixed(2)}'),
            RadioGroup<String>(
              groupValue: _method,
              onChanged: (value) {
                if (_processing || value == null) return;
                setState(() {
                  _method = value;
                  _error = null;
                });
              },
              child: Column(children: [
                for (final method in [
                  'UPI',
                  'Card',
                  'Net Banking',
                  'Cash on Delivery'
                ])
                  RadioListTile<String>(
                    contentPadding: EdgeInsets.zero,
                    value: method,
                    enabled: !_processing,
                    title: Text(method),
                  ),
              ]),
            ),
            if (_method == 'UPI')
              TextField(
                  controller: _upi,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                      labelText: 'UPI ID', hintText: 'name@bank')),
            if (_error != null)
              Text(_error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error)),
            const SizedBox(height: 12),
            FilledButton(
                onPressed: _processing ? null : _pay,
                child: Text(_processing
                    ? 'Processing...'
                    : 'Pay ₹${widget.total.toStringAsFixed(2)}')),
          ])));
}

class _AddressFlowSheet extends StatefulWidget {
  const _AddressFlowSheet({this.initial, this.initialName, this.initialMobile});
  final Map<String, String>? initial;
  final String? initialName;
  final String? initialMobile;
  @override
  State<_AddressFlowSheet> createState() => _AddressFlowSheetState();
}

class _AddressFlowSheetState extends State<_AddressFlowSheet> {
  bool _located = false;
  bool _tried = false;
  bool _lookingUp = false;
  String _type = 'Site';
  final _name = TextEditingController();
  final _mobile = TextEditingController();
  final _pin = TextEditingController();
  final _locality = TextEditingController();
  final _address = TextEditingController();
  final _city = TextEditingController();
  final _state = TextEditingController();
  final _landmark = TextEditingController();
  final _alternate = TextEditingController();

  @override
  void initState() {
    super.initState();
    final address = widget.initial;
    _name.text = address?['name'] ?? widget.initialName ?? '';
    _mobile.text = address?['mobile'] ?? widget.initialMobile ?? '';
    _located = address?['location'] == 'current';
    _pin.text = address?['pincode'] ?? '';
    _locality.text = address?['locality'] ?? '';
    _address.text = address?['address'] ?? '';
    _city.text = address?['city'] ?? '';
    _state.text = address?['state'] ?? '';
    _landmark.text = address?['landmark'] ?? '';
    _alternate.text = address?['alternatePhone'] ?? '';
    _type = address?['type'] ?? 'Site';
  }

  @override
  void dispose() {
    for (final controller in [
      _name,
      _mobile,
      _pin,
      _locality,
      _address,
      _city,
      _state,
      _landmark,
      _alternate,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  String? _required(TextEditingController controller, {int min = 2}) =>
      controller.text.trim().length < min ? 'Required' : null;

  Future<void> _lookupPin() async {
    if (!RegExp(r'^\d{6}$').hasMatch(_pin.text)) return;
    setState(() => _lookingUp = true);
    try {
      final response = await Dio()
          .get('https://api.postalpincode.in/pincode/${_pin.text.trim()}');
      final offices =
          response.data is List && (response.data as List).isNotEmpty
              ? response.data[0]['PostOffice'] as List?
              : null;
      if (offices != null && offices.isNotEmpty && mounted) {
        _city.text = '${offices.first['District'] ?? ''}';
        _state.text = '${offices.first['State'] ?? ''}';
      }
    } catch (_) {
      // City and state remain editable if the lookup service is unavailable.
    }
    if (mounted) setState(() => _lookingUp = false);
  }

  void _save() {
    setState(() => _tried = true);
    final valid = _located &&
        RegExp(r'^\d{6}$').hasMatch(_pin.text.trim()) &&
        _required(_city) == null &&
        _required(_state) == null &&
        _required(_locality) == null &&
        _required(_address, min: 5) == null;
    if (!valid) return;
    Navigator.pop(context, {
      'location': 'current',
      'name': _name.text.trim(),
      'mobile': _mobile.text.trim(),
      'pincode': _pin.text.trim(),
      'locality': _locality.text.trim(),
      'address': _address.text.trim(),
      'city': _city.text.trim(),
      'state': _state.text.trim(),
      'landmark': _landmark.text.trim(),
      'alternatePhone': _alternate.text.trim(),
      'type': _type,
    });
  }

  InputDecoration _decoration(
    String hint, {
    String? error,
    int? maxLength,
  }) {
    final colors = Theme.of(context).colorScheme;
    final borderColor = _tried && error != null ? colors.error : colors.outline;
    return InputDecoration(
      hintText: hint,
      errorText: _tried ? error : null,
      counterText: '',
      filled: true,
      fillColor: colors.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: borderColor),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: borderColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: colors.primary, width: 1.4),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: colors.error),
      ),
    );
  }

  Widget _field(
    String hint,
    TextEditingController controller, {
    bool required = true,
    int minLength = 2,
    int? maxLength,
    TextInputType? keyboardType,
    ValueChanged<String>? onChanged,
  }) {
    final error = !required
        ? null
        : controller == _pin
            ? (RegExp(r'^\d{6}$').hasMatch(_pin.text.trim())
                ? null
                : 'Enter a 6-digit pincode')
            : _required(controller, min: minLength);
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      maxLength: maxLength,
      onChanged: onChanged,
      textCapitalization: TextCapitalization.words,
      decoration: _decoration(hint, error: error, maxLength: maxLength),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
        MediaQuery.of(context).viewInsets.bottom + AppSpacing.lg,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Delivery address & location',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: colors.primary,
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: AppSpacing.md),
            OutlinedButton.icon(
              onPressed: () => setState(() => _located = true),
              icon: Icon(
                _located ? Icons.check_circle : Icons.location_on,
                color: colors.primary,
              ),
              label: Text(
                _located
                    ? 'Current location selected'
                    : 'Use my current location',
                style: TextStyle(
                    color: colors.onSurface, fontWeight: FontWeight.w700),
              ),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(54),
                backgroundColor: colors.surfaceContainerHighest,
                side: BorderSide(
                    color: _tried && !_located ? colors.error : colors.outline),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
            ),
            if (_tried && !_located)
              Padding(
                padding: const EdgeInsets.only(top: 6, left: 4),
                child: Text('Select your current location to continue',
                    style: TextStyle(color: colors.error, fontSize: 12)),
              ),
            const SizedBox(height: AppSpacing.xl),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _field(
                    'Pincode',
                    _pin,
                    maxLength: 6,
                    keyboardType: TextInputType.number,
                    onChanged: (value) {
                      if (value.length == 6) _lookupPin();
                    },
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(child: _field('City', _city)),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            _field('State', _state),
            const SizedBox(height: AppSpacing.sm),
            _field('Locality / Area', _locality),
            const SizedBox(height: AppSpacing.sm),
            _field('House no., Building, Street', _address, minLength: 5),
            const SizedBox(height: AppSpacing.sm),
            _field('Landmark (optional)', _landmark),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: ['Site', 'Home', 'Work'].map((type) {
                final selected = _type == type;
                return Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(
                      right: type == 'Work' ? 0 : AppSpacing.sm,
                    ),
                    child: InkWell(
                      onTap: () => setState(() => _type = type),
                      borderRadius: BorderRadius.circular(11),
                      child: Container(
                        height: 44,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: selected
                              ? colors.primaryContainer
                              : colors.surface,
                          borderRadius: BorderRadius.circular(11),
                          border: Border.all(
                            color: selected ? colors.primary : colors.outline,
                          ),
                        ),
                        child: Text(
                          type,
                          style: TextStyle(
                            color: colors.onSurface,
                            fontWeight:
                                selected ? FontWeight.w700 : FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: AppSpacing.sm),
            _field('Alternate phone (optional)', _alternate,
                required: false, keyboardType: TextInputType.phone),
            const SizedBox(height: AppSpacing.lg),
            FilledButton(
              onPressed: _lookingUp ? null : _save,
              style: FilledButton.styleFrom(
                backgroundColor: colors.primary,
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              child:
                  Text(_lookingUp ? 'Looking up pincode...' : 'Save address'),
            ),
          ],
        ),
      ),
    );
  }
}
