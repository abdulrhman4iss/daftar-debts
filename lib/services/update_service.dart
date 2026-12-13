import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../app/theme.dart';

/// فحص تحديثات التطبيق من GitHub Releases.
/// يعمل على الويب والأندرويد، والفشل صامت بدون إنترنت في الفحص التلقائي.
class UpdateService {
  /// يطابق version في pubspec.yaml
  static const currentVersion = '0.4.1';
  static const _latestUrl =
      'https://api.github.com/repos/abdulrhman4iss/daftar-debts/releases/latest';
  static const _dismissedKey = 'update_dismissed';

  static List<int> _parse(String v) => v
      .replaceFirst(RegExp(r'^v'), '')
      .split('+')
      .first
      .split('.')
      .map((e) => int.tryParse(e) ?? 0)
      .toList();

  static bool _isNewer(String latest, String current) {
    final a = _parse(latest);
    final b = _parse(current);
    for (var i = 0; i < 3; i++) {
      final x = i < a.length ? a[i] : 0;
      final y = i < b.length ? b[i] : 0;
      if (x != y) return x > y;
    }
    return false;
  }

  /// يرجع (رقم النسخة، رابط التحديث) إذا وجد أحدث، وإلا null.
  static Future<(String, String)?> check() async {
    try {
      final res = await http
          .get(Uri.parse(_latestUrl),
              headers: {
                'Accept': 'application/vnd.github+json',
                'User-Agent': 'daftar-debts-app',
              })
          .timeout(const Duration(seconds: 10));
      if (res.statusCode != 200) return null;
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final tag = data['tag_name'] as String? ?? '';
      if (tag.isEmpty || !_isNewer(tag, currentVersion)) return null;
      var url = data['html_url'] as String? ?? '';
      final assets = data['assets'] as List? ?? [];
      for (final a in assets) {
        final m = Map<String, dynamic>.from(a as Map);
        final name = m['name'] as String? ?? '';
        if (name.endsWith('.apk')) {
          url = m['browser_download_url'] as String? ?? url;
          break;
        }
      }
      return (tag.replaceFirst(RegExp(r'^v'), ''), url);
    } catch (_) {
      return null; // بدون إنترنت: صامت
    }
  }

  static Future<void> _showDialog(
      BuildContext context, String version, String url) async {
    final go = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.system_update_alt_rounded,
            color: daftarDeepOrange, size: 40),
        title: const Text('يوجد تحديث جديد 🎉'),
        content: Text(
          'نسخة جديدة من دفتر الديون متاحة: $version\n'
          'نسختك الحالية: $currentVersion\n\n'
          'اضغط «حدّث الآن» وسيتم تحديث التطبيق الآن، '
          'وبياناتك تبقى محفوظة كما هي.',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('لاحقًا')),
          FilledButton.icon(
            onPressed: () => Navigator.pop(ctx, true),
            icon: const Icon(Icons.download_rounded),
            label: const Text('حدّث الآن'),
          ),
        ],
      ),
    );
    if (go == true && url.isNotEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('جاري التحديث... سيتم تنزيل النسخة الجديدة الآن ⬇️'),
            duration: Duration(seconds: 4),
          ),
        );
      }
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } else {
      // لا نزعجه بنفس النسخة إلا بعد يوم
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
          _dismissedKey, '$version|${DateTime.now().toIso8601String()}');
    }
  }

  /// فحص تلقائي عند الإقلاع — صامت تمامًا إذا لا تحديث أو لا إنترنت.
  static Future<void> checkOnStartup(BuildContext context) async {
    final found = await check();
    if (found == null || !context.mounted) return;
    final prefs = await SharedPreferences.getInstance();
    final dismissed = prefs.getString(_dismissedKey) ?? '';
    final parts = dismissed.split('|');
    if (parts.length == 2 && parts[0] == found.$1) {
      final when = DateTime.tryParse(parts[1]);
      if (when != null &&
          DateTime.now().difference(when) < const Duration(days: 1)) {
        return;
      }
    }
    if (context.mounted) await _showDialog(context, found.$1, found.$2);
  }

  /// فحص يدوي من الإعدادات — يخبر المستخدم بالنتيجة دائمًا.
  static Future<void> checkManually(BuildContext context) async {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('جاري فحص التحديثات…')),
    );
    final found = await check();
    if (!context.mounted) return;
    if (found == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text(
                'التطبيق محدّث ✅ أنت على أحدث نسخة ($currentVersion)')),
      );
      return;
    }
    await _showDialog(context, found.$1, found.$2);
  }
}
