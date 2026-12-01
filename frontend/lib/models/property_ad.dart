class PropertyAd {
  const PropertyAd({
    required this.id,
    required this.type,
    required this.title,
    required this.locality,
    this.city = '',
    required this.priceInr,
    required this.areaSqFt,
    required this.shortDescription,
    required this.description,
    this.imageAsset,
    this.imageUrl,
    this.isSample = false,
  }) : assert(type == 'flat' || type == 'plot');

  final String id;
  final String type;
  final String title;
  final String locality;
  final String city;
  final int priceInr;
  final int areaSqFt;
  final String shortDescription;
  final String description;
  final String? imageAsset;
  final String? imageUrl;
  final bool isSample;

  factory PropertyAd.fromApi(Map<String, dynamic> data) {
    final type =
        data['type']?.toString().toLowerCase() == 'plot' ? 'plot' : 'flat';
    final description = data['description']?.toString() ?? '';
    final locality = data['locality']?.toString() ?? '';
    final city = data['city']?.toString() ?? '';
    final location =
        city.isEmpty || locality.toLowerCase().contains(city.toLowerCase())
            ? locality
            : '$locality, $city';
    final images = data['images'];

    return PropertyAd(
      id: (data['_id'] ?? data['id'] ?? '').toString(),
      type: type,
      title: data['title']?.toString() ?? '',
      locality: location,
      city: city,
      priceInr: _integer(data['priceInr']),
      areaSqFt: _integer(data['areaSqFt']),
      shortDescription: description,
      description: description,
      imageUrl:
          images is List && images.isNotEmpty ? images.first?.toString() : null,
      isSample: data['isSample'] == true,
    );
  }

  static int _integer(dynamic value) =>
      value is num ? value.toInt() : int.tryParse(value?.toString() ?? '') ?? 0;
}
