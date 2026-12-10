/// نسخة الويب: قراءة SQLite غير متاحة، JSON وCSV يعملان.
Future<Map<String, List<Map<String, Object?>>>> readSqliteTables(
    List<int> bytes) async {
  throw UnsupportedError(
      'قراءة ملفات SQLite متاحة في تطبيق أندرويد فقط. جرّب ملف JSON أو CSV.');
}
