import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/network/api_client.dart';
import '../core/payments/token_checkout.dart';
import '../ui/design_system.dart';

class DownPaymentScreen extends StatefulWidget {
  const DownPaymentScreen({super.key, required this.bookingId});

  final String bookingId;

  @override
  State<DownPaymentScreen> createState() => _DownPaymentScreenState();
}

class _DownPaymentScreenState extends State<DownPaymentScreen> {
  final _amountController = TextEditingController();
  Map<String, dynamic>? _booking;
  String _paymentMethod = 'UPI';
  String? _error;
  bool _loading = true;
  bool _processing = false;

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
      final response = await ApiClient.instance.get<Map<String, dynamic>>(
        '/bookings/${widget.bookingId}',
      );
      if (!mounted) return;
      final suggestedAmount = _downPaymentBalance(response.data);
      if (_amountController.text.trim().isEmpty && suggestedAmount != null && suggestedAmount > 0) {
        _amountController.text = suggestedAmount.toStringAsFixed(2);
      }
      setState(() {
        _booking = response.data;
        _loading = false;
      });
    } on DioException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = _backendMessage(error, 'Could not load down payment details.');
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not load down payment details.';
        _loading = false;
      });
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _pay() async {
    final booking = _booking;
    final amount = double.tryParse(_amountController.text.trim());
    if (booking == null || amount == null || !amount.isFinite || amount <= 0 || (amount * 100 - (amount * 100).round()).abs() > 0.001) {
      setState(() => _error = 'Enter a down payment amount greater than zero.');
      return;
    }
    final balance = _downPaymentBalance(booking);
    if (balance != null && amount - balance > 0.001) {
      setState(() => _error = 'The amount cannot be more than the remaining balance.');
      return;
    }
    if (_paymentMethod == 'CASH') {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Confirm cash payment'),
          content: Text('Confirm ₹${amount.toStringAsFixed(2)} only if you have already paid this amount in cash to the showroom.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('I have paid cash')),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }
    setState(() {
      _processing = true;
      _error = null;
    });
    try {
      if (_paymentMethod == 'CASH') {
        final cashResponse = await ApiClient.instance.post<dynamic>(
          '/bookings/${widget.bookingId}/down-payment/cash',
          data: {'amount': amount},
        );
        final receipt = cashResponse.data;
        await _showReceipt(paymentId: receipt is Map ? receipt['transactionId']?.toString() : null);
        return;
      }
      final response = await ApiClient.instance.post<dynamic>(
        '/bookings/${widget.bookingId}/down-payment/order',
        data: {'amount': amount},
      );
      final order = response.data;
      if (order is! Map) throw StateError('The server returned an invalid payment order.');
      if (order['alreadyPaid'] == true) {
        await _showReceipt();
        return;
      }
      if (order['processing'] == true) {
        throw StateError('Payment is being confirmed. Check your receipt shortly.');
      }
      final checkoutResult = await openTokenCheckout(
        keyId: order['keyId']?.toString() ?? '',
        orderId: order['orderId']?.toString() ?? '',
        amountInPaise: int.tryParse(order['amountInPaise']?.toString() ?? '') ?? 0,
        productName: booking['productName']?.toString() ?? 'Vehicle',
        paymentMethod: _paymentMethod,
        paymentPurpose: 'Down payment',
      );
      final verified = await ApiClient.instance.post<dynamic>(
        '/bookings/${widget.bookingId}/down-payment/verify',
        data: checkoutResult,
      );
      final receipt = verified.data;
      await _showReceipt(paymentId: receipt is Map ? receipt['transactionId']?.toString() : checkoutResult['razorpay_payment_id']);
    } on DioException catch (error) {
      if (mounted) setState(() => _error = _backendMessage(error, 'Payment could not be verified.'));
    } catch (error) {
      if (mounted) setState(() => _error = error.toString().replaceFirst('Bad state: ', ''));
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

  Future<void> _showReceipt({String? paymentId}) async {
    if (!mounted) return;
    await Navigator.of(context).pushReplacementNamed(
      '/bookings/down-payment/receipt',
      arguments: {'bookingId': widget.bookingId, if (paymentId != null) 'paymentId': paymentId},
    );
  }

  double? _downPaymentBalance(Map<String, dynamic>? booking) {
    final total = (booking?['finalPrice'] as num?)?.toDouble();
    final tokenPaid = ((booking?['tokenPaymentAmount'] ?? booking?['tokenAmount']) as num?)?.toDouble();
    if (total == null || tokenPaid == null) return null;
    final previousDownPayments = (booking?['finalPaymentAmount'] as num?)?.toDouble() ?? 0;
    return (total - tokenPaid - previousDownPayments).clamp(0, double.infinity).toDouble();
  }

  String _backendMessage(DioException error, String fallback) {
    final response = error.response?.data;
    if (response is Map && response['message'] != null) {
      final message = response['message'];
      return message is List ? message.join(', ') : message.toString();
    }
    return fallback;
  }

  @override
  Widget build(BuildContext context) {
    final booking = _booking;
    final balance = _downPaymentBalance(booking);
    final selectedAmount = double.tryParse(_amountController.text.trim());
    final stepIsCurrent = int.tryParse(booking?['vehicleBookingStep']?.toString() ?? '') == 4;
    final amountHasCentsPrecision = selectedAmount != null &&
        (selectedAmount * 100 - (selectedAmount * 100).round()).abs() <= 0.001;
    final canPay = selectedAmount != null && selectedAmount > 0 && amountHasCentsPrecision &&
        (balance == null || selectedAmount - balance <= 0.001) &&
        stepIsCurrent;
    final alreadyPaid = booking?['finalPaymentReceivedAt'] != null;
    final tokenPaid = ((booking?['tokenPaymentAmount'] ?? booking?['tokenAmount']) as num?)?.toDouble();
    final formatter = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 2);

    return Scaffold(
      backgroundColor: AppColors.ivory,
      appBar: AppBar(title: const Text('Down Payment')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : booking == null
              ? AppStateView(
                  icon: AppIcons.alert,
                  title: 'Payment unavailable',
                  description: _error ?? 'Could not load down payment details.',
                  actionLabel: 'Try again',
                  onAction: _load,
                  error: true,
                )
              : Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: ListView(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      children: [
                        AppCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(booking['productName']?.toString() ?? 'Your vehicle', style: const TextStyle(fontWeight: FontWeight.w800)),
                              const SizedBox(height: AppSpacing.md),
                              const Text('Remaining balance', style: TextStyle(color: AppColors.captionColor)),
                              const SizedBox(height: AppSpacing.xs),
                              Text(balance == null ? 'Amount pending' : formatter.format(balance),
                                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(color: AppColors.emerald, fontWeight: FontWeight.w800)),
                              const SizedBox(height: AppSpacing.sm),
                              if (booking['finalPrice'] is num)
                                _AmountRow(label: 'Vehicle total', value: formatter.format(booking['finalPrice'] as num)),
                              if (tokenPaid != null)
                                _AmountRow(label: 'Token payment received', value: formatter.format(tokenPaid)),
                              if ((booking['finalPaymentAmount'] as num?) != null)
                                _AmountRow(label: 'Down payments received', value: formatter.format(booking['finalPaymentAmount'] as num)),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        const Text('Enter the amount you want to pay', style: TextStyle(fontWeight: FontWeight.w800)),
                        const SizedBox(height: AppSpacing.sm),
                        TextField(
                          controller: _amountController,
                          enabled: !_processing && !alreadyPaid,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          onChanged: (_) => setState(() => _error = null),
                          decoration: InputDecoration(
                            labelText: 'Down payment amount',
                            prefixText: '₹ ',
                            helperText: balance == null
                                ? 'Enter any amount you wish to pay.'
                                : 'Choose any amount up to your remaining balance.',
                          ),
                        ),
                        if (selectedAmount != null && balance != null && selectedAmount - balance > 0.001)
                          const Padding(
                            padding: EdgeInsets.only(top: AppSpacing.xs),
                            child: Text('Amount cannot exceed the remaining balance.', style: TextStyle(color: AppColors.error)),
                          ),
                        const SizedBox(height: AppSpacing.lg),
                        const Text('Choose payment method', style: TextStyle(fontWeight: FontWeight.w800)),
                        const SizedBox(height: AppSpacing.sm),
                        for (final option in const [
                          ('UPI', 'UPI', Icons.account_balance_wallet_outlined),
                          ('CARD', 'Card', Icons.credit_card_outlined),
                          ('NETBANKING', 'Net banking', Icons.account_balance_outlined),
                          ('CASH', 'Pay on Cash', Icons.payments_outlined),
                        ])
                          AppCard(
                            padding: EdgeInsets.zero,
                            child: ListTile(
                              leading: Icon(option.$3, color: AppColors.emerald),
                              title: Text(option.$2),
                              trailing: Icon(
                                _paymentMethod == option.$1 ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                                color: _paymentMethod == option.$1 ? AppColors.emerald : AppColors.captionColor,
                              ),
                              onTap: _processing ? null : () => setState(() => _paymentMethod = option.$1),
                            ),
                          ),
                        if (balance != null && balance <= 0)
                          const _ErrorBox(message: 'The down payment balance is already paid.'),
                        if (_error != null) _ErrorBox(message: _error!),
                        const SizedBox(height: AppSpacing.md),
                        AppButton(
                          label: alreadyPaid
                              ? 'View down payment receipt'
                              : _paymentMethod == 'CASH'
                                  ? 'Confirm Cash Payment · ₹${selectedAmount == null ? '0.00' : selectedAmount.toStringAsFixed(2)}'
                                  : 'Pay ₹${selectedAmount == null ? '0.00' : selectedAmount.toStringAsFixed(2)}',
                          icon: alreadyPaid
                              ? Icons.receipt_long_outlined
                              : _paymentMethod == 'CASH'
                                  ? Icons.payments_outlined
                                  : Icons.lock_outline,
                          expanded: true,
                          loading: _processing,
                          onPressed: alreadyPaid
                              ? _showReceipt
                              : canPay && !_processing
                                  ? _pay
                                  : null,
                        ),
                        if (!stepIsCurrent && !alreadyPaid)
                          const Padding(
                            padding: EdgeInsets.only(top: AppSpacing.sm),
                            child: Text('Payment is available when Down Payment is the current booking step.', textAlign: TextAlign.center, style: TextStyle(color: AppColors.captionColor)),
                          ),
                      ],
                    ),
                  ),
                ),
    );
  }
}

class _AmountRow extends StatelessWidget {
  const _AmountRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: AppSpacing.xs),
        child: Row(
          children: [
            Expanded(child: Text(label, style: const TextStyle(color: AppColors.captionColor))),
            Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
          ],
        ),
      );
}

class _ErrorBox extends StatelessWidget {
  const _ErrorBox({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: AppSpacing.md),
        child: AppCard(
          color: AppColors.errorSoft,
          child: Text(message, style: const TextStyle(color: AppColors.error)),
        ),
      );
}
