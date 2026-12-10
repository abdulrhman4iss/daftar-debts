import 'package:intl/intl.dart';

final _money = NumberFormat('#,##0.##', 'ar');
final dateFormat = DateFormat('yyyy/MM/dd', 'ar');
final dayNameFormat = DateFormat('EEEE', 'ar');
String fmt(double v) => _money.format(v);

bool isSameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;
