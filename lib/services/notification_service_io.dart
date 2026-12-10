import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

/// إشعارات النسخ الاحتياطي داخل التطبيق (flutter_local_notifications):
/// - تنبيه مجدول يوميًا 12:30 ليلًا: «راح يتم تنفيذ النسخة الاحتياطية»
/// - إشعار عند بدء النسخ (تلقائي أو يدوي)
/// - إشعار نجاح فيه اسم الملف المؤرخ ومساره، أو إشعار فشل
class NotificationService {
  static const _enabledKey = 'backup_notifications_enabled';
  static const _channelId = 'daftar_backup';
  static const _channelName = 'النسخ الاحتياطي';
  static const _reminderId = 1001;
  static const _startingId = 1002;
  static const _resultId = 1003;
  static const _driveFailureId = 1004;
  static const _restoreId = 1005;
  static const _importId = 1006;

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  static bool _initialized = false;

  static Future<bool> isEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_enabledKey) ?? true;
  }

  static Future<void> setEnabled(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_enabledKey, value);
    if (value) {
      await init(requestPermission: true);
      await scheduleDailyBackupReminder();
    } else {
      try {
        await _plugin.cancel(_reminderId);
      } catch (_) {}
    }
  }

  static Future<void> init({bool requestPermission = false}) async {
    if (_initialized) {
      if (requestPermission) await _requestPermission();
      return;
    }
    try {
      tz_data.initializeTimeZones();
      const settings = InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      );
      await _plugin.initialize(settings);
      _initialized = true;
      if (requestPermission) await _requestPermission();
    } catch (_) {
      // الإشعارات ميزة مساعدة؛ فشلها لا يعطّل النسخ نفسه.
    }
  }

  static Future<void> _requestPermission() async {
    try {
      await _plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
    } catch (_) {}
  }

  static NotificationDetails _details(String bigText) => NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          _channelName,
          channelDescription: 'إشعارات النسخ الاحتياطي اليومي واليدوي',
          importance: Importance.high,
          priority: Priority.high,
          styleInformation: BigTextStyleInformation(bigText),
        ),
        iOS: const DarwinNotificationDetails(),
      );

  static Future<void> _show(int id, String title, String body,
      {bool force = false}) async {
    // فشل Drive تنبيه مهم لا يمر بصمت حتى لو أوقف صاحب المحل
    // إشعارات النسخ العادية؛ يبقى خاضعًا لإذن إشعارات النظام.
    if (!force && !await isEnabled()) return;
    await init();
    if (!_initialized) return;
    try {
      await _plugin.show(id, title, body, _details(body));
    } catch (_) {}
  }

  /// تنبيه يومي قبل النسخ بنصف ساعة (12:30 ليلًا).
  /// الجدولة غير دقيقة عمدًا حتى لا نطلب إذن المنبهات الدقيقة.
  static Future<void> scheduleDailyBackupReminder() async {
    if (!await isEnabled()) return;
    await init();
    if (!_initialized) return;
    try {
      final now = DateTime.now();
      var next = DateTime(now.year, now.month, now.day, 0, 30);
      if (!next.isAfter(now)) next = next.add(const Duration(days: 1));
      // نحسب اللحظة بالتوقيت المحلي ثم نحوّلها؛ التكرار اليومي
      // بنفس وقت UTC يبقيها 12:30 محليًا (لا توقيت صيفي في اليمن).
      final scheduled = tz.TZDateTime.from(next, tz.UTC);
      await _plugin.cancel(_reminderId);
      await _plugin.zonedSchedule(
        _reminderId,
        '⏰ النسخ الاحتياطي اليومي',
        'راح يتم تنفيذ النسخة الاحتياطية الساعة 1:00 ليلًا '
            'في DB/ديون داخل جهازك'
            ' وتُرفع إلى Google Drive إن كان مربوطًا.',
        scheduled,
        _details('راح يتم تنفيذ النسخة الاحتياطية الساعة 1:00 ليلًا '
            'في DB/ديون داخل جهازك، وتُرفع إلى Google Drive/ديون '
            'إن كان حسابك مربوطًا.'),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    } catch (_) {}
  }

  static Future<void> backupStarting({bool manual = false}) => _show(
        _startingId,
        manual ? '💾 جارٍ عمل نسخة احتياطية الآن' : '💾 بدء النسخ الاحتياطي',
        manual
            ? 'راح يتم تنفيذ النسخة الاحتياطية الآن وحفظها ملفًا مرتبًا '
                'في DB/ديون بالتاريخ والوقت.'
            : 'راح يتم تنفيذ النسخة الاحتياطية اليومية الآن '
                'في DB/ديون بالتاريخ والوقت.',
      );

  static Future<void> backupSucceeded(String fileName,
      {String? localPath, bool driveUploaded = false}) {
    final where = [
      if (localPath != null) 'داخل الجهاز: $localPath',
      if (driveUploaded) 'ورُفعت إلى Google Drive/ديون ☁️',
    ].join('\n');
    return _show(
      _resultId,
      '✅ تمت النسخة الاحتياطية',
      'حُفظ الملف المرتب: $fileName\n$where',
    );
  }

  /// إشعار مستقل وواضح عند حفظ النسخة محليًا وفشل رفعها إلى Drive،
  /// أو عند فشل الرفع لأي سبب. لا يُستبدل بإشعار نجاح مضلل.
  static Future<void> driveBackupFailed({
    required String fileName,
    String? localPath,
    String? reason,
    String? action,
  }) {
    final lines = [
      'الملف: $fileName',
      if (localPath != null) 'حُفظ داخل الجهاز في: $localPath',
      if (localPath == null) 'لم تكتمل النسخة داخل الجهاز أيضًا.',
      'السبب: ${reason ?? 'تعذر رفع النسخة إلى Google Drive.'}',
      action ??
          'افتح صفحة جوجل درايف في التطبيق، اربط حساب صاحب المحل '
              'أو تحقق من الإنترنت، ثم اضغط «اعمل نسخة احتياطية الآن».',
    ];
    return _show(
      _driveFailureId,
      '⚠️ لم يُحفظ في Google Drive',
      lines.join('\n'),
      force: true,
    );
  }

  static Future<void> backupFailed() => _show(
        _resultId,
        '⚠️ تعذر النسخ الاحتياطي',
        'لم تُحفظ النسخة هذه المرة. افتح التطبيق وجرّب '
            '«اعمل نسخة احتياطية الآن» من صفحة جوجل درايف.',
      );

  static Future<void> restoreSucceeded(String fileName,
          {required int customersCount, String? safetyPath}) =>
      _show(
        _restoreId,
        '✅ تم استرجاع النسخة الاحتياطية',
        'صار محتوى التطبيق كاملًا كما في الملف: $fileName\n'
            'الزبائن الآن: $customersCount'
            '${safetyPath == null ? '' : '\nنسخة أمان من حالتك قبل الاسترجاع: $safetyPath'}',
        force: true,
      );

  static Future<void> restoreFailed(String fileName, {String? reason}) =>
      _show(
        _restoreId,
        '⚠️ تعذر استرجاع النسخة الاحتياطية',
        'لم يتغير محتوى التطبيق. الملف: $fileName'
            '${reason == null ? '' : '\nالسبب: $reason'}',
        force: true,
      );

  static Future<void> importSucceeded(String fileName,
          {required int addedCustomers,
          required int addedEntries,
          required int skippedDuplicates,
          String? safetyPath}) =>
      _show(
        _importId,
        '✅ تم استيراد بيانات التطبيق القديم',
        'الملف: $fileName\n'
            'زبائن جدد: $addedCustomers، حركات أُضيفت: $addedEntries'
            '${skippedDuplicates == 0 ? '' : '، مكررة تُخطيت: $skippedDuplicates'}'
            '${safetyPath == null ? '' : '\nنسخة أمان قبل الاستيراد: $safetyPath'}',
        force: true,
      );

  static Future<void> importFailed(String fileName, {String? reason}) =>
      _show(
        _importId,
        '⚠️ تعذر استيراد بيانات التطبيق القديم',
        'لم يتغير محتوى التطبيق. الملف: $fileName'
            '${reason == null ? '' : '\nالسبب: $reason'}',
        force: true,
      );
}
