import 'package:flutter/material.dart';
import '../app/theme.dart';
import '../models/customer.dart';
import '../services/backup_service.dart';
import '../services/update_service.dart';
import '../widgets/backup_countdown_card.dart';
import '../widgets/menu_actions.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    super.key,
    required this.customers,
    required this.onImport,
  });

  final List<Customer> customers;
  final Future<void> Function(List<Customer>) onImport;

  Future<void> _import(BuildContext context) => showImportDialog(
        context,
        customers: customers,
        onImport: onImport,
      );

  Future<void> _feedback(BuildContext context) =>
      showFeedbackDialog(context);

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
              title: const Text('استرجاع قاعدة البيانات'),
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
              title: const Text('للتواصل والدعم'),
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
                  'دفتر الديون — نسخة 0.2.1\nتطبيق ديون سهل لصاحب البقالة، يشتغل بدون إنترنت.\n© issa'),
              isThreeLine: true,
            ),
          ]),
        ),
      ],
    );
  }
}
