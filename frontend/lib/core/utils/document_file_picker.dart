import 'picked_document_file.dart';
import 'document_file_picker_stub.dart'
    if (dart.library.html) 'document_file_picker_web.dart' as platform;

Future<PickedDocumentFile?> pickDocumentFile() => platform.pickDocumentFile();
