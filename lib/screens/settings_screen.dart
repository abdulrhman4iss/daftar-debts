import 'dart:async';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:url_launcher/url_launcher.dart';
import '../app/theme.dart';
import '../models/customer.dart';
import '../services/backup_alarm_service.dart';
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
              subtitle: const Text('ملف مؤرخ في DB/ديون'),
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
              subtitle: const Text('اختر ملفًا من DB/ديون أو الملفات'),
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
        const SizedBox(height: 10),
        const _NightlyBackupCard(),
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
                  'دفتر الديون — نسخة ${UpdateService.currentVersion} • © issa'),
            ),
          ]),
        ),
        const SizedBox(height: 18),
        Center(
          child: InkWell(
            borderRadius: BorderRadius.circular(999),
            onTap: () => unawaited(launchUrl(
              Uri.parse('https://wa.me/967773360830'),
              mode: LaunchMode.externalApplication,
            )),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Text(
                'صاحب التطبيق: عيسى — ‎+967 773 360 830‎',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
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
'تأكيد قبل إرسال كشف قصير للزبون'),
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
'تنبيه 10:00 وإشعار نتيجة النسخ'),
        value: _enabled ?? true,
        onChanged: (v) async {
          setState(() => _enabled = v);
          await NotificationService.setEnabled(v);
        },
      ),
    );
  }
}

class _NightlyBackupCard extends StatefulWidget {
  const _NightlyBackupCard();

  @override
  State<_NightlyBackupCard> createState() => _NightlyBackupCardState();
}

class _NightlyBackupCardState extends State<_NightlyBackupCard>
    with WidgetsBindingObserver {
  bool? _exactAllowed;
  bool? _batteryFree;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_refresh());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_refresh());
  }

  Future<void> _refresh() async {
    final exact = await BackupAlarmService.canScheduleExactAlarms();
    final battery =
        await BackupAlarmService.isIgnoringBatteryOptimizations();
    if (!mounted) return;
    setState(() {
      _exactAllowed = exact;
      _batteryFree = battery;
    });
  }

  Widget _status(String label, bool? ok) {
    final color = ok == null
        ? Colors.grey
        : ok
            ? Colors.green.shade600
            : Colors.red.shade600;
    return Row(
      children: [
        Icon(
          ok == null
              ? Icons.hourglass_empty_rounded
              : ok
                  ? Icons.check_circle_rounded
                  : Icons.warning_amber_rounded,
          size: 18,
          color: color,
        ),
        const SizedBox(width: 7),
        Expanded(child: Text(label, style: const TextStyle(fontSize: 13))),
        Text(
          ok == null ? '…' : ok ? 'جاهز' : 'يحتاج سماح',
          style: TextStyle(
            color: color,
            fontSize: 12.5,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.alarm_rounded),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'النسخ الاحتياطي الليلي 10:30',
                    style: TextStyle(fontWeight: FontWeight.w900),
                  ),
                ),
                IconButton(
                  tooltip: 'تحديث الحالة',
                  onPressed: _refresh,
                  icon: const Icon(Icons.refresh_rounded, size: 20),
                ),
              ],
            ),
            const Text(
              'منبّه دقيق يكتب الملف وحده في DB/ديون، حتى لو التطبيق مغلق.',
              style: TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 10),
            _status('المنبهات الدقيقة', _exactAllowed),
            const SizedBox(height: 6),
            _status('استثناء توفير الطاقة', _batteryFree),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: () async {
                    await BackupAlarmService.requestExactAlarmPermission();
                    await Future<void>.delayed(
                        const Duration(milliseconds: 500));
                    await _refresh();
                  },
                  icon: const Icon(Icons.alarm_on_outlined, size: 18),
                  label: const Text('السماح بالمنبهات الدقيقة'),
                ),
                OutlinedButton.icon(
                  onPressed: () async {
                    await BackupAlarmService
                        .requestIgnoreBatteryOptimizations();
                    await Future<void>.delayed(
                        const Duration(milliseconds: 500));
                    await _refresh();
                  },
                  icon: const Icon(Icons.battery_saver_outlined, size: 18),
                  label: const Text('استثناء من توفير الطاقة'),
                ),
                OutlinedButton.icon(
                  onPressed: () async {
                    var opened = false;
                    try {
                      opened = await openAppSettings();
                    } catch (_) {}
                    if (!opened && context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                              'الإعدادات ← التطبيقات ← دفتر الديون ← البطارية ← غير مقيد'),
                        ),
                      );
                    }
                  },
                  icon: const Icon(Icons.settings_outlined, size: 18),
                  label: const Text('فتح إعدادات التطبيق'),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () async {
                  final ok =
                      await BackupAlarmService.scheduleTestBackup(2);
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        ok
                            ? 'أغلق التطبيق الآن. بعد دقيقتين شيّك DB/ديون — لازم تلقى ملفًا جديدًا.'
                            : 'تعذر جدولة الاختبار. اسمح بالمنبهات الدقيقة أولًا.',
                      ),
                      duration: const Duration(seconds: 6),
                    ),
                  );
                },
                icon: const Icon(Icons.timer_outlined),
                label: const Text('اختبار: نسخة بعد دقيقتين'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
