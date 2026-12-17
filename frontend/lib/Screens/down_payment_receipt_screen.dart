import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../core/network/api_client.dart';
import '../core/payments/receipt_download.dart';
import '../ui/design_system.dart';

class DownPaymentReceiptScreen extends StatefulWidget {
  const DownPaymentReceiptScreen({super.key, required this.bookingId, this.paymentId});
  final String bookingId;
  final String? paymentId;

  @override
  State<DownPaymentReceiptScreen> createState() => _DownPaymentReceiptScreenState();
}

class _DownPaymentReceiptScreenState extends State<DownPaymentReceiptScreen> {
  Map<String, dynamic>? _receipt;
  Uint8List? _pdf;
  String? _error;
  bool _loading = true;
  bool _working = false;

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
        '/bookings/${widget.bookingId}/down-payment/receipt',
        query: {if (widget.paymentId != null) 'paymentId': widget.paymentId},
      );
      if (!mounted) return;
      setState(() {
        _receipt = response.data;
        _loading = false;
      });
    } on DioException catch (error) {
      if (!mounted) return;
      setState(() {
        final data = error.response?.data;
        _error = data is Map && data['message'] != null
            ? data['message'].toString()
            : 'Could not load the down payment receipt.';
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not load the down payment receipt.';
        _loading = false;
      });
    }
  }

  Future<Uint8List> _loadPdf() async {
    if (_pdf != null) return _pdf!;
    final response = await ApiClient.instance.getBytes(
      '/bookings/${widget.bookingId}/down-payment/receipt/pdf',
      query: {if (widget.paymentId != null) 'paymentId': widget.paymentId},
    );
    final bytes = response.data;
    if (bytes == null || bytes.isEmpty) throw StateError('The receipt PDF was empty.');
    return _pdf = Uint8List.fromList(bytes);
  }

  Future<void> _download() => _work(() async {
        final bytes = await _loadPdf();
        final name = '${_receipt?['receiptNumber'] ?? 'down-payment-receipt'}.pdf';
        await downloadReceiptPdf(bytes, name);
      }, 'Could not download the receipt.');

  Future<void> _share() => _work(() async {
        final bytes = await _loadPdf();
        final name = '${_receipt?['receiptNumber'] ?? 'down-payment-receipt'}.pdf';
        await SharePlus.instance.share(ShareParams(
          text: 'Down payment receipt ${_receipt?['receiptNumber'] ?? ''}',
          files: [XFile.fromData(bytes, name: name, mimeType: 'application/pdf')],
        ));
      }, 'Could not share the receipt.');

  Future<void> _work(Future<void> Function() action, String fallback) async {
    setState(() {
      _working = true;
      _error = null;
    });
    try {
      await action();
    } on DioException catch (error) {
      if (mounted) {
        final data = error.response?.data;
        setState(() => _error = data is Map && data['message'] != null
            ? data['message'].toString()
            : fallback);
      }
    } catch (error) {
      if (mounted) setState(() => _error = error.toString().replaceFirst('Bad state: ', ''));
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  String _formatDate(Object? value) {
    final date = DateTime.tryParse(value?.toString() ?? '');
    return date == null ? 'Not available' : DateFormat('dd MMM yyyy, hh:mm a', 'en_IN').format(date.toLocal());
  }

  @override
  Widget build(BuildContext context) {
    final receipt = _receipt;
    final amount = receipt?['amount'] as num?;
    final paidTotal = receipt?['paidTotal'] as num?;
    final balanceRemaining = receipt?['balanceRemaining'] as num?;
    final stepComplete = receipt?['stepComplete'] == true;
    final money = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 2);
    return Scaffold(
      backgroundColor: AppColors.ivory,
      appBar: AppBar(title: const Text('Down Payment Receipt')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : receipt == null
              ? Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: ListView(shrinkWrap: true, padding: const EdgeInsets.all(AppSpacing.lg), children: [
                      AppStateView(icon: AppIcons.alert, title: 'Receipt unavailable', description: _error ?? 'Could not load the receipt.', actionLabel: 'Try again', onAction: _load, error: true),
                    ]),
                  ),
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
                              const Row(children: [
                                Icon(Icons.check_circle, color: AppColors.success),
                                SizedBox(width: AppSpacing.sm),
                                Expanded(child: Text('Down payment successful', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18))),
                                Text('PAID', style: TextStyle(color: AppColors.success, fontWeight: FontWeight.w800)),
                              ]),
                              const SizedBox(height: AppSpacing.md),
                              Text(
                                amount == null ? 'Amount unavailable' : NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 2).format(amount),
                                style: Theme.of(context).textTheme.headlineSmall?.copyWith(color: AppColors.emerald, fontWeight: FontWeight.w800),
                              ),
                              const SizedBox(height: AppSpacing.lg),
                              _ReceiptDetail(label: 'Receipt number', value: receipt['receiptNumber']?.toString() ?? '—'),
                              _ReceiptDetail(label: 'Vehicle', value: receipt['productName']?.toString() ?? '—'),
                              _ReceiptDetail(label: 'Payment method', value: _methodLabel(receipt['paymentMethod']?.toString())),
                              _ReceiptDetail(label: 'Transaction ID', value: receipt['transactionId']?.toString() ?? '—'),
                              _ReceiptDetail(label: 'Date', value: _formatDate(receipt['paidAt'])),
                              if (paidTotal != null)
                                _ReceiptDetail(label: 'Total paid so far', value: money.format(paidTotal)),
                              if (balanceRemaining != null && balanceRemaining > 0 && !stepComplete)
                                _ReceiptDetail(label: 'Balance remaining', value: money.format(balanceRemaining)),
                            ],
                          ),
                        ),
                        if (_error != null) _ErrorBox(message: _error!),
                        const SizedBox(height: AppSpacing.lg),
                        AppButton(label: 'Download receipt PDF', icon: Icons.download_outlined, expanded: true, loading: _working, onPressed: _working ? null : _download),
                        const SizedBox(height: AppSpacing.sm),
                        OutlinedButton.icon(onPressed: _working ? null : _share, icon: const Icon(Icons.share_outlined), label: const Text('Share receipt')),
                        const SizedBox(height: AppSpacing.md),
                        AppButton(
                          label: stepComplete ? 'Continue to Paperwork & Documentation' : 'Continue with Down Payment',
                          icon: Icons.arrow_forward_rounded,
                          expanded: true,
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ],
                    ),
                  ),
                ),
    );
  }

  String _methodLabel(String? value) => switch (value) {
        'UPI' => 'UPI',
        'CARD' => 'Card',
        'NETBANKING' => 'Net banking',
        'CASH' => 'Cash',
        _ => value ?? '—',
      };
}

class _ReceiptDetail extends StatelessWidget {
  const _ReceiptDetail({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 125, child: Text(label, style: const TextStyle(color: AppColors.captionColor))),
          Expanded(child: Text(value, style: const TextStyle(fontWeight: FontWeight.w600))),
        ]),
      );
}

class _ErrorBox extends StatelessWidget {
  const _ErrorBox({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: AppSpacing.md),
        child: AppCard(color: AppColors.errorSoft, child: Text(message, style: const TextStyle(color: AppColors.error))),
      );
}
