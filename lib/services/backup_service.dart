import 'dart:convert';
import 'package:share_plus/share_plus.dart';
import '../models/customer.dart';

/// النسخ الاحتياطي: تصدير واستيراد البيانات.
/// التلقائي اليومي الساعة 1:00 ليلًا إلى Google Drive يحتاج ربط حساب
/// صاحب المحل، ويُفعَّل في نسخة الأندرويد النهائية.
class BackupService {
  static String encode(List<Customer> customers) => jsonEncode({
        'app': 'daftar-debts',
        'backupDate': DateTime.now().toIso8601String(),
        'customers': customers.map((c) => c.toJson()).toList(),
      });

  static Future<void> exportBackup(List<Customer> customers) async {
    await Share.share(encode(customers),
        subject: 'نسخة احتياطية — دفتر الديون');
  }

  static List<Customer>? decode(String raw) {
    try {
      final data = jsonDecode(raw) as Map<String, dynamic>;
      final list = data['customers'] as List;
      return list
          .map((e) => Customer.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (_) {
      return null;
    }
  }
}
