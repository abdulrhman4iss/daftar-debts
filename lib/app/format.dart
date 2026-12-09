import 'package:intl/intl.dart';

final _money = NumberFormat('#,##0.##', 'ar');
final dateFormat = DateFormat('yyyy/MM/dd', 'ar');
String fmt(double v) => _money.format(v);
