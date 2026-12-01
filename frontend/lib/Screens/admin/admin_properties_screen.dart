import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../core/network/api_client.dart';
import '../../core/utils/price_format.dart';
import '../../core/utils/picked_property_image.dart';
import '../../core/utils/property_image_picker.dart';
import '../../ui/design_system.dart';
import 'admin_error.dart';
import 'admin_navigation.dart';
import 'admin_guard.dart';

abstract class AdminPropertiesRepository {
  Future<Map<String, dynamic>> list({String? status});
  Future<Map<String, dynamic>> save(Map<String, dynamic> data, {String? id});
  Future<void> delete(String id);
  Future<void> uploadImage(String id, Uint8List bytes, String filename);
  Future<void> removeImage(String id, String imageUrl);
}

class ApiAdminPropertiesRepository implements AdminPropertiesRepository {
  @override
  Future<Map<String, dynamic>> list({String? status}) async {
    final response = await ApiClient.instance.get<Map<String, dynamic>>(
      '/admin/properties',
      query: {if (status != null && status.isNotEmpty) 'status': status},
    );
    return response.data ?? const {};
  }

  @override
  Future<Map<String, dynamic>> save(
    Map<String, dynamic> data, {
    String? id,
  }) async {
    final response = id == null
        ? await ApiClient.instance.post<Map<String, dynamic>>(
            '/admin/properties',
            data: data,
          )
        : await ApiClient.instance.patch<Map<String, dynamic>>(
            '/admin/properties/$id',
            data: data,
          );
    return response.data ?? const {};
  }

  @override
  Future<void> delete(String id) async {
    await ApiClient.instance.delete('/admin/properties/$id');
  }

  @override
  Future<void> uploadImage(String id, Uint8List bytes, String filename) async {
    await ApiClient.instance.uploadFile(
      '/admin/properties/$id/images',
      bytes: bytes,
      filename: filename,
    );
  }

  @override
  Future<void> removeImage(String id, String imageUrl) async {
    await ApiClient.instance.delete(
      '/admin/properties/$id/images',
      data: {'imageUrl': imageUrl},
    );
  }
}

class AdminPropertiesScreen extends StatelessWidget {
  const AdminPropertiesScreen({super.key, this.repository});

  final AdminPropertiesRepository? repository;

  @override
  Widget build(BuildContext context) =>
      AdminGuard(child: _AdminPropertiesContent(repository: repository));
}

class _AdminPropertiesContent extends StatefulWidget {
  const _AdminPropertiesContent({this.repository});
  final AdminPropertiesRepository? repository;

  @override
  State<_AdminPropertiesContent> createState() => _AdminPropertiesScreenState();
}

class _AdminPropertiesScreenState extends State<_AdminPropertiesContent> {
  late final AdminPropertiesRepository _repository =
      widget.repository ?? ApiAdminPropertiesRepository();
  bool _loading = true;
  bool _failed = false;
  String _loadError = 'Could not load properties.';
  String _statusFilter = '';
  List<Map<String, dynamic>> _properties = [];
  final Set<String> _busyPropertyIds = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _failed = false;
      });
    }
    try {
      final result = await _repository.list(status: _statusFilter);
      final items = (result['items'] as List? ?? const [])
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
      if (mounted) {
        setState(() {
          _properties = items;
          _loading = false;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _failed = true;
          _loadError = adminErrorMessage(error);
          _loading = false;
        });
      }
    }
  }

  Future<void> _openForm([Map<String, dynamic>? property]) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) =>
            _PropertyFormScreen(repository: _repository, property: property),
      ),
    );
    if (saved == true) await _load();
  }

  Future<void> _setStatus(Map<String, dynamic> property, String status) async {
    final id = _id(property);
    if (!_busyPropertyIds.add(id)) return;
    setState(() {});
    try {
      await _repository.save({'status': status}, id: id);
      _message(
        status == 'PUBLISHED'
            ? 'Property published.'
            : status == 'DRAFT'
                ? 'Property unpublished.'
                : 'Property marked as sold.',
      );
      await _load();
    } catch (error) {
      _message(adminErrorMessage(error));
    } finally {
      _busyPropertyIds.remove(id);
      if (mounted) setState(() {});
    }
  }

  Future<void> _delete(Map<String, dynamic> property) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete property?'),
        content: const Text(
          'This will permanently delete the listing and its photos.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    final id = _id(property);
    if (!_busyPropertyIds.add(id)) return;
    setState(() {});
    try {
      await _repository.delete(id);
      _message('Property deleted.');
      await _load();
    } catch (error) {
      _message(adminErrorMessage(error));
    } finally {
      _busyPropertyIds.remove(id);
      if (mounted) setState(() {});
    }
  }

  void _message(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Properties'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.maybePop(context),
        ),
      ),
      bottomNavigationBar: const AdminNavigation(currentIndex: 3),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _failed
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_loadError),
                      const SizedBox(height: AppSpacing.md),
                      FilledButton(
                          onPressed: _load, child: const Text('Retry')),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 800),
                      child: ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        children: [
                          Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: AppSpacing.md,
                            runSpacing: AppSpacing.sm,
                            children: [
                              SizedBox(
                                width: 220,
                                child: DropdownButtonFormField<String>(
                                  initialValue: _statusFilter,
                                  isExpanded: true,
                                  decoration: const InputDecoration(
                                    labelText: 'Filter by status',
                                  ),
                                  items: const [
                                    DropdownMenuItem(
                                      value: '',
                                      child: Text('All statuses'),
                                    ),
                                    DropdownMenuItem(
                                      value: 'DRAFT',
                                      child: Text('Draft'),
                                    ),
                                    DropdownMenuItem(
                                      value: 'PUBLISHED',
                                      child: Text('Published'),
                                    ),
                                    DropdownMenuItem(
                                      value: 'SOLD',
                                      child: Text('Sold'),
                                    ),
                                  ],
                                  onChanged: (value) {
                                    setState(() => _statusFilter = value ?? '');
                                    _load();
                                  },
                                ),
                              ),
                              FilledButton.icon(
                                onPressed: () => _openForm(),
                                icon: const Icon(Icons.add),
                                label: const Text('Add property'),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.md),
                          if (_properties.isEmpty)
                            const Padding(
                              padding: EdgeInsets.symmetric(
                                vertical: AppSpacing.xxl,
                              ),
                              child:
                                  Center(child: Text('No properties found.')),
                            ),
                          for (final property in _properties)
                            _AdminPropertyCard(
                              property: property,
                              busy: _busyPropertyIds.contains(_id(property)),
                              onEdit: () => _openForm(property),
                              onPublish: () =>
                                  _setStatus(property, 'PUBLISHED'),
                              onUnpublish: () => _setStatus(property, 'DRAFT'),
                              onSold: () => _setStatus(property, 'SOLD'),
                              onDelete: () => _delete(property),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
    );
  }
}

class _AdminPropertyCard extends StatelessWidget {
  const _AdminPropertyCard({
    required this.property,
    required this.busy,
    required this.onEdit,
    required this.onPublish,
    required this.onUnpublish,
    required this.onSold,
    required this.onDelete,
  });
  final Map<String, dynamic> property;
  final bool busy;
  final VoidCallback onEdit;
  final VoidCallback onPublish;
  final VoidCallback onUnpublish;
  final VoidCallback onSold;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final status = property['status']?.toString() ?? 'DRAFT';
    final type = property['type']?.toString() ?? 'FLAT';
    final price = int.tryParse(property['priceInr']?.toString() ?? '') ?? 0;
    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _StatusChip(status: status),
                Text(
                  type == 'PLOT' ? 'Plot' : 'Flat',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                if (property['isFeatured'] == true)
                  const Chip(
                    label: Text('Featured'),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              property['title']?.toString() ?? '',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            Text(
              property['locality']?.toString() ?? '',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              formatPriceInr(price),
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: AppColors.emerald,
                    fontWeight: FontWeight.w700,
                  ),
            ),
            Wrap(
              spacing: AppSpacing.xs,
              children: [
                TextButton(
                  onPressed: busy ? null : onEdit,
                  child: const Text('Edit'),
                ),
                if (status == 'DRAFT')
                  TextButton(
                    onPressed: busy ? null : onPublish,
                    child: const Text('Publish'),
                  ),
                if (status == 'PUBLISHED')
                  TextButton(
                    onPressed: busy ? null : onUnpublish,
                    child: const Text('Unpublish'),
                  ),
                if (status != 'SOLD')
                  TextButton(
                    onPressed: busy ? null : onSold,
                    child: const Text('Mark as sold'),
                  ),
                TextButton(
                  onPressed: busy ? null : onDelete,
                  child: const Text('Delete'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});
  final String status;

  @override
  Widget build(BuildContext context) {
    final label = switch (status) {
      'PUBLISHED' => 'Published',
      'SOLD' => 'Sold',
      _ => 'Draft',
    };
    final color = switch (status) {
      'PUBLISHED' => AppColors.success,
      'SOLD' => AppColors.captionColor,
      _ => AppColors.warning,
    };
    return Chip(
      label: Text(label),
      visualDensity: VisualDensity.compact,
      side: BorderSide(color: color.withValues(alpha: 0.4)),
      labelStyle: TextStyle(color: color, fontWeight: FontWeight.w600),
    );
  }
}

class _PropertyFormScreen extends StatefulWidget {
  const _PropertyFormScreen({required this.repository, this.property});
  final AdminPropertiesRepository repository;
  final Map<String, dynamic>? property;

  @override
  State<_PropertyFormScreen> createState() => _PropertyFormScreenState();
}

class _PropertyFormScreenState extends State<_PropertyFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _title = TextEditingController(text: _value('title'));
  late final _locality = TextEditingController(text: _value('locality'));
  late final _city = TextEditingController(text: _value('city', 'Nagpur'));
  late final _price = TextEditingController(text: _value('priceInr'));
  late final _area = TextEditingController(text: _value('areaSqFt'));
  late final _bedrooms = TextEditingController(text: _value('bedrooms'));
  late final _description = TextEditingController(text: _value('description'));
  late final _rera = TextEditingController(text: _value('reraNumber'));
  late final _phone = TextEditingController(text: _value('contactPhone'));
  late PropertyType _type =
      _value('type', 'FLAT') == 'PLOT' ? PropertyType.plot : PropertyType.flat;
  late String _status = _value('status', 'DRAFT');
  late bool _featured = widget.property?['isFeatured'] == true;
  late final List<String> _images = List<String>.from(
    widget.property?['images'] ?? const [],
  );
  final List<PickedPropertyImage> _newPhotos = [];
  String? _savedPropertyId;
  bool _saving = false;

  String _value(String key, [String fallback = '']) =>
      widget.property?[key]?.toString() ?? fallback;
  String get _id =>
      (_savedPropertyId ?? widget.property?['_id'] ?? widget.property?['id'] ?? '')
          .toString();

  @override
  void dispose() {
    for (final controller in [
      _title,
      _locality,
      _city,
      _price,
      _area,
      _bedrooms,
      _description,
      _rera,
      _phone,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  String? _requiredLength(String? value, String label, int min, int max) {
    final text = value?.trim() ?? '';
    if (text.length < min) return '$label must be at least $min characters.';
    if (text.length > max) return '$label must be $max characters or fewer.';
    return null;
  }

  String? _integer(String? value, String label, int min, int max) {
    final parsed = int.tryParse(value?.trim() ?? '');
    if (parsed == null) return 'Enter a whole-number $label.';
    if (parsed < min || parsed > max) {
      return '$label must be between $min and $max.';
    }
    return null;
  }

  Future<void> _pickPhotos() async {
    final remaining = 5 - _images.length - _newPhotos.length;
    if (remaining <= 0) {
      _showMessage('A property can have at most 5 photos.');
      return;
    }
    try {
      final selected = await pickPropertyImages();
      if (!mounted) return;
      if (selected.isEmpty) return;
      final accepted = <PickedPropertyImage>[];
      var skipped = 0;
      for (final image in selected) {
        final extension = image.filename.split('.').last.toLowerCase();
        final validType = const {'jpg', 'jpeg', 'png', 'webp'}.contains(extension) &&
            const {'image/jpeg', 'image/png', 'image/webp'}
                .contains(image.mimeType.toLowerCase());
        if (!validType || image.bytes.lengthInBytes > 5 * 1024 * 1024) {
          skipped++;
          continue;
        }
        if (accepted.length >= remaining) {
          skipped++;
          continue;
        }
        accepted.add(image);
      }
      setState(() => _newPhotos.addAll(accepted));
      if (accepted.isEmpty && skipped == 0) {
        _showMessage('The selected photos could not be read. Try again.');
      }
      if (skipped > 0) {
        _showMessage(
          'Some photos were skipped. Choose up to 5 JPG, PNG, or WebP files under 5 MB each.',
        );
      }
    } on UnsupportedError catch (error) {
      _showMessage(error.message?.toString() ?? 'Photo uploads are unavailable.');
    } catch (error) {
      _showMessage(adminErrorMessage(error));
    }
  }

  Future<void> _removeSavedPhoto(String url) async {
    setState(() => _saving = true);
    try {
      await widget.repository.removeImage(_id, url);
      if (mounted) {
        setState(() {
          _images.remove(url);
          _saving = false;
        });
      }
    } catch (error) {
      if (mounted) setState(() => _saving = false);
      _showMessage(adminErrorMessage(error));
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final body = <String, dynamic>{
        'type': _type == PropertyType.flat ? 'FLAT' : 'PLOT',
        'title': _title.text.trim(),
        'locality': _locality.text.trim(),
        'city': _city.text.trim(),
        'priceInr': int.parse(_price.text.trim()),
        'areaSqFt': int.parse(_area.text.trim()),
        'description': _description.text.trim(),
        'isFeatured': _featured,
        'status': _status,
        if (_type == PropertyType.flat && _bedrooms.text.trim().isNotEmpty)
          'bedrooms': int.parse(_bedrooms.text.trim()),
        if (_rera.text.trim().isNotEmpty) 'reraNumber': _rera.text.trim(),
        if (_phone.text.trim().isNotEmpty) 'contactPhone': _phone.text.trim(),
      };
      final property = await widget.repository.save(
        body,
        id: widget.property == null && _savedPropertyId == null ? null : _id,
      );
      final id = (property['_id'] ?? property['id'] ?? _id).toString();
      if (id.isEmpty) {
        throw StateError('The saved property did not include an ID.');
      }
      _savedPropertyId = id;
      for (final photo in List<PickedPropertyImage>.from(_newPhotos)) {
        await widget.repository.uploadImage(id, photo.bytes, photo.filename);
        if (mounted) setState(() => _newPhotos.remove(photo));
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        setState(() => _saving = false);
        _showMessage(adminErrorMessage(error));
      }
    }
  }

  void _showMessage(String message) {
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.property == null ? 'Add property' : 'Edit property'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 800),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SegmentedButton<PropertyType>(
                    segments: const [
                      ButtonSegment(
                        value: PropertyType.flat,
                        label: Text('Flat'),
                      ),
                      ButtonSegment(
                        value: PropertyType.plot,
                        label: Text('Plot'),
                      ),
                    ],
                    selected: {_type},
                    onSelectionChanged: _saving
                        ? null
                        : (selection) =>
                            setState(() => _type = selection.first),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  _textField(
                    _title,
                    'Title',
                    validator: (v) => _requiredLength(v, 'Title', 3, 80),
                  ),
                  _textField(
                    _locality,
                    'Locality',
                    validator: (v) => _requiredLength(v, 'Locality', 2, 80),
                  ),
                  _textField(
                    _city,
                    'City',
                    validator: (v) => _requiredLength(v, 'City', 2, 60),
                  ),
                  _textField(
                    _price,
                    'Price in rupees',
                    keyboardType: TextInputType.number,
                    onChanged: (_) => setState(() {}),
                    validator: (v) => _integer(v, 'price', 1, 100000000000),
                  ),
                  if (int.tryParse(_price.text.trim()) case final int price
                      when price > 0)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.md),
                      child: Text(
                        'Price preview: ${formatPriceInr(price)}',
                        style: const TextStyle(
                          color: AppColors.emerald,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  _textField(
                    _area,
                    'Area in sq ft',
                    keyboardType: TextInputType.number,
                    validator: (v) => _integer(v, 'area', 1, 10000000),
                  ),
                  if (_type == PropertyType.flat)
                    _textField(
                      _bedrooms,
                      'Bedrooms',
                      keyboardType: TextInputType.number,
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                              ? null
                              : _integer(value, 'bedrooms', 1, 20),
                    ),
                  _textField(
                    _description,
                    'Description',
                    maxLines: 4,
                    validator: (v) =>
                        _requiredLength(v, 'Description', 10, 1500),
                  ),
                  _textField(
                    _rera,
                    'RERA number (optional)',
                    validator: (v) => (v?.length ?? 0) > 40
                        ? 'RERA number must be 40 characters or fewer.'
                        : null,
                  ),
                  _textField(
                    _phone,
                    'Contact phone (optional)',
                    keyboardType: TextInputType.phone,
                    validator: (value) {
                      final phone = value?.trim() ?? '';
                      return phone.isEmpty ||
                              RegExp(r'^\+?\d{10,15}$').hasMatch(phone)
                          ? null
                          : 'Enter 10 to 15 digits, with an optional leading +.';
                    },
                  ),
                  SwitchListTile(
                    title: const Text('Featured'),
                    value: _featured,
                    onChanged: _saving
                        ? null
                        : (value) => setState(() => _featured = value),
                  ),
                  DropdownButtonFormField<String>(
                    initialValue: _status,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Status'),
                    items: const [
                      DropdownMenuItem(value: 'DRAFT', child: Text('Draft')),
                      DropdownMenuItem(
                        value: 'PUBLISHED',
                        child: Text('Published'),
                      ),
                      DropdownMenuItem(value: 'SOLD', child: Text('Sold')),
                    ],
                    onChanged: _saving
                        ? null
                        : (value) => setState(() => _status = value ?? 'DRAFT'),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'Photos (${_images.length + _newPhotos.length}/5)',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  if (_newPhotos.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Save property to upload the selected photos.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                  const SizedBox(height: AppSpacing.sm),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: [
                      for (final url in _images)
                        _photoTile(
                          _savedImage(url),
                          () => _removeSavedPhoto(url),
                        ),
                      for (final photo in _newPhotos)
                        _photoTile(
                          Image.memory(photo.bytes, fit: BoxFit.cover),
                          () => setState(() => _newPhotos.remove(photo)),
                        ),
                      if (_images.length + _newPhotos.length < 5)
                        OutlinedButton.icon(
                          onPressed: _saving ? null : _pickPhotos,
                          icon: const Icon(Icons.add_photo_alternate_outlined),
                          label: const Text('Add photos'),
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  FilledButton(
                    onPressed: _saving ? null : _save,
                    child: _saving
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Save property'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _textField(
    TextEditingController controller,
    String label, {
    int maxLines = 1,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
    ValueChanged<String>? onChanged,
  }) =>
      Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.md),
        child: TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          maxLines: maxLines,
          validator: validator,
          onChanged: onChanged,
          decoration: InputDecoration(
            labelText: label,
            border: const OutlineInputBorder(),
          ),
        ),
      );

  Widget _photoTile(Widget image, VoidCallback onRemove) => SizedBox(
        width: 88,
        height: 88,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.sm),
              child: image,
            ),
            Positioned(
              top: 0,
              right: 0,
              child: IconButton.filledTonal(
                onPressed: _saving ? null : onRemove,
                icon: const Icon(Icons.close, size: 16),
                tooltip: 'Remove photo',
              ),
            ),
          ],
        ),
      );

  Widget _savedImage(String url) {
    final absolute = Uri.parse(apiBaseUrl).resolve(url).toString();
    return Image.network(
      absolute,
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) => const ColoredBox(
        color: AppColors.stone,
        child: Icon(Icons.image_not_supported_outlined),
      ),
    );
  }
}

String _id(Map<String, dynamic> property) =>
    (property['_id'] ?? property['id'] ?? '').toString();

enum PropertyType { flat, plot }
