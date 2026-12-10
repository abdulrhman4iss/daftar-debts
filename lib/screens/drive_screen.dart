import 'package:flutter/material.dart';
import '../models/customer.dart';
import '../services/backup_service.dart';
import '../services/drive_service.dart';
import '../widgets/backup_countdown_card.dart';
import '../widgets/customer_dialogs.dart';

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
    if (mounted) {
      setState(() {
        _email = user?.email;
        _localDir = dir;
        _lastBackup = last;
      });
    }
  }

  void _msg(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(text)));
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
    _msg(r.ok
        ? 'حُفظت النسخة ${r.fileName}'
            '${r.localPath != null ? '\n${r.localPath}' : ''}'
            '${r.driveUploaded ? '\nورُفعت إلى Google Drive/ديون ☁️' : '\nلم تُرفع إلى Drive (غير مربوط)'}'
        : 'تعذر حفظ النسخة');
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
    final restored = fromDrive
        ? await BackupService.restoreFromDrive()
        : await BackupService.restoreLatestLocal();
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
