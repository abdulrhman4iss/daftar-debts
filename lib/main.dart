import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:share_plus/share_plus.dart';

void main() => runApp(const DaftarApp());

class DaftarApp extends StatelessWidget {
  const DaftarApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'دفتر الديون',
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFF57C00),
          brightness: Brightness.light,
        ),
        fontFamily: 'sans-serif',
      ),
      home: const HomeScreen(),
    );
  }
}

class Entry {
  Entry({required this.amount, required this.isDebt, required this.note, required this.date});
  final double amount;
  final bool isDebt; // true = دين, false = دفعة
  final String note;
  final DateTime date;
  Map<String, dynamic> toJson() => {
        'amount': amount,
        'isDebt': isDebt,
        'note': note,
        'date': date.toIso8601String(),
      };
  factory Entry.fromJson(Map<String, dynamic> j) => Entry(
        amount: (j['amount'] as num).toDouble(),
        isDebt: j['isDebt'] as bool,
        note: j['note'] as String? ?? '',
        date: DateTime.parse(j['date'] as String),
      );
}

class Customer {
  Customer({required this.id, required this.name, this.phone = '', List<Entry>? entries})
      : entries = entries ?? [];
  final String id;
  String name;
  String phone;
  final List<Entry> entries;
  double get balance =>
      entries.fold(0, (s, e) => s + (e.isDebt ? e.amount : -e.amount));
  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'phone': phone,
        'entries': entries.map((e) => e.toJson()).toList(),
      };
  factory Customer.fromJson(Map<String, dynamic> j) => Customer(
        id: j['id'] as String,
        name: j['name'] as String,
        phone: j['phone'] as String? ?? '',
        entries: (j['entries'] as List)
            .map((e) => Entry.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
      );
}

class Store {
  static const _key = 'daftar_customers_v1';
  static Future<List<Customer>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) return [];
    final list = jsonDecode(raw) as List;
    return list
        .map((e) => Customer.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  static Future<void> save(List<Customer> customers) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _key, jsonEncode(customers.map((c) => c.toJson()).toList()));
  }
}

final _money = NumberFormat('#,##0.##', 'ar');
final _date = DateFormat('yyyy/MM/dd', 'ar');
String fmt(double v) => _money.format(v);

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

  Future<void> _backup() async {
    final data = jsonEncode({
      'app': 'daftar-debts',
      'backupDate': DateTime.now().toIso8601String(),
      'customers': customers.map((c) => c.toJson()).toList(),
    });
    await Share.share(data, subject: 'نسخة احتياطية — دفتر الديون');
  }

  @override
  Widget build(BuildContext context) {
    final shown = customers
        .where((c) => c.name.contains(query))
        .toList()
      ..sort((a, b) => b.balance.compareTo(a.balance));
    return Scaffold(
      appBar: AppBar(
        title: const Text('دفتر الديون'),
        actions: [
          IconButton(
            icon: const Icon(Icons.backup),
            tooltip: 'نسخة احتياطية',
            onPressed: _backup,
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
                      child: _StatCard(
                          title: 'إجمالي الديون الباقية',
                          value: fmt(totalOutstanding),
                          icon: Icons.account_balance_wallet,
                          color: Colors.deepOrange)),
                  const SizedBox(width: 12),
                  Expanded(
                      child: _StatCard(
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
                          return Card(
                            margin: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 6),
                            child: ListTile(
                              leading: CircleAvatar(
                                  child: Text(c.name.characters.first)),
                              title: Text(c.name,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold)),
                              subtitle: Text(c.phone.isEmpty
                                  ? '${c.entries.length} حركة'
                                  : c.phone),
                              trailing: Text(fmt(c.balance),
                                  style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                      color: c.balance > 0
                                          ? Colors.red
                                          : Colors.green)),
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
                            ),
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

class _StatCard extends StatelessWidget {
  const _StatCard(
      {required this.title,
      required this.value,
      required this.icon,
      required this.color});
  final String title;
  final String value;
  final IconData icon;
  final Color color;
  @override
  Widget build(BuildContext context) {
    return Card(
      color: color.withOpacity(0.12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, color: color),
          const SizedBox(height: 8),
          Text(value,
              style: const TextStyle(
                  fontSize: 24, fontWeight: FontWeight.bold)),
          Text(title, style: const TextStyle(color: Colors.black54)),
        ]),
      ),
    );
  }
}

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
      ..writeln('التاريخ: ${_date.format(DateTime.now())}')
      ..writeln('------------------------------');
    for (final e in c.entries) {
      b.writeln(
          '${_date.format(e.date)}  ${e.isDebt ? 'دين' : 'دفعة'}  ${fmt(e.amount)}${e.note.isEmpty ? '' : '  (${e.note})'}');
    }
    b
      ..writeln('------------------------------')
      ..writeln('المبلغ الباقي: ${fmt(c.balance)}');
    await Share.share(b.toString(), subject: 'كشف حساب ${c.name}');
  }

  @override
  Widget build(BuildContext context) {
    final entries = [...c.entries]
      ..sort((a, b) => b.date.compareTo(a.date));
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
          child: _StatCard(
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
                      title: Text(
                          '${e.isDebt ? 'دين' : 'دفعة'}: ${fmt(e.amount)}'),
                      subtitle: Text(
                          '${_date.format(e.date)}${e.note.isEmpty ? '' : ' — ${e.note}'}'),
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
