import 'dart:ui' show SemanticsRole;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

typedef DiscountCategoryOption = ({String id, String name});
typedef AddDiscountPayload = Map<String, dynamic>;
typedef AddDiscountSave = Future<void> Function(AddDiscountPayload payload);

class AddDiscountDialog extends StatefulWidget {
  const AddDiscountDialog({
    super.key,
    required this.open,
    required this.categories,
    this.brandsByCategory = const {},
    this.periodLabel = 'daily',
    required this.onSave,
    required this.onClose,
  });

  final bool open;
  final List<DiscountCategoryOption> categories;
  final Map<String, List<String>> brandsByCategory;
  final String periodLabel;
  final AddDiscountSave onSave;
  final VoidCallback onClose;

  @override
  State<AddDiscountDialog> createState() => _AddDiscountDialogState();
}

class _AddDiscountDialogState extends State<AddDiscountDialog> {
  bool _showing = false;

  @override
  void initState() {
    super.initState();
    if (widget.open) _scheduleDialog();
  }

  @override
  void didUpdateWidget(covariant AddDiscountDialog oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.open && !oldWidget.open) _scheduleDialog();
  }

  void _scheduleDialog() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.open && !_showing) _presentDialog();
    });
  }

  Future<void> _presentDialog() async {
    if (_showing || !mounted || !widget.open) return;
    _showing = true;
    await showDialog<void>(
      context: context,
      barrierDismissible: true,
      traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop,
      builder: (dialogContext) => _AddDiscountDialogForm(
        categories: widget.categories,
        brandsByCategory: widget.brandsByCategory,
        periodLabel: widget.periodLabel,
        onSave: widget.onSave,
        onClose: () => Navigator.of(dialogContext).pop(),
      ),
    );
    if (!mounted) return;
    _showing = false;
    if (widget.open) widget.onClose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class _AddDiscountDialogForm extends StatefulWidget {
  const _AddDiscountDialogForm({
    required this.categories,
    required this.brandsByCategory,
    required this.periodLabel,
    required this.onSave,
    required this.onClose,
  });

  final List<DiscountCategoryOption> categories;
  final Map<String, List<String>> brandsByCategory;
  final String periodLabel;
  final AddDiscountSave onSave;
  final VoidCallback onClose;

  @override
  State<_AddDiscountDialogForm> createState() => _AddDiscountDialogFormState();
}

class _AddDiscountDialogFormState extends State<_AddDiscountDialogForm> {
  static const _green = Color(0xFF14392C);
  static const _gold = Color(0xFF8A6414);
  static const _rowGrey = Color(0xFFF3F6F4);
  static const _radius = 12.0;

  final _formKey = GlobalKey<FormState>();
  final _valueController = TextEditingController();
  String _appliesTo = 'all';
  String? _brand;
  String _type = 'percent';
  bool _active = true;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _valueController.dispose();
    super.dispose();
  }

  String? _validateValue(String? raw) {
    final value = double.tryParse(raw?.trim() ?? '');
    if (value == null || !value.isFinite || value <= 0) {
      return 'Enter a value greater than 0.';
    }
    if (_type == 'percent' && value > 100) {
      return 'Percent must be 100 or less.';
    }
    return null;
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onSave({
        'appliesTo': _appliesTo,
        if (_appliesTo != 'all' && _brand != null) 'brand': _brand,
        'type': _type,
        'value': double.parse(_valueController.text.trim()),
        'active': _active,
      });
      if (mounted) widget.onClose();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString().replaceFirst(RegExp(r'^Exception: ?'), '');
        _saving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Shortcuts(
      shortcuts: const {
        SingleActivator(LogicalKeyboardKey.escape): DismissIntent(),
      },
      child: Actions(
        actions: {
          DismissIntent: CallbackAction<DismissIntent>(
            onInvoke: (_) {
              widget.onClose();
              return null;
            },
          ),
        },
        child: DefaultTextStyle.merge(
          style: GoogleFonts.inter(color: _green),
          child: Dialog(
            semanticsRole: SemanticsRole.dialog,
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.transparent,
            insetPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(_radius),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Form(
                  key: _formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Add discount',
                          style: GoogleFonts.inter(
                            color: _green,
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                          )),
                      const SizedBox(height: 6),
                      Text(
                        'Set a discount for a category or your whole menu.',
                        style: GoogleFonts.inter(
                            color: const Color(0xFF52615A), fontSize: 14),
                      ),
                      const SizedBox(height: 24),
                      _label('APPLIES TO'),
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 48,
                        child: Semantics(
                          label: 'Applies to',
                          child: DropdownButtonFormField<String>(
                            initialValue: _appliesTo,
                            isExpanded: true,
                            decoration: _decoration(),
                            style:
                                GoogleFonts.inter(color: _green, fontSize: 14),
                            items: [
                              const DropdownMenuItem(
                                  value: 'all', child: Text('All categories')),
                              for (final category in widget.categories)
                                DropdownMenuItem(
                                  value: category.id,
                                  child: Text(category.name),
                                ),
                            ],
                            onChanged: _saving
                                ? null
                                : (value) => setState(() {
                                      _appliesTo = value ?? 'all';
                                      _brand = null;
                                      _error = null;
                                    }),
                          ),
                        ),
                      ),
                      if (_appliesTo != 'all') ...[
                        const SizedBox(height: 20),
                        _label('BRAND (OPTIONAL)'),
                        const SizedBox(height: 8),
                        SizedBox(
                          height: 48,
                          child: DropdownButtonFormField<String?>(
                            initialValue: _brand,
                            isExpanded: true,
                            decoration: _decoration(),
                            items: [
                              const DropdownMenuItem<String?>(
                                value: null,
                                child: Text('All brands'),
                              ),
                              for (final brand
                                  in widget.brandsByCategory[_appliesTo] ??
                                      const <String>[])
                                DropdownMenuItem<String?>(
                                  value: brand,
                                  child: Text(brand),
                                ),
                            ],
                            onChanged: _saving
                                ? null
                                : (value) => setState(() => _brand = value),
                          ),
                        ),
                      ],
                      const SizedBox(height: 20),
                      _label('DISCOUNT TYPE'),
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 48,
                        width: double.infinity,
                        child: SegmentedButton<String>(
                          showSelectedIcon: false,
                          segments: const [
                            ButtonSegment(
                                value: 'percent', label: Text('Percent (%)')),
                            ButtonSegment(
                                value: 'flat', label: Text('Flat amount (₹)')),
                          ],
                          selected: {_type},
                          onSelectionChanged: _saving
                              ? null
                              : (selection) => setState(() {
                                    _type = selection.first;
                                    _error = null;
                                  }),
                          style: ButtonStyle(
                            backgroundColor: WidgetStateProperty.resolveWith(
                                (states) =>
                                    states.contains(WidgetState.selected)
                                        ? _green
                                        : Colors.white),
                            foregroundColor: WidgetStateProperty.resolveWith(
                                (states) =>
                                    states.contains(WidgetState.selected)
                                        ? Colors.white
                                        : _green),
                            side: WidgetStateProperty.all(
                                const BorderSide(color: Color(0xFFD4DDD7))),
                            shape: WidgetStateProperty.all(
                                RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10))),
                            textStyle: WidgetStateProperty.all(
                                GoogleFonts.inter(
                                    fontSize: 13, fontWeight: FontWeight.w600)),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      _label(_type == 'percent' ? 'Value' : 'Amount value'),
                      const SizedBox(height: 8),
                      Semantics(
                        label: _type == 'percent' ? 'Value' : 'Amount value',
                        textField: true,
                        child: TextFormField(
                          controller: _valueController,
                          autofocus: true,
                          enabled: !_saving,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          textInputAction: TextInputAction.done,
                          onFieldSubmitted: (_) => _save(),
                          onChanged: (_) => setState(() => _error = null),
                          validator: _validateValue,
                          style: GoogleFonts.inter(color: _green, fontSize: 14),
                          decoration: _decoration(
                            hint: _type == 'percent' ? 'e.g. 10' : 'e.g. 50',
                            suffix: _type == 'percent' ? '%' : '₹',
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      Container(
                        decoration: BoxDecoration(
                          color: _rowGrey,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 8),
                        child: Row(children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Active',
                                    style: GoogleFonts.inter(
                                        color: _green,
                                        fontWeight: FontWeight.w600)),
                                const SizedBox(height: 3),
                                Text(
                                  'Dates auto-fill for the ${widget.periodLabel} tab (IST)',
                                  style: GoogleFonts.inter(
                                      color: const Color(0xFF52615A),
                                      fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                          Semantics(
                            label: 'Active discount',
                            hint: 'Turn the discount on or off',
                            toggled: _active,
                            child: Switch(
                              value: _active,
                              activeTrackColor: _green,
                              onChanged: _saving
                                  ? null
                                  : (value) => setState(() => _active = value),
                            ),
                          ),
                        ]),
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: 14),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFEEEE),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(_error!,
                              style: GoogleFonts.inter(
                                  color: const Color(0xFF8B1E1E),
                                  fontSize: 13)),
                        ),
                      ],
                      const SizedBox(height: 24),
                      Row(children: [
                        Expanded(
                          flex: 10,
                          child: SizedBox(
                            height: 48,
                            child: OutlinedButton(
                              onPressed: widget.onClose,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: _green,
                                side:
                                    const BorderSide(color: Color(0xFFB9C6BE)),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10)),
                                textStyle: GoogleFonts.inter(
                                    fontSize: 14, fontWeight: FontWeight.w600),
                              ),
                              child: const Text('Cancel'),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 16,
                          child: SizedBox(
                            height: 48,
                            child: FilledButton(
                              onPressed: _saving ? null : _save,
                              style: FilledButton.styleFrom(
                                backgroundColor: _green,
                                foregroundColor: Colors.white,
                                disabledBackgroundColor: _green,
                                disabledForegroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10)),
                                textStyle: GoogleFonts.inter(
                                    fontSize: 14, fontWeight: FontWeight.w700),
                              ),
                              child: _saving
                                  ? const SizedBox.square(
                                      dimension: 20,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2, color: Colors.white))
                                  : const Text('Save discount'),
                            ),
                          ),
                        ),
                      ]),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _label(String text) => Text(
        text,
        style: GoogleFonts.inter(
          color: _gold,
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.8,
        ),
      );

  InputDecoration _decoration({String? hint, String? suffix}) =>
      InputDecoration(
        hintText: hint,
        suffixText: suffix,
        suffixStyle:
            GoogleFonts.inter(color: _green, fontWeight: FontWeight.w700),
        filled: true,
        fillColor: Colors.white,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        constraints: const BoxConstraints(minHeight: 52),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFFD4DDD7)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: _green, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFF8B1E1E)),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFF8B1E1E), width: 1.5),
        ),
      );
}
