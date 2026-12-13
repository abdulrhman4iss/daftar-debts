import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/customer.dart';
import '../services/backup_files.dart';
import '../services/backup_service.dart';
import '../services/system_file_picker.dart';
import '../widgets/customer_dialogs.dart';

/// ملفات قاعدة البيانات — محلية فقط في DB/ديون، بلا Google Drive.
///
/// العرض مجمّع حسب اليوم والتاريخ: كل مجموعة يوم (مثلًا
/// «الجمعة 11-12-2026») تُفتح بالضغط عليها فتظهر ملفات ذلك اليوم.
/// فوقها بحث نصي وفلتر بالتاريخ (منتقي تاريخ) وفلتر باسم اليوم
/// وزر «الكل» لإلغاء الفلاتر.
///
/// الاسترجاع من داخل التطبيق بطريقتين:
/// 1. الضغط على ملف في يومه: تأكيد ثم يتحول التطبيق كاملًا
///    إلى تلك النسخة، بعد حفظ نسخة أمان من الحالة الحالية.
/// 2. زر «استرجاع من الملفات»: يفتح منتقي ملفات النظام فيختار
///    صاحب النشاط التجاري أي ملف نسخة (من DB/ديون أو غيره) ثم تأكيد واسترجاع.
///
/// زر «كشف — ملفات DB» في الأعلى يفتح مجلد DB/ديون في مدير
/// ملفات النظام، حتى يرفع صاحب النشاط التجاري الملف بنفسه إلى Drive
/// أو أي مكان، ويسترجعه لاحقًا بنفسه من داخل التطبيق.
class BackupListScreen extends StatefulWidget {
  const BackupListScreen({
    super.key,
    required this.customers,
    this.onImport,
    this.initialDate,
  });
  final List<Customer> customers;
  final Future<void> Function(List<Customer>)? onImport;

  /// بعد عمل نسخة احتياطية يُمرَّر تاريخ اليوم هنا فيُفتح
  /// تلقائيًا وتُنتقل الصفحة إلى مجموعة ذلك اليوم.
  final DateTime? initialDate;

  @override
  State<BackupListScreen> createState() => _BackupListScreenState();
}

class _BackupListScreenState extends State<BackupListScreen> {
  List<LocalBackupInfo> _local = [];
  bool _loading = true;
  bool _busy = false;

  final _queryCtrl = TextEditingController();
  String _query = '';
  DateTime? _selectedDate;
  String? _dayName; // اسم اليوم بالعربية، مثل «الجمعة»
  String? _expandedKey; // مفتاح مجموعة اليوم المفتوحة yyyy-MM-dd

  static const _weekDays = [
    'السبت',
    'الأحد',
    'الاثنين',
    'الثلاثاء',
    'الأربعاء',
    'الخميس',
    'الجمعة',
  ];

  @override
  void initState() {
    super.initState();
    if (widget.initialDate != null) {
      _expandedKey = _dateKey(widget.initialDate!);
      _selectedDate = widget.initialDate;
    }
    _load();
  }

  @override
  void dispose() {
    _queryCtrl.dispose();
    super.dispose();
  }

  String _dateKey(DateTime t) => DateFormat('yyyy-MM-dd').format(t);

  String _dayLabel(DateTime t) =>
      '${DateFormat('EEEE', 'ar').format(t)} ${DateFormat('yyyy-MM-dd').format(t)}';

  String _timeLabel(DateTime t) => DateFormat('hh:mm a', 'ar').format(t);

  Future<void> _load() async {
    setState(() => _loading = true);
    final local = await BackupService.localBackups();
    if (!mounted) return;
    setState(() {
      _local = local;
      _loading = false;
    });
  }

  void _msg(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(text)));
    }
  }

  /// مجموعات اليوم بعد تطبيق البحث والفلاتر، مرتبة من الأحدث.
  Map<String, List<LocalBackupInfo>> get _filteredGroups {
    final q = _query.trim();
    final out = <String, List<LocalBackupInfo>>{};
    for (final f in _local) {
      final key = _dateKey(f.modified);
      if (_selectedDate != null && key != _dateKey(_selectedDate!)) continue;
      if (_dayName != null &&
          DateFormat('EEEE', 'ar').format(f.modified) != _dayName) continue;
      if (q.isNotEmpty) {
        final hay = '${f.name} $key ${_dayLabel(f.modified)} ${f.path}';
        if (!hay.contains(q)) continue;
      }
      out.putIfAbsent(key, () => []).add(f);
    }
    // الأحدث أولًا (المفاتيح yyyy-MM-dd فالترتيب الأبجدي يكفي).
    final keys = out.keys.toList()..sort((a, b) => b.compareTo(a));
    return {for (final k in keys) k: out[k]!};
  }

  bool get _hasFilter =>
      _query.trim().isNotEmpty || _selectedDate != null || _dayName != null;

  void _clearFilters() {
    setState(() {
      _query = '';
      _queryCtrl.clear();
      _selectedDate = null;
      _dayName = null;
      _expandedKey = _local.isEmpty ? null : _dateKey(_local.first.modified);
    });
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 1)),
      locale: const Locale('ar'),
    );
    if (picked == null) return;
    setState(() {
      _selectedDate = picked;
      _expandedKey = _dateKey(picked);
    });
  }

  Future<void> _restoreFile({
    required String fileName,
    required String whenLabel,
    required Future<RestoreResult> Function() run,
  }) async {
    final sure = await confirmDialog(context,
        title: 'استرجاع هذه النسخة؟',
        message: 'سيتحول محتوى التطبيق كاملًا (العملاء والديون '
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

  /// «كشف — ملفات DB»: يفتح مجلد DB/ديون في مدير ملفات النظام.
  Future<void> _openInFiles() async {
    final opened = await SystemFilePicker.openBackupFolder();
    if (!mounted) return;
    if (!opened) {
      final dir = await BackupService.localDirLabel();
      _msg('تعذر فتح مدير الملفات تلقائيًا.\n'
          'افتح تطبيق «ملفاتي» ثم التخزين الداخلي ثم:\n$dir');
    }
  }

  /// «استرجاع من الملفات»: منتقي النظام يختار ملف نسخة من أي
  /// مكان (DB/ديون أو غيره)، ثم تأكيد واسترجاع كامل للتطبيق.
  Future<void> _restoreFromFiles() async {
    if (_busy) return;
    final file = await SystemFilePicker.pickBackupFile();
    if (file == null) return; // ألغى الاختيار.
    String raw;
    try {
      raw = utf8.decode(file.bytes);
    } catch (_) {
      _msg('الملف المختار ليس نسخة احتياطية صالحة ⚠️');
      return;
    }
    if (!mounted) return;
    await _restoreFile(
      fileName: file.name,
      whenLabel: 'ملف مختار من الملفات',
      run: () => BackupService.restorePickedBackup(
          file.name, raw, widget.customers),
    );
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final groups = _filteredGroups;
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
                // الأعلى: كشف ملفات DB + استرجاع من الملفات.
                Row(children: [
                  Expanded(
                    child: FilledButton.tonalIcon(
                      onPressed: _busy ? null : _openInFiles,
                      icon: const Icon(Icons.folder_open_outlined),
                      label: const Text('كشف — ملفات DB'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _busy ? null : _restoreFromFiles,
                      icon: const Icon(Icons.file_open_outlined),
                      label: const Text('استرجاع من الملفات'),
                    ),
                  ),
                ]),
                const SizedBox(height: 6),
                const Text(
                  '«كشف» يفتح مجلد DB/ديون في ملفات تلفونك: ارفع أي '
                  'ملف بنفسك إلى Drive أو واتساب أو أي مكان، '
                  'وارجع هنا واسترجعه متى شئت. واضغط على أي ملف '
                  'لاسترجاع التطبيق كاملًا إلى تلك النسخة بالضبط.',
                  style: TextStyle(height: 1.6),
                ),
                const SizedBox(height: 14),
                // البحث.
                TextField(
                  controller: _queryCtrl,
                  decoration: InputDecoration(
                    hintText: 'ابحث باسم الملف أو التاريخ…',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _query.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.clear_rounded),
                            onPressed: () =>
                                setState(() {
                                  _query = '';
                                  _queryCtrl.clear();
                                }),
                          ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onChanged: (v) => setState(() => _query = v),
                ),
                const SizedBox(height: 10),
                // الفلاتر: التاريخ + اليوم + الكل.
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    ActionChip(
                      avatar: const Icon(Icons.calendar_month_outlined,
                          size: 18),
                      label: Text(_selectedDate == null
                          ? 'فلتر بالتاريخ'
                          : '📅 ${_dateKey(_selectedDate!)} ✕'),
                      onPressed: _selectedDate == null
                          ? _pickDate
                          : () => setState(() => _selectedDate = null),
                    ),
                    DropdownButton<String?>(
                      value: _dayName,
                      hint: const Text('فلتر باليوم'),
                      items: [
                        const DropdownMenuItem<String?>(
                            value: null, child: Text('كل الأيام')),
                        for (final d in _weekDays)
                          DropdownMenuItem<String?>(
                              value: d, child: Text(d)),
                      ],
                      onChanged: (v) => setState(() => _dayName = v),
                    ),
                    if (_hasFilter)
                      TextButton.icon(
                        onPressed: _clearFilters,
                        icon: const Icon(Icons.filter_alt_off_outlined),
                        label: const Text('الكل'),
                      ),
                  ],
                ),
                if (_busy) ...[
                  const SizedBox(height: 16),
                  const Center(child: CircularProgressIndicator()),
                ],
                const SizedBox(height: 8),
                if (groups.isEmpty)
                  Text(
                    _local.isEmpty
                        ? 'لا توجد ملفات نسخ في DB/ديون بعد.\n'
                            'اضغط «اعمل نسخة احتياطية الآن» من القائمة '
                            'الجانبية أو الإعدادات.'
                        : 'لا توجد ملفات تطابق البحث/الفلتر.\n'
                            'جرّب يومًا أو تاريخًا آخر، أو اضغط «الكل».',
                    style: const TextStyle(height: 1.7),
                  ),
                for (final entry in groups.entries) ...[
                  Card(
                    child: ExpansionTile(
                      key: ValueKey(
                          '${entry.key}|${_expandedKey == entry.key}'),
                      initiallyExpanded: _expandedKey == entry.key,
                      onExpansionChanged: (open) => setState(() =>
                          _expandedKey = open ? entry.key : null),
                      leading: const Icon(Icons.folder_outlined),
                      title: Text(
                        _dayLabel(entry.value.first.modified),
                        style: const TextStyle(fontWeight: FontWeight.w900),
                      ),
                      subtitle: Text(
                          '${entry.value.length} ${entry.value.length == 1 ? 'ملف' : 'ملفات'} — اضغط لعرض ملفات هذا اليوم'),
                      children: [
                        for (final f in entry.value)
                          ListTile(
                            leading:
                                const Icon(Icons.description_outlined),
                            title: Text(f.name),
                            subtitle: Text(
                                'الساعة ${_timeLabel(f.modified)}\n${f.path}'),
                            isThreeLine: true,
                            trailing:
                                const Icon(Icons.restore_rounded),
                            onTap: _busy
                                ? null
                                : () => _restoreFile(
                                      fileName: f.name,
                                      whenLabel:
                                          '${_dayLabel(f.modified)} — ${_timeLabel(f.modified)}',
                                      run: () =>
                                          BackupService.restoreLocalFile(
                                              f, widget.customers),
                                    ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                ],
              ],
            ),
    );
  }
}
