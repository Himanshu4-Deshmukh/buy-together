import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/network/api_client.dart';
import '../core/payments/token_checkout.dart';
import '../ui/design_system.dart';

class TokenPaymentScreen extends StatefulWidget {
  const TokenPaymentScreen({super.key, required this.bookingId});

  final String bookingId;

  @override
  State<TokenPaymentScreen> createState() => _TokenPaymentScreenState();
}

class _TokenPaymentScreenState extends State<TokenPaymentScreen> {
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
      setState(() {
        _booking = response.data;
        _loading = false;
      });
    } on DioException catch (error) {
      if (!mounted) return;
      setState(() {
        _error =
            _backendMessage(error, 'Could not load token payment details.');
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not load token payment details: $error';
        _loading = false;
      });
    }
  }

  Future<void> _pay() async {
    final booking = _booking;
    final amount = booking?['tokenAmount'] as num?;
    if (booking == null || amount == null || amount <= 0) {
      setState(
          () => _error = 'The showroom team has not set the token amount yet.');
      return;
    }
    setState(() {
      _processing = true;
      _error = null;
    });
    try {
      final orderResponse = await ApiClient.instance.post<dynamic>(
        '/bookings/${widget.bookingId}/token-payment/order',
      );
      final order = orderResponse.data;
      if (order is! Map) {
        throw StateError('The server returned an invalid payment order.');
      }
      if (order['alreadyPaid'] == true) {
        await _showReceipt();
        return;
      }
      if (order['processing'] == true) {
        throw StateError(
            'Payment is being confirmed. Check your receipt shortly.');
      }
      final checkoutResult = await openTokenCheckout(
        keyId: order['keyId']?.toString() ?? '',
        orderId: order['orderId']?.toString() ?? '',
        amountInPaise:
            int.tryParse(order['amountInPaise']?.toString() ?? '') ?? 0,
        productName: booking['productName']?.toString() ?? 'Vehicle booking',
        paymentMethod: _paymentMethod,
      );
      await ApiClient.instance.post<dynamic>(
        '/bookings/${widget.bookingId}/token-payment/verify',
        data: checkoutResult,
      );
      await _showReceipt();
    } on DioException catch (error) {
      if (mounted) {
        setState(() =>
            _error = _backendMessage(error, 'Payment could not be verified.'));
      }
    } catch (error) {
      if (mounted) {
        setState(
            () => _error = error.toString().replaceFirst('Bad state: ', ''));
      }
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

  Future<void> _showReceipt() async {
    if (!mounted) return;
    await Navigator.of(context).pushReplacementNamed(
      '/bookings/receipt',
      arguments: widget.bookingId,
    );
  }

  String _backendMessage(DioException error, String fallback) {
    final response = error.response?.data;
    if (response is Map) {
      final message = response['message'];
      if (message is List) return message.join(', ');
      if (message != null) return message.toString();
    }
    return fallback;
  }

  @override
  Widget build(BuildContext context) {
    final booking = _booking;
    final amount = booking?['tokenAmount'] as num?;
    final canPay = amount != null &&
        amount > 0 &&
        int.tryParse(booking?['vehicleBookingStep']?.toString() ?? '') == 2;
    return Scaffold(
      backgroundColor: AppColors.ivory,
      appBar: AppBar(title: const Text('Token Payment')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : booking == null
              ? AppStateView(
                  icon: AppIcons.alert,
                  title: 'Payment unavailable',
                  description:
                      _error ?? 'Could not load token payment details.',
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
                          child: Row(
                            children: [
                              Container(
                                width: 48,
                                height: 48,
                                decoration: BoxDecoration(
                                  color: AppColors.emeraldSoft,
                                  borderRadius:
                                      BorderRadius.circular(AppRadius.md),
                                ),
                                child: const Icon(AppIcons.car,
                                    color: AppColors.emerald),
                              ),
                              const SizedBox(width: AppSpacing.md),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      booking['productName']?.toString() ??
                                          'Your vehicle',
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w800),
                                    ),
                                    const Text(
                                      'Vehicle booking token',
                                      style: TextStyle(
                                          color: AppColors.captionColor),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        AppCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Amount due',
                                  style:
                                      TextStyle(color: AppColors.captionColor)),
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                amount == null
                                    ? 'Not set'
                                    : NumberFormat.currency(
                                        locale: 'en_IN',
                                        symbol: '₹',
                                        decimalDigits: 0,
                                      ).format(amount),
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineSmall
                                    ?.copyWith(
                                      color: AppColors.emerald,
                                      fontWeight: FontWeight.w800,
                                    ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        const Text('Choose payment method',
                            style: TextStyle(fontWeight: FontWeight.w800)),
                        const SizedBox(height: AppSpacing.sm),
                        for (final option in const [
                          ('UPI', 'UPI', Icons.account_balance_wallet_outlined),
                          ('CARD', 'Card', Icons.credit_card_outlined),
                          (
                            'NETBANKING',
                            'Net banking',
                            Icons.account_balance_outlined
                          ),
                        ])
                          AppCard(
                            padding: EdgeInsets.zero,
                            child: ListTile(
                              leading:
                                  Icon(option.$3, color: AppColors.emerald),
                              title: Text(option.$2),
                              trailing: Icon(
                                _paymentMethod == option.$1
                                    ? Icons.radio_button_checked
                                    : Icons.radio_button_unchecked,
                                color: _paymentMethod == option.$1
                                    ? AppColors.emerald
                                    : AppColors.captionColor,
                              ),
                              onTap: _processing
                                  ? null
                                  : () => setState(
                                        () => _paymentMethod = option.$1,
                                      ),
                            ),
                          ),
                        if (amount == null || amount <= 0)
                          _ErrorBox(
                            message:
                                'The showroom team has not set the token amount yet.',
                          )
                        else if (!canPay)
                          const _ErrorBox(
                            message:
                                'Token payment is available only at the Token Payment step.',
                          ),
                        if (_error != null) _ErrorBox(message: _error!),
                        const SizedBox(height: AppSpacing.md),
                        AppButton(
                          label: 'Pay securely',
                          icon: Icons.lock_outline,
                          expanded: true,
                          loading: _processing,
                          onPressed: canPay && !_processing ? _pay : null,
                        ),
                      ],
                    ),
                  ),
                ),
    );
  }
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
