import 'package:flutter/material.dart';
import '../app/format.dart';
import '../app/stats.dart';
import '../app/theme.dart';
import '../models/customer.dart';

enum ReportKind { totals, details, monthly, categories, accounts }

extension ReportKindLabel on ReportKind {
  String get title => switch (this) {
        ReportKind.totals => 'تقرير - إجمالي المبالغ',
        ReportKind.details => 'تقرير - تفاصيل كل المبالغ',
        ReportKind.monthly => 'تقرير - إجمالي المبالغ شهريًا',
        ReportKind.categories => 'تقرير - إجمالي التصنيفات',
        ReportKind.accounts => 'تقرير - حركة الحسابات',
      };
}

/// تقارير التطبيق القديم بتصميم حديث زجاجي.
class ReportsScreen extends StatelessWidget {
  const ReportsScreen({super.key, required this.customers, required this.kind});
  final List<Customer> customers;
  final ReportKind kind;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(kind.title)),
      body: switch (kind) {
        ReportKind.totals => _totals(context),
        ReportKind.details => _details(context),
        ReportKind.monthly => _monthly(context),
        ReportKind.categories => _categories(context),
        ReportKind.accounts => _accounts(context),
      },
    );
  }

  Widget _hero(String label, double value, {Color? color}) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: color == null
                ? const [daftarOrange, daftarDeepOrange]
                : [color, color.withValues(alpha: 0.75)],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
          borderRadius: BorderRadius.circular(28),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label,
              style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.92),
                  fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Text(fmt(value),
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 36,
                  fontWeight: FontWeight.w900)),
        ]),
      );

  Widget _row(BuildContext context, String title, String subtitle, double value,
          {bool debt = true, IconData? icon}) =>
      Card(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: ListTile(
          leading: CircleAvatar(
            backgroundColor:
                (debt ? Colors.red : Colors.green).withValues(alpha: 0.12),
            child: Icon(
              icon ?? (debt ? Icons.arrow_upward : Icons.arrow_downward),
              color: debt ? daftarDebtColor(context) : daftarPaidColor(context),
              size: 19,
            ),
          ),
          title:
              Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
          subtitle: subtitle.isEmpty ? null : Text(subtitle),
          trailing: Text(fmt(value),
              style: TextStyle(
                  fontWeight: FontWeight.w900,
                  color: debt ? daftarDebtColor(context) : daftarPaidColor(context))),
        ),
      );

  Widget _empty(String text) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(text, textAlign: TextAlign.center),
        ),
      );

  Widget _totals(BuildContext context) {
    final debts = totalOf(customers, debt: true);
    final pays = totalOf(customers, debt: false);
    final outstanding = totalOutstanding(customers);
    final withDebt = customers.where((c) => c.balance > 0).length;
    final settled =
        customers.where((c) => c.entries.isNotEmpty && c.balance <= 0).length;
    final now = DateTime.now();
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        _hero('الديون المستحقة', outstanding),
        const SizedBox(height: 14),
        _row(context, 'إجمالي الديون المسجلة', 'كل الديون منذ البداية', debts),
        _row(context, 'إجمالي المدفوعات', 'كل الدفعات منذ البداية', pays, debt: false),
        _row(context, 'ديون اليوم', dateFormat.format(now),
            sumOnDay(customers, now, debt: true)),
        _row(context, 'مدفوعات اليوم', dateFormat.format(now),
            sumOnDay(customers, now, debt: false),
            debt: false),
        _row(context, 'عملاء عليهم ديون', 'من أصل ${customers.length} عميل',
            withDebt.toDouble(),
            icon: Icons.people_outline),
        _row(context, 'عملاء سددوا بالكامل', '', settled.toDouble(),
            debt: false, icon: Icons.check_circle_outline),
      ],
    );
  }

  Widget _details(BuildContext context) {
    final all = recentMovements(customers, limit: 100000);
    if (all.isEmpty) return _empty('لا توجد معاملات بعد.\nأضف أول دين من القائمة: إضافة مبلغ.');
    return ListView.builder(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: all.length,
      itemBuilder: (_, i) {
        final m = all[i];
        final e = m.entry;
        return _row(context,
          '${m.customer.name} — ${e.isDebt ? 'دين' : 'دفعة'}',
          '${dateFormat.format(e.date)} • ${e.category}'
          '${e.note.isEmpty ? '' : ' • ${e.note}'}',
          e.amount,
          debt: e.isDebt,
        );
      },
    );
  }

  Widget _monthly(BuildContext context) {
    final map = <String, ({double debts, double pays})>{};
    for (final c in customers) {
      for (final e in c.entries) {
        final key =
            '${e.date.year}/${e.date.month.toString().padLeft(2, '0')}';
        final cur = map[key] ?? (debts: 0.0, pays: 0.0);
        map[key] = e.isDebt
            ? (debts: cur.debts + e.amount, pays: cur.pays)
            : (debts: cur.debts, pays: cur.pays + e.amount);
      }
    }
    if (map.isEmpty) return _empty('لا توجد معاملات بعد لعرضها شهريًا.');
    final keys = map.keys.toList()..sort((a, b) => b.compareTo(a));
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 8),
      children: [
        for (final k in keys) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
            child: Text(k,
                style:
                    const TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
          ),
          _row(context, 'ديون الشهر', '', map[k]!.debts),
          _row(context, 'مدفوعات الشهر', '', map[k]!.pays, debt: false),
          _row(context, 'الباقي من الشهر', '', map[k]!.debts - map[k]!.pays,
              icon: Icons.account_balance_wallet_outlined),
        ],
      ],
    );
  }

  Widget _categories(BuildContext context) {
    final map = <String, ({double debts, double pays, int count})>{};
    for (final c in customers) {
      for (final e in c.entries) {
        final cur = map[e.category] ?? (debts: 0.0, pays: 0.0, count: 0);
        map[e.category] = e.isDebt
            ? (debts: cur.debts + e.amount, pays: cur.pays, count: cur.count + 1)
            : (debts: cur.debts, pays: cur.pays + e.amount, count: cur.count + 1);
      }
    }
    if (map.isEmpty) return _empty('لا توجد معاملات بعد لعرض تصنيفاتها.');
    final entries = map.entries.toList()
      ..sort((a, b) => b.value.debts.compareTo(a.value.debts));
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 8),
      children: [
        for (final en in entries)
          _row(context, 
            en.key,
            '${en.value.count} حركة • مدفوعات ${fmt(en.value.pays)} • '
            'الباقي ${fmt(en.value.debts - en.value.pays)}',
            en.value.debts,
            icon: Icons.category_outlined,
          ),
      ],
    );
  }

  Widget _accounts(BuildContext context) {
    if (customers.isEmpty) return _empty('لا يوجد عملاء بعد.');
    final sorted = [...customers]
      ..sort((a, b) => b.balance.compareTo(a.balance));
    return ListView.builder(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: sorted.length,
      itemBuilder: (_, i) {
        final c = sorted[i];
        final debts =
            c.entries.where((e) => e.isDebt).fold(0.0, (s, e) => s + e.amount);
        final pays = c.entries
            .where((e) => !e.isDebt)
            .fold(0.0, (s, e) => s + e.amount);
        return _row(context,
          c.name,
          'ديون ${fmt(debts)} • مدفوعات ${fmt(pays)} • ${c.entries.length} حركة',
          c.balance,
          debt: c.balance > 0,
          icon: Icons.person_outline,
        );
      },
    );
  }
}
