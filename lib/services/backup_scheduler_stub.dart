import 'dart:async';

import 'backup_alarm_service.dart';
import 'backup_service.dart';
import 'store.dart';

Timer? _timer;

/// ويب: مؤقّت داخل الصفحة حتى 22:30 فقط — لا نسخ عند فتح الصفحة.
/// قناة المنبّه الأصلية غير موجودة هنا وترجع false بهدوء.
Future<void> initBackupScheduler() async {
  await BackupAlarmService.scheduleNextDailyBackup();
  _armTimer();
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
