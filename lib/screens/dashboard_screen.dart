import 'package:flutter/material.dart';
import '../app/format.dart';
import '../app/stats.dart';
import '../app/theme.dart';
import '../models/customer.dart';
import '../widgets/backup_countdown_card.dart';
import '../widgets/customer_tile.dart';
import '../widgets/stat_card.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({
    super.key,
    required this.customers,
    required this.onOpenCustomer,
    required this.onAddCustomer,
    required this.onSeeAllCustomers,
  });

  final List<Customer> customers;
  final ValueChanged<Customer> onOpenCustomer;
  final VoidCallback onAddCustomer;
  final VoidCallback onSeeAllCustomers;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final top = topDebtors(customers);
    final recent = recentMovements(customers);
    final lateCount = customers.where(isLate).length;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
      children: [
        Row(children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Image.asset('assets/logo.png',
                width: 58, height: 58, fit: BoxFit.cover),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('دفتر الديون',
                    style:
                        TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
                Text('${dayNameFormat.format(now)} ${dateFormat.format(now)}',
                    style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant)),
              ],
            ),
          ),
          IconButton.filledTonal(
            onPressed: onAddCustomer,
            icon: const Icon(Icons.person_add_alt_1),
            tooltip: 'زبون جديد',
          ),
        ]),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFFFFB74D), daftarOrange, daftarDeepOrange],
              stops: [0, 0.48, 1],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            borderRadius: BorderRadius.circular(28),
            boxShadow: [
              BoxShadow(
                color: daftarDeepOrange.withValues(alpha: 0.35),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                const Icon(Icons.account_balance_wallet_outlined,
                    color: Colors.white),
                const SizedBox(width: 8),
                Text('إجمالي الديون الباقية',
                    style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.92),
                        fontSize: 15,
                        fontWeight: FontWeight.w600)),
              ]),
              const SizedBox(height: 8),
              Text(fmt(totalOutstanding(customers)),
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 40,
                      fontWeight: FontWeight.w900)),
              Text(
                '${customers.where((c) => c.balance > 0).length} زبون عليهم ديون${lateCount > 0 ? ' • $lateCount متأخر' : ''}',
                style: TextStyle(color: Colors.white.withValues(alpha: 0.9)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(
            child: StatCard(
              title: 'ديون اليوم',
              value: fmt(sumOnDay(customers, now, debt: true)),
              icon: Icons.trending_up,
              color: Colors.red.shade600,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: StatCard(
              title: 'مدفوعات اليوم',
              value: fmt(sumOnDay(customers, now, debt: false)),
              icon: Icons.payments_outlined,
              color: Colors.green.shade600,
            ),
          ),
        ]),
        const SizedBox(height: 14),
        const BackupCountdownCard(),
        const SizedBox(height: 22),
        Row(children: [
          const Expanded(
            child: Text('أكثر الزبائن دينًا',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          ),
          TextButton(
              onPressed: onSeeAllCustomers, child: const Text('كل الزبائن')),
        ]),
        if (top.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Text('ما في ديون باقية حاليًا 🎉',
                  textAlign: TextAlign.center),
            ),
          )
        else
          for (final c in top)
            Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: CustomerTile(
                  customer: c, onTap: () => onOpenCustomer(c)),
            ),
        const SizedBox(height: 18),
        const Text('آخر الحركات',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        if (recent.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Text('لا توجد حركات بعد — أضف زبونًا وابدأ',
                  textAlign: TextAlign.center),
            ),
          )
        else
          Card(
            child: Column(
              children: [
                for (var i = 0; i < recent.length; i++) ...[
                  ListTile(
                    leading: CircleAvatar(
                      backgroundColor: (recent[i].entry.isDebt
                              ? Colors.red
                              : Colors.green)
                          .withValues(alpha: 0.12),
                      child: Icon(
                        recent[i].entry.isDebt
                            ? Icons.arrow_upward
                            : Icons.arrow_downward,
                        color: recent[i].entry.isDebt
                            ? Colors.red.shade600
                            : Colors.green.shade600,
                        size: 19,
                      ),
                    ),
                    title: Text(
                        '${recent[i].customer.name} — ${recent[i].entry.isDebt ? 'دين' : 'دفعة'}',
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text(
                        '${dateFormat.format(recent[i].entry.date)}${recent[i].entry.note.isEmpty ? '' : ' • ${recent[i].entry.note}'}'),
                    trailing: Text(fmt(recent[i].entry.amount),
                        style: const TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 16)),
                    onTap: () => onOpenCustomer(recent[i].customer),
                  ),
                  if (i != recent.length - 1)
                    const Divider(height: 1, indent: 72),
                ],
              ],
            ),
          ),
        const SizedBox(height: 16),
        const Center(
          child: Text('© issa',
              style: TextStyle(color: Colors.grey, fontSize: 12)),
        ),
      ],
    );
  }
}
