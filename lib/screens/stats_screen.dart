import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../app/format.dart';
import '../app/stats.dart';
import '../app/theme.dart';
import '../models/customer.dart';
import '../widgets/stat_card.dart';

class StatsScreen extends StatelessWidget {
  const StatsScreen({super.key, required this.customers});
  final List<Customer> customers;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final days = [
      for (var i = 6; i >= 0; i--)
        DateTime(now.year, now.month, now.day).subtract(Duration(days: i)),
    ];
    final debts = [for (final d in days) sumOnDay(customers, d, debt: true)];
    final pays = [for (final d in days) sumOnDay(customers, d, debt: false)];
    final maxV = math.max(1.0, [...debts, ...pays].reduce(math.max));
    final weekDebt = debts.fold(0.0, (a, b) => a + b);
    final weekPay = pays.fold(0.0, (a, b) => a + b);
    final dayShort = DateFormat('EEE', 'ar');

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
      children: [
        const Text('الإحصائيات',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(
            child: StatCard(
              title: 'ديون باقية',
              value: fmt(totalOutstanding(customers)),
              icon: Icons.account_balance_wallet_outlined,
              color: daftarDeepOrange,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: StatCard(
              title: 'عدد العملاء',
              value: fmt(customers.length.toDouble()),
              icon: Icons.people_outline,
              color: Theme.of(context).brightness == Brightness.dark ? Colors.blue.shade300 : Colors.blue.shade700,
            ),
          ),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: StatCard(
              title: 'كل الديون المسجلة',
              value: fmt(totalOf(customers, debt: true)),
              icon: Icons.trending_up,
              color: daftarDebtColor(context),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: StatCard(
              title: 'كل المدفوعات',
              value: fmt(totalOf(customers, debt: false)),
              icon: Icons.payments_outlined,
              color: daftarPaidColor(context),
            ),
          ),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: StatCard(
              title: 'سددوا بالكامل 🎉',
              value: fmt(customers.where((c) => c.balance <= 0).length.toDouble()),
              icon: Icons.verified_outlined,
              color: Theme.of(context).brightness == Brightness.dark ? Colors.teal.shade300 : Colors.teal.shade700,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: StatCard(
              title: 'متأخرين +30 يوم',
              value: fmt(customers.where(isLate).length.toDouble()),
              icon: Icons.schedule,
              color: daftarDeepOrange,
            ),
          ),
        ]),
        const SizedBox(height: 22),
        const Text('آخر 7 أيام',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Row(children: [
          _legend(daftarDebtColor(context), 'ديون ${fmt(weekDebt)}'),
          const SizedBox(width: 16),
          _legend(daftarPaidColor(context), 'مدفوعات ${fmt(weekPay)}'),
        ]),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 20, 14, 14),
            child: SizedBox(
              height: 190,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (var i = 0; i < days.length; i++)
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              _bar(debts[i] / maxV, daftarDebtColor(context)),
                              const SizedBox(width: 4),
                              _bar(pays[i] / maxV, daftarPaidColor(context)),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(dayShort.format(days[i]),
                              style: const TextStyle(fontSize: 11.5)),
                          Text('${days[i].day}',
                              style: TextStyle(
                                  fontSize: 11,
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 22),
        const Text('ملخص سريع',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Card(
          child: Column(children: [
            ListTile(
              leading: const Icon(Icons.person_outline),
              title: const Text('عملاء عليهم ديون'),
              trailing: Text(
                  '${customers.where((c) => c.balance > 0).length}',
                  style: const TextStyle(fontWeight: FontWeight.w800)),
            ),
            const Divider(height: 1, indent: 56),
            ListTile(
              leading: const Icon(Icons.check_circle_outline),
              title: const Text('عملاء سددوا بالكامل'),
              trailing: Text(
                  '${customers.where((c) => c.balance <= 0).length}',
                  style: const TextStyle(fontWeight: FontWeight.w800)),
            ),
            const Divider(height: 1, indent: 56),
            ListTile(
              leading: const Icon(Icons.schedule),
              title: const Text('متأخرين أكثر من 30 يوم'),
              trailing: Text('${customers.where(isLate).length}',
                  style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: daftarDebtColor(context))),
            ),
          ]),
        ),
      ],
    );
  }

  Widget _legend(Color color, String label) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
                color: color, borderRadius: BorderRadius.circular(4)),
          ),
          const SizedBox(width: 6),
          Text(label, style: const TextStyle(fontSize: 13)),
        ],
      );

  Widget _bar(double ratio, Color color) {
    final double h = 8 + ratio.clamp(0.0, 1.0) * 128;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeOutCubic,
      width: 13,
      height: h,
      decoration: BoxDecoration(
        color: color,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(7)),
      ),
    );
  }
}
