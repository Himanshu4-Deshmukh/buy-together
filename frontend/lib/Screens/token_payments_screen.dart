import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/network/api_client.dart';
import '../ui/design_system.dart';

class TokenPaymentsScreen extends StatefulWidget {
  const TokenPaymentsScreen({super.key, this.initialBookingId});
  final String? initialBookingId;

  @override
  State<TokenPaymentsScreen> createState() => _TokenPaymentsScreenState();
}

class _TokenPaymentsScreenState extends State<TokenPaymentsScreen> {
  bool _loading = true;
  String? _error;
  String? _payingBookingId;
  List<Map<String, dynamic>> _bookings = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool showLoading = true}) async {
    if (showLoading && mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final response = await ApiClient.instance.list('/bookings/me');
      final rows = response
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .where(_isPropertiesBooking)
          .toList();
      final selectedId = widget.initialBookingId;
      if (selectedId != null) {
        rows.sort((a, b) =>
            (b['_id']?.toString() == selectedId ? 1 : 0) -
            (a['_id']?.toString() == selectedId ? 1 : 0));
      }
      if (!mounted) return;
      setState(() {
        _bookings = rows;
        _loading = false;
        _error = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not load your token payments. Please try again.';
        _loading = false;
      });
    }
  }

  bool _isPropertiesBooking(Map<String, dynamic> booking) {
    final category = booking['categoryId'];
    if (category is! Map) return false;
    final slug = category['slug']?.toString().toLowerCase();
    final name = category['name']?.toString().toLowerCase() ?? '';
    return slug == 'property-buying' ||
        name.contains('propert') ||
        name.contains('flat') ||
        name.contains('plot');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.ivory,
        appBar: AppBar(
          title: const Text('My Token Payments'),
          actions: [
            IconButton(
              tooltip: 'Refresh payments',
              onPressed: _loading ? null : _load,
              icon: const Icon(Icons.refresh),
            ),
            const SizedBox(width: AppSpacing.xs),
          ],
        ),
        body: _loading
            ? const AppSkeletonList(count: 2)
            : _error != null
                ? AppStateView(
                    icon: AppIcons.alert,
                    title: 'Unable to load payments',
                    description: _error!,
                    actionLabel: 'Try again',
                    onAction: _load,
                    error: true,
                  )
                : _bookings.isEmpty
                    ? const AppStateView(
                        icon: AppIcons.inbox,
                        title: 'No Properties token payments',
                        description:
                            'Token amounts for your Properties bookings will appear here.',
                      )
                    : RefreshIndicator(
                        color: AppColors.emeraldLight,
                        onRefresh: _load,
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 900),
                            child: ListView.separated(
                              physics: const AlwaysScrollableScrollPhysics(),
                              padding: const EdgeInsets.all(AppSpacing.lg),
                              itemCount: _bookings.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: AppSpacing.md),
                              itemBuilder: (context, index) =>
                                  _paymentCard(_bookings[index]),
                            ),
                          ),
                        ),
                      ),
      );

  Widget _paymentCard(Map<String, dynamic> booking) {
    final slot = booking['slotId'] is Map
        ? Map<String, dynamic>.from(booking['slotId'])
        : const <String, dynamic>{};
    final tokenPaid = booking['tokenPaidAt'] != null;
    final discountReady = booking['discountVisible'] == true;
    final slotAmount = slot['tokenAmount'] as num?;
    final amount = tokenPaid ? booking['tokenPaidAmount'] as num? : slotAmount;
    final demoEnabled = booking['demoPaymentEnabled'] == true;
    final bookingId = booking['_id']?.toString();
    final paying = bookingId != null && _payingBookingId == bookingId;
    final title = booking['productName']?.toString() ??
        slot['productName']?.toString() ??
        'Properties booking';
    final status = tokenPaid
        ? 'Token received'
        : discountReady
            ? 'Payment due'
            : 'Waiting for final offer';

    return AnimatedSize(
      duration: AppMotion.normal,
      curve: AppMotion.curve,
      alignment: Alignment.topCenter,
      child: AppCard(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: AppColors.emeraldSoft,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  child: const Icon(
                    Icons.apartment_rounded,
                    color: AppColors.emerald,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'Properties · ${slot['city'] ?? 'Location not set'}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                _PaymentStatus(label: status, complete: tokenPaid),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            _PaymentProgress(paid: tokenPaid, offerReady: discountReady),
            const SizedBox(height: AppSpacing.lg),
            if (amount != null)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.ivory,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(color: AppColors.stone),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Token amount',
                        style: Theme.of(context).textTheme.bodySmall),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      '₹${amount.toStringAsFixed(0)}',
                      style:
                          Theme.of(context).textTheme.headlineSmall?.copyWith(
                                color: AppColors.emerald,
                                fontWeight: FontWeight.w800,
                              ),
                    ),
                  ],
                ),
              ),
            if (!discountReady) ...[
              const SizedBox(height: AppSpacing.md),
              const _InfoBanner(
                icon: Icons.schedule_rounded,
                message:
                    'The token payment step will open after the site visit and final offer are complete.',
              ),
            ],
            if (discountReady && !tokenPaid && slotAmount == null) ...[
              const SizedBox(height: AppSpacing.md),
              const _InfoBanner(
                icon: Icons.info_outline_rounded,
                message:
                    'Our team is setting the token amount. It will appear here.',
              ),
            ],
            if (discountReady &&
                !tokenPaid &&
                amount != null &&
                demoEnabled) ...[
              const SizedBox(height: AppSpacing.md),
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.goldSoft.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.info_outline_rounded, color: AppColors.goldDeep),
                    SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        'Demo payment only. No money will be charged.',
                        style: TextStyle(color: AppColors.bodyColor),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed:
                      paying ? null : () => _payDemoToken(booking, amount),
                  icon: paying
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.lock_outline_rounded),
                  label: Text(
                    paying
                        ? 'Recording payment…'
                        : 'Pay ₹${amount.toStringAsFixed(0)}',
                  ),
                ),
              ),
            ],
            if (discountReady && !tokenPaid && !demoEnabled) ...[
              const SizedBox(height: AppSpacing.md),
              const _InfoBanner(
                icon: Icons.support_agent_rounded,
                message:
                    'Online token payment is not available yet. Please contact our team for help.',
              ),
            ],
            if (tokenPaid) ...[
              const SizedBox(height: AppSpacing.lg),
              _receiptCard(booking, amount),
            ],
          ],
        ),
      ),
    );
  }

  Widget _receiptCard(Map<String, dynamic> booking, num? amount) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.successSoft,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: AppColors.success.withValues(alpha: 0.2)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.verified_rounded, color: AppColors.success),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    booking['tokenPaymentMode'] == 'SIMULATED'
                        ? 'Demo payment receipt'
                        : 'Token payment received',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            _receiptLine(
              'Amount',
              amount == null ? 'Not recorded' : '₹${amount.toStringAsFixed(0)}',
            ),
            _receiptLine(
              'Method',
              _methodLabel(
                booking['tokenPaymentMethod']?.toString(),
                booking['tokenPaymentMode']?.toString(),
              ),
            ),
            _receiptLine(
              'Receipt',
              booking['tokenReceiptNumber']?.toString() ??
                  booking['tokenPaymentReference']?.toString() ??
                  'Not available',
            ),
            _receiptLine(
                'Paid on', _paidAt(booking['tokenPaidAt']?.toString())),
            if (booking['tokenPaymentMode'] == 'SIMULATED') ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Demo receipt only. No money was charged.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ],
        ),
      );

  Widget _receiptLine(String label, String value) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.xs),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 82,
              child: Text(
                label,
                style: const TextStyle(color: AppColors.captionColor),
              ),
            ),
            Expanded(child: SelectableText(value)),
          ],
        ),
      );

  String _methodLabel(String? method, String? mode) => switch (method) {
        'UPI' => 'UPI',
        'CARD' => 'Card',
        'BANK_TRANSFER' => 'Bank transfer',
        _ => mode == 'SIMULATED' ? 'Demo' : 'Manual confirmation',
      };

  String _paidAt(String? value) {
    final date = DateTime.tryParse(value ?? '');
    return date == null
        ? 'Time unavailable'
        : DateFormat('dd MMM yyyy, hh:mm a').format(date.toLocal());
  }

  Future<void> _payDemoToken(Map<String, dynamic> booking, num amount) async {
    var method = 'UPI';
    final selectedMethod = await showDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Pay token amount'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Amount: ₹${amount.toStringAsFixed(0)}',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpacing.xs),
              const Text(
                  'Select a demo payment method. No money will be charged.'),
              const SizedBox(height: AppSpacing.sm),
              DropdownButtonFormField<String>(
                initialValue: method,
                decoration: const InputDecoration(labelText: 'Payment method'),
                items: const [
                  DropdownMenuItem(value: 'UPI', child: Text('UPI')),
                  DropdownMenuItem(value: 'CARD', child: Text('Card')),
                  DropdownMenuItem(
                    value: 'BANK_TRANSFER',
                    child: Text('Bank transfer'),
                  ),
                ],
                onChanged: (value) =>
                    setDialogState(() => method = value ?? 'UPI'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, method),
              child: const Text('Complete demo payment'),
            ),
          ],
        ),
      ),
    );
    if (selectedMethod == null) return;
    final bookingId = booking['_id']?.toString();
    if (bookingId == null) return;
    setState(() => _payingBookingId = bookingId);
    try {
      await ApiClient.instance.post(
        '/bookings/${booking['_id']}/simulate-token-payment',
        data: {'paymentMethod': selectedMethod},
      );
      await _load(showLoading: false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Demo token payment recorded.')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Payment could not be recorded: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _payingBookingId = null);
    }
  }
}

class _PaymentStatus extends StatelessWidget {
  const _PaymentStatus({required this.label, required this.complete});
  final String label;
  final bool complete;

  @override
  Widget build(BuildContext context) {
    final color = complete ? AppColors.success : AppColors.goldDeep;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: complete ? AppColors.successSoft : AppColors.goldSoft,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: color,
              letterSpacing: 0.3,
            ),
      ),
    );
  }
}

class _PaymentProgress extends StatelessWidget {
  const _PaymentProgress({required this.paid, required this.offerReady});
  final bool paid;
  final bool offerReady;

  @override
  Widget build(BuildContext context) {
    final steps = [
      ('Final offer', offerReady),
      ('Token payment', paid),
      ('Receipt', paid),
    ];
    return Row(
      children: [
        for (var index = 0; index < steps.length; index++) ...[
          Expanded(
            child: Column(
              children: [
                AnimatedContainer(
                  duration: AppMotion.fast,
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color:
                        steps[index].$2 ? AppColors.emerald : AppColors.surface,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color:
                          steps[index].$2 ? AppColors.emerald : AppColors.stone,
                    ),
                  ),
                  child: Icon(
                    steps[index].$2 ? Icons.check_rounded : Icons.circle,
                    size: steps[index].$2 ? 17 : 7,
                    color:
                        steps[index].$2 ? Colors.white : AppColors.captionColor,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  steps[index].$1,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          if (index < steps.length - 1)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 20),
                child: Container(
                  height: 2,
                  color: steps[index].$2 ? AppColors.emerald : AppColors.stone,
                ),
              ),
            ),
        ],
      ],
    );
  }
}

class _InfoBanner extends StatelessWidget {
  const _InfoBanner({required this.icon, required this.message});
  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: AppColors.stone),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: AppColors.emeraldLight, size: 20),
            const SizedBox(width: AppSpacing.sm),
            Expanded(child: Text(message)),
          ],
        ),
      );
}
