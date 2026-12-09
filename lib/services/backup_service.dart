import 'dart:convert';
import 'package:share_plus/share_plus.dart';
import '../models/customer.dart';

/// نسخة احتياطية: تصدير البيانات لمشاركتها/حفظها.
/// الخطوة التالية: رفع تلقائي إلى Google Drive الساعة 1:00 ليلًا.
class BackupService {
  static Future<void> exportBackup(List<Customer> customers) async {
    final data = jsonEncode({
      'app': 'daftar-debts',
      'backupDate': DateTime.now().toIso8601String(),
      'customers': customers.map((c) => c.toJson()).toList(),
    });
    await Share.share(data, subject: 'نسخة احتياطية — دفتر الديون');
  }
}
