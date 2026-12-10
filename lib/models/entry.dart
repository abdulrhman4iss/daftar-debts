/// تصنيفات الحركات المتاحة في التطبيق.
const daftarCategories = <String>[
  'عام',
  'مواد غذائية',
  'مشروبات',
  'منظفات',
  'أخرى',
];

class Entry {
  Entry({
    required this.amount,
    required this.isDebt,
    required this.note,
    required this.date,
    this.category = 'عام',
  });

  final double amount;
  final bool isDebt; // true = دين, false = دفعة
  final String note;
  final DateTime date;
  final String category;

  Map<String, dynamic> toJson() => {
        'amount': amount,
        'isDebt': isDebt,
        'note': note,
        'date': date.toIso8601String(),
        'category': category,
      };

  factory Entry.fromJson(Map<String, dynamic> j) => Entry(
        amount: (j['amount'] as num).toDouble(),
        isDebt: j['isDebt'] as bool,
        note: j['note'] as String? ?? '',
        date: DateTime.parse(j['date'] as String),
        // توافق مع بيانات النسخ القديمة التي لا تحتوي تصنيفًا.
        category: (j['category'] as String?)?.trim().isNotEmpty == true
            ? j['category'] as String
            : 'عام',
      );
}
