import 'package:flutter/material.dart';
import 'package:dio/dio.dart';

import '../core/network/api_client.dart';
import '../core/utils/document_file_picker.dart';
import '../core/utils/picked_document_file.dart';
import '../ui/design_system.dart';

class BookingDocumentsScreen extends StatefulWidget {
  const BookingDocumentsScreen({super.key, required this.bookingId});

  final String bookingId;

  @override
  State<BookingDocumentsScreen> createState() => _BookingDocumentsScreenState();
}

class _BookingDocumentsScreenState extends State<BookingDocumentsScreen> {
  final Map<String, PickedDocumentFile> _documents = {};
  String _incomeType = 'Business';
  bool _submitting = false;
  bool _submitted = false;
  String? _error;

  Future<void> _pickDocument(String key) async {
    try {
      final file = await pickDocumentFile();
      if (!mounted || file == null) return;
      if (file.bytes.lengthInBytes > 8 * 1024 * 1024) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Choose a file smaller than 8 MB.')),
        );
        return;
      }
      setState(() => _documents[key] = file);
    } on UnsupportedError catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.message ?? 'File upload is unavailable.')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open the file picker.')),
      );
    }
  }

  InputDecoration _decoration(String hint) => InputDecoration(
        hintText: hint,
        filled: true,
        fillColor: AppColors.surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: const BorderSide(color: AppColors.stone),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: const BorderSide(color: AppColors.stone),
        ),
      );

  Widget _uploadControl(String keyName) => Row(
        children: [
          Expanded(
            child: Text(
              _documents[keyName]?.name ?? 'PDF or image, up to 8 MB',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: _documents.containsKey(keyName)
                    ? AppColors.emerald
                    : AppColors.captionColor,
              ),
            ),
          ),
          TextButton.icon(
            onPressed: _submitted || _submitting
                ? null
                : () => _pickDocument(keyName),
            icon: Icon(_documents.containsKey(keyName)
                ? Icons.change_circle_outlined
                : Icons.upload_file_outlined),
            label: Text(
                _documents.containsKey(keyName) ? 'Change file' : 'Upload'),
          ),
        ],
      );

  Widget _documentUploadCard({required String title, required String keyName}) =>
      AppCard(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: AppSpacing.sm),
            _uploadControl(keyName),
          ],
        ),
      );

  Future<void> _submit() async {
    if (widget.bookingId.trim().isEmpty) {
      setState(() => _error =
          'This booking could not be identified. Reopen Documents from its booking tracker.');
      return;
    }
    const requiredDocuments = ['aadhar', 'pan', 'income', 'bankPrep'];
    if (requiredDocuments.any((key) => !_documents.containsKey(key))) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Upload all four requested documents.')),
      );
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await ApiClient.instance.uploadFiles<dynamic>(
        '/bookings/${widget.bookingId}/documents',
        fields: {'incomeType': _incomeType.toUpperCase()},
        files: {
          for (final entry in _documents.entries)
            entry.key: MapEntry(entry.value.name, entry.value.bytes),
        },
      );
      if (!mounted) return;
      setState(() => _submitted = true);
      Navigator.of(context).pop(true);
    } on DioException catch (error) {
      final response = error.response?.data;
      final message = response is Map
          ? response['message']?.toString() ?? 'Could not upload documents.'
          : 'Could not upload documents. Check your connection and try again.';
      if (mounted) setState(() => _error = message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not upload documents. Try again.');
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.ivory,
        appBar: AppBar(title: const Text('Documents')),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
                padding: const EdgeInsets.all(AppSpacing.lg),
                children: [
                  const Text(
                    'Please provide the details requested by your showroom team.',
                    style: TextStyle(color: AppColors.bodyColor),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  _documentUploadCard(
                    title: 'Aadhar Card',
                    keyName: 'aadhar',
                  ),
                  const SizedBox(height: AppSpacing.md),
                  _documentUploadCard(
                    title: 'PAN Card',
                    keyName: 'pan',
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppCard(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Income (Business / Job)',
                            style: TextStyle(fontWeight: FontWeight.w800)),
                        const SizedBox(height: AppSpacing.sm),
                        DropdownButtonFormField<String>(
                          value: _incomeType,
                          decoration: _decoration('Income source'),
                          items: const [
                            DropdownMenuItem(
                                value: 'Business', child: Text('Business')),
                            DropdownMenuItem(value: 'Job', child: Text('Job')),
                          ],
                          onChanged: (value) => setState(
                              () => _incomeType = value ?? 'Business'),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        _uploadControl('income'),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  _documentUploadCard(
                    title: 'Bank Prep',
                    keyName: 'bankPrep',
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  if (_error != null) ...[
                    AppCard(
                      color: AppColors.errorSoft,
                      child: Text(
                        _error!,
                        style: const TextStyle(color: AppColors.error),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  AppButton(
                    label: _submitted ? 'Submitted' : 'Submit',
                    icon: AppIcons.check,
                    expanded: true,
                    loading: _submitting,
                    onPressed: _submitted || _submitting ? null : _submit,
                  ),
                ],
            ),
          ),
        ),
      );
}
