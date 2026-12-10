import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../app/theme.dart';
import '../models/customer.dart';
import '../services/backup_service.dart';
import '../services/update_service.dart';
import '../widgets/backup_countdown_card.dart';
import '../widgets/customer_dialogs.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    super.key,
    required this.customers,
    required this.onImport,
  });

  final List<Customer> customers;
  final Future<void> Function(List<Customer>) onImport;

  Future<void> _import(BuildContext context) async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('استعادة نسخة احتياطية'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('الصق نص النسخة الاحتياطية هنا. '
              'تنبيه: الاستعادة تستبدل البيانات الحالية.'),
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
              child: const Text('استعادة')),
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
      message: 'سيتم استبدال ${customers.length} زبون حالي '
          'بـ ${restored.length} زبون من النسخة الاحتياطية.',
      confirmLabel: 'استبدال',
    );
    if (sure) {
      await onImport(restored);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تمت الاستعادة بنجاح ✅')),
        );
      }
    }
  }

  Future<void> _feedback(BuildContext context) async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('ملاحظاتك تهمنا 💬'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          maxLines: 5,
          decoration: const InputDecoration(
            hintText: 'اكتب ملاحظتك أو اقتراحك لتحسين التطبيق…',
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
      await Share.share('ملاحظة على تطبيق دفتر الديون:\n${ctrl.text.trim()}',
          subject: 'Feedback — دفتر الديون');
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
      children: [
        const Text('الإعدادات',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
        const SizedBox(height: 16),
        const Text('المظهر',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: ValueListenableBuilder<ThemeMode>(
              valueListenable: themeModeNotifier,
              builder: (_, mode, __) => SegmentedButton<ThemeMode>(
                segments: const [
                  ButtonSegment(
                      value: ThemeMode.system,
                      icon: Icon(Icons.phone_android_outlined),
                      label: Text('النظام')),
                  ButtonSegment(
                      value: ThemeMode.light,
                      icon: Icon(Icons.light_mode_outlined),
                      label: Text('فاتح')),
                  ButtonSegment(
                      value: ThemeMode.dark,
                      icon: Icon(Icons.dark_mode_outlined),
                      label: Text('داكن')),
                ],
                selected: {mode},
                onSelectionChanged: (s) => setThemeMode(s.first),
              ),
            ),
          ),
        ),
        const SizedBox(height: 22),
        const Text('النسخ الاحتياطي',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        const BackupCountdownCard(),
        const SizedBox(height: 10),
        Card(
          child: Column(children: [
            ListTile(
              leading: const Icon(Icons.upload_outlined),
              title: const Text('نسخ احتياطي الآن'),
              subtitle: const Text('تصدير كل البيانات ومشاركتها أو حفظها'),
              onTap: () => BackupService.exportBackup(customers),
            ),
            const Divider(height: 1, indent: 56),
            ListTile(
              leading: const Icon(Icons.download_outlined),
              title: const Text('استعادة نسخة احتياطية'),
              subtitle: const Text('لصق نص نسخة سابقة لاسترجاع البيانات'),
              onTap: () => _import(context),
            ),
          ]),
        ),
        const Padding(
          padding: EdgeInsets.only(top: 8),
          child: Text(
            'الرفع التلقائي اليومي الساعة 1:00 ليلًا إلى Google Drive '
            'والإشعارات تُفعَّل في المرحلة التالية بعد ربط حساب صاحب المحل.',
            style: TextStyle(color: Colors.grey, fontSize: 12.5),
          ),
        ),
        const SizedBox(height: 22),
        Card(
          child: Column(children: [
            ListTile(
              leading: const Icon(Icons.feedback_outlined),
              title: const Text('أرسل ملاحظة'),
              subtitle: const Text('اقتراح أو مشكلة واجهتك في التطبيق'),
              onTap: () => _feedback(context),
            ),
            const Divider(height: 1, indent: 56),
            ListTile(
              leading: const Icon(Icons.system_update_alt_rounded),
              title: const Text('فحص التحديثات'),
              subtitle:
                  const Text('النسخة الحالية ${UpdateService.currentVersion}'),
              onTap: () => UpdateService.checkManually(context),
            ),
            const Divider(height: 1, indent: 56),
            ListTile(
              leading: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.asset('assets/logo.png',
                    width: 36, height: 36, fit: BoxFit.cover),
              ),
              title: const Text('حول التطبيق'),
              subtitle: const Text(
                  'دفتر الديون — نسخة 0.2.0\nتطبيق ديون سهل لصاحب البقالة، يشتغل بدون إنترنت.\n© issa'),
              isThreeLine: true,
            ),
          ]),
        ),
      ],
    );
  }
}
