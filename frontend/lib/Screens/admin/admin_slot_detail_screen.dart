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
    child: _AdminSlotDetailContent(slotId: slotId, api: api ?? defaultAdminApi),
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
      'Reveal scheduled. The notification service will publish the discount shortly.',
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
                if (_slot['status'] == 'CLOSED')
                  Text(
                    'Locked discount: ${_slot['lockedDiscountPercent'] ?? 'Not set'}%',
                  ),
                if (_slot['status'] == 'OPEN') ...[
                  const SizedBox(height: AppSpacing.md),
                  FilledButton.tonalIcon(
                    onPressed: _busy ? null : _cancelSlot,
                    icon: const Icon(Icons.cancel_outlined),
                    label: const Text('Cancel slot'),
                  ),
                ],
                if (_slot['status'] == 'CLOSED' && _hasUnrevealedBookings) ...[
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
                        participant['name']?.toString() ?? 'Unknown user',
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
