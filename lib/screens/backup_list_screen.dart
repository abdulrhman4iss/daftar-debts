import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/customer.dart';
import '../services/backup_files.dart';
import '../services/backup_service.dart';
import '../services/drive_service.dart';
import '../widgets/customer_dialogs.dart';

/// قائمة ملفات قاعدة البيانات/النسخ الاحتياطية مرتبة بالتاريخ
/// واليوم، محليًا في DB/ديون ومن Google Drive/ديون.
/// الضغط على أي ملف يعرض تأكيدًا ثم يسترجع محتوى التطبيق
/// كاملًا إلى تلك النسخة بالضبط.
class BackupListScreen extends StatefulWidget {
  const BackupListScreen({super.key, required this.customers, this.onImport});
  final List<Customer> customers;
  final Future<void> Function(List<Customer>)? onImport;
  @override
  State<BackupListScreen> createState() => _BackupListScreenState();
}

class _BackupListScreenState extends State<BackupListScreen> {
  List<LocalBackupInfo> _local = [];
  List<DriveBackupInfo> _drive = [];
  String? _driveError;
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final local = await BackupService.localBackups();
    final drive = await BackupService.driveBackups();
    if (!mounted) return;
    setState(() {
      _local = local;
      _drive = drive.files;
      _driveError = drive.error == null
          ? null
          : '${drive.error!.reason ?? 'تعذر جلب نسخ Google Drive.'}'
              '\n${drive.error!.action ?? ''}';
      _loading = false;
    });
  }

  void _msg(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(text)));
    }
  }

  Future<void> _restoreFile({
    required String fileName,
    required String whenLabel,
    required Future<RestoreResult> Function() run,
  }) async {
    final sure = await confirmDialog(context,
        title: 'استرجاع هذه النسخة؟',
        message: 'سيتحول محتوى التطبيق كاملًا (الزبائن والديون '
            'والإعدادات) إلى ما في هذا الملف بالضبط:\n\n'
            '$fileName\n$whenLabel\n\n'
            'وقبل الاستبدال تُحفظ نسخة أمان من حالتك الحالية '
            'في DB/ديون حتى تقدر ترجع لها.',
        confirmLabel: 'استرجاع');
    if (!sure || !mounted) return;
    setState(() => _busy = true);
    final result = await run();
    if (!mounted) return;
    setState(() => _busy = false);
    if (!result.ok || result.customers == null) {
      _msg('تعذر الاسترجاع ⚠️ ${result.reason ?? ''}');
      return;
    }
    await widget.onImport?.call(result.customers!);
    _msg('تم الاسترجاع ✅ صار التطبيق كما في $fileName'
        '${result.safetyPath == null ? '' : '\nنسخة الأمان: ${result.safetyPath}'}');
    if (mounted) Navigator.pop(context);
  }

  String _dayLabel(DateTime t) =>
      '${DateFormat('EEEE', 'ar').format(t)} ${DateFormat('yyyy-MM-dd').format(t)}';

  String _timeLabel(DateTime t) => DateFormat('hh:mm a', 'ar').format(t);

  Map<String, List<T>> _groupBy<T>(
      List<T> items, String Function(T) keyOf) {
    final out = <String, List<T>>{};
    for (final item in items) {
      out.putIfAbsent(keyOf(item), () => []).add(item);
    }
    return out;
  }

  Widget _sectionTitle(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
        child: Text(text,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
      );

  Widget _dayTitle(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 12, 4, 6),
        child: Text(text,
            style: TextStyle(
                fontWeight: FontWeight.w800,
                color: Theme.of(context).colorScheme.primary)),
      );

  @override
  Widget build(BuildContext context) {
    final localGroups =
        _groupBy(_local, (f) => _dayLabel(f.modified));
    final driveGroups = _groupBy(
        _drive,
        (f) => f.dayFolder.isNotEmpty
            ? f.dayFolder.replaceAll('_', ' — ')
            : _dayLabel(f.modified ?? DateTime.now()));
    return Scaffold(
      appBar: AppBar(
        title: const Text('ملفات قاعدة البيانات'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'تحديث القائمة',
            onPressed: _loading || _busy ? null : _load,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                const Text(
                  'اضغط على أي ملف لاسترجاع التطبيق كاملًا إلى '
                  'تلك النسخة بالضبط. النسخ مرتبة من الأحدث، '
                  'ومقسمة بالتاريخ واليوم.',
                  style: TextStyle(height: 1.6),
                ),
                if (_busy) ...[
                  const SizedBox(height: 16),
                  const Center(child: CircularProgressIndicator()),
                ],
                _sectionTitle('📁 داخل الجهاز — DB/ديون'),
                if (_local.isEmpty)
                  const Text('لا توجد ملفات نسخ داخل الجهاز بعد.'),
                for (final group in localGroups.entries) ...[
                  _dayTitle(group.key),
                  for (final f in group.value)
                    Card(
                      child: ListTile(
                        leading: const Icon(Icons.description_outlined),
                        title: Text(f.name),
                        subtitle:
                            Text('الساعة ${_timeLabel(f.modified)}\n${f.path}'),
                        isThreeLine: true,
                        trailing: const Icon(Icons.restore_rounded),
                        onTap: _busy
                            ? null
                            : () => _restoreFile(
                                  fileName: f.name,
                                  whenLabel:
                                      '${_dayLabel(f.modified)} — ${_timeLabel(f.modified)}',
                                  run: () => BackupService.restoreLocalFile(
                                      f, widget.customers),
                                ),
                      ),
                    ),
                ],
                _sectionTitle('☁️ Google Drive — مجلد ديون'),
                if (_driveError != null)
                  Text(_driveError!,
                      style: const TextStyle(height: 1.6)),
                if (_driveError == null && _drive.isEmpty)
                  const Text('لا توجد ملفات نسخ في Google Drive/ديون بعد.'),
                for (final group in driveGroups.entries) ...[
                  _dayTitle(group.key),
                  for (final f in group.value)
                    Card(
                      child: ListTile(
                        leading: const Icon(Icons.cloud_outlined),
                        title: Text(f.name),
                        subtitle: Text([
                          if (f.modified != null)
                            'الساعة ${_timeLabel(f.modified!)}',
                          if (f.sizeBytes != null)
                            '${(f.sizeBytes! / 1024).toStringAsFixed(1)} KB',
                        ].join(' — ')),
                        trailing: const Icon(Icons.restore_rounded),
                        onTap: _busy
                            ? null
                            : () => _restoreFile(
                                  fileName: f.name,
                                  whenLabel: group.key,
                                  run: () => BackupService.restoreDriveFile(
                                      f, widget.customers),
                                ),
                      ),
                    ),
                ],
              ],
            ),
    );
  }
}
