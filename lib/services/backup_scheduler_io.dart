import 'package:workmanager/workmanager.dart';

import 'backup_service.dart';
import 'cloud_notification_service.dart';
import 'notification_service.dart';
import 'store.dart';

/// مهمة الخلفية اليومية: تُنفذ حتى لو التطبيق مغلق (أندرويد).
/// مهمتان مجدولتان عبر WorkManager — بلا مكتبة إشعارات محلية:
/// - `daftarDailyBackup`: نسخة 1:00 ليلًا (مع إشعاري البدء والنتيجة).
/// - `daftarBackupReminder`: تنبيه 12:30 ليلًا قبل النسخ بنصف ساعة.
@pragma('vm:entry-point')
void daftarBackupCallback() {
  Workmanager().executeTask((task, inputData) async {
    try {
      if (task == 'daftarBackupReminder') {
        await NotificationService.showDailyReminder();
      } else {
        final customers = await Store.load();
        await BackupService.saveDatedBackup(customers);
      }
      await CloudNotificationService.flushPending();
    } catch (_) {
      // لا نفشل المهمة حتى لا تتكرر بلا فائدة؛ التعويض عند فتح التطبيق.
    }
    return true;
  });
}

/// جدولة يومية 1:00 ليلًا + تنبيه 12:30 + تعويض فوري إن فاتت نسخة اليوم.
Future<void> initBackupScheduler() async {
  try {
    await Workmanager().initialize(daftarBackupCallback);
    final now = DateTime.now();
    var nextBackup = DateTime(now.year, now.month, now.day, 1);
    if (!nextBackup.isAfter(now)) {
      nextBackup = nextBackup.add(const Duration(days: 1));
    }
    await Workmanager().registerPeriodicTask(
      'daftar-daily-backup',
      'daftarDailyBackup',
      frequency: const Duration(hours: 24),
      initialDelay: nextBackup.difference(now),
      existingWorkPolicy: ExistingWorkPolicy.update,
      constraints: Constraints(networkType: NetworkType.notRequired),
    );
    var nextReminder = DateTime(now.year, now.month, now.day, 0, 30);
    if (!nextReminder.isAfter(now)) {
      nextReminder = nextReminder.add(const Duration(days: 1));
    }
    await Workmanager().registerPeriodicTask(
      'daftar-backup-reminder',
      'daftarBackupReminder',
      frequency: const Duration(hours: 24),
      initialDelay: nextReminder.difference(now),
      existingWorkPolicy: ExistingWorkPolicy.update,
      constraints: Constraints(networkType: NetworkType.notRequired),
    );
  } catch (_) {}
  // تعويض: إن مرّت 1:00 اليوم ولم تُحفظ نسخة، احفظ الآن عند الفتح.
  try {
    final now = DateTime.now();
    final todayOneAm = DateTime(now.year, now.month, now.day, 1);
    if (now.isAfter(todayOneAm)) {
      final last = await BackupService.lastBackupAt();
      if (last == null || last.isBefore(todayOneAm)) {
        final customers = await Store.load();
        if (customers.isNotEmpty) {
          await BackupService.saveDatedBackup(customers);
        }
      }
    }
  } catch (_) {}
}
