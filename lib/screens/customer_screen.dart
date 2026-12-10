import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../app/format.dart';
import '../app/theme.dart';
import '../models/customer.dart';
import '../models/entry.dart';
import '../services/statement_service.dart';
import '../widgets/customer_dialogs.dart';

class CustomerScreen extends StatefulWidget {
  const CustomerScreen(
      {super.key, required this.customer, required this.onChanged});
  final Customer customer;
  final Future<void> Function() onChanged;
  @override
  State<CustomerScreen> createState() => _CustomerScreenState();
}

class _CustomerScreenState extends State<CustomerScreen> {
  Customer get c => widget.customer;
  bool _pdfBusy = false;

  Future<void> _addEntry(bool isDebt) async {
    final amountCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isDebt ? 'إضافة دين' : 'تسجيل دفعة'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
            controller: amountCtrl,
            autofocus: true,
            keyboardType:
                const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'المبلغ',
              prefixIcon: Icon(Icons.payments_outlined),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final v in [500, 1000, 2000, 5000, 10000])
                ActionChip(
                  label: Text(fmt(v.toDouble())),
                  onPressed: () => amountCtrl.text = '$v',
                ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: noteCtrl,
            decoration: const InputDecoration(
              labelText: 'ملاحظة (اختياري) — مثال: أرز وزيت',
              prefixIcon: Icon(Icons.note_outlined),
            ),
          ),
        ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('إلغاء')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('حفظ')),
        ],
      ),
    );
    final amount = double.tryParse(
        amountCtrl.text.trim().replaceAll(',', '').replaceAll('٬', ''));
    if (ok == true && amount != null && amount > 0) {
      setState(() => c.entries.add(Entry(
            amount: amount,
            isDebt: isDebt,
            note: noteCtrl.text.trim(),
            date: DateTime.now(),
          )));
      HapticFeedback.lightImpact();
      await widget.onChanged();
    }
  }

  void _textStatementSheet() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 4, 20, 8),
            child: Text('كشف حساب نصي — اختر طريقة الإرسال',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          ),
          ListTile(
            leading: const Icon(Icons.chat_outlined, color: Colors.green),
            title: const Text('واتساب'),
            subtitle: Text(c.phone.isEmpty
                ? 'اختر الزبون من واتساب'
                : 'إلى ${c.phone} مباشرة'),
            onTap: () {
              Navigator.pop(ctx);
              StatementService.whatsapp(c);
            },
          ),
          ListTile(
            leading: const Icon(Icons.sms_outlined, color: Colors.blue),
            title: const Text('رسالة SMS'),
            onTap: () {
              Navigator.pop(ctx);
              StatementService.sms(c);
            },
          ),
          ListTile(
            leading: const Icon(Icons.copy_outlined),
            title: const Text('نسخ النص'),
            subtitle: const Text('الصقه في أي مكان'),
            onTap: () {
              Navigator.pop(ctx);
              StatementService.copy(context, c);
            },
          ),
          ListTile(
            leading: const Icon(Icons.share_outlined),
            title: const Text('مشاركة…'),
            onTap: () {
              Navigator.pop(ctx);
              StatementService.shareText(c);
            },
          ),
          const SizedBox(height: 8),
        ]),
      ),
    );
  }

  Future<void> _pdf() async {
    setState(() => _pdfBusy = true);
    try {
      await StatementService.sharePdf(c);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('تعذر إنشاء PDF — جرّب الكشف النصي')),
        );
      }
    } finally {
      if (mounted) setState(() => _pdfBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final entries = [...c.entries]..sort((a, b) => b.date.compareTo(a.date));
    final totalDebt =
        c.entries.where((e) => e.isDebt).fold(0.0, (s, e) => s + e.amount);
    final totalPay =
        c.entries.where((e) => !e.isDebt).fold(0.0, (s, e) => s + e.amount);
    return Scaffold(
      appBar: AppBar(
        title: Text(c.name),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            tooltip: 'تعديل الزبون',
            onPressed: () => showCustomerDialog(context,
                existing: c,
                onSave: (_) {
                  setState(() {});
                  widget.onChanged();
                }),
          ),
        ],
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: c.balance > 0
                    ? [const Color(0xFFFF9800), daftarDeepOrange]
                    : [const Color(0xFF66BB6A), const Color(0xFF2E7D32)],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(28),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  c.balance > 0 ? 'المبلغ الباقي على ${c.name}' : 'مسدد بالكامل 🎉',
                  style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.92),
                      fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                Text(fmt(c.balance),
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 38,
                        fontWeight: FontWeight.w900)),
                const SizedBox(height: 6),
                Text(
                  'مجموع الديون ${fmt(totalDebt)} • مجموع الدفعات ${fmt(totalPay)}'
                  '${c.phone.isEmpty ? '' : ' • ${c.phone}'}',
                  style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.9),
                      fontSize: 13),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
          child: Row(children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: () => _addEntry(true),
                icon: const Icon(Icons.add),
                label: const Text('إضافة دين'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.tonalIcon(
                onPressed: () => _addEntry(false),
                icon: const Icon(Icons.payments_outlined),
                label: const Text('تسجيل دفعة'),
              ),
            ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Row(children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _textStatementSheet,
                icon: const Icon(Icons.receipt_long_outlined),
                label: const Text('كشف نصي'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _pdfBusy ? null : _pdf,
                icon: _pdfBusy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.picture_as_pdf_outlined),
                label: const Text('كشف PDF'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                ),
              ),
            ),
          ]),
        ),
        const SizedBox(height: 14),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 20),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text('سجل الحركات',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          ),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: entries.isEmpty
              ? const Center(child: Text('لا توجد حركات بعد'))
              : ListView.builder(
                  padding: const EdgeInsets.only(bottom: 24),
                  itemCount: entries.length,
                  itemBuilder: (_, i) {
                    final e = entries[i];
                    return Card(
                      margin: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 4),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor:
                              (e.isDebt ? Colors.red : Colors.green)
                                  .withValues(alpha: 0.12),
                          child: Icon(
                            e.isDebt
                                ? Icons.arrow_upward
                                : Icons.arrow_downward,
                            color: e.isDebt
                                ? Colors.red.shade600
                                : Colors.green.shade600,
                            size: 19,
                          ),
                        ),
                        title: Text(
                            '${e.isDebt ? 'دين' : 'دفعة'}: ${fmt(e.amount)}',
                            style:
                                const TextStyle(fontWeight: FontWeight.w800)),
                        subtitle: Text(
                            '${dateFormat.format(e.date)}${e.note.isEmpty ? '' : ' — ${e.note}'}'),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline),
                          tooltip: 'حذف الحركة',
                          onPressed: () async {
                            final ok = await confirmDialog(
                              context,
                              title: 'حذف الحركة؟',
                              message:
                                  '${e.isDebt ? 'دين' : 'دفعة'} بمبلغ ${fmt(e.amount)} بتاريخ ${dateFormat.format(e.date)}',
                            );
                            if (ok) {
                              setState(() => c.entries.remove(e));
                              await widget.onChanged();
                            }
                          },
                        ),
                      ),
                    );
                  },
                ),
        ),
      ]),
    );
  }
}
