import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../app_colors.dart';
import '../core/network/api_client.dart';
import '../ui/design_system.dart';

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
        backgroundColor: AppColors.ivory,
        appBar: AppBar(
          title: const Text('Create a slot'),
          actions: [
            AppIconButton(
              icon: AppIcons.info,
              tooltip: 'How slots work',
              onPressed: () => Navigator.pushNamed(context, '/help'),
            ),
            const SizedBox(width: AppSpacing.sm),
          ],
        ),
        body: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.md,
              AppSpacing.lg,
              120,
            ),
            children: [
              Container(
                padding: const EdgeInsets.all(AppSpacing.lg),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                  gradient: const LinearGradient(
                    colors: [AppColors.dark, AppColors.emeraldDark],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  border: Border.all(
                    color: AppColors.goldHairline.withValues(alpha: 0.5),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: AppColors.gold.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(AppRadius.md),
                      ),
                      child: const Icon(
                        AppIcons.groups,
                        color: AppColors.gold,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Start a buying group',
                            style: const TextStyle(
                              color: AppColors.ivory,
                              fontFamily: AppFonts.display,
                              fontVariations: <FontVariation>[
                                FontVariation('wght', 600),
                              ],
                              fontSize: 17,
                            ),
                          ),
                          SizedBox(height: AppSpacing.xs),
                          Text(
                            'You are the first member. Invite others before the deadline.',
                            style: TextStyle(
                              color: AppColors.goldPale,
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              _sectionTitle('Category'),
              AppCard(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Row(
                  children: [
                    const Icon(
                      AppIcons.tag,
                      color: AppColors.emeraldLight,
                      size: 20,
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Selected category',
                            style: TextStyle(
                              color: AppColors.bodyColor,
                              fontSize: 11,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            widget.categoryName ?? 'Select a category first',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ],
                      ),
                    ),
                    const StatusPill(
                      label: 'ready',
                      color: AppColors.success,
                      backgroundColor: AppColors.successSoft,
                      compact: true,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              _sectionTitle('Product details'),
              AppCard(
                child: Column(
                  children: [
                    _field(_name, 'Product name',
                        icon: AppIcons.package, min: 2),
                    const SizedBox(height: AppSpacing.md),
                    _field(
                      _description,
                      'Description',
                      icon: AppIcons.info,
                      min: 3,
                      lines: 3,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    _field(
                      _brand,
                      'Brand / model (optional)',
                      icon: AppIcons.tag,
                      optional: true,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              _sectionTitle('Group settings'),
              AppCard(
                child: Column(
                  children: [
                    _field(
                      _quantity,
                      'Quantity per user',
                      icon: AppIcons.groups,
                      number: true,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    _field(
                      _city,
                      'City',
                      icon: AppIcons.mapPin,
                      min: 2,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    InkWell(
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      onTap: _pickDeadline,
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.lg,
                          14,
                          AppSpacing.lg,
                          14,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.ivory,
                          borderRadius: BorderRadius.circular(AppRadius.md),
                          border: Border.all(color: AppColors.stone),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              AppIcons.calendar,
                              size: 19,
                              color: AppColors.bodyColor,
                            ),
                            const SizedBox(width: AppSpacing.md),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Slot closes on',
                                    style: TextStyle(
                                      color: AppColors.bodyColor,
                                      fontSize: 11,
                                    ),
                                  ),
                                  const SizedBox(height: AppSpacing.xs),
                                  Text(
                                    DateFormat('d MMM y, h:mm a')
                                        .format(_deadline),
                                    style: const TextStyle(
                                      color: AppColors.headingColor,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(
                              AppIcons.chevronRight,
                              size: 16,
                              color: AppColors.bodyColor,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.sm,
              AppSpacing.lg,
              AppSpacing.sm,
            ),
            child: AppButton(
              label: 'Create slot',
              icon: AppIcons.plus,
              onPressed: _submit,
              loading: _saving,
              expanded: true,
            ),
          ),
        ),
      );

  Widget _sectionTitle(String title) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.md),
        child: Text(
          title,
          style: const TextStyle(
            color: AppColors.emerald,
            fontSize: 15,
            fontWeight: FontWeight.w800,
          ),
        ),
      );

  Widget _field(
    TextEditingController controller,
    String label, {
    int min = 1,
    bool optional = false,
    bool number = false,
    int lines = 1,
    IconData? icon,
  }) =>
      AppTextField(
        controller: controller,
        label: label,
        icon: icon,
        maxLines: lines,
        keyboardType: number ? TextInputType.number : TextInputType.text,
        validator: (value) {
          final text = value?.trim() ?? '';
          if (optional && text.isEmpty) return null;
          if (text.length < min) return 'Enter at least $min characters';
          if (number && (int.tryParse(text) == null || int.parse(text) < 1)) {
            return 'Enter a positive whole number';
          }
          return null;
        },
      );
}
