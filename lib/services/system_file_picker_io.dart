import 'dart:typed_data';

import 'package:flutter/services.dart';

/// ملف مختار من منتقي نظام أندرويد الأصلي.
class PickedFile {
  const PickedFile({required this.name, required this.bytes});
  final String name;
  final Uint8List bytes;
}

/// منتقي ملفات نظام أصلي بلا حزمة file_picker (التي كانت تتعارض
/// في البناء عبر flutter_plugin_android_lifecycle وcompileSdk):
/// قناة MethodChannel `daftar/file_picker` تفتح ACTION_OPEN_DOCUMENT
/// في MainActivity وتعيد اسم الملف وبايتاته.
class SystemFilePicker {
  static const _channel = MethodChannel('daftar/file_picker');

  static Future<PickedFile?> pickLegacyDatabase() async {
    try {
      final result = await _channel.invokeMethod<Map<Object?, Object?>>(
        'pickFile',
      );
      if (result == null) return null;
      final name = result['name']?.toString() ?? 'database.db';
      final bytes = result['bytes'];
      if (bytes is Uint8List && bytes.isNotEmpty) {
        return PickedFile(name: name, bytes: bytes);
      }
      if (bytes is List<int> && bytes.isNotEmpty) {
        return PickedFile(name: name, bytes: Uint8List.fromList(bytes));
      }
      return null;
    } catch (_) {
      return null;
    }
  }
}
