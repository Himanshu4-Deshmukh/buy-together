import 'package:flutter/material.dart';

import '../../ui/design_system.dart';
import 'admin_api.dart';
import 'admin_error.dart';
import 'admin_guard.dart';
import 'admin_navigation.dart';

class AdminSlotDetailScreen extends StatelessWidget {
  const AdminSlotDetailScreen({super.key, required this.slotId, this.api});
  final String slotId;
  final AdminApi? api;

  @override
  Widget build(BuildContext context) => AdminGuard(
        child: _AdminSlotDetailContent(
            slotId: slotId, api: api ?? defaultAdminApi),
      );
}

class _AdminSlotDetailContent extends StatefulWidget {
  const _AdminSlotDetailContent({required this.slotId, required this.api});
  final String slotId;
  final AdminApi api;

  @override
  State<_AdminSlotDetailContent> createState() =>
      _AdminSlotDetailContentState();
}

class _AdminSlotDetailContentState extends State<_AdminSlotDetailContent> {
  bool _loading = true;
  bool _busy = false;
  String? _error;
  Map<String, dynamic> _detail = {};

  Map<String, dynamic> get _slot =>
      Map<String, dynamic>.from(_detail['slot'] as Map? ?? const {});
  List<Map<String, dynamic>> get _participants =>
      (_detail['participants'] as List? ?? const [])
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
  List<Map<String, dynamic>> get _bookings =>
      (_detail['bookings'] as List? ?? const [])
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();

  bool get _hasUnrevealedBookings =>
      _bookings.any((booking) => booking['discountStatus'] != 'READY');

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final detail = await widget.api.get('/admin/slots/${widget.slotId}');
      if (!mounted) return;
      setState(() {
        _detail = detail;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = adminErrorMessage(error);
      });
    }
  }

  Future<void> _cancelSlot() async {
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => const _CancelSlotDialog(),
    );
    if (reason == null) return;
    await _performAction(
      () => widget.api.post(
        '/admin/slots/${widget.slotId}/cancel',
        data: {'reason': reason},
      ),
      'Slot cancelled.',
    );
  }

  Future<void> _closeAndFinalize() async {
    final values = await showDialog<Map<String, double>?>(
      context: context,
      builder: (_) => _CloseSlotDialog(
        currentDiscount:
            (_slot['currentDiscountPercent'] as num?)?.toDouble() ?? 0,
        maxAllowed:
            ((_slot['productId'] as Map?)?['maxDiscountPercent'] as num?)
                    ?.toDouble() ??
                (_slot['discountTargetPercent'] as num?)?.toDouble() ??
                100,
      ),
    );
    if (values == null) return;
    await _performAction(
      () => widget.api.post(
        '/admin/slots/${widget.slotId}/close',
        data: values,
      ),
      'Slot closed and bookings finalized.',
    );
  }

  Future<void> _setFinalDiscount() async {
    final percent = await showDialog<double>(
      context: context,
      builder: (_) => const _FinalDiscountDialog(),
    );
    if (percent == null) return;
    await _performAction(
      () => widget.api.post(
        '/admin/slots/${widget.slotId}/final-discount',
        data: {'percent': percent},
      ),
      'Final discount updated.',
    );
  }

  Future<void> _revealNow() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Reveal discounts now?'),
        content: const Text(
          'This will make the final discount visible to all members.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Reveal now'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _performAction(
      () => widget.api.post('/admin/slots/${widget.slotId}/reveal'),
      'Final offer is now visible to all slot members.',
    );
  }

  bool get _isProperty =>
      _slot['categoryName']?.toString().toLowerCase().startsWith('propert') ==
      true;

  Future<void> _setSiteVisit(String status) async {
    DateTime? visitAt;
    if (status == 'SCHEDULED') {
      visitAt = await showDatePicker(
        context: context,
        firstDate: DateTime.now(),
        lastDate: DateTime.now().add(const Duration(days: 365)),
        initialDate: DateTime.now().add(const Duration(days: 1)),
      );
      if (visitAt == null) return;
    }
    await _performAction(
      () => widget.api
          .patch('/admin/slots/${widget.slotId}/property-workflow', data: {
        'siteVisitStatus': status,
        if (visitAt != null) 'siteVisitAt': visitAt.toUtc().toIso8601String(),
      }),
      status == 'COMPLETED'
          ? 'Site visit marked complete.'
          : 'Site visit scheduled.',
    );
  }

  Future<void> _editPropertyDetails() async {
    final token =
        TextEditingController(text: _slot['tokenAmount']?.toString() ?? '');
    final name =
        TextEditingController(text: _slot['sellerName']?.toString() ?? '');
    final phone =
        TextEditingController(text: _slot['sellerPhone']?.toString() ?? '');
    final payment = TextEditingController(
        text: _slot['sellerPaymentDetails']?.toString() ?? '');
    final details = await showDialog<Map<String, dynamic>>(
        context: context,
        builder: (dialogContext) => AlertDialog(
              title: const Text('Token and seller details'),
              content: SingleChildScrollView(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                TextField(
                    controller: token,
                    keyboardType: TextInputType.number,
                    decoration:
                        const InputDecoration(labelText: 'Token amount (INR)')),
                TextField(
                    controller: name,
                    decoration:
                        const InputDecoration(labelText: 'Seller name')),
                TextField(
                    controller: phone,
                    decoration:
                        const InputDecoration(labelText: 'Seller phone')),
                TextField(
                    controller: payment,
                    maxLines: 3,
                    decoration: const InputDecoration(
                        labelText: 'Seller payment details')),
              ])),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(dialogContext),
                    child: const Text('Cancel')),
                FilledButton(
                    onPressed: () => Navigator.pop(dialogContext, {
                          'tokenAmount': double.tryParse(token.text.trim()),
                          'sellerName': name.text.trim(),
                          'sellerPhone': phone.text.trim(),
                          'sellerPaymentDetails': payment.text.trim(),
                        }),
                    child: const Text('Save'))
              ],
            ));
    token.dispose();
    name.dispose();
    phone.dispose();
    payment.dispose();
    if (details == null) return;
    final amount = details.remove('tokenAmount');
    if (amount != null) details['tokenAmount'] = amount;
    await _performAction(
        () => widget.api.patch(
            '/admin/slots/${widget.slotId}/property-workflow',
            data: details),
        'Properties workflow details saved.');
  }

  Future<void> _editTokenAmount() async {
    final controller =
        TextEditingController(text: _slot['tokenAmount']?.toString() ?? '');
    final amount = await showDialog<double>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Set token amount'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Token amount (INR)'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(
                  dialogContext, double.tryParse(controller.text.trim())),
              child: const Text('Save')),
        ],
      ),
    );
    controller.dispose();
    if (amount == null || amount <= 0) return;
    await _performAction(
      () => widget.api.patch('/admin/slots/${widget.slotId}/property-workflow',
          data: {'tokenAmount': amount}),
      'Token amount saved.',
    );
  }

  Future<void> _performAction(
    Future<dynamic> Function() request,
    String success,
  ) async {
    setState(() => _busy = true);
    try {
      await request();
      _message(success);
      await _load();
    } catch (error) {
      _message(adminErrorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _message(String message) {
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Slot details')),
        bottomNavigationBar: const AdminNavigation(currentIndex: 1),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? AdminLoadFailure(message: _error!, onRetry: _load)
                : RefreshIndicator(
                    onRefresh: _load,
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      children: [
                        Text(
                          _slot['productName']?.toString() ?? 'Slot',
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                        Text(
                          '${_slot['categoryName'] ?? 'Category'} - ${_slot['city'] ?? ''}',
                        ),
                        Text('Status: ${_slot['status'] ?? 'Unknown'}'),
                        if (_isProperty) ...[
                          const SizedBox(height: AppSpacing.md),
                          Card(
                              child: Padding(
                                  padding: const EdgeInsets.all(AppSpacing.md),
                                  child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text('Properties workflow',
                                            style: Theme.of(context)
                                                .textTheme
                                                .titleMedium),
                                        Text(
                                            'Site visit: ${_slot['siteVisitStatus'] ?? 'NOT_REQUESTED'}${_slot['siteVisitAt'] == null ? '' : ' · ${_slot['siteVisitAt']}'}'),
                                        if (_slot['status'] == 'CLOSED' &&
                                            _slot['siteVisitStatus'] !=
                                                'COMPLETED') ...[
                                          TextButton(
                                              onPressed: _busy
                                                  ? null
                                                  : () => _setSiteVisit(
                                                      'SCHEDULED'),
                                              child: const Text(
                                                  'Schedule site visit')),
                                          FilledButton.tonal(
                                              onPressed: _busy
                                                  ? null
                                                  : () => _setSiteVisit(
                                                      'COMPLETED'),
                                              child: const Text(
                                                  'Mark site visit completed')),
                                        ],
                                        TextButton.icon(
                                            onPressed: _busy
                                                ? null
                                                : _editPropertyDetails,
                                            icon:
                                                const Icon(Icons.edit_outlined),
                                            label: const Text(
                                                'Token and seller details')),
                                      ]))),
                        ],
                        if (!_isProperty)
                          TextButton.icon(
                            onPressed: _busy ? null : _editTokenAmount,
                            icon: const Icon(Icons.payments_outlined),
                            label: const Text('Set token amount'),
                          ),
                        if (_slot['status'] == 'CLOSED')
                          Text(
                            'Locked discount: ${_slot['lockedDiscountPercent'] ?? 'Not set'}%',
                          ),
                        if (_slot['status'] == 'OPEN') ...[
                          const SizedBox(height: AppSpacing.md),
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: Theme.of(context).colorScheme.primary,
                            ),
                            onPressed: _busy ? null : _closeAndFinalize,
                            icon: const Icon(Icons.check_circle_outline),
                            label: const Text('Close & Finalize'),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          FilledButton.tonalIcon(
                            onPressed: _busy ? null : _cancelSlot,
                            icon: const Icon(Icons.cancel_outlined),
                            label: const Text('Cancel slot'),
                          ),
                        ],
                        if (_slot['status'] == 'CLOSED' &&
                            _hasUnrevealedBookings &&
                            (!_isProperty ||
                                _slot['siteVisitStatus'] == 'COMPLETED')) ...[
                          const SizedBox(height: AppSpacing.md),
                          OutlinedButton(
                            onPressed: _busy ? null : _setFinalDiscount,
                            child: const Text('Set final discount'),
                          ),
                          FilledButton(
                            onPressed: _busy ? null : _revealNow,
                            child: const Text('Reveal now'),
                          ),
                        ],
                        if (_isProperty &&
                            _slot['status'] == 'CLOSED' &&
                            _hasUnrevealedBookings &&
                            _slot['siteVisitStatus'] != 'COMPLETED')
                          const Padding(
                              padding: EdgeInsets.only(top: AppSpacing.sm),
                              child: Text(
                                  'Complete the site visit before setting and sharing the final discount.')),
                        const SizedBox(height: AppSpacing.lg),
                        Text(
                          'Participants',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        if (_participants.isEmpty)
                          const Padding(
                            padding: EdgeInsets.all(AppSpacing.md),
                            child: Text('No participants found.'),
                          ),
                        for (final participant in _participants)
                          Card(
                            child: ListTile(
                              title: Text(
                                participant['name']?.toString() ??
                                    'Unknown user',
                              ),
                              subtitle: Text(
                                [
                                  participant['email']?.toString() ?? '',
                                  if (participant['phone'] != null)
                                    participant['phone'].toString(),
                                  'Joined: ${participant['joinedAt'] ?? 'Unknown'}',
                                  'Status: ${participant['status'] ?? 'JOINED'}',
                                ].where((value) => value.isNotEmpty).join('\n'),
                              ),
                              isThreeLine: true,
                              trailing: participant['bookingId'] == null
                                  ? null
                                  : const Icon(Icons.receipt_long_outlined),
                            ),
                          ),
                        if (_slot['status'] == 'CLOSED') ...[
                          const SizedBox(height: AppSpacing.lg),
                          Text(
                            'Bookings',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          if (_bookings.isEmpty)
                            const Padding(
                              padding: EdgeInsets.all(AppSpacing.md),
                              child: Text('No booking summaries found.'),
                            ),
                          for (final booking in _bookings)
                            Card(
                              child: ListTile(
                                title: Text(
                                  booking['name']?.toString() ?? 'Unknown user',
                                ),
                                subtitle: Text(
                                  'Fulfillment: ${booking['fulfillmentStatus']} · Discount: ${booking['discountStatus']}',
                                ),
                                trailing: Text(
                                  '${booking['lockedDiscountPercent'] ?? '—'}%',
                                ),
                              ),
                            ),
                        ],
                      ],
                    ),
                  ),
      );
}

class _CloseSlotDialog extends StatefulWidget {
  const _CloseSlotDialog({
    required this.currentDiscount,
    required this.maxAllowed,
  });
  final double currentDiscount;
  final double maxAllowed;

  @override
  State<_CloseSlotDialog> createState() => _CloseSlotDialogState();
}

class _CloseSlotDialogState extends State<_CloseSlotDialog> {
  late final TextEditingController _controller;
  final _formKey = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Close & finalize slot?'),
        content: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Current discount: ${widget.currentDiscount.toStringAsFixed(2)}%',
              ),
              TextFormField(
                controller: _controller,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Final discount % (optional)',
                ),
                validator: (value) {
                  if ((value ?? '').trim().isEmpty) return null;
                  final parsed = double.tryParse(value!.trim());
                  if (parsed == null ||
                      parsed < 0 ||
                      parsed > widget.maxAllowed) {
                    return 'Enter a number from 0 to ${widget.maxAllowed}.';
                  }
                  return null;
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Keep open'),
          ),
          FilledButton(
            onPressed: () {
              if (!_formKey.currentState!.validate()) return;
              final value = _controller.text.trim();
              Navigator.pop(
                context,
                value.isEmpty
                    ? <String, double>{}
                    : {'finalDiscount': double.parse(value)},
              );
            },
            child: const Text('Close & Finalize'),
          ),
        ],
      );
}

class _CancelSlotDialog extends StatefulWidget {
  const _CancelSlotDialog();

  @override
  State<_CancelSlotDialog> createState() => _CancelSlotDialogState();
}

class _CancelSlotDialogState extends State<_CancelSlotDialog> {
  final _controller = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Cancel slot?'),
        content: Form(
          key: _formKey,
          child: TextFormField(
            controller: _controller,
            minLines: 2,
            maxLines: 4,
            maxLength: 200,
            decoration: const InputDecoration(labelText: 'Reason'),
            validator: (value) => (value?.trim().length ?? 0) < 5
                ? 'Enter at least 5 characters.'
                : null,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Keep slot'),
          ),
          FilledButton(
            onPressed: () {
              if (_formKey.currentState!.validate()) {
                Navigator.pop(context, _controller.text.trim());
              }
            },
            child: const Text('Cancel slot'),
          ),
        ],
      );
}

class _FinalDiscountDialog extends StatefulWidget {
  const _FinalDiscountDialog();

  @override
  State<_FinalDiscountDialog> createState() => _FinalDiscountDialogState();
}

class _FinalDiscountDialogState extends State<_FinalDiscountDialog> {
  final _controller = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Set final discount'),
        content: Form(
          key: _formKey,
          child: TextFormField(
            controller: _controller,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Discount percent'),
            validator: (value) {
              final parsed = double.tryParse(value?.trim() ?? '');
              if (parsed == null || parsed < 0 || parsed > 100) {
                return 'Enter a number from 0 to 100.';
              }
              return null;
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (_formKey.currentState!.validate()) {
                Navigator.pop(context, double.parse(_controller.text.trim()));
              }
            },
            child: const Text('Set discount'),
          ),
        ],
      );
}
