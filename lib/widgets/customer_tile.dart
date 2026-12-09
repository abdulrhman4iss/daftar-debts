import 'package:flutter/material.dart';
import '../app/format.dart';
import '../models/customer.dart';

class CustomerTile extends StatelessWidget {
  const CustomerTile({super.key, required this.customer, required this.onTap});

  final Customer customer;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = customer;
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: ListTile(
        leading: CircleAvatar(child: Text(c.name.characters.first)),
        title: Text(c.name, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(c.phone.isEmpty ? '${c.entries.length} حركة' : c.phone),
        trailing: Text(
          fmt(c.balance),
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: c.balance > 0 ? Colors.red : Colors.green,
          ),
        ),
        onTap: onTap,
      ),
    );
  }
}
