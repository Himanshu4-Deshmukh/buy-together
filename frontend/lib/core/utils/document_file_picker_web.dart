import 'dart:async';
import 'dart:html' as html;
import 'dart:typed_data';

import 'picked_document_file.dart';

Future<PickedDocumentFile?> pickDocumentFile() {
  final input = html.FileUploadInputElement()
    ..accept = '.pdf,image/jpeg,image/png,image/webp'
    ..style.position = 'fixed'
    ..style.left = '-10000px'
    ..style.width = '1px'
    ..style.height = '1px'
    ..style.opacity = '0';
  final completer = Completer<PickedDocumentFile?>();
  late StreamSubscription<html.Event> changeSubscription;

  changeSubscription = input.onChange.listen((_) async {
    final files = input.files;
    final file = files == null || files.isEmpty ? null : files.first;
    if (file == null) {
      if (!completer.isCompleted) completer.complete();
      return;
    }

    final reader = html.FileReader();
    final loaded = Completer<void>();
    final loadSubscription = reader.onLoadEnd.listen((_) {
      if (!loaded.isCompleted) loaded.complete();
    });
    reader.readAsArrayBuffer(file);
    await loaded.future;
    await loadSubscription.cancel();
    final result = reader.result;
    Uint8List? bytes;
    if (result is Uint8List) {
      bytes = Uint8List.fromList(result);
    } else if (result is ByteBuffer) {
      bytes = Uint8List.view(result);
    }
    if (!completer.isCompleted) {
      completer.complete(
        reader.error == null && bytes != null && bytes.isNotEmpty
            ? PickedDocumentFile(
                name: file.name,
                bytes: bytes,
                mimeType: file.type,
              )
            : null,
      );
    }
  });
  void handleCancel(html.Event _) {
    if (!completer.isCompleted) completer.complete();
  }

  input.addEventListener('cancel', handleCancel);
  html.document.body?.append(input);
  input.click();

  return completer.future.whenComplete(() async {
    await changeSubscription.cancel();
    input.removeEventListener('cancel', handleCancel);
    input.remove();
  });
}
