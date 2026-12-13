import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'cloud_notification_service.dart';

/// إشعارات النسخ الاحتياطي — بلا مكتبة flutter_local_notifications
/// وبلا timezone (حُذفتا نهائيًا من pubspec لتعارضهما في البناء).
///
/// التسليم بثلاث طبقات، وكلها لا تعارض النسخ نفسه:
/// 1. إشعار نظام أندرويد عبر قناة MethodChannel أصلية
///    `daftar/notifications` (NotificationManager في MainActivity).
/// 2. طبقة سحابية بسيطة (CloudNotificationService): تسجيل الحدث
///    محليًا دائمًا + POST اختياري لنقطة نهاية webhook إن ضُبطت،
///    مع صندوق صادر تعيد مهمة WorkManager إرساله.
/// 3. الجدولة اليومية عبر WorkManager (تنبيه 22:00 قبل نسخة
///    22:30 بالمنبّه الدقيق). لا نسخ عند فتح التطبيق.
///
/// نفس الواجهة السابقة تمامًا حتى لا يتغير أي مستدعٍ:
/// تنبيه قبل النسخ، إشعار بدء، نجاح باسم الملف ومساره، فشل.
class NotificationService {
  static const _enabledKey = 'backup_notifications_enabled';
  static const _channel = MethodChannel('daftar/notifications');
  static const _navigationChannel = MethodChannel('daftar/navigation');

  /// يُستدعى عند الضغط على إشعار نسخ احتياطي والتطبيق مفتوح/بالخلفية.
  static void Function()? onBackupNotificationTap;

  static bool _pendingBackupRoute = false;

  /// هل وصل طلب فتح صفحة النسخ والاسترجاع قبل جاهزية الواجهة؟
  static bool consumePendingBackupRoute() {
    final pending = _pendingBackupRoute;
    _pendingBackupRoute = false;
    return pending;
  }

  static void _handleRoute(Object? route) {
    if (route != 'backup') return;
    final handler = onBackupNotificationTap;
    if (handler != null) {
      handler();
    } else {
      _pendingBackupRoute = true;
    }
  }

  static const _arabicMonths = [
    'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
    'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
  ];

  static String _arabicDate(DateTime date) =>
      '${date.day} ${_arabicMonths[date.month - 1]} ${date.year}';
  static const _reminderId = 1001;
  static const _startingId = 1002;
  static const _resultId = 1003;
  static const _restoreId = 1005;
  static const _importId = 1006;

  static const _reminderTitle = '⏰ النسخ الاحتياطي اليومي';
  static const _reminderBody = 'راح يتم تنفيذ النسخة الاحتياطية '
      'الساعة 10:30 ليلًا في DB/ديون داخل جهازك.';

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
        await _channel.invokeMethod('cancelDailyReminder');
      } catch (_) {}
    }
  }

  static Future<void> init({bool requestPermission = false}) async {
    if (_initialized) {
      if (requestPermission) await _requestPermission();
      return;
    }
    try {
      _navigationChannel.setMethodCallHandler((call) async {
        if (call.method == 'openRoute') _handleRoute(call.arguments);
        return null;
      });
      try {
        _handleRoute(
            await _navigationChannel.invokeMethod<String>('getInitialRoute'));
      } catch (_) {}
      if (requestPermission) await _requestPermission();
      _initialized = true;
      // إعادة إرسال أي أحداث سحابية عالقة من قبل.
      await CloudNotificationService.flushPending();
    } catch (_) {
      // الإشعارات ميزة مساعدة؛ فشلها لا يعطّل النسخ نفسه.
    }
  }

  static Future<void> _requestPermission() async {
    try {
      await _channel.invokeMethod('requestPermission');
    } catch (_) {}
  }

  static Future<void> _show(int id, String title, String body,
      {bool force = false, String kind = 'backup', String? route}) async {
    if (!force && !await isEnabled()) return;
    await init();
    // طبقة سحابية + سجل محلي: لا تفشل أبدًا ولا تعطل النسخ.
    try {
      await CloudNotificationService.postEvent(
          kind: kind, title: title, body: body);
    } catch (_) {}
    // إشعار نظام أندرويد عبر القناة الأصلية (بلا مكتبة).
    try {
      await _channel.invokeMethod('showNotification',
          {'id': id, 'title': title, 'body': body, 'route': route});
    } catch (_) {}
  }

  /// تنبيه يومي قبل النسخ بنصف ساعة (22:00).
  /// يُجدول أصليًا عبر AlarmManager في MainActivity، وتُعيده أيضًا
  /// مهمة WorkManager اليومية (daftarBackupReminder)،
  /// فلا يعتمد على مكتبة جدولة خارجية.
  static Future<void> scheduleDailyBackupReminder() async {
    if (!await isEnabled()) return;
    await init();
    try {
      await _channel.invokeMethod('scheduleDailyReminder', {
        'hour': 22,
        'minute': 0,
        'title': _reminderTitle,
        'body': _reminderBody,
      });
    } catch (_) {}
  }

  /// يعرض تنبيه 22:00 (تستدعيه مهمة WorkManager المجدولة).
  static Future<void> showDailyReminder() => _show(
        _reminderId,
        _reminderTitle,
        _reminderBody,
        kind: 'reminder',
      );

  static Future<void> backupStarting({bool manual = false}) => _show(
        _startingId,
        manual ? '💾 جارٍ عمل نسخة احتياطية الآن' : '💾 بدء النسخ الاحتياطي',
        manual
            ? 'راح يتم تنفيذ النسخة الاحتياطية الآن وحفظها ملفًا مرتبًا '
                'في DB/ديون بالتاريخ والوقت.'
            : 'راح يتم تنفيذ النسخة الاحتياطية اليومية الآن '
                'في DB/ديون بالتاريخ والوقت.',
        kind: 'backup_starting',
      );

  /// إشعار نجاح النسخ: تاريخ فقط، بلا وقت ولا تفاصيل تقنية.
  /// يُرسل فقط بعد إنشاء الملف فعليًا (يتحقق منه المستدعي).
  static Future<void> backupSucceeded(String fileName,
          {String? localPath}) =>
      _show(
        _resultId,
        'تم إنشاء النسخة الاحتياطية بنجاح',
        'تم إنشاء نسخة احتياطية بتاريخ: ${_arabicDate(DateTime.now())}',
        kind: 'backup_succeeded',
        route: 'backup',
      );

  static Future<void> backupFailed() => _show(
        _resultId,
        'تعذر إنشاء النسخة الاحتياطية',
        'يرجى المحاولة مرة أخرى',
        kind: 'backup_failed',
        route: 'backup',
      );

  static Future<void> restoreSucceeded(String fileName,
          {required int customersCount, String? safetyPath}) =>
      _show(
        _restoreId,
        '✅ تم استرجاع النسخة الاحتياطية',
        'صار محتوى التطبيق كاملًا كما في الملف: $fileName\n'
            'العملاء الآن: $customersCount'
            '${safetyPath == null ? '' : '\nنسخة أمان من حالتك قبل الاسترجاع: $safetyPath'}',
        force: true,
        kind: 'restore_succeeded',
      );

  static Future<void> restoreFailed(String fileName, {String? reason}) =>
      _show(
        _restoreId,
        '⚠️ تعذر استرجاع النسخة الاحتياطية',
        'لم يتغير محتوى التطبيق. الملف: $fileName'
            '${reason == null ? '' : '\nالسبب: $reason'}',
        force: true,
        kind: 'restore_failed',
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
            'عملاء جدد: $addedCustomers، معاملات أُضيفت: $addedEntries'
            '${skippedDuplicates == 0 ? '' : '، مكررة تُخطيت: $skippedDuplicates'}'
            '${safetyPath == null ? '' : '\nنسخة أمان قبل الاستيراد: $safetyPath'}',
        force: true,
        kind: 'import_succeeded',
      );

  static Future<void> importFailed(String fileName, {String? reason}) =>
      _show(
        _importId,
        '⚠️ تعذر استيراد بيانات التطبيق القديم',
        'لم يتغير محتوى التطبيق. الملف: $fileName'
            '${reason == null ? '' : '\nالسبب: $reason'}',
        force: true,
        kind: 'import_failed',
      );

  /// سجل الإشعارات داخل التطبيق (لمن فاته إشعار نظام).
  static Future<List<Map<String, Object?>>> inbox() =>
      CloudNotificationService.inbox();
}
