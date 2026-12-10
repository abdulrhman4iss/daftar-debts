/// قالب مبلغ متكرر: دين أو دفعة تتكرر كل عدد أيام أو شهريًا.
class RecurringTemplate {
  RecurringTemplate({
    required this.id,
    required this.customerId,
    required this.customerName,
    required this.amount,
    required this.isDebt,
    this.category = 'عام',
    this.note = '',
    this.intervalDays = 30,
    this.monthly = true,
    this.lastApplied,
  });

  final String id;
  final String customerId;
  final String customerName;
  final double amount;
  final bool isDebt;
  final String category;
  final String note;
  final int intervalDays;
  final bool monthly;
  DateTime? lastApplied;

  String get periodLabel => monthly ? 'شهريًا' : 'كل $intervalDays يوم';

  DateTime? get nextDue {
    final last = lastApplied;
    if (last == null) return null;
    if (monthly) return DateTime(last.year, last.month + 1, last.day);
    return last.add(Duration(days: intervalDays));
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'customerId': customerId,
        'customerName': customerName,
        'amount': amount,
        'isDebt': isDebt,
        'category': category,
        'note': note,
        'intervalDays': intervalDays,
        'monthly': monthly,
        'lastApplied': lastApplied?.toIso8601String(),
      };

  factory RecurringTemplate.fromJson(Map<String, dynamic> j) =>
      RecurringTemplate(
        id: j['id'] as String,
        customerId: j['customerId'] as String? ?? '',
        customerName: j['customerName'] as String? ?? '',
        amount: (j['amount'] as num).toDouble(),
        isDebt: j['isDebt'] as bool? ?? true,
        category: j['category'] as String? ?? 'عام',
        note: j['note'] as String? ?? '',
        intervalDays: (j['intervalDays'] as num?)?.toInt() ?? 30,
        monthly: j['monthly'] as bool? ?? true,
        lastApplied: j['lastApplied'] == null
            ? null
            : DateTime.tryParse(j['lastApplied'] as String),
      );
}
