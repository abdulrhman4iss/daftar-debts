import '../models/customer.dart';
import '../models/entry.dart';
import 'format.dart';

class Movement {
  const Movement(this.customer, this.entry);
  final Customer customer;
  final Entry entry;
}

double totalOutstanding(List<Customer> cs) =>
    cs.fold(0, (s, c) => s + (c.balance > 0 ? c.balance : 0));

double sumOnDay(List<Customer> cs, DateTime day, {required bool debt}) {
  var sum = 0.0;
  for (final c in cs) {
    for (final e in c.entries) {
      if (e.isDebt == debt && isSameDay(e.date, day)) sum += e.amount;
    }
  }
  return sum;
}

double totalOf(List<Customer> cs, {required bool debt}) {
  var sum = 0.0;
  for (final c in cs) {
    for (final e in c.entries) {
      if (e.isDebt == debt) sum += e.amount;
    }
  }
  return sum;
}

List<Movement> recentMovements(List<Customer> cs, {int limit = 6}) {
  final all = [
    for (final c in cs)
      for (final e in c.entries) Movement(c, e),
  ]..sort((a, b) => b.entry.date.compareTo(a.entry.date));
  return all.take(limit).toList();
}

List<Customer> topDebtors(List<Customer> cs, {int limit = 5}) {
  final list = cs.where((c) => c.balance > 0).toList()
    ..sort((a, b) => b.balance.compareTo(a.balance));
  return list.take(limit).toList();
}

/// متأخر: عليه دين وآخر حركة من أكثر من 30 يوم.
bool isLate(Customer c) {
  if (c.balance <= 0 || c.entries.isEmpty) return false;
  final last = c.entries.map((e) => e.date).reduce((a, b) => a.isAfter(b) ? a : b);
  return DateTime.now().difference(last).inDays > 30;
}

bool activeToday(Customer c) =>
    c.entries.any((e) => isSameDay(e.date, DateTime.now()));
