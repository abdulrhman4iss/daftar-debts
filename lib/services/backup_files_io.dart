import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';

class LocalBackupInfo {
  LocalBackupInfo(this.path, this.name, this.modified);
  final String path;
  final String name;
  final DateTime modified;
}

/// المجلد الأساسي المطلوب داخل الجهاز: DB/ديون
/// ثم مجلد فرعي بتاريخ اليوم، واسم ملف مؤرخ باليوم والوقت.
const _publicRoot = '/storage/emulated/0/DB/ديون';

Future<Directory?> _rootDir({bool requestPermission = false}) async {
  if (Platform.isAndroid) {
    try {
      if (requestPermission) {
        // إذن الوصول لكل الملفات حتى يظهر المجلد في مدير الملفات.
        await Permission.manageExternalStorage.request();
      }
      final dir = Directory(_publicRoot);
      await dir.create(recursive: true);
      // اختبار كتابة فعلي قبل الاعتماد عليه.
      final probe = File('${dir.path}/.probe');
      await probe.writeAsString('ok', flush: true);
      await probe.delete();
      return dir;
    } catch (_) {
      // بدون الإذن: مجلد التطبيق الخارجي بنفس المسار DB/ديون.
      try {
        final ext = await getExternalStorageDirectory();
        if (ext != null) {
          final dir = Directory('${ext.path}/DB/ديون');
          await dir.create(recursive: true);
          return dir;
        }
      } catch (_) {}
    }
  }
  try {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory('${docs.path}/DB/ديون');
    await dir.create(recursive: true);
    return dir;
  } catch (_) {
    return null;
  }
}

Future<String?> saveLocalBackupFile(
    String contents, String fileName, String dateFolder,
    {bool requestPermission = false}) async {
  final root = await _rootDir(requestPermission: requestPermission);
  if (root == null) return null;
  try {
    final dayDir = Directory('${root.path}/$dateFolder');
    await dayDir.create(recursive: true);
    final file = File('${dayDir.path}/$fileName');
    await file.writeAsString(contents, flush: true);
    return file.path;
  } catch (_) {
    return null;
  }
}

Future<List<LocalBackupInfo>> listLocalBackupFiles() async {
  final root = await _rootDir();
  if (root == null || !await root.exists()) return [];
  final out = <LocalBackupInfo>[];
  try {
    await for (final e in root.list(recursive: true)) {
      if (e is File && e.path.endsWith('.json')) {
        final stat = await e.stat();
        out.add(LocalBackupInfo(
            e.path, e.uri.pathSegments.last, stat.modified));
      }
    }
  } catch (_) {}
  out.sort((a, b) => b.modified.compareTo(a.modified));
  return out;
}

Future<String?> readLocalBackupFile(String path) async {
  try {
    return await File(path).readAsString();
  } catch (_) {
    return null;
  }
}

Future<String> localBackupDirLabel() async {
  final root = await _rootDir();
  return root?.path ?? 'DB/ديون';
}
