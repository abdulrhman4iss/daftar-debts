import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../app/format.dart';
import '../models/customer.dart';
import '../models/entry.dart';
import '../widgets/stat_card.dart';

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

  Future<void> _addEntry(bool isDebt) async {
    final amountCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(isDebt ? 'إضافة دين' : 'تسجيل دفعة'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
              controller: amountCtrl,
              autofocus: true,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'المبلغ')),
          TextField(
              controller: noteCtrl,
              decoration: const InputDecoration(
                  labelText: 'ملاحظة (اختياري) — مثال: أرز وزيت')),
        ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('إلغاء')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('حفظ')),
        ],
      ),
    );
    final amount = double.tryParse(amountCtrl.text.trim());
    if (ok == true && amount != null && amount > 0) {
      setState(() => c.entries.add(Entry(
            amount: amount,
            isDebt: isDebt,
            note: noteCtrl.text.trim(),
            date: DateTime.now(),
          )));
      await widget.onChanged();
    }
  }

  Future<void> _shareStatement() async {
    final b = StringBuffer()
      ..writeln('كشف حساب — ${c.name}')
      ..writeln('التاريخ: ${dateFormat.format(DateTime.now())}')
      ..writeln('------------------------------');
    for (final e in c.entries) {
      b.writeln(
          '${dateFormat.format(e.date)}  ${e.isDebt ? 'دين' : 'دفعة'}  ${fmt(e.amount)}${e.note.isEmpty ? '' : '  (${e.note})'}');
    }
    b
      ..writeln('------------------------------')
      ..writeln('المبلغ الباقي: ${fmt(c.balance)}');
    await Share.share(b.toString(), subject: 'كشف حساب ${c.name}');
  }

  @override
  Widget build(BuildContext context) {
    final entries = [...c.entries]..sort((a, b) => b.date.compareTo(a.date));
    return Scaffold(
      appBar: AppBar(
        title: Text(c.name),
        actions: [
          IconButton(
            icon: const Icon(Icons.share),
            tooltip: 'مشاركة كشف الحساب',
            onPressed: _shareStatement,
          ),
        ],
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: StatCard(
            title: 'المبلغ الباقي على ${c.name}',
            value: fmt(c.balance),
            icon: Icons.receipt_long,
            color: c.balance > 0 ? Colors.red : Colors.green,
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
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
                icon: const Icon(Icons.payments),
                label: const Text('تسجيل دفعة'),
              ),
            ),
          ]),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: entries.isEmpty
              ? const Center(child: Text('لا توجد حركات بعد'))
              : ListView.builder(
                  itemCount: entries.length,
                  itemBuilder: (_, i) {
                    final e = entries[i];
                    return ListTile(
                      leading: Icon(
                        e.isDebt ? Icons.arrow_upward : Icons.arrow_downward,
                        color: e.isDebt ? Colors.red : Colors.green,
                      ),
                      title: Text('${e.isDebt ? 'دين' : 'دفعة'}: ${fmt(e.amount)}'),
                      subtitle: Text(
                          '${dateFormat.format(e.date)}${e.note.isEmpty ? '' : ' — ${e.note}'}'),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () async {
                          setState(() => c.entries.remove(e));
                          await widget.onChanged();
                        },
                      ),
                    );
                  },
                ),
        ),
      ]),
    );
  }
}
