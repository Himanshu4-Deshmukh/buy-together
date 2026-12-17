import 'dart:typed_data';

class PickedDocumentFile {
  const PickedDocumentFile({
    required this.name,
    required this.bytes,
    required this.mimeType,
  });

  final String name;
  final Uint8List bytes;
  final String mimeType;
}
