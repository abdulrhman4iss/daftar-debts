import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../app/format.dart';
import '../models/customer.dart';
import '../models/entry.dart';

enum SmsResult {
  sent,
  declined,
  disabled,
  noPhone,
  permissionDenied,
  failed,
  unsupported
}

/// إرسال SMS لرقم الزبون عند الحفظ، بعد موافقة صاحب المحل من نافذة
/// تأكيد (popup) تظهر قبل الإرسال — يقدر يرفض خصوصًا عند التجربة.
/// الإرسال الفعلي يتم عبر MethodChannel في أندرويد (SmsManager)،
/// والحفظ يتم طبيعيًا دائمًا سواء أُرسلت الرسالة أم لا.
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

  static bool _hasPhone(String phone) =>
      _cleanPhone(phone).replaceAll('+', '').length >= 7;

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

  /// نافذة التأكيد قبل الإرسال: معاينة مختصرة وزرا «إرسال» و«لا ترسل».
  /// الإغلاق من خارج النافذة = لا ترسل.
  static Future<bool> _confirm(
    BuildContext context, {
    required Customer customer,
    required String message,
  }) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.sms_outlined, size: 32),
        title: const Text('إرسال رسالة SMS للزبون؟'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'إلى ${customer.name}',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            Directionality(
              textDirection: TextDirection.ltr,
              child: Text(
                _cleanPhone(customer.phone),
                style: TextStyle(
                  color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(ctx)
                    .colorScheme
                    .surfaceContainerHighest
                    .withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                message,
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('لا ترسل'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.pop(ctx, true),
            icon: const Icon(Icons.send, size: 18),
            label: const Text('إرسال'),
          ),
        ],
      ),
    );
    return ok == true;
  }

  /// يرسل فقط بعد موافقة صاحب المحل من النافذة، مع احترام مفتاح
  /// الإعدادات: إن كان مطفأً أو لا رقم للزبون فلا نافذة ولا إرسال.
  static Future<SmsResult> _sendWithConfirm(
    BuildContext context,
    Customer customer,
    String message,
  ) async {
    if (!await isEnabled()) return SmsResult.disabled;
    if (!_hasPhone(customer.phone)) return SmsResult.noPhone;
    if (kIsWeb) return SmsResult.unsupported;
    if (!context.mounted) return SmsResult.declined;
    final approved =
        await _confirm(context, customer: customer, message: message);
    if (!approved) return SmsResult.declined;
    return _send(customer.phone, message);
  }

  /// رسالة عند إضافة دين أو دفعة: المبلغ والرصيد المتبقي.
  static Future<SmsResult> notifyEntry(
      BuildContext context, Customer c, Entry e) {
    final kind = e.isDebt ? 'دين جديد' : 'دفعة مستلمة';
    final msg = 'أهلًا ${c.name}، تم تسجيل $kind بمبلغ ${fmt(e.amount)} '
        'في دفتر الديون بتاريخ ${dateFormat.format(e.date)}.'
        '${e.note.isEmpty ? '' : ' (${e.note})'} '
        'المبلغ المتبقي عليك الآن: ${fmt(c.balance)}. شكرًا لتعاملك معنا.';
    return _sendWithConfirm(context, c, msg);
  }

  /// رسالة ترحيب عند إضافة زبون جديد برقمه.
  static Future<SmsResult> notifyNewCustomer(
      BuildContext context, Customer c) {
    final msg = 'أهلًا ${c.name}، تمت إضافتك إلى دفتر الديون. '
        'سيصلك إشعار SMS عند تسجيل أي دين أو دفعة، '
        'مع المبلغ المتبقي عليك. شكرًا لتعاملك معنا.';
    return _sendWithConfirm(context, c, msg);
  }

  /// نص تنبيه للمستخدم حسب نتيجة الإرسال (null = لا تنبيه).
  static String? feedback(SmsResult r, String name) => switch (r) {
        SmsResult.sent => 'أُرسلت SMS إلى $name 📩',
        SmsResult.declined => 'حُفظت العملية ✅ بدون إرسال SMS',
        SmsResult.permissionDenied =>
          'حُفظت العملية ✅ لكن إذن SMS مرفوض، لم تُرسل الرسالة',
        SmsResult.failed => 'حُفظت العملية ✅ لكن تعذر إرسال SMS',
        SmsResult.noPhone => null,
        SmsResult.disabled => null,
        SmsResult.unsupported => null,
      };
}
