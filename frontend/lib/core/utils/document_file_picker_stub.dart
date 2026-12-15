import 'picked_document_file.dart';

Future<PickedDocumentFile?> pickDocumentFile() =>
    Future<PickedDocumentFile?>.error(
      UnsupportedError('Document uploads are currently available on web.'),
    );
