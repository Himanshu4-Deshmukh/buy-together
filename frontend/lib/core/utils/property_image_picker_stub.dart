import 'picked_property_image.dart';

Future<List<PickedPropertyImage>> pickPropertyImages() =>
    Future<List<PickedPropertyImage>>.error(
      UnsupportedError(
        'Photo uploads are available in the web admin console.',
      ),
    );
