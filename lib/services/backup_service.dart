import 'dart:convert';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../app/theme.dart';
import '../models/customer.dart';
import 'store.dart';
import 'backup_files.dart';
import 'notification_service.dart';

class BackupResult {
  BackupResult({this.localPath, this.fileName = ''});
  final String? localPath;
  final String fileName;

  bool get ok => localPath != null;
}

/// محتوى نسخة احتياطية كامل: العملاء وديونهم، قوالب التكرار،
/// والإعدادات المحفوظة، حتى يرجع التطبيق كما كان بالضبط.
class BackupSnapshot {
  const BackupSnapshot({
    required this.customers,
    this.recurringRaw,
    this.settings = const {},
  });
  final List<Customer> customers;

  /// JSON قوالب التكرار كما هو محفوظ، أو null في النسخ القديمة.
  final String? recurringRaw;
  final Map<String, Object?> settings;
}

/// نتيجة استرجاع ملف بعينه، مع مسار نسخة الأمان قبل الاستبدال.
class RestoreResult {
  const RestoreResult({
    required this.ok,
    this.customers,
    this.safetyPath,
    this.reason,
  });
  final bool ok;
  final List<Customer>? customers;
  final String? safetyPath;
  final String? reason;
}

/// النسخ الاحتياطي المؤرخ — محلي فقط:
/// في DB/ديون/<تاريخ اليوم>/ديون_<اليوم>_<التاريخ>_<الوقت>.json
/// داخل الجهاز. صاحب النشاط التجاري يرفع الملف بنفسه من مدير الملفات
/// إلى Drive أو أي مكان، ويسترجعه لاحقًا من داخل التطبيق.
class BackupService {
  static const _lastBackupKey = 'last_backup_at';

  /// ملف مرتب منظم (JSON منسق بمسافات) لا نص مبعثر:
  /// بيانات وصفية واضحة ثم العملاء وديونهم مرتبة.
  static const _settingKeys = [
    'theme_mode',
    'sms_auto_enabled',
    'backup_notifications_enabled',
  ];

  /// نسخة كاملة بالحالة الحالية: عملاء + تكرار + إعدادات محفوظة.
  static Future<String> encodeFull(List<Customer> customers) async {
    final prefs = await SharedPreferences.getInstance();
    final settings = <String, Object?>{};
    for (final key in _settingKeys) {
      final v = prefs.get(key);
      if (v != null) settings[key] = v;
    }
    return encode(customers,
        recurringRaw: prefs.getString('daftar_recurring_v1'),
        settings: settings);
  }

  static String encode(List<Customer> customers,
      {String? recurringRaw, Map<String, Object?> settings = const {}}) {
    final now = DateTime.now();
    final data = {
      'app': 'daftar-debts',
      'appName': 'دفتر الديون',
      'formatVersion': 2,
      'backupDate': now.toIso8601String(),
      'backupDay': DateFormat('EEEE', 'ar').format(now),
      'customersCount': customers.length,
      'totalRemainingDebt':
          customers.fold<double>(0, (sum, c) => sum + c.balance),
      'customers': customers.map((c) => c.toJson()).toList(),
      if (recurringRaw != null) 'recurring': jsonDecode(recurringRaw),
      if (settings.isNotEmpty) 'settings': settings,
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

  /// حفظ نسخة مؤرخة الآن داخل الجهاز فقط (DB/ديون).
  static Future<BackupResult> saveDatedBackup(List<Customer> customers,
      {bool requestPermission = false,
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
      final contents = await encodeFull(customers);
      final localPath = await saveLocalBackupFile(contents, fileName, folder,
          requestPermission: requestPermission);
      final result = BackupResult(localPath: localPath, fileName: fileName);
      if (result.ok) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_lastBackupKey, now.toIso8601String());
      }
      if (notify) {
        if (result.ok) {
          await NotificationService.backupSucceeded(fileName,
              localPath: localPath);
        } else {
          await NotificationService.backupFailed();
        }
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

  /// استرجاع ملف محلي محدد من DB/ديون بالضغط عليه.
  static Future<RestoreResult> restoreLocalFile(
      LocalBackupInfo file, List<Customer> current) async {
    final raw = await readLocalBackupFile(file.path);
    if (raw == null) {
      await NotificationService.restoreFailed(file.name,
          reason: 'تعذر قراءة الملف من الجهاز.');
      return const RestoreResult(
          ok: false, reason: 'تعذر قراءة الملف من الجهاز.');
    }
    return restoreFromRaw(raw, file.name, current);
  }

  /// استرجاع ملف نسخة اختاره صاحب النشاط التجاري من منتقي الملفات
  /// (من DB/ديون أو أي مكان آخر): يُقرأ كنص ثم يمر بنفس طريق
  /// الاسترجاع — تأكيد في الواجهة، نسخة أمان، ثم استبدال كامل.
  static Future<RestoreResult> restorePickedBackup(
      String fileName, String raw, List<Customer> current) {
    return restoreFromRaw(raw, fileName, current);
  }

  /// قلب الاسترجاع: نسخة أمان من الحالة الحالية أولًا، ثم استبدال
  /// محتوى التطبيق كاملًا بمحتوى الملف بالضبط، مع إشعار نجاح/فشل.
  /// إن كان الملف تالفًا لا يتغير أي شيء.
  static Future<RestoreResult> restoreFromRaw(
      String raw, String fileName, List<Customer> current) async {
    final snapshot = decodeSnapshot(raw);
    if (snapshot == null) {
      const reason = 'الملف تالف أو ليس نسخة احتياطية صالحة.';
      await NotificationService.restoreFailed(fileName, reason: reason);
      return const RestoreResult(ok: false, reason: reason);
    }
    // نسخة أمان قبل الاستبدال حتى يقدر يرجع إن اختار ملفًا غلط.
    String? safetyPath;
    try {
      final safety = await saveDatedBackup(current, notify: false);
      safetyPath = safety.localPath;
    } catch (_) {}
    try {
      await Store.save(snapshot.customers);
      final prefs = await SharedPreferences.getInstance();
      if (snapshot.recurringRaw != null) {
        await prefs.setString('daftar_recurring_v1', snapshot.recurringRaw!);
      }
      for (final e in snapshot.settings.entries) {
        if (!_settingKeys.contains(e.key)) continue;
        final v = e.value;
        if (v is bool) await prefs.setBool(e.key, v);
        if (v is String) await prefs.setString(e.key, v);
      }
      await loadThemeMode();
      await NotificationService.restoreSucceeded(fileName,
          customersCount: snapshot.customers.length,
          safetyPath: safetyPath);
      return RestoreResult(
          ok: true, customers: snapshot.customers, safetyPath: safetyPath);
    } catch (_) {
      const reason = 'حدث خطأ أثناء تطبيق النسخة على التطبيق.';
      await NotificationService.restoreFailed(fileName, reason: reason);
      return RestoreResult(ok: false, reason: reason, safetyPath: safetyPath);
    }
  }

  static Future<void> exportBackup(List<Customer> customers) async {
    await Share.share(await encodeFull(customers),
        subject: 'نسخة احتياطية — دفتر الديون');
  }

  static List<Customer>? decode(String raw) =>
      decodeSnapshot(raw)?.customers;

  /// فك نسخة كاملة، ويقبل النسخ القديمة (عملاء فقط) كما هي.
  static BackupSnapshot? decodeSnapshot(String raw) {
    try {
      final data = jsonDecode(raw) as Map<String, dynamic>;
      final list = data['customers'] as List;
      final customers = list
          .map((e) => Customer.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      final recurring = data['recurring'];
      final settingsRaw = data['settings'];
      return BackupSnapshot(
        customers: customers,
        recurringRaw: recurring == null ? null : jsonEncode(recurring),
        settings: settingsRaw is Map
            ? Map<String, Object?>.from(settingsRaw)
            : const {},
      );
    } catch (_) {
      return null;
    }
  }
}
