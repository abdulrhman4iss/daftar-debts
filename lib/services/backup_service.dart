import 'dart:convert';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/customer.dart';
import 'backup_files.dart';
import 'drive_service.dart';
import 'notification_service.dart';

class BackupResult {
  BackupResult({this.localPath, this.driveUploaded = false, this.fileName = ''});
  final String? localPath;
  final bool driveUploaded;
  final String fileName;
  bool get ok => localPath != null || driveUploaded;
}

/// النسخ الاحتياطي المؤرخ:
/// محليًا في DB/ديون/<تاريخ اليوم>/ديون_<اليوم>_<التاريخ>_<الوقت>.json
/// وعلى Google Drive صاحب المحل داخل مجلد «ديون» بنفس التقسيم والاسم.
class BackupService {
  static const _lastBackupKey = 'last_backup_at';

  /// ملف مرتب منظم (JSON منسق بمسافات) لا نص مبعثر:
  /// بيانات وصفية واضحة ثم الزبائن وديونهم مرتبة.
  static String encode(List<Customer> customers) {
    final now = DateTime.now();
    final data = {
      'app': 'daftar-debts',
      'appName': 'دفتر الديون',
      'formatVersion': 1,
      'backupDate': now.toIso8601String(),
      'backupDay': DateFormat('EEEE', 'ar').format(now),
      'customersCount': customers.length,
      'totalRemainingDebt':
          customers.fold<double>(0, (sum, c) => sum + c.balance),
      'customers': customers.map((c) => c.toJson()).toList(),
    };
    return const JsonEncoder.withIndent('  ').convert(data);
  }

  static String dateFolderFor(DateTime t) =>
      DateFormat('yyyy-MM-dd').format(t);

  static String fileNameFor(DateTime t) {
    final day = DateFormat('EEEE', 'ar').format(t);
    final stamp = DateFormat('yyyy-MM-dd_HH-mm-ss').format(t);
    return 'ديون_${day}_$stamp.json';
  }

  /// حفظ نسخة مؤرخة الآن: محليًا دائمًا، وDrive إن كان مربوطًا
  /// (أو تفاعليًا عند ضغط صاحب المحل زر الحفظ بنفسه).
  static Future<BackupResult> saveDatedBackup(List<Customer> customers,
      {bool interactiveDrive = false,
      bool requestPermission = false,
      bool manual = false,
      bool notify = true}) async {
    final now = DateTime.now();
    final fileName = fileNameFor(now);
    final folder = dateFolderFor(now);
    if (notify) {
      await NotificationService.init(requestPermission: manual);
      await NotificationService.backupStarting(manual: manual);
    }
    try {
      final contents = encode(customers);
      final localPath = await saveLocalBackupFile(contents, fileName, folder,
          requestPermission: requestPermission);
      final uploaded = await DriveService.uploadBackup(
          contents, fileName, folder,
          interactive: interactiveDrive);
      final result = BackupResult(
          localPath: localPath, driveUploaded: uploaded, fileName: fileName);
      if (result.ok) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_lastBackupKey, now.toIso8601String());
        if (notify) {
          await NotificationService.backupSucceeded(fileName,
              localPath: localPath, driveUploaded: uploaded);
        }
      } else if (notify) {
        await NotificationService.backupFailed();
      }
      return result;
    } catch (_) {
      if (notify) await NotificationService.backupFailed();
      return BackupResult(fileName: fileName);
    }
  }

  static Future<DateTime?> lastBackupAt() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_lastBackupKey);
    return raw == null ? null : DateTime.tryParse(raw);
  }

  static Future<List<LocalBackupInfo>> localBackups() =>
      listLocalBackupFiles();

  static Future<String> localDirLabel() => localBackupDirLabel();

  static Future<List<Customer>?> restoreLatestLocal() async {
    final files = await listLocalBackupFiles();
    if (files.isEmpty) return null;
    final raw = await readLocalBackupFile(files.first.path);
    return raw == null ? null : decode(raw);
  }

  static Future<List<Customer>?> restoreFromDrive(
      {bool interactive = true}) async {
    final raw =
        await DriveService.downloadLatestBackup(interactive: interactive);
    return raw == null ? null : decode(raw);
  }

  static Future<void> exportBackup(List<Customer> customers) async {
    await Share.share(encode(customers),
        subject: 'نسخة احتياطية — دفتر الديون');
  }

  static List<Customer>? decode(String raw) {
    try {
      final data = jsonDecode(raw) as Map<String, dynamic>;
      final list = data['customers'] as List;
      return list
          .map((e) => Customer.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (_) {
      return null;
    }
  }
}
