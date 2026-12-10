import 'package:flutter/material.dart';
import '../models/customer.dart';
import '../services/backup_service.dart';
import '../services/drive_service.dart';
import '../widgets/backup_countdown_card.dart';
import '../widgets/customer_dialogs.dart';
import '../widgets/legacy_import_button.dart';
import 'backup_list_screen.dart';

/// جوجل درايف والنسخ المؤرخ: ربط حساب صاحب المحل، حفظ الآن
/// في DB/ديون داخل الجهاز ورفع لنفس الملف إلى Drive/ديون، واسترجاع.
class DriveScreen extends StatefulWidget {
  const DriveScreen({super.key, required this.customers, this.onImport});
  final List<Customer> customers;
  final Future<void> Function(List<Customer>)? onImport;
  @override
  State<DriveScreen> createState() => _DriveScreenState();
}

class _DriveScreenState extends State<DriveScreen> {
  String? _email;
  String _localDir = 'DB/ديون';
  DateTime? _lastBackup;
  DriveBackupStatus? _driveStatus;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final user = await DriveService.currentUser();
    final dir = await BackupService.localDirLabel();
    final last = await BackupService.lastBackupAt();
    final driveStatus = await BackupService.lastDriveStatus();
    if (mounted) {
      setState(() {
        _email = user?.email;
        _localDir = dir;
        _lastBackup = last;
        _driveStatus = driveStatus;
      });
    }
  }

  void _msg(String text, {bool long = false}) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(text),
        duration: Duration(seconds: long ? 10 : 4),
      ));
    }
  }

  /// يربط الحساب أولًا إن لزم، ثم يفتح مجلد «ديون» نفسه في Drive
  /// ليرى صاحب المحل مجلدات التاريخ واليوم وملفات النسخ مباشرة.
  Future<void> _openDriveFolder() async {
    setState(() => _busy = true);
    final r = await DriveService.openBackupFolder();
    if (!mounted) return;
    setState(() => _busy = false);
    await _refresh();
    if (!r.ok) {
      _msg(
        'لم يُفتح Google Drive\n${r.reason ?? ''}'
        '${r.action == null ? '' : '\n${r.action}'}',
        long: true,
      );
    }
  }

  Future<void> _connect() async {
    setState(() => _busy = true);
    final user = await DriveService.connect();
    setState(() => _busy = false);
    if (user == null) {
      _msg('تعذر ربط Google Drive — تأكد من الإنترنت وحاول مجددًا');
    } else {
      _msg('تم ربط حساب ${user.email} ✅');
      await _refresh();
    }
  }

  Future<void> _backupNow() async {
    setState(() => _busy = true);
    final r = await BackupService.saveDatedBackup(widget.customers,
        interactiveDrive: true, requestPermission: true, manual: true);
    setState(() => _busy = false);
    await _refresh();
    if (r.driveUploaded) {
      _msg('حُفظت النسخة ${r.fileName}'
          '${r.localPath != null ? '\n${r.localPath}' : ''}'
          '\nورُفعت إلى Google Drive/ديون ☁️');
    } else {
      // لا نكتفي بقول «حُفظت»؛ فشل Drive يظهر بعنوانه وسببه وإرشاده.
      _msg(
        '⚠️ لم يُحفظ في Google Drive'
        '${r.localPath != null ? '\nحُفظ داخل الجهاز فقط: ${r.localPath}' : ''}'
        '\nالسبب: ${r.driveReason ?? 'تعذر الرفع إلى Google Drive.'}'
        '${r.driveAction == null ? '' : '\n${r.driveAction}'}',
        long: true,
      );
    }
  }

  Future<void> _restore({required bool fromDrive}) async {
    final sure = await confirmDialog(context,
        title: 'استرجاع النسخة؟',
        message: fromDrive
            ? 'سيُستبدل كل ما في التطبيق بأحدث نسخة من Google Drive/ديون.'
            : 'سيُستبدل كل ما في التطبيق بأحدث ملف في DB/ديون داخل الجهاز.',
        confirmLabel: 'استرجاع');
    if (!sure) return;
    setState(() => _busy = true);
    // أحدث ملف يمر بنفس طريق الضغط على ملف: نسخة أمان ثم
    // استبدال كامل وإشعار نجاح/فشل.
    RestoreResult? result;
    if (fromDrive) {
      final listed = await BackupService.driveBackups();
      if (listed.files.isNotEmpty) {
        result = await BackupService.restoreDriveFile(
            listed.files.first, widget.customers);
      }
    } else {
      final files = await BackupService.localBackups();
      if (files.isNotEmpty) {
        result = await BackupService.restoreLocalFile(
            files.first, widget.customers);
      }
    }
    final restored = result?.customers;
    setState(() => _busy = false);
    if (restored == null) {
      _msg(fromDrive
          ? 'لا توجد نسخة في Google Drive/ديون بعد'
          : 'لا توجد ملفات نسخ في DB/ديون بعد');
      return;
    }
    if (widget.onImport != null) {
      await widget.onImport!(restored);
      _msg('تم استرجاع ${restored.length} زبون ✅');
      if (mounted) Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('جوجل درايف والنسخ الاحتياطي')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          const BackupCountdownCard(),
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Icon(Icons.cloud_outlined,
                        size: 32, color: Theme.of(context).colorScheme.primary),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                          _email == null
                              ? 'حالة الربط: غير مربوط بعد'
                              : 'مربوط بحساب: $_email',
                          style: const TextStyle(
                              fontSize: 17, fontWeight: FontWeight.w800)),
                    ),
                  ]),
                  const SizedBox(height: 10),
                  Text(
                    'كل يوم الساعة 1:00 ليلًا تُحفظ نسخة مؤرخة تلقائيًا '
                    'داخل الجهاز في:\n$_localDir\n'
                    'مقسمة بمجلد تاريخ اليوم، واسم الملف باليوم والتاريخ والوقت.\n'
                    'وإن ربطت حسابك، تُرفع نفس النسخة إلى Google Drive '
                    'داخل مجلد «ديون» بنفس التقسيم، فإذا امتسح التطبيق '
                    'أو حدث شيء للتلفون ترجع بياناتك من حسابك.'
                    '${_lastBackup == null ? '' : '\nآخر نسخة: $_lastBackup'}',
                    style: const TextStyle(height: 1.6),
                  ),
                  const SizedBox(height: 14),
                  if (_email == null)
                    FilledButton.icon(
                      onPressed: _busy ? null : _connect,
                      icon: const Icon(Icons.link_rounded),
                      label: const Text('ربط حساب Google Drive'),
                    )
                  else
                    OutlinedButton.icon(
                      onPressed: _busy
                          ? null
                          : () async {
                              await DriveService.disconnect();
                              await _refresh();
                            },
                      icon: const Icon(Icons.link_off_rounded),
                      label: const Text('فصل الحساب'),
                    ),
                ],
              ),
            ),
          ),
          if (_driveStatus != null && !_driveStatus!.uploaded) ...[
            const SizedBox(height: 14),
            Card(
              color: Theme.of(context).colorScheme.errorContainer,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(children: [
                      Icon(Icons.cloud_off_outlined),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text('⚠️ لم يُحفظ في Google Drive',
                            style: TextStyle(
                                fontSize: 17, fontWeight: FontWeight.w900)),
                      ),
                    ]),
                    const SizedBox(height: 8),
                    Text(
                      'آخر محاولة: ${_driveStatus!.at}\n'
                      'السبب: ${_driveStatus!.reason ?? 'تعذر رفع النسخة إلى Google Drive.'}'
                      '${_driveStatus!.action == null ? '' : '\n${_driveStatus!.action}'}',
                      style: const TextStyle(height: 1.6),
                    ),
                    const SizedBox(height: 12),
                    Wrap(spacing: 10, runSpacing: 10, children: [
                      FilledButton.icon(
                        onPressed: _busy ? null : _backupNow,
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('إعادة المحاولة الآن'),
                      ),
                      if (_email == null)
                        OutlinedButton.icon(
                          onPressed: _busy ? null : _connect,
                          icon: const Icon(Icons.link_rounded),
                          label: const Text('ربط الحساب'),
                        ),
                    ]),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            height: 56,
            child: OutlinedButton.icon(
              onPressed: _busy ? null : _openDriveFolder,
              icon: const Icon(Icons.folder_open_outlined, size: 26),
              label: Text(
                _email == null
                    ? 'ربط الحساب وفتح ملفات Google Drive'
                    : 'فتح ملفات النسخ في Google Drive',
                style:
                    const TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
              ),
            ),
          ),
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text(
              'يفتح مجلد «ديون» في حساب صاحب المحل مباشرة، '
              'وداخله مجلد لكل تاريخ ويوم وملفات النسخ مرتبة.',
              style: TextStyle(color: Colors.grey, fontSize: 12.5, height: 1.6),
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            height: 58,
            child: FilledButton.icon(
              onPressed: _busy ? null : _backupNow,
              icon: const Icon(Icons.backup_outlined, size: 26),
              label: const Text('اعمل نسخة احتياطية الآن',
                  style:
                      TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
            ),
          ),
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text(
              'قبل فرمتة التلفون أو تغييره: اضغط الزر فيُحفظ فورًا '
              'ملف مرتب في DB/ديون بالتاريخ والوقت، ويُرفع إلى '
              'Google Drive/ديون إن كان حسابك مربوطًا، '
              'ويصلك إشعار عند البدء والانتهاء.',
              style: TextStyle(color: Colors.grey, fontSize: 12.5, height: 1.6),
            ),
          ),
          const SizedBox(height: 14),
          LegacyImportButton(
              customers: widget.customers,
              onImport: widget.onImport,
              filled: true),
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text(
              'عندك بيانات في تطبيقك الأول؟ اختر ملف قاعدة بياناته '
              '(SQLite أو JSON أو CSV) فتظهر معاينة بالزبائن والديون، '
              'ثم تُدمج هنا وتكمل عليها — مع نسخة أمان قبل الاستيراد.',
              style: TextStyle(color: Colors.grey, fontSize: 12.5, height: 1.6),
            ),
          ),
          const SizedBox(height: 10),
          FilledButton.tonalIcon(
            onPressed: _busy
                ? null
                : () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => BackupListScreen(
                          customers: widget.customers,
                          onImport: widget.onImport,
                        ),
                      ),
                    ),
            icon: const Icon(Icons.folder_open_outlined),
            label: const Text('ملفات قاعدة البيانات — اختر نسخة لاسترجاعها'),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _busy ? null : () => _restore(fromDrive: false),
            icon: const Icon(Icons.folder_outlined),
            label: const Text('استرجاع أحدث نسخة من الجهاز (DB/ديون)'),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _busy ? null : () => _restore(fromDrive: true),
            icon: const Icon(Icons.cloud_download_outlined),
            label: const Text('استرجاع أحدث نسخة من Google Drive'),
          ),
          if (_busy) ...[
            const SizedBox(height: 16),
            const Center(child: CircularProgressIndicator()),
          ],
        ],
      ),
    );
  }
}
