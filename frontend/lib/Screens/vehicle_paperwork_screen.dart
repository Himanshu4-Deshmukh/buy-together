import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../core/network/api_client.dart';
import '../core/utils/document_file_picker.dart';
import '../core/utils/picked_document_file.dart';
import '../ui/design_system.dart';

class VehiclePaperworkScreen extends StatefulWidget {
  const VehiclePaperworkScreen({super.key, required this.bookingId});
  final String bookingId;

  @override
  State<VehiclePaperworkScreen> createState() => _VehiclePaperworkScreenState();
}

class _VehiclePaperworkScreenState extends State<VehiclePaperworkScreen> {
  Map<String, dynamic>? _booking;
  PickedDocumentFile? _agreement;
  String? _error;
  bool _loading = true;
  bool _uploading = false;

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
        _error = _message(error, 'Could not load your paperwork details.');
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not load your paperwork details.';
        _loading = false;
      });
    }
  }

  Future<void> _pickAgreement() async {
    try {
      final file = await pickDocumentFile();
      if (!mounted || file == null) return;
      if (file.bytes.lengthInBytes > 8 * 1024 * 1024) {
        setState(() => _error = 'Choose a file smaller than 8 MB.');
        return;
      }
      setState(() {
        _agreement = file;
        _error = null;
      });
    } on UnsupportedError catch (error) {
      if (mounted) setState(() => _error = error.message ?? 'File upload is unavailable.');
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not open the file picker.');
    }
  }

  Future<void> _submit() async {
    final agreement = _agreement;
    if (agreement == null) {
      setState(() => _error = 'Upload the signed purchase agreement to continue.');
      return;
    }
    setState(() {
      _uploading = true;
      _error = null;
    });
    try {
      await ApiClient.instance.uploadFile<dynamic>(
        '/bookings/${widget.bookingId}/paperwork/agreement',
        bytes: agreement.bytes,
        filename: agreement.name,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Signed agreement uploaded. Vehicle paperwork is complete.')),
      );
      Navigator.of(context).pop(true);
    } on DioException catch (error) {
      if (mounted) setState(() => _error = _message(error, 'Could not upload the signed agreement.'));
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not upload the signed agreement. Try again.');
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  String _message(DioException error, String fallback) {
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
    final agreementSigned = booking?['agreementSigned'] == true;
    final isCurrentStep = int.tryParse(booking?['vehicleBookingStep']?.toString() ?? '') == 5;
    final documents = booking?['vehicleBookingDocuments'] is List
        ? (booking!['vehicleBookingDocuments'] as List)
        : const [];

    return Scaffold(
      backgroundColor: AppColors.ivory,
      appBar: AppBar(title: const Text('Paperwork & Documentation')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : booking == null
              ? AppStateView(
                  icon: AppIcons.alert,
                  title: 'Paperwork unavailable',
                  description: _error ?? 'Could not load your paperwork details.',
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
                              const SizedBox(height: AppSpacing.xs),
                              const Text('Complete the showroom paperwork to move your booking to vehicle delivery.', style: TextStyle(color: AppColors.captionColor)),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        AppCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Documents already submitted', style: TextStyle(fontWeight: FontWeight.w800)),
                              const SizedBox(height: AppSpacing.sm),
                              for (final document in documents.whereType<Map>())
                                _ChecklistRow(
                                  title: _documentLabel(document['type']?.toString()),
                                  complete: true,
                                ),
                              if (documents.isEmpty)
                                const Text('Your identity and income documents will appear here after submission.', style: TextStyle(color: AppColors.captionColor)),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        AppCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(children: [
                                Expanded(child: Text('Signed purchase agreement', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800))),
                                Icon(agreementSigned ? Icons.check_circle : Icons.pending_outlined, color: agreementSigned ? AppColors.success : AppColors.captionColor),
                              ]),
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                agreementSigned
                                    ? 'Your signed agreement has been received.'
                                    : 'Get the purchase agreement from your showroom, sign it, then upload a clear PDF or image here.',
                                style: const TextStyle(color: AppColors.captionColor),
                              ),
                              if (!agreementSigned && isCurrentStep) ...[
                                const SizedBox(height: AppSpacing.md),
                                OutlinedButton.icon(
                                  onPressed: _uploading ? null : _pickAgreement,
                                  icon: Icon(_agreement == null ? Icons.upload_file_outlined : Icons.change_circle_outlined),
                                  label: Text(_agreement?.name ?? 'Choose signed agreement'),
                                ),
                                const SizedBox(height: AppSpacing.sm),
                                const Text('PDF, JPG, PNG, or WebP · up to 8 MB', style: TextStyle(color: AppColors.captionColor, fontSize: 12)),
                              ],
                            ],
                          ),
                        ),
                        if (_error != null) ...[
                          const SizedBox(height: AppSpacing.md),
                          AppCard(color: AppColors.errorSoft, child: Text(_error!, style: const TextStyle(color: AppColors.error))),
                        ],
                        if (agreementSigned) ...[
                          const SizedBox(height: AppSpacing.lg),
                          AppButton(label: 'Continue to Vehicle Delivery', icon: Icons.arrow_forward_rounded, expanded: true, onPressed: () => Navigator.of(context).pop()),
                        ] else if (isCurrentStep) ...[
                          const SizedBox(height: AppSpacing.lg),
                          AppButton(label: 'Submit paperwork', icon: Icons.check_rounded, expanded: true, loading: _uploading, onPressed: _uploading ? null : _submit),
                        ] else ...[
                          const SizedBox(height: AppSpacing.md),
                          const Text('Paperwork upload is available when this is your current booking step.', textAlign: TextAlign.center, style: TextStyle(color: AppColors.captionColor)),
                        ],
                      ],
                    ),
                  ),
                ),
    );
  }

  String _documentLabel(String? type) => switch (type) {
        'AADHAAR' => 'Aadhaar card',
        'PAN' => 'PAN card',
        'INCOME' => 'Income proof',
        'BANK_PREP' => 'Bank preparation document',
        _ => type ?? 'Booking document',
      };
}

class _ChecklistRow extends StatelessWidget {
  const _ChecklistRow({required this.title, required this.complete});
  final String title;
  final bool complete;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: AppSpacing.xs),
        child: Row(children: [
          Icon(complete ? Icons.check_circle : Icons.radio_button_unchecked, size: 18, color: complete ? AppColors.success : AppColors.captionColor),
          const SizedBox(width: AppSpacing.sm),
          Expanded(child: Text(title)),
        ]),
      );
}
