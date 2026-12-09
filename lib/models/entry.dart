class Entry {
  Entry({
    required this.amount,
    required this.isDebt,
    required this.note,
    required this.date,
  });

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
