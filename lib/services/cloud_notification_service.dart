import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// طبقة إشعارات «سحابية» بسيطة — بديل مكتبة الإشعارات المحلية
/// (flutter_local_notifications + timezone) التي كانت تتعارض في البناء.
///
/// الفكرة:
/// 1. كل حدث إشعار (قبل النسخ، بدء، نجاح/فشل، فشل، استرجاع،
///    استيراد) يُسجَّل دائمًا في سجل محلي داخل التطبيق (inbox) حتى لو
///    كان الهاتف بلا إنترنت، فلا يضيع أي تنبيه بصمت.
/// 2. إن ضبط صاحب النشاط التجاري نقطة نهاية (webhook) اختيارية، يُرسَل الحدث
///    إليها كـ JSON عبر POST؛ وإن فشل الإرسال يُحفظ في صندوق صادر
///    (outbox) وتعيد مهمة WorkManager إرساله لاحقًا.
/// 3. عرض الإشعار كنظام أندرويد يتم عبر قناة MethodChannel أصلية
///    (NotificationManager في MainActivity) بلا أي مكتبة خارجية،
///    والجدولة اليومية عبر WorkManager — فلا توجد مكتبة متعارضة.
///
/// لا يوجد خادم FCM هنا: نقطة النهاية اختيارية تمامًا، والإشعارات
/// المحلية (النظام + السجل داخل التطبيق) تعمل بدونها.
class CloudNotificationService {
  static const _endpointKey = 'cloud_notification_endpoint';
  static const _inboxKey = 'notification_inbox';
  static const _outboxKey = 'cloud_notification_outbox';
  static const _maxStored = 100;

  static Future<String?> endpoint() async {
    final prefs = await SharedPreferences.getInstance();
    final url = prefs.getString(_endpointKey)?.trim();
    return (url == null || url.isEmpty) ? null : url;
  }

  static Future<void> setEndpoint(String? url) async {
    final prefs = await SharedPreferences.getInstance();
    final value = url?.trim() ?? '';
    if (value.isEmpty) {
      await prefs.remove(_endpointKey);
    } else {
      await prefs.setString(_endpointKey, value);
    }
  }

  /// يسجّل الحدث محليًا دائمًا، ويرسله لنقطة النهاية إن ضُبطت.
  static Future<void> postEvent({
    required String kind,
    required String title,
    required String body,
  }) async {
    final event = <String, Object?>{
      'app': 'daftar-debts',
      'kind': kind,
      'title': title,
      'body': body,
      'at': DateTime.now().toIso8601String(),
    };
    await _append(_inboxKey, event);
    final url = await endpoint();
    if (url == null) return; // بلا نقطة نهاية: التسليم المحلي يكفي.
    try {
      final res = await http
          .post(Uri.parse(url),
              headers: {'Content-Type': 'application/json'},
              body: jsonEncode(event))
          .timeout(const Duration(seconds: 10));
      if (res.statusCode >= 200 && res.statusCode < 300) return;
    } catch (_) {}
    // فشل الإرسال السحابي: يبقى في الصادر لإعادة المحاولة،
    // ولا يؤثر أبدًا على النسخ أو على الإشعار المحلي.
    await _append(_outboxKey, event);
  }

  /// إعادة إرسال الأحداث العالقة في الصادر (تستدعيها مهمة WorkManager).
  static Future<void> flushPending() async {
    final url = await endpoint();
    if (url == null) return;
    final prefs = await SharedPreferences.getInstance();
    final pending = _decodeList(prefs.getString(_outboxKey));
    if (pending.isEmpty) return;
    final remaining = <Map<String, Object?>>[];
    for (final event in pending) {
      try {
        final res = await http
            .post(Uri.parse(url),
                headers: {'Content-Type': 'application/json'},
                body: jsonEncode(event))
            .timeout(const Duration(seconds: 10));
        if (res.statusCode < 200 || res.statusCode >= 300) {
          remaining.add(event);
        }
      } catch (_) {
        remaining.add(event);
      }
    }
    await prefs.setString(_outboxKey, jsonEncode(remaining));
  }

  /// سجل الإشعارات داخل التطبيق (الأحدث أولًا)، لعرضه إن فات إشعار نظام.
  static Future<List<Map<String, Object?>>> inbox() async {
    final prefs = await SharedPreferences.getInstance();
    final items = _decodeList(prefs.getString(_inboxKey));
    return items.reversed.toList();
  }

  static Future<void> clearInbox() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_inboxKey);
  }

  static Future<void> _append(
      String key, Map<String, Object?> event) async {
    final prefs = await SharedPreferences.getInstance();
    final items = _decodeList(prefs.getString(key));
    items.add(event);
    final trimmed = items.length > _maxStored
        ? items.sublist(items.length - _maxStored)
        : items;
    await prefs.setString(key, jsonEncode(trimmed));
  }

  static List<Map<String, Object?>> _decodeList(String? raw) {
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List;
      return list
          .map((e) => Map<String, Object?>.from(e as Map))
          .toList();
    } catch (_) {
      return [];
    }
  }
}
