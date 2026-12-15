import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../core/network/api_client.dart';
import '../core/payments/receipt_download.dart';
import '../ui/design_system.dart';

class TokenReceiptScreen extends StatefulWidget {
  const TokenReceiptScreen({super.key, required this.bookingId});

  final String bookingId;

  @override
  State<TokenReceiptScreen> createState() => _TokenReceiptScreenState();
}

class _TokenReceiptScreenState extends State<TokenReceiptScreen> {
  Map<String, dynamic>? _receipt;
  String? _error;
  bool _loading = true;
  bool _working = false;
  Uint8List? _pdf;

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
        '/bookings/${widget.bookingId}/receipt',
      );
      if (!mounted) return;
      setState(() {
        _receipt = response.data;
        _loading = false;
      });
    } on DioException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = _errorMessage(error, 'Could not load the receipt.');
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not load the receipt: $error';
        _loading = false;
      });
    }
  }

  Future<Uint8List> _loadPdf() async {
    if (_pdf != null) return _pdf!;
    final response = await ApiClient.instance.getBytes(
      '/bookings/${widget.bookingId}/receipt/pdf',
    );
    final bytes = response.data;
    if (bytes == null || bytes.isEmpty) {
      throw StateError('The receipt PDF was empty.');
    }
    return _pdf = Uint8List.fromList(bytes);
  }

  Future<void> _download() async {
    setState(() {
      _working = true;
      _error = null;
    });
    try {
      final bytes = await _loadPdf();
      final receiptNumber =
          _receipt?['receiptNumber']?.toString() ?? 'token-receipt';
      await downloadReceiptPdf(bytes, '$receiptNumber.pdf');
    } on DioException catch (error) {
      if (mounted) {
        setState(
            () => _error = _errorMessage(error, 'Could not download the PDF.'));
      }
    } catch (error) {
      if (mounted) {
        setState(
            () => _error = error.toString().replaceFirst('Bad state: ', ''));
      }
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _share() async {
    setState(() {
      _working = true;
      _error = null;
    });
    try {
      final bytes = await _loadPdf();
      final receiptNumber =
          _receipt?['receiptNumber']?.toString() ?? 'token-receipt';
      await SharePlus.instance.share(
        ShareParams(
          text: 'Token payment receipt $receiptNumber',
          files: [
            XFile.fromData(
              bytes,
              name: '$receiptNumber.pdf',
              mimeType: 'application/pdf',
            ),
          ],
        ),
      );
    } on DioException catch (error) {
      if (mounted) {
        setState(() =>
            _error = _errorMessage(error, 'Could not share the receipt.'));
      }
    } catch (error) {
      if (mounted) {
        setState(() => _error = 'Could not share the receipt: $error');
      }
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  String _errorMessage(DioException error, String fallback) {
    final response = error.response?.data;
    if (response is Map && response['message'] != null) {
      final message = response['message'];
      return message is List ? message.join(', ') : message.toString();
    }
    return fallback;
  }

  String _formatDate(Object? value) {
    final date = DateTime.tryParse(value?.toString() ?? '');
    return date == null
        ? 'Not available'
        : DateFormat('dd MMM yyyy, hh:mm a', 'en_IN').format(date.toLocal());
  }

  @override
  Widget build(BuildContext context) {
    final receipt = _receipt;
    final amount = receipt?['amount'] as num?;
    return Scaffold(
      backgroundColor: AppColors.ivory,
      appBar: AppBar(title: const Text('Token Receipt')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : receipt == null
              ? Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: ListView(
                      shrinkWrap: true,
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      children: [
                        _ErrorBox(message: _error ?? 'Receipt unavailable.'),
                        const SizedBox(height: AppSpacing.md),
                        AppButton(
                          label: 'Try again',
                          onPressed: _load,
                          expanded: true,
                        ),
                      ],
                    ),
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
                              Row(
                                children: [
                                  const Expanded(
                                    child: Text(
                                      'Payment successful',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 18,
                                      ),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: AppSpacing.md,
                                      vertical: AppSpacing.xs,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.success
                                          .withValues(alpha: 0.12),
                                      borderRadius:
                                          BorderRadius.circular(AppRadius.lg),
                                    ),
                                    child: const Text(
                                      'PAID',
                                      style: TextStyle(
                                        color: AppColors.success,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: AppSpacing.md),
                              Text(
                                amount == null
                                    ? 'Amount not available'
                                    : NumberFormat.currency(
                                        locale: 'en_IN',
                                        symbol: '₹',
                                        decimalDigits: 2,
                                      ).format(amount),
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineSmall
                                    ?.copyWith(
                                      color: AppColors.emerald,
                                      fontWeight: FontWeight.w800,
                                    ),
                              ),
                              const SizedBox(height: AppSpacing.lg),
                              _ReceiptDetail(
                                label: 'Receipt number',
                                value:
                                    receipt['receiptNumber']?.toString() ?? '—',
                              ),
                              _ReceiptDetail(
                                label: 'Vehicle',
                                value:
                                    receipt['productName']?.toString() ?? '—',
                              ),
                              _ReceiptDetail(
                                label: 'Payment method',
                                value: _methodLabel(
                                    receipt['paymentMethod']?.toString()),
                              ),
                              _ReceiptDetail(
                                label: 'Transaction ID',
                                value:
                                    receipt['transactionId']?.toString() ?? '—',
                              ),
                              _ReceiptDetail(
                                label: 'Date',
                                value: _formatDate(receipt['paidAt']),
                              ),
                            ],
                          ),
                        ),
                        if (_error != null) _ErrorBox(message: _error!),
                        const SizedBox(height: AppSpacing.lg),
                        AppButton(
                          label: 'Download PDF',
                          icon: Icons.download_outlined,
                          expanded: true,
                          loading: _working,
                          onPressed: _working ? null : _download,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        OutlinedButton.icon(
                          onPressed: _working ? null : _share,
                          icon: const Icon(Icons.share_outlined),
                          label: const Text('Share receipt'),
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
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 125,
              child: Text(label,
                  style: const TextStyle(color: AppColors.captionColor)),
            ),
            Expanded(
                child: Text(value,
                    style: const TextStyle(fontWeight: FontWeight.w600))),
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
