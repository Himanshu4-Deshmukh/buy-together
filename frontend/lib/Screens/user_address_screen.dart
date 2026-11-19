import 'package:flutter/material.dart';

import '../app_colors.dart';
import '../core/network/api_client.dart';
import '../ui/design_system.dart';

class UserAddressScreen extends StatefulWidget {
  const UserAddressScreen({super.key});
  @override
  State<UserAddressScreen> createState() => _UserAddressScreenState();
}

class _UserAddressScreenState extends State<UserAddressScreen> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final rows = await ApiClient.instance.list('/addresses');
      if (mounted) {
        setState(() => _items = rows
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList());
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'Sign in to manage addresses.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _edit() async {
    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: AppColors.surface,
      builder: (_) => const _AddressForm(),
    );
    if (result == true) _load();
  }

  Future<void> _action(String id, String action) async {
    try {
      if (action == 'default') {
        await ApiClient.instance.patch('/addresses/$id/default');
      } else {
        await ApiClient.instance.dio.delete('/api/v1/addresses/$id');
      }
      await _load();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not update this address.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.canvasColor,
        appBar: AppBar(
          title: const Text('My addresses'),
          actions: [
            AppIconButton(
              icon: AppIcons.plus,
              tooltip: 'Add address',
              onPressed: _edit,
            ),
            const SizedBox(width: AppSpacing.sm),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _edit,
          icon: const Icon(AppIcons.plus),
          label: const Text('Add address'),
        ),
        body: _loading
            ? const AppSkeletonList(count: 3, itemHeight: 104)
            : _error != null
                ? AppStateView(
                    icon: AppIcons.alert,
                    title: 'Unable to load addresses',
                    description: _error,
                    actionLabel: 'Try again',
                    onAction: _load,
                    error: true,
                  )
                : _items.isEmpty
                    ? AppStateView(
                        icon: AppIcons.mapPin,
                        title: 'No addresses yet',
                        description:
                            'Add a delivery address so your group orders know where to arrive.',
                        actionLabel: 'Add address',
                        onAction: _edit,
                      )
                    : RefreshIndicator(
                        color: AppColors.royalBlueColor,
                        onRefresh: _load,
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(
                            AppSpacing.lg,
                            AppSpacing.md,
                            AppSpacing.lg,
                            110,
                          ),
                          children: _items
                              .map((address) => Padding(
                                    padding: const EdgeInsets.only(
                                      bottom: AppSpacing.md,
                                    ),
                                    child: _addressCard(address),
                                  ))
                              .toList(),
                        ),
                      ),
      );

  Widget _addressCard(Map<String, dynamic> address) {
    final isDefault = address['isDefault'] == true;
    return AppCard(
      color: isDefault ? AppColors.royalSoft : AppColors.surface,
      borderColor: isDefault
          ? AppColors.royalBlueColor.withValues(alpha: 0.18)
          : AppColors.borderColor,
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: isDefault ? AppColors.surface : AppColors.royalSoft,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Icon(
              isDefault ? AppIcons.checkCircle : AppIcons.mapPin,
              size: 20,
              color: isDefault ? AppColors.successColor : AppColors.navyColor,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        '${address['label'] ?? 'Address'} · ${address['recipientName'] ?? ''}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.textColor,
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (isDefault) ...[
                      const SizedBox(width: AppSpacing.sm),
                      const StatusPill(
                        label: 'default',
                        color: AppColors.tealAccent,
                        backgroundColor: AppColors.tealSoft,
                        compact: true,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  '${address['line1'] ?? ''}, ${address['city'] ?? ''}, ${address['state'] ?? ''} ${address['pincode'] ?? ''}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        height: 1.45,
                      ),
                ),
              ],
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'Address actions',
            onSelected: (value) =>
                _action(address['_id'].toString(), value),
            itemBuilder: (_) => [
              if (!isDefault)
                const PopupMenuItem(
                  value: 'default',
                  child: Text('Set as default'),
                ),
              const PopupMenuItem(value: 'delete', child: Text('Remove')),
            ],
          ),
        ],
      ),
    );
  }
}

class _AddressForm extends StatefulWidget {
  const _AddressForm();
  @override
  State<_AddressForm> createState() => _AddressFormState();
}

class _AddressFormState extends State<_AddressForm> {
  final _form = GlobalKey<FormState>();
  final _label = TextEditingController(text: 'Home');
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _line = TextEditingController();
  final _line2 = TextEditingController();
  final _city = TextEditingController();
  final _state = TextEditingController();
  final _pin = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    for (final controller in [
      _label,
      _name,
      _phone,
      _line,
      _line2,
      _city,
      _state,
      _pin
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await ApiClient.instance.post('/addresses', data: {
        'label': _label.text.trim(),
        'recipientName': _name.text.trim(),
        'phone': _phone.text.trim(),
        'line1': _line.text.trim(),
        'line2': _line2.text.trim(),
        'city': _city.text.trim(),
        'state': _state.text.trim(),
        'pincode': _pin.text.trim(),
      });
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Sign in and try again.')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.lg,
          MediaQuery.viewInsetsOf(context).bottom + AppSpacing.lg,
        ),
        child: Form(
          key: _form,
          child: ListView(
            shrinkWrap: true,
            children: [
              const Text(
                'Add address',
                style: TextStyle(
                  color: AppColors.navyColor,
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              const Text(
                'Your group orders will be delivered here.',
                style: TextStyle(
                  color: AppColors.mutedTextColor,
                  fontSize: 12.5,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              _field(_label, 'Label', icon: AppIcons.tag),
              _field(_name, 'Recipient name', icon: AppIcons.user),
              _field(
                _phone,
                'Phone',
                icon: AppIcons.info,
                keyboardType: TextInputType.phone,
              ),
              _field(_line, 'Address line 1', icon: AppIcons.mapPin),
              _field(_line2, 'Address line 2', required: false),
              _field(_city, 'City'),
              _field(_state, 'State'),
              _field(
                _pin,
                'PIN code',
                keyboardType: TextInputType.number,
                maxLength: 6,
              ),
              const SizedBox(height: AppSpacing.sm),
              AppButton(
                label: 'Save address',
                icon: AppIcons.check,
                onPressed: _save,
                loading: _saving,
                expanded: true,
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
          ),
        ),
      );

  Widget _field(
    TextEditingController controller,
    String label, {
    bool required = true,
    IconData? icon,
    TextInputType? keyboardType,
    int? maxLength,
  }) =>
      Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.md),
        child: AppTextField(
          label: label,
          controller: controller,
          icon: icon,
          keyboardType: keyboardType,
          maxLength: maxLength,
          validator: required
              ? (value) =>
                  value == null || value.trim().isEmpty ? 'Required' : null
              : null,
        ),
      );
}
