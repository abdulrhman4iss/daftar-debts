import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../app/format.dart';
import '../app/theme.dart';
import '../models/customer.dart';
import '../models/entry.dart';
import '../models/recurring.dart';
import '../services/recurring_service.dart';
import '../services/sms_service.dart';
import '../widgets/customer_dialogs.dart';

/// التكرار التلقائي: قوالب مبالغ تتكرر على عميل كل فترة.
class RecurringScreen extends StatefulWidget {
  const RecurringScreen(
      {super.key, required this.customers, required this.onChanged});
  final List<Customer> customers;
  final Future<void> Function() onChanged;
  @override
  State<RecurringScreen> createState() => _RecurringScreenState();
}

class _RecurringScreenState extends State<RecurringScreen> {
  List<RecurringTemplate> templates = [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    RecurringService.load().then((v) {
      if (mounted) {
        setState(() {
          templates = v;
          loading = false;
        });
      }
    });
  }

  Future<void> _saveTemplates() => RecurringService.save(templates);

  Future<void> _add() async {
    if (widget.customers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('أضف عميلًا أولًا ثم أنشئ قالب تكرار له')),
      );
      return;
    }
    final amountCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    final daysCtrl = TextEditingController(text: '30');
    var customer = widget.customers.first;
    var isDebt = true;
    var monthly = true;
    var category = daftarCategories.first;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('قالب تكرار جديد'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              DropdownButtonFormField<Customer>(
                value: customer,
                decoration: const InputDecoration(
                  labelText: 'العميل',
                  prefixIcon: Icon(Icons.person_outline),
                ),
                items: [
                  for (final c in widget.customers)
                    DropdownMenuItem(value: c, child: Text(c.name)),
                ],
                onChanged: (v) =>
                    setLocal(() => customer = v ?? widget.customers.first),
              ),
              const SizedBox(height: 14),
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(
                      value: true,
                      icon: Icon(Icons.arrow_upward),
                      label: Text('دين')),
                  ButtonSegment(
                      value: false,
                      icon: Icon(Icons.arrow_downward),
                      label: Text('دفعة')),
                ],
                selected: {isDebt},
                onSelectionChanged: (s) => setLocal(() => isDebt = s.first),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: amountCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'المبلغ',
                  prefixIcon: Icon(Icons.payments_outlined),
                ),
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                value: category,
                decoration: const InputDecoration(
                  labelText: 'التصنيف',
                  prefixIcon: Icon(Icons.category_outlined),
                ),
                items: [
                  for (final c in daftarCategories)
                    DropdownMenuItem(value: c, child: Text(c)),
                ],
                onChanged: (v) =>
                    setLocal(() => category = v ?? daftarCategories.first),
              ),
              const SizedBox(height: 14),
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: true, label: Text('شهريًا')),
                  ButtonSegment(value: false, label: Text('كل كم يوم')),
                ],
                selected: {monthly},
                onSelectionChanged: (s) => setLocal(() => monthly = s.first),
              ),
              if (!monthly) ...[
                const SizedBox(height: 14),
                TextField(
                  controller: daysCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'كل كم يوم؟',
                    prefixIcon: Icon(Icons.calendar_month_outlined),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              TextField(
                controller: noteCtrl,
                decoration: const InputDecoration(
                  labelText: 'ملاحظة (اختياري)',
                  prefixIcon: Icon(Icons.note_outlined),
                ),
              ),
            ]),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('إلغاء')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('حفظ القالب')),
          ],
        ),
      ),
    );
    final amount = double.tryParse(
        amountCtrl.text.trim().replaceAll(',', '').replaceAll('٬', ''));
    if (ok != true || amount == null || amount <= 0) return;
    final days = int.tryParse(daysCtrl.text.trim()) ?? 30;
    setState(() => templates.add(RecurringTemplate(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          customerId: customer.id,
          customerName: customer.name,
          amount: amount,
          isDebt: isDebt,
          category: category,
          note: noteCtrl.text.trim(),
          intervalDays: days < 1 ? 1 : days,
          monthly: monthly,
        )));
    await _saveTemplates();
  }

  Future<void> _apply(RecurringTemplate t) async {
    Customer? customer;
    for (final c in widget.customers) {
      if (c.id == t.customerId) customer = c;
    }
    if (customer == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('العميل لم يعد موجودًا — احذف هذا القالب')),
      );
      return;
    }
    final entry = Entry(
      amount: t.amount,
      isDebt: t.isDebt,
      note: t.note.isEmpty ? 'تكرار تلقائي' : t.note,
      date: DateTime.now(),
      category: t.category,
    );
    customer.entries.add(entry);
    t.lastApplied = DateTime.now();
    HapticFeedback.lightImpact();
    await widget.onChanged();
    await _saveTemplates();
    await SmsService.notifyEntry(context, customer, entry);
    if (mounted) {
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(
                'تم تطبيق ${fmt(t.amount)} على ${customer.name} ✅')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('التكرار التلقائي')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _add,
        icon: const Icon(Icons.add),
        label: const Text('قالب جديد'),
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(children: [
                      const Icon(Icons.autorenew_rounded,
                          color: Colors.deepOrange, size: 30),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text(
                          'أنشئ قالبًا لمبلغ يتكرر على عميل، وطبّقه بضغطة '
                          '«تطبيق الآن». التطبيق التلقائي في الخلفية مع '
                          'الإشعارات يأتي في مرحلة قادمة.',
                          style: TextStyle(height: 1.5),
                        ),
                      ),
                    ]),
                  ),
                ),
                const SizedBox(height: 14),
                if (templates.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(32),
                    child: Text(
                      'لا توجد قوالب تكرار بعد.\nمثال: دين شهري ثابت لعميل دائم.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                for (final t in templates)
                  Card(
                    margin: const EdgeInsets.symmetric(vertical: 6),
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: (t.isDebt ? Colors.red : Colors.green)
                            .withValues(alpha: 0.12),
                        child: Icon(
                          t.isDebt
                              ? Icons.arrow_upward
                              : Icons.arrow_downward,
                          color: t.isDebt
                              ? daftarDebtColor(context)
                              : daftarPaidColor(context),
                          size: 19,
                        ),
                      ),
                      title: Text(
                        '${t.customerName} — ${fmt(t.amount)}',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      subtitle: Text(
                        '${t.isDebt ? 'دين' : 'دفعة'} • ${t.periodLabel} • ${t.category}'
                        '${t.note.isEmpty ? '' : ' • ${t.note}'}\n'
                        '${t.lastApplied == null ? 'لم يُطبق بعد' : 'آخر تطبيق ${dateFormat.format(t.lastApplied!)} • القادم ${dateFormat.format(t.nextDue!)}'}',
                      ),
                      isThreeLine: true,
                      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                        IconButton(
                          icon: const Icon(Icons.play_circle_fill_rounded,
                              color: Colors.deepOrange),
                          tooltip: 'تطبيق الآن',
                          onPressed: () => _apply(t),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline),
                          tooltip: 'حذف القالب',
                          onPressed: () async {
                            final sure = await confirmDialog(
                              context,
                              title: 'حذف القالب؟',
                              message:
                                  'قالب ${t.customerName} بمبلغ ${fmt(t.amount)}',
                            );
                            if (sure) {
                              setState(() => templates.remove(t));
                              await _saveTemplates();
                            }
                          },
                        ),
                      ]),
                    ),
                  ),
              ],
            ),
    );
  }
}
