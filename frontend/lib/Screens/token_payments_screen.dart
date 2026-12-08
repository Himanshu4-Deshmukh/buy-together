import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/network/api_client.dart';
import '../core/network/workflow_realtime_client.dart';
import '../ui/design_system.dart';

class TokenPaymentsScreen extends StatefulWidget {
  const TokenPaymentsScreen({super.key, this.initialBookingId});
  final String? initialBookingId;

  @override
  State<TokenPaymentsScreen> createState() => _TokenPaymentsScreenState();
}

class _TokenPaymentsScreenState extends State<TokenPaymentsScreen>
    with WidgetsBindingObserver {
  bool _loading = true;
  String? _error;
  String? _payingBookingId;
  List<Map<String, dynamic>> _bookings = [];
  StreamSubscription<Map<String, dynamic>>? _realtimeSubscription;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(WorkflowRealtimeClient.instance.connect());
    _realtimeSubscription =
        WorkflowRealtimeClient.instance.events.listen((event) {
      if (const {
        'property:offer-ready',
        'property:offer-response',
        'token-payment:updated',
        'connection:restored',
      }.contains(event['event'])) {
        _load(showLoading: false);
      }
    });
    _load();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load(showLoading: false);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _realtimeSubscription?.cancel();
    super.dispose();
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
                        title: 'No token payments',
                        description:
                            'Token amounts for your confirmed group bookings will appear here.',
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
    final category = booking['categoryId'];
    final categoryName = category is Map
        ? category['name']?.toString() ?? 'Group booking'
        : 'Group booking';
    final isProperty = categoryName.toLowerCase().contains('propert') ||
        categoryName.toLowerCase().contains('flat') ||
        categoryName.toLowerCase().contains('plot');
    final offerAccepted = booking['offerResponse'] == 'ACCEPTED';
    final offerDeclined = booking['offerResponse'] == 'REJECTED';
    final slotAmount = slot['tokenAmount'] as num?;
    final amount = slotAmount;
    final canPay = discountReady &&
        !tokenPaid &&
        amount != null &&
        (!isProperty || offerAccepted);
    final demoEnabled = booking['demoPaymentEnabled'] == true;
    final paymentGatewayEnabled = booking['paymentGatewayEnabled'] == true;
    final bookingId = booking['_id']?.toString();
    final paying = bookingId != null && _payingBookingId == bookingId;
    final title = booking['productName']?.toString() ??
        slot['productName']?.toString() ??
        'Group booking';
    final status = tokenPaid
        ? 'Token Received'
        : canPay
            ? 'Payment due'
            : isProperty && discountReady && offerDeclined
                ? 'Offer declined'
                : isProperty && discountReady
                    ? 'Offer response needed'
                    : 'Waiting for final discount';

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
                    Icons.shopping_bag_outlined,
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
            _PaymentProgress(
                paid: tokenPaid, offerAccepted: !isProperty || offerAccepted),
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
            if (isProperty &&
                discountReady &&
                !offerAccepted &&
                !offerDeclined) ...[
              const SizedBox(height: AppSpacing.md),
              const _InfoBanner(
                icon: Icons.fact_check_outlined,
                message:
                    'Review and accept the final offer in My Bookings before paying the token.',
              ),
            ],
            if (isProperty && discountReady && offerDeclined) ...[
              const SizedBox(height: AppSpacing.md),
              const _InfoBanner(
                icon: Icons.info_outline_rounded,
                message:
                    'You declined this offer. Token payment is unavailable.',
              ),
            ],
            if (canPay && paymentGatewayEnabled) ...[
              const SizedBox(height: AppSpacing.md),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed:
                      paying ? null : () => _payOnlineToken(booking, amount),
                  icon: paying
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.lock_outline_rounded),
                  label: Text(
                    paying ? 'Opening secure payment…' : 'Pay securely',
                  ),
                ),
              ),
            ],
            if (canPay && demoEnabled) ...[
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
                        'Demo payment: use a simulated method. No money will be charged; your receipt will be marked DEMO.',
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
                    paying ? 'Recording payment…' : 'Demo token payment',
                  ),
                ),
              ),
            ],
            if (canPay && !demoEnabled && !paymentGatewayEnabled) ...[
              const SizedBox(height: AppSpacing.md),
              const _InfoBanner(
                icon: Icons.support_agent_rounded,
                message:
                    'Online token payment is not available yet. Contact our team for help.',
              ),
            ],
            if (tokenPaid) ...[
              const SizedBox(height: AppSpacing.lg),
              _receiptCard(booking, amount),
              const SizedBox(height: AppSpacing.md),
              _supportContact(isProperty: isProperty),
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
              'Transaction ID',
              booking['tokenReceiptNumber']?.toString() ??
                  booking['tokenPaymentReference']?.toString() ??
                  'Not available',
            ),
            _receiptLine(
              'Payment status',
              booking['tokenPaymentMode'] == 'SIMULATED'
                  ? 'Token Received (DEMO)'
                  : 'Token Received',
            ),
            _receiptLine(
                'Paid on', _paidAt(booking['tokenPaidAt']?.toString())),
            if (booking['tokenPaymentMode'] == 'SIMULATED') ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                'DEMO transaction. No money was charged.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ],
        ),
      );

  Widget _supportContact({required bool isProperty}) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: AppColors.stone),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'For further details regarding this ${isProperty ? 'property' : 'product'}, please contact us at:',
              style: TextStyle(color: AppColors.bodyColor),
            ),
            const SizedBox(height: AppSpacing.xs),
            TextButton.icon(
              onPressed: _callSupport,
              icon: const Icon(Icons.call_rounded),
              label: const Text('8055223358'),
            ),
          ],
        ),
      );

  Future<void> _callSupport() async {
    final uri = Uri(scheme: 'tel', path: '8055223358');
    await launchUrl(uri);
  }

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
        : DateFormat('dd MMM yyyy, hh:mm a', 'en_IN').format(date.toLocal());
  }

  Future<void> _payOnlineToken(
    Map<String, dynamic> booking,
    num amount,
  ) async {
    final bookingId = booking['_id']?.toString();
    if (bookingId == null) return;
    setState(() => _payingBookingId = bookingId);
    try {
      final response = await ApiClient.instance.post(
        '/bookings/$bookingId/token-payment-link',
      );
      final data = response.data;
      final url = data is Map ? data['url']?.toString() : null;
      if (url == null || url.isEmpty) {
        await _load(showLoading: false);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text(
                'Payment is processing. This screen will update when confirmed.'),
          ));
        }
        return;
      }
      final launched = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
      if (!launched) throw StateError('Could not open the secure payment page');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(
              'Complete the ₹${amount.toStringAsFixed(0)} payment. The receipt will appear after verification.'),
        ));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Could not start payment. Please try again.')),
        );
      }
    } finally {
      if (mounted) setState(() => _payingBookingId = null);
    }
  }

  Future<void> _payDemoToken(Map<String, dynamic> booking, num amount) async {
    var method = 'UPI';
    var acceptedTerms = false;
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
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: acceptedTerms,
                title: const Text('I agree to the token and refund terms'),
                onChanged: (value) =>
                    setDialogState(() => acceptedTerms = value ?? false),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: acceptedTerms
                  ? () => Navigator.pop(dialogContext, method)
                  : null,
              child: const Text('Pay token'),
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
        await showDialog<void>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            icon: const Icon(Icons.check_circle_rounded,
                color: AppColors.success, size: 56),
            title: const Text('Your order is confirmed'),
            content: Text(
              'Token paid: ₹${amount.toStringAsFixed(0)}\nYour order ID: $bookingId',
            ),
            actions: [
              FilledButton.icon(
                onPressed: () {
                  Navigator.pop(dialogContext);
                  Navigator.pushNamed(
                    context,
                    '/bookings/track-order',
                    arguments: bookingId,
                  );
                },
                icon: const Icon(Icons.local_shipping_outlined),
                label: const Text('Track your order'),
              ),
            ],
          ),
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
  const _PaymentProgress({required this.paid, required this.offerAccepted});
  final bool paid;
  final bool offerAccepted;

  @override
  Widget build(BuildContext context) {
    final steps = [
      ('Final Offer', offerAccepted, offerAccepted ? 'Completed' : 'Pending'),
      ('Token Payment', paid, paid ? 'Completed' : 'Pending'),
      ('Receipt', paid, paid ? 'Available' : 'Pending'),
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
                  '${steps[index].$1}\n${steps[index].$3}',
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
