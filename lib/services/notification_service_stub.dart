/// نسخة الويب: لا إشعارات نظام، الواجهة داخل الصفحة تكفي.
/// (طبقة سحابية + قناة أصلية فقط على أندرويد؛ بلا مكتبة محلية.)
class NotificationService {
  static void Function()? onBackupNotificationTap;
  static bool consumePendingBackupRoute() => false;
  static Future<void> init({bool requestPermission = false}) async {}
  static Future<bool> isEnabled() async => false;
  static Future<void> setEnabled(bool value) async {}
  static Future<void> scheduleDailyBackupReminder() async {}
  static Future<void> showDailyReminder() async {}
  static Future<void> backupStarting({bool manual = false}) async {}
  static Future<void> backupSucceeded(String fileName,
      {String? localPath}) async {}
  static Future<void> backupFailed() async {}
  static Future<void> restoreSucceeded(String fileName,
      {required int customersCount, String? safetyPath}) async {}
  static Future<void> restoreFailed(String fileName, {String? reason}) async {}
  static Future<void> importSucceeded(String fileName,
      {required int addedCustomers,
      required int addedEntries,
      required int skippedDuplicates,
      String? safetyPath}) async {}
  static Future<void> importFailed(String fileName,
      {String? reason}) async {}
  static Future<List<Map<String, Object?>>> inbox() async => [];
}
