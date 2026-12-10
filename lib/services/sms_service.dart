import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../app/format.dart';
import '../models/customer.dart';
import '../models/entry.dart';

enum SmsResult { sent, disabled, noPhone, permissionDenied, failed, unsupported }

/// إرسال SMS تلقائي مباشر لرقم الزبون عند الحفظ — بدون ضغط يدوي.
/// الإرسال الفعلي يتم عبر MethodChannel في أندرويد (SmsManager)،
/// وأي فشل هنا لا يؤثر أبدًا على حفظ العملية.
class SmsService {
  static const _channel = MethodChannel('daftar/sms');
  static const _enabledKey = 'sms_auto_enabled';

  static Future<bool> isEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_enabledKey) ?? true;
  }

  static Future<void> setEnabled(bool v) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_enabledKey, v);
  }

  static String _cleanPhone(String phone) {
    var d = phone.replaceAll(RegExp(r'[^0-9+]'), '');
    if (d.startsWith('00')) d = '+${d.substring(2)}';
    return d;
  }

  static Future<SmsResult> _send(String phone, String message) async {
    if (!await isEnabled()) return SmsResult.disabled;
    final to = _cleanPhone(phone);
    if (to.replaceAll('+', '').length < 7) return SmsResult.noPhone;
    if (kIsWeb) return SmsResult.unsupported;
    try {
      final ok = await _channel.invokeMethod<bool>(
          'sendSms', {'phone': to, 'message': message});
      return ok == true ? SmsResult.sent : SmsResult.failed;
    } on PlatformException catch (e) {
      if (e.code == 'PERMISSION_DENIED') return SmsResult.permissionDenied;
      return SmsResult.failed;
    } catch (_) {
      return SmsResult.failed;
    }
  }

  /// رسالة عند إضافة دين أو دفعة: المبلغ والرصيد المتبقي.
  static Future<SmsResult> notifyEntry(Customer c, Entry e) {
    final kind = e.isDebt ? 'دين جديد' : 'دفعة مستلمة';
    final msg = 'أهلًا ${c.name}، تم تسجيل $kind بمبلغ ${fmt(e.amount)} '
        'في دفتر الديون بتاريخ ${dateFormat.format(e.date)}.'
        '${e.note.isEmpty ? '' : ' (${e.note})'} '
        'المبلغ المتبقي عليك الآن: ${fmt(c.balance)}. شكرًا لتعاملك معنا.';
    return _send(c.phone, msg);
  }

  /// رسالة ترحيب عند إضافة زبون جديد برقمه.
  static Future<SmsResult> notifyNewCustomer(Customer c) {
    final msg = 'أهلًا ${c.name}، تمت إضافتك إلى دفتر الديون. '
        'سيصلك إشعار SMS عند تسجيل أي دين أو دفعة، '
        'مع المبلغ المتبقي عليك. شكرًا لتعاملك معنا.';
    return _send(c.phone, msg);
  }

  /// نص تنبيه للمستخدم حسب نتيجة الإرسال (null = لا تنبيه).
  static String? feedback(SmsResult r, String name) => switch (r) {
        SmsResult.sent => 'أُرسلت SMS تلقائيًا إلى $name 📩',
        SmsResult.permissionDenied =>
          'حُفظت العملية ✅ لكن إذن SMS مرفوض، لم تُرسل الرسالة',
        SmsResult.failed => 'حُفظت العملية ✅ لكن تعذر إرسال SMS',
        SmsResult.noPhone => null,
        SmsResult.disabled => null,
        SmsResult.unsupported => null,
      };
}
