import 'package:flutter/material.dart';
import '../app/theme.dart';
import '../models/customer.dart';
import '../services/backup_service.dart';
import '../services/notification_service.dart';
import '../services/sms_service.dart';
import '../services/update_service.dart';
import '../widgets/backup_countdown_card.dart';
import '../widgets/legacy_import_button.dart';
import '../widgets/menu_actions.dart';
import 'backup_list_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    super.key,
    required this.customers,
    required this.onImport,
  });

  final List<Customer> customers;
  final Future<void> Function(List<Customer>) onImport;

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
        const Text('رسائل SMS التلقائية',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        const _SmsToggleCard(),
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
              title: const Text('اعمل نسخة احتياطية الآن'),
              subtitle: const Text(
                  'حفظ ملف مؤرخ في DB/ديون داخل الجهاز، ثم الانتقال '
                  'إلى صفحة الملفات وفتح مجموعة تاريخ اليوم'),
              onTap: () async {
                final r = await BackupService.saveDatedBackup(customers,
                    requestPermission: true,
                    manual: true);
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                  content: Text(r.ok
                      ? 'حُفظت النسخة ${r.fileName}'
                          '${r.localPath != null ? '\n${r.localPath}' : ''}'
                      : '⚠️ تعذر حفظ النسخة — جرّب مجددًا'),
                ));
                if (r.ok) {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => BackupListScreen(
                        customers: customers,
                        initialDate: DateTime.now(),
                        onImport: onImport,
                      ),
                    ),
                  );
                }
              },
            ),
            const Divider(height: 1, indent: 56),
            LegacyImportButton(customers: customers, onImport: onImport),
            const Divider(height: 1, indent: 56),
            ListTile(
              leading: const Icon(Icons.download_outlined),
              title: const Text('استرجاع قاعدة البيانات'),
              subtitle: const Text('اختر ملف نسخة من DB/ديون أو من الملفات لاسترجاعه'),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => BackupListScreen(
                    customers: customers,
                    onImport: onImport,
                  ),
                ),
              ),
            ),
          ]),
        ),
        const SizedBox(height: 10),
        const _BackupNotificationsToggleCard(),
        const Padding(
          padding: EdgeInsets.only(top: 8),
          child: Text(
            'تُحفظ نسخة مؤرخة تلقائيًا كل يوم الساعة 1:00 ليلًا في '
            'DB/ديون داخل الجهاز. ومن صفحة الملفات تقدر تفتح '
            'المجلد في ملفات تلفونك وترفع أي نسخة بنفسك إلى '
            'Drive أو أي مكان، وتسترجعها لاحقًا من داخل التطبيق.',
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
                  'دفتر الديون — نسخة 0.3.0\nتطبيق ديون سهل لصاحب البقالة، يشتغل بدون إنترنت.\n© issa'),
              isThreeLine: true,
            ),
          ]),
        ),
      ],
    );
  }
}

class _SmsToggleCard extends StatefulWidget {
  const _SmsToggleCard();
  @override
  State<_SmsToggleCard> createState() => _SmsToggleCardState();
}

class _SmsToggleCardState extends State<_SmsToggleCard> {
  bool? _enabled;
  @override
  void initState() {
    super.initState();
    SmsService.isEnabled().then((v) {
      if (mounted) setState(() => _enabled = v);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: SwitchListTile(
        secondary: const Icon(Icons.sms_outlined),
        title: const Text('رسالة SMS عند الحفظ'),
        subtitle: const Text(
            'عند إضافة زبون أو دين أو دفعة، تظهر نافذة تأكيد قبل إرسال '
            'رسالة لرقم الزبون فيها المبلغ والمتبقي عليه — وتقدر ترفض الإرسال'),
        value: _enabled ?? true,
        onChanged: (v) async {
          setState(() => _enabled = v);
          await SmsService.setEnabled(v);
        },
      ),
    );
  }
}


class _BackupNotificationsToggleCard extends StatefulWidget {
  const _BackupNotificationsToggleCard();
  @override
  State<_BackupNotificationsToggleCard> createState() =>
      _BackupNotificationsToggleCardState();
}

class _BackupNotificationsToggleCardState
    extends State<_BackupNotificationsToggleCard> {
  bool? _enabled;
  @override
  void initState() {
    super.initState();
    NotificationService.isEnabled().then((v) {
      if (mounted) setState(() => _enabled = v);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: SwitchListTile(
        secondary: const Icon(Icons.notifications_active_outlined),
        title: const Text('إشعارات النسخ الاحتياطي'),
        subtitle: const Text(
            'تنبيه 12:30 ليلًا قبل النسخ، وإشعار عند بدئه '
            'ونجاحه أو فشله، وعند النسخ اليدوي'),
        value: _enabled ?? true,
        onChanged: (v) async {
          setState(() => _enabled = v);
          await NotificationService.setEnabled(v);
        },
      ),
    );
  }
}
