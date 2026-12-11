import 'dart:async';
import 'dart:html' as html;
import 'dart:typed_data';

/// منتقي ملفات الويب: عنصر input أصلي، بلا حزمة خارجية.
class PickedFile {
  const PickedFile({required this.name, required this.bytes});
  final String name;
  final Uint8List bytes;
}

class SystemFilePicker {
  static Future<PickedFile?> pickBackupFile() async {
    final input = html.FileUploadInputElement()
      ..accept = '.json'
      ..click();
    final completer = Completer<PickedFile?>();
    input.onChange.listen((_) {
      final files = input.files;
      final file = (files != null && files.isNotEmpty) ? files[0] : null;
      if (file == null) {
        if (!completer.isCompleted) completer.complete(null);
        return;
      }
      final reader = html.FileReader();
      reader.onLoad.listen((_) {
        final data = reader.result;
        if (data is ByteBuffer) {
          completer.complete(
            PickedFile(name: file.name, bytes: data.asUint8List()),
          );
        } else if (data is List<int>) {
          completer.complete(
            PickedFile(name: file.name, bytes: Uint8List.fromList(data)),
          );
        } else {
          completer.complete(null);
        }
      });
      reader.onError.listen((_) {
        if (!completer.isCompleted) completer.complete(null);
      });
      reader.readAsArrayBuffer(file);
    });
    return completer.future;
  }

  /// على الويب لا مدير ملفات نظام: يعرض التطبيق المسار نصًا.
  static Future<bool> openBackupFolder() async => false;

  static Future<PickedFile?> pickLegacyDatabase() async {
    final input = html.FileUploadInputElement()
      ..accept = '.db,.sqlite,.sqlite3,.json,.csv'
      ..click();
    final completer = Completer<PickedFile?>();
    input.onChange.listen((_) {
      final files = input.files;
      final file = (files != null && files.isNotEmpty) ? files[0] : null;
      if (file == null) {
        if (!completer.isCompleted) completer.complete(null);
        return;
      }
      final reader = html.FileReader();
      reader.onLoad.listen((_) {
        final data = reader.result;
        if (data is ByteBuffer) {
          completer.complete(
            PickedFile(name: file.name, bytes: data.asUint8List()),
          );
        } else if (data is List<int>) {
          completer.complete(
            PickedFile(name: file.name, bytes: Uint8List.fromList(data)),
          );
        } else {
          completer.complete(null);
        }
      });
      reader.onError.listen((_) {
        if (!completer.isCompleted) completer.complete(null);
      });
      reader.readAsArrayBuffer(file);
    });
    return completer.future;
  }
}
