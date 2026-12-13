import 'package:workmanager/workmanager.dart';

import 'backup_alarm_service.dart';
import 'backup_service.dart';
import 'cloud_notification_service.dart';
import 'notification_service.dart';
import 'store.dart';

/// طبقات النسخ اليومي 22:30 — الملف نفسه هو الأهم:
/// 1. منبّه دقيق أصلي (`daftar/backup_alarm`) يكتب الملف مباشرة
///    حتى لو التطبيق مغلق، ويعيد جدولة اليوم التالي بنفسه.
/// 2. WorkManager كل 6 ساعات كشبكة أمان وتعويض إن منع النظام
///    المنبّه أو أجّل المهمة.
/// 3. تعويض عند فتح التطبيق وعودته للواجهة.
/// 4. تنبيه 22:00 قبل النسخة بنصف ساعة، وهو ثانوي فقط.
@pragma('vm:entry-point')
void daftarBackupCallback() {
  Workmanager().executeTask((task, inputData) async {
    try {
      if (task == 'daftarBackupReminder') {
        await NotificationService.showDailyReminder();
      } else {
        await maybeCatchUpBackup();
      }
      await CloudNotificationService.flushPending();
    } catch (_) {
      // لا نفشل المهمة حتى لا تتكرر بلا فائدة؛ المنبّه الدقيق
      // والتعويض عند فتح التطبيق طبقتان إضافيتان.
    }
    return true;
  });
}

/// هل النسخة مستحقة الآن؟
/// - إن مرّت 22:30 اليوم ولم تُحفظ نسخة بعدها.
/// - أو إن آخر نسخة أقدم من 24 ساعة، في أي وقت من اليوم.
/// تُحفظ النسخة دائمًا حتى لو لا زبائن بعد، ليكون لكل يوم ملف مؤرخ.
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
    if (dueToday || overdue) {
      final customers = await Store.load();
      await BackupService.saveDatedBackup(customers);
    }
  } catch (_) {}
}

/// جدولة المنبّه الدقيق 22:30 + WorkManager كل 6 ساعات +
/// تنبيه 22:00 + تعويض فوري إن فاتت نسخة مستحقة.
Future<void> initBackupScheduler() async {
  // الطبقة الصارمة أولًا: منبّه دقيق يكتب الملف أصليًا.
  await BackupAlarmService.scheduleNextDailyBackup();
  try {
    await Workmanager().initialize(daftarBackupCallback);
    final now = DateTime.now();
    final nextBackup = BackupAlarmService.nextBackupTime(now);
    await Workmanager().registerPeriodicTask(
      'daftar-daily-backup',
      'daftarDailyBackup',
      // كل 6 ساعات بدل 24: فرص تعويض إن أجّل النظام أي طبقة.
      frequency: const Duration(hours: 6),
      initialDelay: nextBackup.difference(now),
      existingWorkPolicy: ExistingWorkPolicy.update,
      constraints: Constraints(networkType: NetworkType.notRequired),
    );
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
  // تعويض: إن فاتت 22:30 أو مرّ أكثر من 24 ساعة، احفظ الآن.
  await maybeCatchUpBackup();
}
