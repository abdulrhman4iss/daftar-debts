import 'package:workmanager/workmanager.dart';
import 'backup_service.dart';
import 'store.dart';

/// مهمة الخلفية اليومية: تُنفذ حتى لو التطبيق مغلق (أندرويد).
@pragma('vm:entry-point')
void daftarBackupCallback() {
  Workmanager().executeTask((task, inputData) async {
    try {
      final customers = await Store.load();
      await BackupService.saveDatedBackup(customers);
    } catch (_) {
      // لا نفشل المهمة حتى لا تتكرر بلا فائدة؛ التعويض عند فتح التطبيق.
    }
    return true;
  });
}

/// جدولة يومية 1:00 ليلًا + تعويض فوري إن فاتت نسخة اليوم.
Future<void> initBackupScheduler() async {
  try {
    await Workmanager().initialize(daftarBackupCallback);
    final now = DateTime.now();
    var next = DateTime(now.year, now.month, now.day, 1);
    if (!next.isAfter(now)) next = next.add(const Duration(days: 1));
    await Workmanager().registerPeriodicTask(
      'daftar-daily-backup',
      'daftarDailyBackup',
      frequency: const Duration(hours: 24),
      initialDelay: next.difference(now),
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
