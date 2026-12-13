import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../app/theme.dart';
import '../models/customer.dart';
import '../services/backup_service.dart';
import '../services/update_service.dart';
import 'customer_dialogs.dart';

/// استرجاع قاعدة البيانات: لصق نص نسخة احتياطية مع تأكيد الاستبدال.
Future<void> showImportDialog(
  BuildContext context, {
  required List<Customer> customers,
  required Future<void> Function(List<Customer>) onImport,
}) async {
  final ctrl = TextEditingController();
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('استرجاع قاعدة البيانات'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        const Text('الصق نص النسخة الاحتياطية هنا. '
            'تنبيه: الاسترجاع يستبدل البيانات الحالية.'),
        const SizedBox(height: 12),
        TextField(
          controller: ctrl,
          maxLines: 6,
          decoration: const InputDecoration(hintText: '{"app": …}'),
        ),
      ]),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء')),
        FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('استرجاع')),
      ],
    ),
  );
  if (ok != true || !context.mounted) return;
  final restored = BackupService.decode(ctrl.text.trim());
  if (restored == null) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('النص غير صالح — تأكد أنك لصقت النسخة كاملة')),
    );
    return;
  }
  final sure = await confirmDialog(
    context,
    title: 'استبدال البيانات؟',
    message: 'سيتم استبدال ${customers.length} عميل حالي '
        'بـ ${restored.length} عميل من النسخة الاحتياطية.',
    confirmLabel: 'استبدال',
  );
  if (sure) {
    await onImport(restored);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم الاسترجاع بنجاح ✅')),
      );
    }
  }
}

/// للتواصل والدعم: كتابة رسالة ومشاركتها.
Future<void> showFeedbackDialog(BuildContext context) async {
  final ctrl = TextEditingController();
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('للتواصل والدعم 💬'),
      content: TextField(
        controller: ctrl,
        autofocus: true,
        maxLines: 5,
        decoration: const InputDecoration(
          hintText: 'اكتب ملاحظتك أو مشكلتك أو اقتراحك لتحسين التطبيق…',
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء')),
        FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('إرسال')),
      ],
    ),
  );
  if (ok == true && ctrl.text.trim().isNotEmpty) {
    await Share.share('رسالة دعم — تطبيق دفتر الديون:\n${ctrl.text.trim()}',
        subject: 'للتواصل والدعم — دفتر الديون');
  }
}

/// حول البرنامج.
Future<void> showAboutDaftar(BuildContext context) async {
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Row(children: [
        const DaftarLogo(size: 44),
        const SizedBox(width: 12),
        const Text('حول البرنامج'),
      ]),
      content: const Text(
        'دفتر الديون — نسخة ${UpdateService.currentVersion}\n\n'
        'نظام عربي سهل وحديث لإدارة حسابات وديون العملاء لأي نشاط تجاري: '
        'يشتغل بدون إنترنت، كشف حساب نصي وPDF، تقارير، '
        'تكرار تلقائي، ونسخ احتياطي يومي الساعة 10:30 ليلًا.\n\n'
        '© issa',
      ),
      actions: [
        FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('حسنًا')),
      ],
    ),
  );
}
