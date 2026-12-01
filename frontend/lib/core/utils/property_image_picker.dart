import 'picked_property_image.dart';
import 'property_image_picker_stub.dart'
    if (dart.library.html) 'property_image_picker_web.dart' as platform;

Future<List<PickedPropertyImage>> pickPropertyImages() =>
    platform.pickPropertyImages();
