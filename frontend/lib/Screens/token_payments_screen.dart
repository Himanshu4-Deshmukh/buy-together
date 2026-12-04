import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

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
  String? _reportingPaymentType;
  String? _editingPaymentType;
  String? _editingBookingId;
  final TextEditingController _paymentReferenceController =
      TextEditingController();
  List<Map<String, dynamic>> _bookings = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _paymentReferenceController.dispose();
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
              const SizedBox(height: AppSpacing.md),
              _postTokenWorkflow(booking),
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

  Widget _postTokenWorkflow(Map<String, dynamic> booking) {
    final bookingReference = booking['bookingPaymentReference']?.toString();
    final finalReference = booking['finalPaymentReference']?.toString();
    final agreementShared = booking['agreementDocumentUrl'] != null;
    final agreementSigned = booking['agreementSigned'] == true;
    final finalPaymentReceived = booking['finalPaymentReceivedAt'] != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionHeading(
          title: 'What happens next',
          subtitle:
              'Our team will keep the booking and document status updated here.',
        ),
        const SizedBox(height: AppSpacing.md),
        _ContactCard(onCall: _callSupport),
        const SizedBox(height: AppSpacing.md),
        _WorkflowStep(
          number: '1',
          title: 'Booking payment',
          status: bookingReference == null ? 'NEXT' : 'SUBMITTED',
          complete: bookingReference != null,
          child: bookingReference == null
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Contact our team for payment guidance. After paying the seller, submit your payment reference here.',
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    TextButton.icon(
                      onPressed: _editingPaymentType == null
                          ? () => _startPaymentReport(booking, 'BOOKING')
                          : null,
                      icon: const Icon(Icons.receipt_long_outlined),
                      label: const Text('Report booking payment'),
                    ),
                    if (_editingBookingId == booking['_id'] &&
                        _editingPaymentType == 'BOOKING')
                      _paymentReferenceForm(booking, 'BOOKING'),
                  ],
                )
              : Text('Payment reference: $bookingReference'),
        ),
        if (booking['sellerReceiptUrl'] != null || agreementShared) ...[
          const SizedBox(height: AppSpacing.sm),
          _WorkflowStep(
            number: '2',
            title: 'Receipt and agreement',
            status: agreementSigned ? 'SIGNED' : 'IN PROGRESS',
            complete: agreementSigned,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (booking['sellerReceiptUrl'] != null)
                  _documentLink('Booking receipt', booking['sellerReceiptUrl']),
                if (agreementShared)
                  _documentLink(
                      'Agreement document', booking['agreementDocumentUrl']),
                Text(
                  agreementSigned
                      ? 'Agreement signed'
                      : agreementShared
                          ? 'Agreement shared. Signature is pending.'
                          : 'Our team is preparing the agreement.',
                ),
              ],
            ),
          ),
        ] else ...[
          const SizedBox(height: AppSpacing.sm),
          const _WorkflowStep(
            number: '2',
            title: 'Receipt and agreement',
            status: 'PENDING',
            complete: false,
            child: Text('Our team will add the receipt and agreement here.'),
          ),
        ],
        if (agreementSigned ||
            finalPaymentReceived ||
            finalReference != null) ...[
          const SizedBox(height: AppSpacing.sm),
          _WorkflowStep(
            number: '3',
            title: 'Final payment and closure',
            status: booking['dealClosed'] == true
                ? 'CLOSED'
                : finalPaymentReceived
                    ? 'RECEIVED'
                    : finalReference != null
                        ? 'SUBMITTED'
                        : 'NEXT',
            complete: finalPaymentReceived,
            child: booking['dealClosed'] == true
                ? const Text(
                    'The deal is closed. Thank you for booking with us.')
                : finalPaymentReceived
                    ? const Text('Final payment confirmed by our team.')
                    : finalReference != null
                        ? Text(
                            'Payment reference: $finalReference. Awaiting confirmation.')
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'After signing the agreement, contact our team for payment guidance. Submit the reference after paying the seller.',
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              TextButton.icon(
                                onPressed: _editingPaymentType == null
                                    ? () =>
                                        _startPaymentReport(booking, 'FINAL')
                                    : null,
                                icon: const Icon(Icons.receipt_long_outlined),
                                label: const Text('Report final payment'),
                              ),
                              if (_editingBookingId == booking['_id'] &&
                                  _editingPaymentType == 'FINAL')
                                _paymentReferenceForm(booking, 'FINAL'),
                            ],
                          ),
          ),
        ],
      ],
    );
  }

  Widget _documentLink(String label, dynamic value) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.xs),
        child: SelectableText('$label: $value'),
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

  Widget _paymentReferenceForm(
    Map<String, dynamic> booking,
    String paymentType,
  ) =>
      Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _paymentReferenceController,
              enabled: _reportingPaymentType == null,
              decoration: const InputDecoration(
                labelText: 'Payment reference',
                hintText: 'Enter the seller payment reference',
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: AppSpacing.sm,
              children: [
                TextButton(
                  onPressed: _reportingPaymentType == null
                      ? () => setState(() {
                            _editingPaymentType = null;
                            _editingBookingId = null;
                            _paymentReferenceController.clear();
                          })
                      : null,
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: _reportingPaymentType == null
                      ? () => _submitSellerPayment(booking, paymentType)
                      : null,
                  child: _reportingPaymentType == paymentType
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Submit reference'),
                ),
              ],
            ),
          ],
        ),
      );

  void _startPaymentReport(
    Map<String, dynamic> booking,
    String paymentType,
  ) {
    setState(() {
      _editingPaymentType = paymentType;
      _editingBookingId = booking['_id']?.toString();
      _paymentReferenceController.clear();
    });
  }

  Future<void> _callSupport() async {
    final launched = await launchUrl(Uri(scheme: 'tel', path: '8055223358'));
    if (!launched && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open your phone app.')),
      );
    }
  }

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

  Future<void> _submitSellerPayment(
    Map<String, dynamic> booking,
    String paymentType,
  ) async {
    final reference = _paymentReferenceController.text.trim();
    if (reference.length < 3) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a valid payment reference.')),
      );
      return;
    }
    setState(() => _reportingPaymentType = paymentType);
    try {
      await ApiClient.instance.patch(
        '/bookings/${booking['_id']}/seller-payment',
        data: {'paymentReference': reference, 'paymentType': paymentType},
      );
      await _load(showLoading: false);
      if (mounted) {
        setState(() {
          _editingPaymentType = null;
          _editingBookingId = null;
        });
        _paymentReferenceController.clear();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Payment reference submitted.')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not submit payment reference: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _reportingPaymentType = null);
    }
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

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.title, required this.subtitle});
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: AppSpacing.xs),
          Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
        ],
      );
}

class _ContactCard extends StatelessWidget {
  const _ContactCard({required this.onCall});
  final VoidCallback onCall;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.emerald,
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const Icon(Icons.support_agent_rounded,
                color: Colors.white, size: 25),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'For further details regarding this property, please contact us at:',
                    style: TextStyle(color: Colors.white, height: 1.4),
                  ),
                  SizedBox(height: AppSpacing.xs),
                  InkWell(
                    onTap: onCall,
                    child: const Text(
                      '8055223358',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            IconButton.filledTonal(
              tooltip: 'Call 8055223358',
              onPressed: onCall,
              style: IconButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: AppColors.emerald,
              ),
              icon: const Icon(Icons.call_rounded),
            ),
          ],
        ),
      );
}

class _WorkflowStep extends StatelessWidget {
  const _WorkflowStep({
    required this.number,
    required this.title,
    required this.status,
    required this.complete,
    required this.child,
  });
  final String number;
  final String title;
  final String status;
  final bool complete;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final color = complete ? AppColors.success : AppColors.captionColor;
    return Container(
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
          Row(
            children: [
              CircleAvatar(
                radius: 14,
                backgroundColor:
                    complete ? AppColors.successSoft : AppColors.ivory,
                foregroundColor: color,
                child: complete
                    ? const Icon(Icons.check_rounded, size: 17)
                    : Text(number, style: const TextStyle(fontSize: 12)),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child:
                    Text(title, style: Theme.of(context).textTheme.titleSmall),
              ),
              _PaymentStatus(label: status, complete: complete),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Padding(
            padding: const EdgeInsets.only(left: 38),
            child: child,
          ),
        ],
      ),
    );
  }
}
