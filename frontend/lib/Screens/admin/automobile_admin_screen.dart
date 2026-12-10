import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../Services/Providers/auth.provider.dart';
import '../../core/automobile_flow.dart';
import '../../core/network/api_client.dart';
import '../../ui/design_system.dart';
import 'access_screen.dart';
import 'admin_error.dart';
import 'admin_navigation.dart';

class AutomobileAdminScreen extends StatelessWidget {
  const AutomobileAdminScreen({super.key, this.bookingId});

  final String? bookingId;

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    if (auth.isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (!automobileBuyingFlowEnabled || !auth.canManageAutomobileBookings) {
      return const AccessDeniedScreen();
    }
    return bookingId == null
        ? const _AutomobileBookingList()
        : _AutomobileBookingDetail(bookingId: bookingId!);
  }
}

class _AutomobileBookingList extends StatefulWidget {
  const _AutomobileBookingList();

  @override
  State<_AutomobileBookingList> createState() => _AutomobileBookingListState();
}

class _AutomobileBookingListState extends State<_AutomobileBookingList> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final response = await ApiClient.instance.get<List<dynamic>>(
        '/admin/automobile-bookings',
      );
      if (!mounted) return;
      setState(() {
        _items = (response.data ?? const [])
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList();
        _loading = false;
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = adminErrorMessage(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Automobile bookings')),
        bottomNavigationBar: const AdminNavigation(currentIndex: 7),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? AdminLoadFailure(message: _error!, onRetry: _load)
                : RefreshIndicator(
                    onRefresh: _load,
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      children: [
                        if (_items.isEmpty)
                          const Padding(
                            padding: EdgeInsets.all(AppSpacing.xl),
                            child: Center(
                              child: Text('No automobile bookings found.'),
                            ),
                          ),
                        for (final item in _items)
                          Card(
                            child: ListTile(
                              leading: const Icon(Icons.directions_car),
                              title: Text(_bookingTitle(item)),
                              subtitle: Text(
                                '${_userName(item)} · ${_label(item['status']?.toString())}',
                              ),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () => Navigator.pushNamed(
                                context,
                                '/admin/automobile-bookings/${_bookingId(item)}',
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
      );
}

class _AutomobileBookingDetail extends StatefulWidget {
  const _AutomobileBookingDetail({required this.bookingId});

  final String bookingId;

  @override
  State<_AutomobileBookingDetail> createState() =>
      _AutomobileBookingDetailState();
}

class _AutomobileBookingDetailState extends State<_AutomobileBookingDetail> {
  final _plan = TextEditingController();
  final _bank = TextEditingController();
  final _tokenUtr = TextEditingController();
  final _onRoadPrice = TextEditingController();
  final _car = TextEditingController();
  final _loan = TextEditingController();
  final _paperwork = TextEditingController();
  final _deliveryChecklist = TextEditingController();
  String _status = automobileFlowStatuses.first;
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _plan.dispose();
    _bank.dispose();
    _tokenUtr.dispose();
    _onRoadPrice.dispose();
    _car.dispose();
    _loan.dispose();
    _paperwork.dispose();
    _deliveryChecklist.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final response = await ApiClient.instance.get<Map<String, dynamic>>(
        '/admin/automobile-bookings/${widget.bookingId}',
      );
      final flow = response.data ?? <String, dynamic>{};
      if (!mounted) return;
      setState(() {
        _status = flow['status']?.toString() ?? automobileFlowStatuses.first;
        _plan.text = flow['plan']?.toString() ?? '';
        _bank.text = flow['bank']?.toString() ?? '';
        _tokenUtr.text = flow['tokenUtr']?.toString() ?? '';
        _onRoadPrice.text = flow['onRoadPrice']?.toString() ?? '';
        _car.text = _jsonText(flow['car']);
        _loan.text = _jsonText(flow['loan']);
        _paperwork.text = _jsonText(flow['paperwork']);
        _deliveryChecklist.text = _jsonText(flow['deliveryChecklist']);
        _loading = false;
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = adminErrorMessage(error);
      });
    }
  }

  Future<void> _save() async {
    Map<String, dynamic>? objectValue(TextEditingController controller) {
      final value = controller.text.trim();
      if (value.isEmpty) return null;
      final decoded = jsonDecode(value);
      if (decoded is! Map) throw const FormatException('Expected a JSON object');
      final result = Map<String, dynamic>.from(decoded);
      return result.isEmpty ? null : result;
    }

    setState(() => _saving = true);
    try {
      final price = double.tryParse(_onRoadPrice.text.trim());
      final car = objectValue(_car);
      final loan = objectValue(_loan);
      final paperwork = objectValue(_paperwork);
      final deliveryChecklist = objectValue(_deliveryChecklist);
      if (_onRoadPrice.text.trim().isNotEmpty && price == null) {
        throw const FormatException('On-road price must be a number');
      }
      await ApiClient.instance.patch(
        '/admin/automobile-bookings/${widget.bookingId}',
        data: {
          'status': _status,
          'plan': _plan.text.trim(),
          'bank': _bank.text.trim(),
          'tokenUtr': _tokenUtr.text.trim(),
          if (price != null) 'onRoadPrice': price,
          if (car != null) 'car': car,
          if (loan != null) 'loan': loan,
          if (paperwork != null) 'paperwork': paperwork,
          if (deliveryChecklist != null) 'deliveryChecklist': deliveryChecklist,
        },
      );
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Automobile booking updated.')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(adminErrorMessage(error))),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Automobile booking')),
        bottomNavigationBar: const AdminNavigation(currentIndex: 7),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? AdminLoadFailure(message: _error!, onRetry: _load)
                : ListView(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    children: [
                      Text(
                        'Plan, bank, token, loan, insurance, RTO, allotment and PDI',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      DropdownButtonFormField<String>(
                        initialValue: _status,
                        decoration: const InputDecoration(labelText: 'Stage'),
                        items: [
                          for (var index = 0;
                              index < automobileFlowStatuses.length;
                              index++)
                            if (index <=
                                automobileFlowStatuses
                                        .indexOf(_status)
                                        .clamp(0, automobileFlowStatuses.length - 1) +
                                    1)
                              DropdownMenuItem(
                                value: automobileFlowStatuses[index],
                                child: Text(automobileFlowLabels[index]),
                              ),
                        ],
                        onChanged: _saving
                            ? null
                            : (value) => setState(() {
                                  if (value != null) _status = value;
                                }),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      _field(_plan, 'Plan'),
                      _field(_bank, 'Bank'),
                      _field(_tokenUtr, 'Token UTR'),
                      _field(_onRoadPrice, 'On-road price', number: true),
                      _field(_car, 'Car details (JSON object)', lines: 3),
                      _field(_loan, 'Loan details (JSON object)', lines: 3),
                      _field(_paperwork, 'Paperwork verification (JSON object)', lines: 3),
                      _field(
                        _deliveryChecklist,
                        'Delivery / PDI checklist (JSON object)',
                        lines: 3,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      FilledButton(
                        onPressed: _saving ? null : _save,
                        child: _saving
                            ? const CircularProgressIndicator()
                            : const Text('Save automobile update'),
                      ),
                    ],
                  ),
      );

  Widget _field(
    TextEditingController controller,
    String label, {
    bool number = false,
    int lines = 1,
  }) =>
      Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
        child: TextField(
          controller: controller,
          enabled: !_saving,
          minLines: lines,
          maxLines: lines,
          keyboardType:
              number ? const TextInputType.numberWithOptions(decimal: true) : null,
          decoration: InputDecoration(labelText: label),
        ),
      );
}

String _bookingId(Map<String, dynamic> item) {
  final booking = item['bookingId'];
  return booking is Map ? booking['_id']?.toString() ?? '' : '';
}

String _bookingTitle(Map<String, dynamic> item) {
  final booking = item['bookingId'];
  return booking is Map
      ? booking['productName']?.toString() ?? 'Automobile booking'
      : 'Automobile booking';
}

String _userName(Map<String, dynamic> item) {
  final booking = item['bookingId'];
  final user = booking is Map ? booking['userId'] : null;
  return user is Map ? user['fullName']?.toString() ?? 'Customer' : 'Customer';
}

String _jsonText(dynamic value) =>
    value is Map ? const JsonEncoder.withIndent('  ').convert(value) : '';

String _label(String? status) {
  final index = automobileFlowStatuses.indexOf(status ?? '');
  return index < 0 ? 'Booking received' : automobileFlowLabels[index];
}
