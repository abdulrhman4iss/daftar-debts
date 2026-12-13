import 'package:flutter/services.dart';

/// عقد قناة المنبّه الدقيق مع أندرويد (`daftar/backup_alarm`).
///
/// الهدف أن يكتب النظام نفسه ملف النسخة الساعة 22:30 حتى لو كان
/// التطبيق مغلقًا تمامًا، بدل الاعتماد وحده على WorkManager الذي
/// قد تؤجله أنظمة توفير الطاقة في سامسونج وغيرها.
///
/// طرق القناة:
/// - `scheduleExactBackup(epochMillis)` لجدولة النسخة اليومية.
/// - `scheduleTestBackup(minutesFromNow)` لاختبار سريع بعد دقيقتين.
/// - `canScheduleExactAlarms()` لحالة إذن المنبهات الدقيقة.
/// - `requestExactAlarmPermission()` لفتح إعداد منح الإذن.
/// - `requestIgnoreBatteryOptimizations()` لطلب استثناء البطارية.
/// - `isIgnoringBatteryOptimizations()` لحالة استثناء البطارية.
///
/// على الويب أو أي منصة بلا تنفيذ أصلي ترجع الدوال false بهدوء.
class BackupAlarmService {
  static const _channel = MethodChannel('daftar/backup_alarm');

  static const backupHour = 22;
  static const backupMinute = 30;
  static const reminderHour = 22;
  static const reminderMinute = 0;

  /// موعد النسخة اليومية القادمة 22:30.
  static DateTime nextBackupTime([DateTime? from]) {
    final now = from ?? DateTime.now();
    var next = DateTime(
      now.year,
      now.month,
      now.day,
      backupHour,
      backupMinute,
    );
    if (!next.isAfter(now)) {
      next = next.add(const Duration(days: 1));
    }
    return next;
  }

  /// موعد تنبيه 22:00 القادم، قبل النسخة بنصف ساعة.
  static DateTime nextReminderTime([DateTime? from]) {
    final now = from ?? DateTime.now();
    var next = DateTime(
      now.year,
      now.month,
      now.day,
      reminderHour,
      reminderMinute,
    );
    if (!next.isAfter(now)) {
      next = next.add(const Duration(days: 1));
    }
    return next;
  }

  static Future<bool> scheduleExactBackup(DateTime when) async {
    try {
      return await _channel.invokeMethod<bool>(
            'scheduleExactBackup',
            {'epochMillis': when.millisecondsSinceEpoch},
          ) ??
          false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// يجدول نسخة النسخة اليومية القادمة 22:30 بالمنبّه الدقيق.
  static Future<bool> scheduleNextDailyBackup() =>
      scheduleExactBackup(nextBackupTime());

  /// اختبار للمستخدم: نسخة حقيقية بعد عدد الدقائق المطلوب،
  /// حتى يغلق التطبيق ويتأكد أن الملف ظهر وحده في DB/ديون.
  static Future<bool> scheduleTestBackup(int minutesFromNow) async {
    try {
      return await _channel.invokeMethod<bool>(
            'scheduleTestBackup',
            {'minutesFromNow': minutesFromNow},
          ) ??
          false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  static Future<bool> canScheduleExactAlarms() =>
      _invokeBool('canScheduleExactAlarms');

  static Future<bool> requestExactAlarmPermission() =>
      _invokeBool('requestExactAlarmPermission');

  static Future<bool> requestIgnoreBatteryOptimizations() =>
      _invokeBool('requestIgnoreBatteryOptimizations');

  static Future<bool> isIgnoringBatteryOptimizations() =>
      _invokeBool('isIgnoringBatteryOptimizations');

  static Future<bool> _invokeBool(String method) async {
    try {
      return await _channel.invokeMethod<bool>(method) ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }
}
