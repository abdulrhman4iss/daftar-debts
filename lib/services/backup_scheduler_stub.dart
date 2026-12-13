import 'dart:async';

import 'backup_alarm_service.dart';
import 'backup_service.dart';
import 'store.dart';

Timer? _timer;

/// ويب: مؤقّت داخل الصفحة حتى 22:30 + تعويض عند الفتح.
/// قناة المنبّه الأصلية غير موجودة هنا وترجع false بهدوء.
Future<void> initBackupScheduler() async {
  await BackupAlarmService.scheduleNextDailyBackup();
  await maybeCatchUpBackup();
  _armTimer();
}

/// هل النسخة مستحقة الآن؟ بعد 22:30 اليوم بلا نسخة بعدها،
/// أو آخر نسخة أقدم من 24 ساعة في أي وقت.
Future<void> maybeCatchUpBackup() async {
  try {
    final now = DateTime.now();
    final todayBackup = DateTime(
      now.year,
      now.month,
      now.day,
      BackupAlarmService.backupHour,
      BackupAlarmService.backupMinute,
    );
    final last = await BackupService.lastBackupAt();
    final dueToday = now.isAfter(todayBackup) &&
        (last == null || last.isBefore(todayBackup));
    final overdue =
        last == null || now.difference(last) > const Duration(hours: 24);
    if (dueToday || overdue) await _runBackup();
  } catch (_) {}
}

void _armTimer() {
  _timer?.cancel();
  final now = DateTime.now();
  final next = BackupAlarmService.nextBackupTime(now);
  _timer = Timer(next.difference(now), () async {
    await _runBackup();
    _armTimer();
  });
}

Future<void> _runBackup() async {
  try {
    final customers = await Store.load();
    await BackupService.saveDatedBackup(customers);
  } catch (_) {}
}
