import 'dart:async';
import 'dart:html' as html;
import 'dart:typed_data';

import 'picked_property_image.dart';

Future<List<PickedPropertyImage>> pickPropertyImages() {
  final input = html.FileUploadInputElement()
    ..accept = 'image/jpeg,image/png,image/webp'
    ..multiple = true
    ..style.position = 'fixed'
    ..style.left = '-10000px'
    ..style.width = '1px'
    ..style.height = '1px'
    ..style.opacity = '0';
  final completer = Completer<List<PickedPropertyImage>>();
  late StreamSubscription<html.Event> changeSubscription;

  void finish(List<PickedPropertyImage> images) {
    if (!completer.isCompleted) completer.complete(images);
  }

  changeSubscription = input.onChange.listen((_) async {
    final selected = <PickedPropertyImage>[];
    for (final file in input.files ?? <html.File>[]) {
      final reader = html.FileReader();
      final loaded = Completer<void>();
      final loadSubscription = reader.onLoadEnd.listen((_) {
        if (!loaded.isCompleted) loaded.complete();
      });
      reader.readAsArrayBuffer(file);
      await loaded.future;
      await loadSubscription.cancel();
      final result = reader.result;
      if (reader.error != null) continue;
      Uint8List? bytes;
      if (result is Uint8List) {
        bytes = Uint8List.fromList(result);
      } else if (result is ByteBuffer) {
        bytes = Uint8List.view(result);
      }
      if (bytes == null || bytes.isEmpty) continue;
      selected.add(
        PickedPropertyImage(
          filename: file.name,
          bytes: bytes,
          mimeType: file.type,
        ),
      );
    }
    finish(selected);
  });
  void handleCancel(html.Event _) => finish(const []);
  // `dart:html` doesn't expose `onCancel`, but browsers dispatch the standard
  // DOM `cancel` event when the user closes the native file picker.
  input.addEventListener('cancel', handleCancel);
  html.document.body?.append(input);
  input.click();

  return completer.future.whenComplete(() async {
    await changeSubscription.cancel();
    input.removeEventListener('cancel', handleCancel);
    input.remove();
  });
}
