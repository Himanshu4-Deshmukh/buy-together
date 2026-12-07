import 'dart:async';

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
    extends State<ConstructionOrderStatusScreen> with WidgetsBindingObserver {
  Map<String, dynamic>? _order;
  late final ConstructionOrderFlowStore _store =
      ConstructionOrderFlowStore.instance;
  bool _loading = true;
  bool _savingPayment = false;
  bool _addressPromptShown = false;
  Timer? _refreshTimer;
  String? _error;

  double? _number(dynamic value) => value is num
      ? value.toDouble()
      : double.tryParse(value?.toString() ?? '');
  String get _rupeeSymbol => String.fromCharCode(0x20B9);

  double? get _bookingTotal => _number(_order?['bookingTotal']);

  double? get _bookingDiscountAmount {
    final order = _order;
    final savedAmount = _number(order?['discountAmount']);
    if (savedAmount != null && savedAmount > 0) return savedAmount;
    final discountUsed = order?['discountUsed'];
    if (discountUsed is Map) {
      final savedUsedAmount = _number(discountUsed['discountAmount']);
      if (savedUsedAmount != null && savedUsedAmount > 0) {
        return savedUsedAmount;
      }
    }
    return null;
  }

  Map<String, String>? get _savedAddress {
    final details = _order?['deliveryDetails'];
    if (details is! Map || details.isEmpty) return null;
    String value(String key, [String fallback = '']) =>
        (details[key] ?? fallback).toString();
    return {
      'name': value('name',
          _order?['fullName']?.toString() ?? value('contactAtSite')),
      'mobile': value('mobile', _order?['mobile']?.toString() ?? ''),
      'address': value('address', value('siteAddress')),
      'locality': value('locality'),
      'city': value('city'),
      'state': value('state'),
      'pincode': value('pincode'),
      'landmark': value('landmark'),
      'type': value('type', 'Site'),
      'location': value('location', 'current'),
      'alternatePhone': value('alternatePhone'),
    };
  }

  bool get _hasAddress => _savedAddress != null;

  String get _savedAddressSummary {
    final address = _savedAddress;
    if (address == null) return 'Delivery address saved';
    return [
      address['name'],
      address['address'],
      address['locality'],
      [address['city'], address['state'], address['pincode']]
          .where((part) => (part ?? '').isNotEmpty)
          .join(', '),
      if ((address['mobile'] ?? '').isNotEmpty)
        'Mobile: ${address['mobile']}',
    ].where((part) => (part ?? '').isNotEmpty).join(' · ');
  }

  bool get _isPaid {
    final order = _order;
    final paymentStatus = order?['paymentStatus']?.toString().toLowerCase();
    return order?['paid'] == true ||
        paymentStatus == 'paid' ||
        paymentStatus == 'completed';
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _store.addListener(_storeChanged);
    _startAutoRefresh();
    _load();
  }

  void _startAutoRefresh() {
    _refreshTimer?.cancel();
    _refreshTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!mounted || _loading ||
          WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed ||
          ModalRoute.of(context)?.isCurrent != true) {
        return;
      }
      _load();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _startAutoRefresh();
      if (!_loading) _load();
    } else {
      _refreshTimer?.cancel();
      _refreshTimer = null;
    }
  }

  void _storeChanged() {
    if (!mounted) return;
    setState(() {});
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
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
      if (!_addressPromptShown && !_hasAddress && !_isPaid) {
        _addressPromptShown = true;
        await Future<void>.delayed(const Duration(milliseconds: 900));
        if (mounted && !_hasAddress && !_isPaid) {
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
          initial: _savedAddress,
          initialName: _savedAddress?['name'],
          initialMobile: _savedAddress?['mobile'],
        ),
      ),
    );
    if (value == null || !mounted) return;
    try {
      final response = await ApiClient.instance.patch<Map<String, dynamic>>(
        '/construction-orders/${widget.orderId}/delivery-address',
        data: value,
      );
      if (!mounted) return;
      final updatedOrder = response.data;
      if (updatedOrder == null) {
        throw StateError('Saved address response did not contain the order');
      }
      _store.initializeOrder(widget.orderId, updatedOrder);
      setState(() => _order = updatedOrder);
    } catch (_) {
      if (mounted) _snack('Could not save the delivery address. Try again.');
      return;
    }
    _snack('Delivery address saved');
    if (_bookingTotal != null) await _paymentSheet();
  }

  Future<void> _paymentSheet() async {
    if (_isPaid || _savingPayment) return;
    if (!_hasAddress) {
      _toast('Save your delivery address before continuing to payment.');
      return;
    }
    final amount = _bookingTotal;
    if (amount == null) return;
    setState(() => _savingPayment = true);
    try {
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
      final paymentId = result.reference ??
          '${result.method}-${DateTime.now().microsecondsSinceEpoch}';
      final response = await ApiClient.instance.patch<Map<String, dynamic>>(
        '/construction-orders/${widget.orderId}/confirm-payment',
        data: {'paymentId': paymentId, 'amount': amount},
      );
      if (!mounted) return;
      final updatedOrder = response.data;
      if (updatedOrder == null ||
          updatedOrder['paymentStatus']?.toString().toLowerCase() != 'paid') {
        throw StateError('Payment confirmation was not saved');
      }
      _store.initializeOrder(widget.orderId, updatedOrder);
      _store.setPayment(widget.orderId, result.method,
          reference: result.reference);
      setState(() => _order = updatedOrder);
      _snack('Payment successful');
    } catch (_) {
      if (mounted) {
        _snack('Payment confirmation failed. Refresh the order to check status.');
      }
    } finally {
      if (mounted) setState(() => _savingPayment = false);
    }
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
    final amount = _bookingTotal;
    final discountAmount = _bookingDiscountAmount;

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
                                        ? _savedAddressSummary
                                        : 'Next step: Add delivery address & location',
                                    hasAddress ? 'Edit' : 'Pending',
                                    hasAddress,
                                    _addressSheet,
                                    active: !hasAddress,
                                  ),
                                  const Divider(height: 1),
                                  _timelineRow(
                                    context,
                                    'Payment',
                                    paid
                                        ? 'Payment successful'
                                        : 'Payment is ready',
                                    paid ? 'Done' : 'Ready',
                                    paid,
                                    null,
                                    active: hasAddress && !paid,
                                  ),
                                  const Divider(height: 1),
                                  _timelineRow(
                                    context,
                                    'Delivery',
                                    'Expected in 3 days after payment',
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
                                  if (discountAmount != null) ...[
                                    Text(
                                      'Discount: ${_rupeeSymbol}${discountAmount.toStringAsFixed(2)}',
                                      style: TextStyle(
                                        color: colors.onSurfaceVariant,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: AppSpacing.xs),
                                  ],
                                  Text(
                                    'Final payable amount ${_rupeeSymbol}${(amount ?? 0).toStringAsFixed(2)}',
                                    style: const TextStyle(
                                      color: Color(0xFF064E3B),
                                      fontSize: 20,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            SizedBox(
                              width: double.infinity,
                              child: FilledButton(
                                onPressed: paid || _savingPayment || !hasAddress
                                    ? null
                                    : amount == null
                                        ? null
                                        : _paymentSheet,
                                style: FilledButton.styleFrom(
                                  backgroundColor: paid || _savingPayment || !hasAddress || amount == null
                                      ? const Color(0xFFCBD5CE)
                                      : const Color(0xFF064E3B),
                                  foregroundColor: paid || _savingPayment || !hasAddress || amount == null
                                      ? const Color(0xFF52615A)
                                      : Colors.white,
                                  disabledBackgroundColor: const Color(0xFFCBD5CE),
                                  disabledForegroundColor: const Color(0xFF52615A),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: AppSpacing.md,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(AppRadius.md),
                                  ),
                                ),
                                child: Text(
                                  paid
                                      ? 'Payment successful'
                                      : _savingPayment
                                          ? 'Saving payment...'
                                      : amount == null
                                          ? 'Waiting for final discount'
                                          : 'Pay ${_rupeeSymbol}${amount.toStringAsFixed(2)}',
                                ),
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
