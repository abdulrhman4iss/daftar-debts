import 'package:flutter/material.dart';
import '../app/format.dart';
import '../models/customer.dart';
import '../services/backup_service.dart';
import '../services/store.dart';
import '../widgets/customer_tile.dart';
import '../widgets/stat_card.dart';
import 'customer_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<Customer> customers = [];
  String query = '';
  bool loading = true;

  @override
  void initState() {
    super.initState();
    Store.load().then((v) => setState(() {
          customers = v;
          loading = false;
        }));
  }

  Future<void> _save() => Store.save(customers);

  double get totalOutstanding =>
      customers.fold(0, (s, c) => s + (c.balance > 0 ? c.balance : 0));

  double get todayDebts {
    final now = DateTime.now();
    var sum = 0.0;
    for (final c in customers) {
      for (final e in c.entries) {
        if (e.isDebt &&
            e.date.year == now.year &&
            e.date.month == now.month &&
            e.date.day == now.day) sum += e.amount;
      }
    }
    return sum;
  }

  Future<void> _addCustomer() async {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('زبون جديد'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
              controller: nameCtrl,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'اسم الزبون')),
          TextField(
              controller: phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration:
                  const InputDecoration(labelText: 'رقم الجوال (اختياري)')),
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
    if (ok == true && nameCtrl.text.trim().isNotEmpty) {
      setState(() => customers.add(Customer(
            id: DateTime.now().microsecondsSinceEpoch.toString(),
            name: nameCtrl.text.trim(),
            phone: phoneCtrl.text.trim(),
          )));
      await _save();
    }
  }

  @override
  Widget build(BuildContext context) {
    final shown = customers.where((c) => c.name.contains(query)).toList()
      ..sort((a, b) => b.balance.compareTo(a.balance));
    return Scaffold(
      appBar: AppBar(
        title: const Text('دفتر الديون'),
        actions: [
          IconButton(
            icon: const Icon(Icons.backup),
            tooltip: 'نسخة احتياطية',
            onPressed: () => BackupService.exportBackup(customers),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addCustomer,
        icon: const Icon(Icons.person_add),
        label: const Text('زبون جديد'),
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : Column(children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(children: [
                  Expanded(
                      child: StatCard(
                          title: 'إجمالي الديون الباقية',
                          value: fmt(totalOutstanding),
                          icon: Icons.account_balance_wallet,
                          color: Colors.deepOrange)),
                  const SizedBox(width: 12),
                  Expanded(
                      child: StatCard(
                          title: 'ديون اليوم',
                          value: fmt(todayDebts),
                          icon: Icons.today,
                          color: Colors.green)),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: SearchBar(
                  hintText: 'ابحث عن زبون…',
                  leading: const Icon(Icons.search),
                  onChanged: (v) => setState(() => query = v.trim()),
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: shown.isEmpty
                    ? const Center(
                        child: Text('لا يوجد زبائن بعد\nاضغط «زبون جديد» للبدء',
                            textAlign: TextAlign.center))
                    : ListView.builder(
                        itemCount: shown.length,
                        itemBuilder: (_, i) {
                          final c = shown[i];
                          return CustomerTile(
                            customer: c,
                            onTap: () async {
                              await Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => CustomerScreen(
                                      customer: c, onChanged: _save),
                                ),
                              );
                              setState(() {});
                            },
                          );
                        },
                      ),
              ),
              const Padding(
                padding: EdgeInsets.all(8),
                child: Text('© issa',
                    style: TextStyle(color: Colors.grey, fontSize: 12)),
              ),
            ]),
    );
  }
}
