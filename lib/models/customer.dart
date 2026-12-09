import 'entry.dart';

class Customer {
  Customer({
    required this.id,
    required this.name,
    this.phone = '',
    List<Entry>? entries,
  }) : entries = entries ?? [];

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
