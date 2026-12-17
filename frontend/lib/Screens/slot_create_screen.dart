import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../app_colors.dart';
import '../core/network/api_client.dart';
import '../core/construction_materials.dart';
import '../core/utils/deadline_format.dart';

typedef DiscountConfigFetcher = Future<Map<String, dynamic>?> Function();

class SlotCreateScreen extends StatefulWidget {
  const SlotCreateScreen(
      {super.key,
      this.categoryId,
      this.categoryName,
      this.initialProductName,
      this.initialDescription,
      this.initialCity,
      this.openCreatedSlot = false,
      this.propertySummary,
      this.materialKey,
      this.fetchDiscountConfig});
  final String? categoryId;
  final String? categoryName;
  final String? initialProductName;
  final String? initialDescription;
  final String? initialCity;
  final bool openCreatedSlot;
  final Map<String, dynamic>? propertySummary;
  final String? materialKey;
  final DiscountConfigFetcher? fetchDiscountConfig;

  @override
  State<SlotCreateScreen> createState() => _SlotCreateScreenState();
}

class _SlotCreateScreenState extends State<SlotCreateScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _description = TextEditingController();
  final _city = TextEditingController();
  final _quantity = TextEditingController();
  final _unitPrice = TextEditingController();
  final _discountTarget = TextEditingController(text: '1.5');
  ConstructionMaterial? _material;
  String? _brand;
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
      (_isConstructionMaterial || _validProductName) &&
      _description.text.length <= 300 &&
      _city.text.trim().length >= 2 &&
      _city.text.trim().length <= 100 &&
      (!_isConstructionMaterial || _validConstructionFields) &&
      (widget.categoryId?.isNotEmpty ?? false);

  bool get _isConstructionMaterial =>
      widget.categoryName?.toLowerCase().contains('construction material') ==
      true;

  bool get _isPropertiesCategory {
    final category = widget.categoryName?.trim().toLowerCase();
    return category == 'property' ||
        category == 'properties' ||
        category == 'property buying';
  }

  bool get _validConstructionFields {
    final quantity = int.tryParse(_quantity.text.trim());
    final price = double.tryParse(_unitPrice.text.trim());
    final target = double.tryParse(_discountTarget.text.trim());
    return _material != null &&
        quantity != null &&
        quantity >= _material!.minimumQuantity &&
        price != null &&
        price > 0 &&
        target != null &&
        target >= (_discountStartsPercent ?? 0.01) &&
        target <= 100 &&
        (_material!.brandOptions.isEmpty || _brand != null);
  }

  @override
  void initState() {
    super.initState();
    _name.text = widget.initialProductName ?? '';
    _description.text = widget.initialDescription ?? '';
    _city.text = widget.initialCity ?? 'Nagpur';
    _material = ConstructionMaterial.byKey(widget.materialKey);
    if (_material != null) _quantity.text = '${_material!.minimumQuantity}';
    if (_material?.brandOptions.isNotEmpty == true) {
      _brand = _material!.brandOptions.first;
    }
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
    _quantity.dispose();
    _unitPrice.dispose();
    _discountTarget.dispose();
    super.dispose();
  }

  String _placeholder() {
    switch (widget.categoryName?.trim().toLowerCase()) {
      case 'property':
      case 'property buying':
      case 'properties':
        return 'e.g. Sai Regency Apartment';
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
          'productName': _isConstructionMaterial
              ? '${_material!.name} bulk order'
              : _name.text.trim(),
          'description': _isConstructionMaterial
              ? 'Minimum ${_material!.minimumQuantity} ${_material!.unit}; unit price ₹${_unitPrice.text.trim()} per ${_material!.unit}'
              : _description.text.trim(),
          'quantityPerUser':
              _isConstructionMaterial ? int.parse(_quantity.text.trim()) : 1,
          if (_isConstructionMaterial) ...{
            'materialKey': _material!.key,
            'brandModel': _brand,
            'unitPrice': double.parse(_unitPrice.text.trim()),
            'discountTargetPercent': double.parse(_discountTarget.text.trim()),
          },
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
        final slotId =
            ((result.data?['slot'] as Map?)?['_id'] ?? '').toString();
        if (widget.openCreatedSlot && slotId.isNotEmpty) {
          Navigator.pushReplacementNamed(
            context,
            '/slots/detail',
            arguments: slotId,
          );
        } else {
          Navigator.pop(context, slotId);
        }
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
                if (widget.propertySummary != null && _isPropertiesCategory)
                  _PropertySummaryCard(summary: widget.propertySummary!)
                else
                  Text(
                    'Category: ${widget.categoryName ?? 'Select a category first'}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                const SizedBox(height: 16),
                if (_isConstructionMaterial) ...[
                  _buildConstructionFields(),
                  const SizedBox(height: 12),
                ] else
                  TextFormField(
                    controller: _name,
                    maxLength: 80,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: _isPropertiesCategory
                          ? 'Listing name'
                          : 'Product name (brand + model)',
                      helperText: _isPropertiesCategory
                          ? 'Use the listing name and location so others can join it'
                          : 'Write brand and model together so others can join the same product',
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
                        return _isPropertiesCategory
                            ? 'Enter the listing name and location.'
                            : 'Please write brand and model, e.g. Asus TUF F15';
                      }
                      return null;
                    },
                  ),
                if (!_isConstructionMaterial) ...[
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _description,
                    maxLength: 300,
                    maxLines: 3,
                    onChanged: (_) => setState(() {}),
                    decoration: _decoration('Details (optional)'),
                  ),
                ],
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

  Widget _buildConstructionFields() {
    final material = _material;
    if (material == null) {
      return DropdownButtonFormField<String>(
        decoration: _decoration('Material'),
        items: ConstructionMaterial.all
            .map((item) => DropdownMenuItem(
                  value: item.key,
                  child: Text(item.name),
                ))
            .toList(),
        onChanged: (key) => setState(() {
          _material = ConstructionMaterial.byKey(key);
          _quantity.text = '${_material!.minimumQuantity}';
          _brand = _material!.brandOptions.isEmpty
              ? null
              : _material!.brandOptions.first;
        }),
        validator: (value) => value == null ? 'Choose a material' : null,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (material.brandOptions.isNotEmpty) ...[
          DropdownButtonFormField<String>(
            initialValue: _brand,
            decoration: _decoration('Brand'),
            items: material.brandOptions
                .map((brand) => DropdownMenuItem(
                      value: brand,
                      child: Text(brand),
                    ))
                .toList(),
            onChanged: (brand) => setState(() => _brand = brand),
          ),
          const SizedBox(height: 12),
        ] else ...[
          Text('${material.name} does not use a brand'),
          const SizedBox(height: 12),
        ],
        TextFormField(
          controller: _quantity,
          keyboardType: TextInputType.number,
          onChanged: (_) => setState(() {}),
          decoration: _decoration('Quantity (${material.unit})'),
          validator: (value) {
            final quantity = int.tryParse(value?.trim() ?? '');
            if (quantity == null || quantity < material.minimumQuantity) {
              return 'Minimum quantity is ${material.minimumQuantity} ${material.unit}';
            }
            return null;
          },
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _unitPrice,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (_) => setState(() {}),
          decoration: _decoration('Price per ${material.unit} (₹)'),
          validator: (value) {
            final price = double.tryParse(value?.trim() ?? '');
            if (price == null || price <= 0) return 'Enter a valid unit price';
            return null;
          },
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _discountTarget,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (_) => setState(() {}),
          decoration: _decoration('Discount target (%)'),
          validator: (value) {
            final target = double.tryParse(value?.trim() ?? '');
            if (target == null || target > 100 || target <= 0) {
              return 'Enter a discount from 0.01% to 100%';
            }
            if (_discountStartsPercent != null &&
                target < _discountStartsPercent!) {
              return 'Must be at least ${_percent(_discountStartsPercent!)}%';
            }
            return null;
          },
        ),
        const SizedBox(height: 12),
      ],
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

class _PropertySummaryCard extends StatelessWidget {
  const _PropertySummaryCard({required this.summary});

  final Map<String, dynamic> summary;

  @override
  Widget build(BuildContext context) {
    final image = summary['imageUrl']?.toString();
    final imageUrl = image == null || image.isEmpty
        ? null
        : Uri.parse(apiBaseUrl).resolve(image).toString();
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: const Color(0xffE4DED2)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              width: 64,
              height: 64,
              child: imageUrl == null
                  ? const ColoredBox(
                      color: Color(0xffF2EFE8),
                      child: Icon(Icons.apartment_outlined,
                          color: Color(0xff77736B)),
                    )
                  : Image.network(
                      imageUrl,
                      fit: BoxFit.cover,
                      cacheWidth: (300 * MediaQuery.of(context).devicePixelRatio).toInt(),
                      cacheHeight: (200 * MediaQuery.of(context).devicePixelRatio).toInt(),
                      loadingBuilder: (context, image, loadingProgress) {
                        if (loadingProgress == null) return image;
                        return Container(
                          width: 300,
                          height: 200,
                          color: AppColors.ivory,
                          child: const Center(
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.emerald,
                            ),
                          ),
                        );
                      },
                      errorBuilder: (_, __, ___) => const ColoredBox(
                        color: Color(0xffF2EFE8),
                        child: Icon(Icons.apartment_outlined,
                            color: Color(0xff77736B)),
                      ),
                    ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  summary['title']?.toString() ?? 'Properties',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                Text(
                  summary['locality']?.toString() ?? '',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 4),
                Text(
                  summary['area']?.toString() ?? '',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xff14513E),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
