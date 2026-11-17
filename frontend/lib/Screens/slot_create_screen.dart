import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../app_colors.dart';
import '../core/network/api_client.dart';

class SlotCreateScreen extends StatefulWidget {
  const SlotCreateScreen({super.key, this.categoryId, this.categoryName});
  final String? categoryId;
  final String? categoryName;
  @override
  State<SlotCreateScreen> createState() => _SlotCreateScreenState();
}

class _SlotCreateScreenState extends State<SlotCreateScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _description = TextEditingController();
  final _brand = TextEditingController();
  final _quantity = TextEditingController(text: '1');
  final _city = TextEditingController();
  DateTime _deadline = DateTime.now().add(const Duration(days: 1));
  bool _saving = false;
  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _brand.dispose();
    _quantity.dispose();
    _city.dispose();
    super.dispose();
  }

  Future<void> _pickDeadline() async {
    final date = await showDatePicker(
        context: context,
        initialDate: _deadline,
        firstDate: DateTime.now().add(const Duration(hours: 1)),
        lastDate: DateTime.now().add(const Duration(days: 30)));
    if (date == null || !mounted) return;
    final time = await showTimePicker(
        context: context, initialTime: TimeOfDay.fromDateTime(_deadline));
    if (time != null) {
      setState(() => _deadline =
          DateTime(date.year, date.month, date.day, time.hour, time.minute));
    }
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    final categoryId = widget.categoryId;
    if (categoryId == null || categoryId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Choose a category first.')));
      return;
    }
    setState(() => _saving = true);
    try {
      final result =
          await ApiClient.instance.post<Map<String, dynamic>>('/slots', data: {
        'categoryId': categoryId,
        'productName': _name.text.trim(),
        'description': _description.text.trim(),
        'brandModel': _brand.text.trim(),
        'quantityPerUser': int.parse(_quantity.text),
        'city': _city.text.trim(),
        'deadline': _deadline.toUtc().toIso8601String()
      });
      if (mounted) {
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
                        child: const Text('Great'))
                  ],
                ));
        if (mounted) {
          Navigator.pop(context, (result.data?['slot'] as Map?)?['_id']);
        }
      }
    } on DioException catch (error) {
      final body = error.response?.data;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(body is Map
                ? body['message']?.toString() ?? 'Could not create slot.'
                : 'Could not create slot. Log in and retry.')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      backgroundColor: const Color(0xffF6F7F5),
      appBar: AppBar(
          title: const Text('Create a slot'),
          backgroundColor: const Color(0xffF6F7F5)),
      body: Form(
          key: _form,
          child: ListView(padding: const EdgeInsets.all(18), children: [
            Text(
                'Category: ${widget.categoryName ?? 'Select a category first'}',
                style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 14),
            _field(_name, 'Product name', min: 2),
            const SizedBox(height: 12),
            _field(_description, 'Description', min: 3, lines: 3),
            const SizedBox(height: 12),
            _field(_brand, 'Brand / model (optional)', optional: true),
            const SizedBox(height: 12),
            _field(_quantity, 'Quantity per user', number: true),
            const SizedBox(height: 12),
            _field(_city, 'City', min: 2),
            const SizedBox(height: 14),
            OutlinedButton.icon(
                onPressed: _pickDeadline,
                icon: const Icon(Icons.schedule),
                label: const Text('Slot closes on')),
            const SizedBox(height: 22),
            FilledButton(
                onPressed: _saving ? null : _submit,
                style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primaryGreenColor,
                    padding: const EdgeInsets.all(15)),
                child: _saving
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text('Create slot')),
          ])));

  Widget _field(TextEditingController controller, String label,
          {int min = 1,
          bool optional = false,
          bool number = false,
          int lines = 1}) =>
      TextFormField(
          controller: controller,
          maxLines: lines,
          keyboardType: number ? TextInputType.number : TextInputType.text,
          decoration: InputDecoration(
              labelText: label,
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none)),
          validator: (value) {
            final text = value?.trim() ?? '';
            if (optional && text.isEmpty) return null;
            if (text.length < min) return 'Enter at least $min characters';
            if (number && (int.tryParse(text) == null || int.parse(text) < 1)) {
              return 'Enter a positive whole number';
            }
            return null;
          });
}
