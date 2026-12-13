import 'package:workmanager/workmanager.dart';

import 'backup_alarm_service.dart';
import 'cloud_notification_service.dart';
import 'notification_service.dart';

/// النسخ اليومي 22:30 — بالمنبّه الدقيق فقط:
/// 1. منبّه دقيق أصلي (`daftar/backup_alarm`) يكتب الملف مباشرة
///    حتى لو التطبيق مغلق، ويعيد جدولة اليوم التالي بنفسه.
/// 2. WorkManager لتنبيه 22:00 وإرسال صندوق الإشعارات الصادر فقط؛
///    لا يعمل نسخة احتياطية أبدًا.
/// لا نسخ عند فتح التطبيق أو عودته للواجهة — النسخة في وقتها
/// 22:30، أو بزر الاختبار، أو يدويًا بزر النسخ الفوري.
@pragma('vm:entry-point')
void daftarBackupCallback() {
  Workmanager().executeTask((task, inputData) async {
    try {
      if (task == 'daftarBackupReminder') {
        await NotificationService.showDailyReminder();
      }
      // أي مهمة قديمة (daftarDailyBackup) لا تعمل نسخة؛
      // تُلغى عند التهيئة أدناه.
      await CloudNotificationService.flushPending();
    } catch (_) {}
    return true;
  });
}

/// جدولة المنبّه الدقيق 22:30 وتنبيه 22:00 فقط — بلا أي نسخ فوري.
Future<void> initBackupScheduler() async {
  // الطبقة الصارمة: منبّه دقيق يكتب الملف أصليًا في وقته.
  await BackupAlarmService.scheduleNextDailyBackup();
  try {
    await Workmanager().initialize(daftarBackupCallback);
    // إلغاء مهمة النسخ الدورية القديمة من نسخ سابقة نهائيًا.
    await Workmanager().cancelByUniqueName('daftar-daily-backup');
    final now = DateTime.now();
    final nextReminder = BackupAlarmService.nextReminderTime(now);
    await Workmanager().registerPeriodicTask(
      'daftar-backup-reminder',
      'daftarBackupReminder',
      frequency: const Duration(hours: 24),
      initialDelay: nextReminder.difference(now),
      existingWorkPolicy: ExistingWorkPolicy.update,
      constraints: Constraints(networkType: NetworkType.notRequired),
    );
  } catch (_) {}
}
