import 'dart:convert';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../app/theme.dart';
import '../models/customer.dart';
import 'store.dart';
import 'backup_files.dart';
import 'drive_service.dart';
import 'notification_service.dart';

class BackupResult {
  BackupResult({
    this.localPath,
    this.driveUploaded = false,
    this.fileName = '',
    this.driveReason,
    this.driveAction,
    this.driveEmail,
    this.driveFolderUrl,
  });
  final String? localPath;
  final bool driveUploaded;
  final String fileName;

  /// عند فشل Drive: السبب والإرشاد، حتى تعرضهما الواجهة والإشعار
  /// ولا يظن صاحب المحل أن النسخة وصلت إلى حسابه وهي لم تصل.
  final String? driveReason;
  final String? driveAction;
  final String? driveEmail;
  final String? driveFolderUrl;

  bool get ok => localPath != null || driveUploaded;
  bool get driveFailed => !driveUploaded;
}

/// آخر حالة لرفع Drive، محفوظة لعرض تحذير واضح داخل التطبيق
/// حتى لو فات صاحب المحل إشعار النظام أو كان التطبيق مغلقًا.
class DriveBackupStatus {
  const DriveBackupStatus({
    required this.at,
    required this.uploaded,
    this.reason,
    this.action,
    this.email,
    this.folderUrl,
  });
  final DateTime at;
  final bool uploaded;
  final String? reason;
  final String? action;
  final String? email;
  final String? folderUrl;
}


/// محتوى نسخة احتياطية كامل: الزبائن وديونهم، قوالب التكرار،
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

/// النسخ الاحتياطي المؤرخ:
/// محليًا في DB/ديون/<تاريخ اليوم>/ديون_<اليوم>_<التاريخ>_<الوقت>.json
/// وعلى Google Drive صاحب المحل داخل مجلد «ديون» بنفس التقسيم والاسم.
class BackupService {
  static const _lastBackupKey = 'last_backup_at';
  static const _driveStatusAtKey = 'last_drive_backup_at';
  static const _driveStatusOkKey = 'last_drive_backup_ok';
  static const _driveStatusReasonKey = 'last_drive_backup_reason';
  static const _driveStatusActionKey = 'last_drive_backup_action';
  static const _driveStatusEmailKey = 'last_drive_backup_email';
  static const _driveStatusFolderUrlKey = 'last_drive_backup_folder_url';

  /// ملف مرتب منظم (JSON منسق بمسافات) لا نص مبعثر:
  /// بيانات وصفية واضحة ثم الزبائن وديونهم مرتبة.
  static const _settingKeys = [
    'theme_mode',
    'sms_auto_enabled',
    'backup_notifications_enabled',
  ];

  /// نسخة كاملة بالحالة الحالية: زبائن + تكرار + إعدادات محفوظة.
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
      final contents = await encodeFull(customers);
      final localPath = await saveLocalBackupFile(contents, fileName, folder,
          requestPermission: requestPermission);
      final driveResult = await DriveService.uploadBackup(
          contents, fileName, folder,
          interactive: interactiveDrive);
      final result = BackupResult(
        localPath: localPath,
        driveUploaded: driveResult.ok,
        fileName: fileName,
        driveReason: driveResult.reason,
        driveAction: driveResult.action,
        driveEmail: driveResult.email,
        driveFolderUrl: driveResult.folderUrl,
      );
      await _rememberDriveStatus(now, driveResult);
      if (result.ok) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_lastBackupKey, now.toIso8601String());
      }
      if (notify) {
        if (!driveResult.ok) {
          // أهم قاعدة: نجاح الحفظ المحلي لا يخفي فشل Drive.
          await NotificationService.driveBackupFailed(
            fileName: fileName,
            localPath: localPath,
            reason: driveResult.reason,
            action: driveResult.action,
          );
        } else if (result.ok) {
          await NotificationService.backupSucceeded(fileName,
              localPath: localPath, driveUploaded: true);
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

  static Future<void> _rememberDriveStatus(
      DateTime at, DriveOperationResult result) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_driveStatusAtKey, at.toIso8601String());
    await prefs.setBool(_driveStatusOkKey, result.ok);
    Future<void> put(String key, String? value) async {
      if (value == null || value.isEmpty) {
        await prefs.remove(key);
      } else {
        await prefs.setString(key, value);
      }
    }

    await put(_driveStatusReasonKey, result.reason);
    await put(_driveStatusActionKey, result.action);
    await put(_driveStatusEmailKey, result.email);
    await put(_driveStatusFolderUrlKey, result.folderUrl);
  }

  static Future<DriveBackupStatus?> lastDriveStatus() async {
    final prefs = await SharedPreferences.getInstance();
    final at = DateTime.tryParse(prefs.getString(_driveStatusAtKey) ?? '');
    if (at == null) return null;
    return DriveBackupStatus(
      at: at,
      uploaded: prefs.getBool(_driveStatusOkKey) ?? false,
      reason: prefs.getString(_driveStatusReasonKey),
      action: prefs.getString(_driveStatusActionKey),
      email: prefs.getString(_driveStatusEmailKey),
      folderUrl: prefs.getString(_driveStatusFolderUrlKey),
    );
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

  /// قائمة نسخ Drive مرتبة من الأحدث، لاختيار ملف بعينه.
  static Future<({List<DriveBackupInfo> files, DriveOperationResult? error})>
      driveBackups({bool interactive = true}) =>
          DriveService.listBackups(interactive: interactive);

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

  /// استرجاع ملف محدد من Drive/ديون بالضغط عليه.
  static Future<RestoreResult> restoreDriveFile(
      DriveBackupInfo file, List<Customer> current) async {
    final got = await DriveService.downloadBackup(file.id);
    if (got.contents == null) {
      final reason = got.error?.reason ?? 'تعذر تنزيل الملف من Google Drive.';
      await NotificationService.restoreFailed(file.name, reason: reason);
      return RestoreResult(ok: false, reason: reason);
    }
    return restoreFromRaw(got.contents!, file.name, current);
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

  /// فك نسخة كاملة، ويقبل النسخ القديمة (زبائن فقط) كما هي.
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
