import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../core/automobile_flow.dart';
import '../core/network/api_client.dart';

typedef AutomobileBookingFetcher = Future<Map<String, dynamic>> Function(
  String bookingId,
);

class AutomobileBookingFlowScreen extends StatefulWidget {
  const AutomobileBookingFlowScreen({
    super.key,
    required this.bookingId,
    this.stepIndex,
    this.fetchBooking,
  });

  final String bookingId;
  final int? stepIndex;
  final AutomobileBookingFetcher? fetchBooking;

  @override
  State<AutomobileBookingFlowScreen> createState() =>
      _AutomobileBookingFlowScreenState();
}

class _AutomobileBookingFlowScreenState
    extends State<AutomobileBookingFlowScreen> {
  Map<String, dynamic>? _booking;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<Map<String, dynamic>> _fetch() async {
    if (widget.fetchBooking case final fetch?) return fetch(widget.bookingId);
    final response = await ApiClient.instance
        .get<Map<String, dynamic>>('/bookings/${widget.bookingId}');
    return response.data ?? <String, dynamic>{};
  }

  Future<void> _load() async {
    try {
      final booking = await _fetch();
      if (!mounted) return;
      final flow = booking['automobile'];
      if (!automobileBuyingFlowEnabled ||
          !isAutomobileCategory(booking['categoryId']) ||
          flow is! Map) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            Navigator.of(context).pushReplacementNamed(
              '/bookings',
              arguments: widget.bookingId,
            );
          }
        });
        return;
      }
      setState(() {
        _booking = booking;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not load this booking: $error';
        _loading = false;
      });
    }
  }

  int get _currentStep {
    final flow = _booking?['automobile'];
    final status = flow is Map ? flow['status']?.toString() : null;
    final index = automobileFlowStatuses.indexOf(status ?? '');
    return index < 0 ? 0 : index;
  }

  Future<void> _shareReceipt() async {
    try {
      final response = await ApiClient.instance.dio.get<List<int>>(
        '/api/v1/bookings/${widget.bookingId}/automobile/receipt',
        options: Options(responseType: ResponseType.bytes),
      );
      final bytes = response.data;
      if (bytes == null || bytes.isEmpty) {
        throw StateError('The receipt response was empty');
      }
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              Uint8List.fromList(bytes),
              mimeType: 'application/pdf',
              name: 'automobile-token-receipt.pdf',
            ),
          ],
        ),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not open the receipt: $error')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_booking == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Automobile booking')),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error ?? 'Booking unavailable'),
              TextButton(
                onPressed: () => Navigator.of(context).pushReplacementNamed(
                  '/bookings',
                  arguments: widget.bookingId,
                ),
                child: const Text('Back to my bookings'),
              ),
            ],
          ),
        ),
      );
    }
    final selected = (widget.stepIndex ?? _currentStep)
        .clamp(0, automobileFlowLabels.length - 1);
    final progress = (_currentStep + 1) / automobileFlowLabels.length;
    final flow = Map<String, dynamic>.from(_booking!['automobile'] as Map);
    final product = _booking!['productName']?.toString() ?? 'Your vehicle';
    return Scaffold(
      appBar: AppBar(title: const Text('Your automobile journey')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(product, style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 16),
          Semantics(
            label: 'Automobile booking progress: ${_currentStep + 1} of 13',
            child: LinearProgressIndicator(value: progress, minHeight: 8),
          ),
          const SizedBox(height: 8),
          Text('Step ${_currentStep + 1} of 13'),
          const SizedBox(height: 20),
          Card(
            child: ListTile(
              leading: const Icon(Icons.directions_car_outlined),
              title: Text(automobileFlowLabels[selected]),
              subtitle: Text(
                selected < _currentStep
                    ? 'Completed'
                    : selected == _currentStep
                        ? 'In progress'
                        : 'We will update you when this step is ready.',
              ),
            ),
          ),
          const SizedBox(height: 12),
          for (var index = 0; index < automobileFlowLabels.length; index++)
            ListTile(
              leading: Icon(
                index < _currentStep
                    ? Icons.check_circle
                    : index == _currentStep
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked,
              ),
              title: Text(automobileFlowLabels[index]),
              selected: index == selected,
              onTap: () => Navigator.pushReplacementNamed(
                context,
                '/bookings/${widget.bookingId}/auto/$index',
              ),
            ),
          if (flow['tokenUtr'] != null) ...[
            const Divider(),
            Text('Token UTR: ${flow['tokenUtr']}'),
          ],
          if (_currentStep >=
              automobileFlowStatuses.indexOf('TOKEN_CONFIRMED')) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _shareReceipt,
              icon: const Icon(Icons.picture_as_pdf_outlined),
              label: const Text('Open token receipt'),
            ),
          ],
        ],
      ),
    );
  }
}
