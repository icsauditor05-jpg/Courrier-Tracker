import 'package:file_selector/file_selector.dart';

import '../core/models.dart';

/// Let the user choose one or more invoice PDFs.
Future<List<UploadFile>> pickPdfs() async {
  const group = XTypeGroup(label: 'PDF invoices', extensions: <String>['pdf'], mimeTypes: <String>['application/pdf']);
  final files = await openFiles(acceptedTypeGroups: <XTypeGroup>[group]);
  final out = <UploadFile>[];
  for (final f in files) {
    out.add(UploadFile(f.name, await f.readAsBytes()));
  }
  return out;
}
