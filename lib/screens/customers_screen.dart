import 'package:flutter/material.dart';
import '../app/stats.dart';
import '../models/customer.dart';
import '../widgets/customer_dialogs.dart';
import '../services/sms_service.dart';
import '../widgets/customer_tile.dart';

enum CustomerFilter { all, debt, paid, late, today }

extension on CustomerFilter {
  String get label => switch (this) {
        CustomerFilter.all => 'الكل',
        CustomerFilter.debt => 'عليهم ديون',
        CustomerFilter.paid => 'سددوا',
        CustomerFilter.late => 'متأخرين',
        CustomerFilter.today => 'نشطين اليوم',
      };
}

class CustomersScreen extends StatefulWidget {
  const CustomersScreen({
    super.key,
    required this.customers,
    required this.onOpenCustomer,
    required this.onChanged,
  });

  final List<Customer> customers;
  final ValueChanged<Customer> onOpenCustomer;
  final Future<void> Function() onChanged;

  @override
  State<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends State<CustomersScreen> {
  String query = '';
  CustomerFilter filter = CustomerFilter.all;

  bool _matches(Customer c) {
    final q = query.trim();
    if (q.isNotEmpty && !c.name.contains(q) && !c.phone.contains(q)) {
      return false;
    }
    return switch (filter) {
      CustomerFilter.all => true,
      CustomerFilter.debt => c.balance > 0,
      CustomerFilter.paid => c.balance <= 0,
      CustomerFilter.late => isLate(c),
      CustomerFilter.today => activeToday(c),
    };
  }

  Future<void> _add() async {
    await showCustomerDialog(context, onSave: (c) async {
      setState(() => widget.customers.add(c));
      await widget.onChanged();
      final r = await SmsService.notifyNewCustomer(context, c);
      final msg = SmsService.feedback(r, c.name);
      if (msg != null && mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(msg)));
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final shown = widget.customers.where(_matches).toList()
      ..sort((a, b) => b.balance.compareTo(a.balance));
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: Row(children: [
          const Expanded(
            child: Text('العملاء',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
          ),
          FilledButton.icon(
            onPressed: _add,
            icon: const Icon(Icons.person_add_alt_1, size: 19),
            label: const Text('عميل جديد'),
          ),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
        child: SearchBar(
          hintText: 'ابحث بالاسم أو رقم الجوال…',
          leading: const Icon(Icons.search),
          elevation: const WidgetStatePropertyAll(0),
          onChanged: (v) => setState(() => query = v),
        ),
      ),
      SizedBox(
        height: 56,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          children: [
            for (final f in CustomerFilter.values)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 10),
                child: ChoiceChip(
                  label: Text(f.label),
                  selected: filter == f,
                  onSelected: (_) => setState(() => filter = f),
                ),
              ),
          ],
        ),
      ),
      Expanded(
        child: shown.isEmpty
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.people_outline,
                          size: 64,
                          color: Theme.of(context)
                              .colorScheme
                              .onSurfaceVariant
                              .withValues(alpha: 0.5)),
                      const SizedBox(height: 14),
                      const Text(
                        'لا يوجد عملاء مطابقين\nجرّب فلترًا آخر أو أضف عميلًا جديدًا',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 16),
                      ),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        onPressed: _add,
                        icon: const Icon(Icons.person_add_alt_1),
                        label: const Text('أضف أول عميل'),
                      ),
                    ],
                  ),
                ),
              )
            : ListView.builder(
                padding: const EdgeInsets.only(bottom: 120),
                itemCount: shown.length,
                itemBuilder: (_, i) {
                  final c = shown[i];
                  return CustomerTile(
                    customer: c,
                    onTap: () => widget.onOpenCustomer(c),
                    onEdit: () => showCustomerDialog(
                      context,
                      existing: c,
                      onSave: (_) {
                        setState(() {});
                        widget.onChanged();
                      },
                    ),
                    onDelete: () async {
                      final ok = await confirmDialog(
                        context,
                        title: 'حذف ${c.name}؟',
                        message:
                            'سيُحذف العميل وكل معاملاته نهائيًا. متأكد؟',
                      );
                      if (ok) {
                        setState(() => widget.customers.remove(c));
                        await widget.onChanged();
                      }
                    },
                  );
                },
              ),
      ),
    ]);
  }
}
