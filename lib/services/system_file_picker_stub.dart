import 'dart:typed_data';

/// لا منتقي ملفات على هذه المنصة.
class PickedFile {
  const PickedFile({required this.name, required this.bytes});
  final String name;
  final Uint8List bytes;
}

class SystemFilePicker {
  static Future<PickedFile?> pickLegacyDatabase() async => null;

  static Future<PickedFile?> pickBackupFile() async => null;

  static Future<bool> openBackupFolder() async => false;
}
