import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../app/format.dart';
import '../models/customer.dart';
import '../services/legacy_import.dart';
import '../services/notification_service.dart';

/// زر «استيراد من التطبيق القديم»: يختار صاحب المحل ملف قاعدة
/// بيانات تطبيقه الأول (SQLite أو JSON أو CSV)، فتظهر معاينة بعدد
/// الزبائن والديون، وبعد التأكيد تُدمج البيانات مع نسخة أمان قبلها.
class LegacyImportButton extends StatefulWidget {
  const LegacyImportButton({
    super.key,
    required this.customers,
    required this.onImport,
    this.filled = false,
  });
  final List<Customer> customers;
  final Future<void> Function(List<Customer>)? onImport;
  final bool filled;

  @override
  State<LegacyImportButton> createState() => _LegacyImportButtonState();
}

class _LegacyImportButtonState extends State<LegacyImportButton> {
  bool _busy = false;

  void _msg(String text, {bool long = false}) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(text),
        duration: Duration(seconds: long ? 10 : 5),
      ));
    }
  }

  Future<void> _pick() async {
    setState(() => _busy = true);
    try {
      final picked = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['db', 'sqlite', 'sqlite3', 'json', 'csv'],
        withData: true,
      );
      final file = picked?.files.single;
      if (file == null) return;
      final bytes = file.bytes;
      if (bytes == null) {
        _msg('تعذر قراءة الملف، جرّب نسخه إلى الجهاز أولًا.', long: true);
        return;
      }
      final preview = await LegacyImportService.parse(file.name, bytes);
      if (!mounted) return;
      final sure = await _previewDialog(preview);
      if (!sure || !mounted) return;
      final result =
          await LegacyImportService.apply(preview, widget.customers);
      if (!mounted) return;
      if (result.ok && result.customers != null) {
        await widget.onImport?.call(result.customers!);
        _msg(
          '✅ تم الاستيراد من التطبيق القديم\n'
          'زبائن جدد: ${result.addedCustomers}، '
          'دُمج مع موجود: ${result.mergedCustomers}، '
          'حركات أُضيفت: ${result.addedEntries}'
          '${result.skippedDuplicates == 0 ? '' : '، مكررة تُخطيت: ${result.skippedDuplicates}'}'
          '${result.safetyPath == null ? '' : '\nنسخة أمان قبل الاستيراد: ${result.safetyPath}'}',
          long: true,
        );
      } else {
        _msg('⚠️ تعذر الاستيراد\n${result.reason ?? ''}', long: true);
      }
    } catch (e) {
      await NotificationService.importFailed('ملف التطبيق القديم',
          reason: e.toString());
      _msg('⚠️ تعذر قراءة الملف\n$e', long: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool> _previewDialog(LegacyImportPreview p) async {
    final sample = p.customers.take(5).map((c) =>
        '• ${c.name} — ${c.entries.length} حركة، '
        'الباقي ${fmt(c.balance)}');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('معاينة الاستيراد من التطبيق القديم'),
        content: SingleChildScrollView(
          child: Text(
            'الملف: ${p.fileName} (${p.format})\n\n'
            '👥 الزبائن: ${p.customers.length}\n'
            '🧾 الحركات: ${p.entriesCount} '
            '(ديون: ${p.debtsCount})\n'
            '💰 إجمالي المتبقي: ${fmt(p.totalRemaining)}\n\n'
            '${sample.join('\n')}'
            '${p.customers.length > 5 ? '\n…وغيرهم' : ''}\n\n'
            'سيُدمج مع بياناتك الحالية بدون تكرار قدر الإمكان '
            '(نفس الرقم أو الاسم = نفس الزبون)، '
            'وستُحفظ نسخة أمان قبل الاستيراد.'
            '${p.warnings.isEmpty ? '' : '\n\n⚠️ ${p.warnings.join('\n')}'}',
            style: const TextStyle(height: 1.6),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('إلغاء')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('استيراد ودمج')),
        ],
      ),
    );
    return ok ?? false;
  }

  @override
  Widget build(BuildContext context) {
    const label = Text('استيراد من التطبيق القديم',
        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900));
    const icon = Icon(Icons.move_to_inbox_outlined);
    if (widget.filled) {
      return SizedBox(
        width: double.infinity,
        height: 54,
        child: FilledButton.tonalIcon(
          onPressed: _busy ? null : _pick,
          icon: icon,
          label: label,
        ),
      );
    }
    return ListTile(
      leading: icon,
      title: label,
      subtitle: const Text(
          'اختر ملف قاعدة بيانات تطبيقك الأول (SQLite أو JSON أو CSV) '
          'فتنتقل زبائنك وديونك هنا وتكمل عليها'),
      onTap: _busy ? null : _pick,
      trailing: _busy
          ? const SizedBox(
              width: 20, height: 20, child: CircularProgressIndicator())
          : null,
    );
  }
}
