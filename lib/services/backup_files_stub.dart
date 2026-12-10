/// نسخة الويب: لا ملفات محلية، التصدير بالمشاركة فقط.
class LocalBackupInfo {
  LocalBackupInfo(this.path, this.name, this.modified);
  final String path;
  final String name;
  final DateTime modified;
}

Future<String?> saveLocalBackupFile(
        String contents, String fileName, String dateFolder,
        {bool requestPermission = false}) async =>
    null;

Future<List<LocalBackupInfo>> listLocalBackupFiles() async => [];

Future<String?> readLocalBackupFile(String path) async => null;

Future<String> localBackupDirLabel() async =>
    'على الويب: صدّر النسخة وشاركها يدويًا';
