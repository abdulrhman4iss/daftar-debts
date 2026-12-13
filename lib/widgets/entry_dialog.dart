import 'package:flutter/material.dart';
import '../app/format.dart';
import '../models/entry.dart';

/// حوار إضافة مبلغ: دين أو دفعة مع تصنيف ومبالغ سريعة.
/// يرجع الحركة الجاهزة أو null عند الإلغاء.
Future<Entry?> showEntryDialog(
  BuildContext context, {
  bool initialIsDebt = true,
  bool allowTypeChoice = false,
  String? customerName,
}) async {
  final amountCtrl = TextEditingController();
  final noteCtrl = TextEditingController();
  var isDebt = initialIsDebt;
  var category = daftarCategories.first;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setLocal) => AlertDialog(
        title: Text(customerName == null
            ? 'إضافة مبلغ'
            : 'إضافة مبلغ — $customerName'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (allowTypeChoice) ...[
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
            ],
            TextField(
              controller: amountCtrl,
              autofocus: true,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: isDebt ? 'مبلغ الدين' : 'مبلغ الدفعة',
                prefixIcon: const Icon(Icons.payments_outlined),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final v in [500, 1000, 2000, 5000, 10000])
                  ActionChip(
                    label: Text(fmt(v.toDouble())),
                    onPressed: () => amountCtrl.text = '$v',
                  ),
              ],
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
            TextField(
              controller: noteCtrl,
              decoration: const InputDecoration(
                labelText: 'ملاحظة (اختياري) — مثال: منتج أو خدمة',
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
              child: const Text('حفظ')),
        ],
      ),
    ),
  );
  final amount = double.tryParse(
      amountCtrl.text.trim().replaceAll(',', '').replaceAll('٬', ''));
  if (ok != true || amount == null || amount <= 0) return null;
  return Entry(
    amount: amount,
    isDebt: isDebt,
    note: noteCtrl.text.trim(),
    date: DateTime.now(),
    category: category,
  );
}
