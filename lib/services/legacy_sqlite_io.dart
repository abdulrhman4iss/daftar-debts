import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

/// يقرأ كل جداول ملف SQLite أرسله صاحب النشاط التجاري من تطبيقه القديم،
/// دون تعديل الملف الأصلي: يُكتب نسخة مؤقتة وتُفتح للقراءة فقط.
Future<Map<String, List<Map<String, Object?>>>> readSqliteTables(
    List<int> bytes) async {
  final dir = await getTemporaryDirectory();
  final file = File(
      '${dir.path}/legacy_import_${DateTime.now().millisecondsSinceEpoch}.db');
  await file.writeAsBytes(bytes, flush: true);
  Database? db;
  try {
    db = await openDatabase(file.path, readOnly: true);
    final tables = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type='table' "
        "AND name NOT LIKE 'sqlite_%' AND name NOT LIKE 'android_%'");
    final out = <String, List<Map<String, Object?>>>{};
    for (final t in tables) {
      final name = t['name']?.toString() ?? '';
      if (name.isEmpty) continue;
      final safe = name.replaceAll('"', '""');
      try {
        out[name] = await db.rawQuery('SELECT * FROM "$safe" LIMIT 20000');
      } catch (_) {
        // جدول غير قابل للقراءة يُتخطى ولا يوقف الاستيراد كله.
      }
    }
    return out;
  } finally {
    await db?.close();
    try {
      await file.delete();
    } catch (_) {}
  }
}
