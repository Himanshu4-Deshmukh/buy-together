import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../app_colors.dart';
import '../core/network/api_client.dart';
import '../core/utils/deadline_format.dart';

typedef DiscountConfigFetcher = Future<Map<String, dynamic>?> Function();

class SlotCreateScreen extends StatefulWidget {
  const SlotCreateScreen(
      {super.key,
      this.categoryId,
      this.categoryName,
      this.fetchDiscountConfig});
  final String? categoryId;
  final String? categoryName;
  final DiscountConfigFetcher? fetchDiscountConfig;

  @override
  State<SlotCreateScreen> createState() => _SlotCreateScreenState();
}

class _SlotCreateScreenState extends State<SlotCreateScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _description = TextEditingController();
  final _city = TextEditingController();
  late DateTime _lastDate;
  int? _selectedPreset = 7;
  bool _saving = false;
  String? _errorMessage;
  double? _discountStartsPercent;

  static const _presets = <int>[7, 15, 30];

  DateTime _todayIst() {
    final ist =
        DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));
    return DateTime(ist.year, ist.month, ist.day);
  }

  DateTime _addDays(DateTime date, int days) =>
      DateTime(date.year, date.month, date.day + days);

  String _dateIso(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  bool get _validProductName {
    final words = _name.text.trim().split(RegExp(r'\s+'));
    return _name.text.trim().length >= 3 &&
        _name.text.trim().length <= 80 &&
        words.length >= 2;
  }

  bool get _canSubmit =>
      !_saving &&
      _validProductName &&
      _description.text.length <= 300 &&
      _city.text.trim().length >= 2 &&
      _city.text.trim().length <= 100 &&
      (widget.categoryId?.isNotEmpty ?? false);

  @override
  void initState() {
    super.initState();
    _lastDate = _addDays(_todayIst(), 7);
    _loadDiscountConfiguration();
  }

  Future<void> _loadDiscountConfiguration() async {
    try {
      final values = widget.fetchDiscountConfig != null
          ? await widget.fetchDiscountConfig!()
          : (await ApiClient.instance
                  .get<Map<String, dynamic>>('/slots/config'))
              .data;
      if (!mounted) return;
      setState(() {
        _discountStartsPercent =
            (values?['discountStartsPercent'] as num?)?.toDouble();
      });
    } catch (_) {
      // The creation flow stays usable if the preview configuration is unavailable.
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _city.dispose();
    super.dispose();
  }

  String _placeholder() {
    switch (widget.categoryName?.trim().toLowerCase()) {
      case 'electronics':
        return 'e.g. Samsung Galaxy S24 128GB';
      case 'vehicles':
        return 'e.g. Honda Activa 6G';
      case 'furniture':
        return 'e.g. Godrej Interio 3-seater sofa';
      default:
        return 'e.g. Brand Model';
    }
  }

  Future<void> _pickEndDate() async {
    final today = _todayIst();
    final picked = await showDatePicker(
      context: context,
      initialDate: _lastDate,
      firstDate: _addDays(today, 1),
      lastDate: _addDays(today, 30),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _lastDate = DateTime(picked.year, picked.month, picked.day);
      _selectedPreset = null;
    });
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    final categoryId = widget.categoryId;
    if (categoryId == null || categoryId.isEmpty) return;
    setState(() {
      _saving = true;
      _errorMessage = null;
    });
    try {
      final result = await ApiClient.instance.post<Map<String, dynamic>>(
        '/slots',
        data: {
          'categoryId': categoryId,
          'productName': _name.text.trim(),
          'description': _description.text.trim(),
          'quantityPerUser': 1,
          'city': _city.text.trim(),
          'lastDate': _dateIso(_lastDate),
        },
      );
      if (!mounted) return;
      final congrats = result.data?['congratulation'];
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Congratulations!'),
          content: Text(congrats is Map
              ? congrats['message']?.toString() ?? 'Your slot is open.'
              : 'Your slot is open.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Great'),
            ),
          ],
        ),
      );
      if (mounted) {
        Navigator.pop(context, (result.data?['slot'] as Map?)?['_id']);
      }
    } on DioException catch (error) {
      final body = error.response?.data;
      if (mounted) {
        setState(() => _errorMessage = body is Map
            ? body['message']?.toString() ?? 'Could not create slot.'
            : 'Could not create slot. Log in and retry.');
      }
    } catch (_) {
      if (mounted) {
        setState(
            () => _errorMessage = 'Could not create slot. Please try again.');
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final days = _lastDate.difference(_todayIst()).inDays;
    final dateLabel =
        formatBuyingPeriodEndDate(lastJoinDate: _dateIso(_lastDate));
    final startsPercent = _discountStartsPercent;
    return Scaffold(
      backgroundColor: const Color(0xffF6F7F5),
      appBar: AppBar(
        title: const Text('Create a slot'),
        backgroundColor: const Color(0xffF6F7F5),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: Form(
            key: _form,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'Category: ${widget.categoryName ?? 'Select a category first'}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _name,
                  maxLength: 80,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: 'Product name (brand + model)',
                    helperText:
                        'Write brand and model together so others can join the same product',
                    hintText: _placeholder(),
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none),
                  ),
                  validator: (value) {
                    final text = value?.trim() ?? '';
                    if (text.isEmpty) return null;
                    final words = text.split(RegExp(r'\s+'));
                    if (text.length < 3 ||
                        text.length > 80 ||
                        words.length < 2) {
                      return 'Please write brand and model, e.g. Asus TUF F15';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _description,
                  maxLength: 300,
                  maxLines: 3,
                  onChanged: (_) => setState(() {}),
                  decoration: _decoration('Details (optional)'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _city,
                  maxLength: 100,
                  onChanged: (_) => setState(() {}),
                  decoration: _decoration('City'),
                  validator: (value) {
                    final length = value?.trim().length ?? 0;
                    if (length < 2) {
                      return 'Enter at least 2 characters';
                    }
                    if (length > 100) {
                      return 'City must be 100 characters or fewer';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 20),
                Text('Buying period',
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    ..._presets.map((preset) => ChoiceChip(
                          label: Text('$preset days'),
                          selected: _selectedPreset == preset,
                          onSelected: (_) => setState(() {
                            _selectedPreset = preset;
                            _lastDate = _addDays(_todayIst(), preset);
                          }),
                        )),
                    ChoiceChip(
                      label: const Text('Pick end date'),
                      selected: _selectedPreset == null,
                      onSelected: (_) => _pickEndDate(),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text('Buying period ends on $dateLabel · $days days',
                    key: const Key('last-date-row')),
                const SizedBox(height: 4),
                Text(startsPercent == null
                    ? 'Discount preview unavailable'
                    : 'Discount starts at ${_percent(startsPercent)}% and grows every day during the buying period'),
                const SizedBox(height: 20),
                if (_errorMessage != null) ...[
                  Text(_errorMessage!,
                      style:
                          TextStyle(color: Theme.of(context).colorScheme.error),
                      key: const Key('create-error')),
                  const SizedBox(height: 12),
                ],
                FilledButton(
                  onPressed: _canSubmit ? _submit : null,
                  style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primaryGreenColor,
                      padding: const EdgeInsets.all(15)),
                  child: _saving
                      ? const SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(
                              color: Colors.white, strokeWidth: 2))
                      : const Text('Create slot'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  InputDecoration _decoration(String label) => InputDecoration(
        labelText: label,
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none),
      );

  String _percent(double value) => value == value.truncateToDouble()
      ? value.toStringAsFixed(0)
      : value
          .toStringAsFixed(2)
          .replaceFirst(RegExp(r'0+$'), '')
          .replaceFirst(RegExp(r'\.$'), '');
}
