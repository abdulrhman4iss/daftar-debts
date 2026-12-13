import 'dart:convert';
import '../models/customer.dart';
import '../models/entry.dart';
import 'backup_service.dart';
import 'legacy_sqlite.dart';
import 'notification_service.dart';
import 'store.dart';

/// معاينة استيراد من التطبيق القديم قبل تطبيقه.
class LegacyImportPreview {
  const LegacyImportPreview({
    required this.fileName,
    required this.format,
    required this.customers,
    required this.warnings,
  });
  final String fileName;
  final String format; // SQLite / JSON / CSV
  final List<Customer> customers;
  final List<String> warnings;

  int get entriesCount =>
      customers.fold(0, (s, c) => s + c.entries.length);
  int get debtsCount => customers.fold(
      0, (s, c) => s + c.entries.where((e) => e.isDebt).length);
  double get totalRemaining =>
      customers.fold(0.0, (s, c) => s + c.balance);
}

class LegacyImportResult {
  const LegacyImportResult({
    required this.ok,
    this.customers,
    this.addedCustomers = 0,
    this.mergedCustomers = 0,
    this.addedEntries = 0,
    this.skippedDuplicates = 0,
    this.safetyPath,
    this.reason,
  });
  final bool ok;
  final List<Customer>? customers;
  final int addedCustomers;
  final int mergedCustomers;
  final int addedEntries;
  final int skippedDuplicates;
  final String? safetyPath;
  final String? reason;
}

/// استيراد بيانات التطبيق الأول لصاحب النشاط التجاري: يرسل ملف قاعدة بياناته
/// (SQLite .db أو JSON أو CSV)، فيقرأه التطبيق ويحوّل العملاء
/// والديون/الدفعات إلى صيغة دفتر الديون ويكمل عليها، بدمج بدون
/// تكرار قدر الإمكان ونسخة أمان قبل الاستيراد وإشعار نجاح/فشل.
class LegacyImportService {
  static Future<LegacyImportPreview> parse(
      String fileName, List<int> bytes) async {
    final warnings = <String>[];
    List<Customer> customers;
    String format;
    if (_isSqlite(bytes)) {
      format = 'SQLite';
      final tables = await readSqliteTables(bytes);
      if (tables.isEmpty) {
        throw const FormatException('ملف قاعدة البيانات فارغ أو غير صالح.');
      }
      customers = _fromTables(tables, warnings);
    } else {
      final text = utf8.decode(bytes, allowMalformed: true).trim();
      if (text.startsWith('{') || text.startsWith('[')) {
        format = 'JSON';
        customers = _fromJson(jsonDecode(text), warnings);
      } else {
        format = 'CSV';
        customers = _fromRows(_parseCsv(text), warnings);
      }
    }
    customers.removeWhere((c) => c.name.trim().isEmpty);
    if (customers.isEmpty) {
      throw const FormatException(
          'لم نجد عملاء في الملف. تأكد أنه ملف قاعدة بيانات التطبيق القديم '
          '(SQLite أو JSON أو CSV).');
    }
    return LegacyImportPreview(
        fileName: fileName,
        format: format,
        customers: customers,
        warnings: warnings);
  }

  static bool _isSqlite(List<int> b) {
    const magic = 'SQLite format 3';
    if (b.length < magic.length) return false;
    return String.fromCharCodes(b.take(magic.length)) == magic;
  }

  /// تطبيق الاستيراد: نسخة أمان أولًا، ثم دمج مع الحالي بدون تكرار.
  static Future<LegacyImportResult> apply(
      LegacyImportPreview preview, List<Customer> current) async {
    String? safetyPath;
    try {
      final safety = await BackupService.saveDatedBackup(current,
          notify: false);
      safetyPath = safety.localPath;
    } catch (_) {}
    try {
      final merged = current
          .map((c) => Customer(
              id: c.id,
              name: c.name,
              phone: c.phone,
              entries: List.of(c.entries)))
          .toList();
      var addedCustomers = 0;
      var mergedCustomers = 0;
      var addedEntries = 0;
      var skipped = 0;
      for (final incoming in preview.customers) {
        final target = _findMatch(merged, incoming);
        if (target == null) {
          merged.add(incoming);
          addedCustomers++;
          addedEntries += incoming.entries.length;
          continue;
        }
        mergedCustomers++;
        if (target.phone.trim().isEmpty && incoming.phone.trim().isNotEmpty) {
          target.phone = incoming.phone;
        }
        final seen = target.entries.map(_entryKey).toSet();
        for (final e in incoming.entries) {
          if (seen.contains(_entryKey(e))) {
            skipped++;
          } else {
            target.entries.add(e);
            seen.add(_entryKey(e));
            addedEntries++;
          }
        }
        target.entries.sort((a, b) => a.date.compareTo(b.date));
      }
      await Store.save(merged);
      await NotificationService.importSucceeded(
        preview.fileName,
        addedCustomers: addedCustomers,
        addedEntries: addedEntries,
        skippedDuplicates: skipped,
        safetyPath: safetyPath,
      );
      return LegacyImportResult(
        ok: true,
        customers: merged,
        addedCustomers: addedCustomers,
        mergedCustomers: mergedCustomers,
        addedEntries: addedEntries,
        skippedDuplicates: skipped,
        safetyPath: safetyPath,
      );
    } catch (e) {
      final reason = 'حدث خطأ أثناء دمج البيانات: $e';
      await NotificationService.importFailed(preview.fileName,
          reason: reason);
      return LegacyImportResult(
          ok: false, reason: reason, safetyPath: safetyPath);
    }
  }

  static String _entryKey(Entry e) =>
      '${e.isDebt}|${e.amount.toStringAsFixed(2)}|'
      '${e.date.toIso8601String()}|${e.note.trim()}';

  static Customer? _findMatch(List<Customer> list, Customer incoming) {
    final phone = _digits(incoming.phone);
    if (phone.length >= 7) {
      for (final c in list) {
        if (_digits(c.phone) == phone) return c;
      }
    }
    final name = _norm(incoming.name);
    for (final c in list) {
      if (_norm(c.name) == name) return c;
    }
    return null;
  }

  static String _digits(String s) => s.replaceAll(RegExp(r'\D'), '');
  static String _norm(String s) =>
      s.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

  // ---------- أسماء الحقول المحتملة عربي/إنجليزي ----------
  static const _nameKeys = [
    'name', 'customer_name', 'customername', 'client_name', 'client',
    'customer', 'full_name', 'الاسم', 'اسم العميل', 'العميل', 'اسم الزبون', 'الزبون',
    'العميل', 'اسم',
  ];
  static const _phoneKeys = [
    'phone', 'mobile', 'phone_number', 'tel', 'telephone', 'رقم الهاتف',
    'الهاتف', 'رقم الجوال', 'الجوال', 'رقم', 'موبايل',
  ];
  static const _amountKeys = [
    'amount', 'value', 'price', 'total', 'المبلغ', 'مبلغ', 'القيمة',
  ];
  static const _balanceKeys = [
    'balance', 'remaining', 'debt', 'total_debt', 'owed', 'المتبقي',
    'الباقي', 'الرصيد', 'إجمالي الدين', 'الدين',
  ];
  static const _typeKeys = ['type', 'kind', 'transaction_type', 'النوع', 'نوع'];
  static const _dateKeys = [
    'date', 'created_at', 'createdat', 'time', 'timestamp', 'التاريخ',
    'تاريخ', 'الوقت',
  ];
  static const _noteKeys = [
    'note', 'notes', 'description', 'details', 'remark', 'ملاحظة',
    'البيان', 'الوصف', 'تفاصيل',
  ];
  static const _customerIdKeys = [
    'customer_id', 'customerid', 'client_id', 'clientid', 'user_id',
    'رقم العميل', 'رقم الزبون',
  ];
  static const _idKeys = ['id', '_id', 'customer_id', 'المعرف'];

  static Object? _pick(Map<String, Object?> row, List<String> keys) {
    final lower = <String, Object?>{};
    row.forEach((k, v) => lower[k.trim().toLowerCase()] = v);
    for (final k in keys) {
      final v = lower[k.toLowerCase()];
      if (v != null && v.toString().trim().isNotEmpty) return v;
    }
    return null;
  }

  static double? _num(Object? v) {
    if (v == null) return null;
    if (v is num) return v.toDouble();
    var cleaned = v.toString().replaceAll(RegExp(r'[^\d.\-]'), '');
    // فواصل آلاف بنقاط: نبقي آخر نقطة عشرية فقط
    final parts = cleaned.split('.');
    if (parts.length > 2) {
      cleaned = '${parts.sublist(0, parts.length - 1).join()}.${parts.last}';
    }
    return double.tryParse(cleaned);
  }

  static DateTime _date(Object? v) {
    if (v is num) {
      // epoch بالثواني أو المللي ثانية
      final ms = v > 100000000000 ? v.toInt() : (v * 1000).toInt();
      return DateTime.fromMillisecondsSinceEpoch(ms);
    }
    final s = v?.toString().trim() ?? '';
    final iso = DateTime.tryParse(s.replaceFirst(' ', 'T'));
    if (iso != null) return iso;
    final m = RegExp(r'(\d{1,2})[/-](\d{1,2})[/-](\d{2,4})').firstMatch(s);
    if (m != null) {
      var y = int.parse(m.group(3)!);
      if (y < 100) y += 2000;
      return DateTime(y, int.parse(m.group(2)!), int.parse(m.group(1)!));
    }
    return DateTime.now();
  }

  static bool _isDebtType(Object? type, double amount) {
    final t = type?.toString().trim().toLowerCase() ?? '';
    if (t.contains('دفعة') ||
        t.contains('سداد') ||
        t.contains('تسديد') ||
        t.contains('payment') ||
        t.contains('paid') ||
        t.contains('pay') ||
        t == '0' ||
        t == 'false') {
      return false;
    }
    if (amount < 0) return false;
    return true; // دين افتراضيًا
  }

  static Entry? _entryFromRow(Map<String, Object?> row,
      {bool balanceOnly = false}) {
    final amount = _num(_pick(row, _amountKeys)) ??
        (balanceOnly ? _num(_pick(row, _balanceKeys)) : null);
    if (amount == null || amount == 0) return null;
    return Entry(
      amount: amount.abs(),
      isDebt: _isDebtType(_pick(row, _typeKeys), amount),
      note: _pick(row, _noteKeys)?.toString() ??
          (balanceOnly ? 'رصيد منقول من التطبيق القديم' : ''),
      date: _date(_pick(row, _dateKeys)),
    );
  }

  static int _seq = 0;
  static String _newId() =>
      'import-${DateTime.now().millisecondsSinceEpoch}-${_seq++}';

  /// صفوف مسطحة (CSV أو جدول واحد): كل صف حركة أو عميل برصيد.
  static List<Customer> _fromRows(
      List<Map<String, Object?>> rows, List<String> warnings) {
    final byKey = <String, Customer>{};
    for (final row in rows) {
      final name = _pick(row, _nameKeys)?.toString().trim() ?? '';
      if (name.isEmpty) continue;
      final phone = _pick(row, _phoneKeys)?.toString().trim() ?? '';
      final key = phone.isNotEmpty ? 'p:${_digits(phone)}' : 'n:${_norm(name)}';
      final customer = byKey.putIfAbsent(
          key, () => Customer(id: _newId(), name: name, phone: phone));
      if (customer.phone.isEmpty && phone.isNotEmpty) customer.phone = phone;
      final entry = _entryFromRow(row) ??
          _entryFromRow(row, balanceOnly: true);
      if (entry != null) customer.entries.add(entry);
    }
    return byKey.values.toList();
  }

  static List<Customer> _fromJson(Object? data, List<String> warnings) {
    // صيغة دفتر الديون نفسه
    if (data is Map && data['customers'] is List) {
      try {
        return BackupService.decode(jsonEncode(data)) ?? [];
      } catch (_) {}
    }
    final rows = <Map<String, Object?>>[];
    void collect(Object? node) {
      if (node is List) {
        for (final item in node) {
          collect(item);
        }
      } else if (node is Map) {
        final row = <String, Object?>{};
        node.forEach((k, v) {
          if (v is! Map && v is! List) row[k.toString()] = v;
        });
        // حركات متداخلة داخل العميل
        var nested = false;
        node.forEach((k, v) {
          if (v is List && v.isNotEmpty && v.first is Map) {
            nested = true;
            for (final item in v) {
              if (item is Map) {
                final r = Map<String, Object?>.of(row);
                item.forEach((ik, iv) {
                  if (iv is! Map && iv is! List) r[ik.toString()] = iv;
                });
                rows.add(r);
              }
            }
          }
        });
        if (!nested && row.isNotEmpty) rows.add(row);
      }
    }

    collect(data);
    return _fromRows(rows, warnings);
  }

  /// جداول SQLite: جدول عملاء + جدول حركات مرتبط برقم العميل،
  /// أو جدول واحد فيه الاسم والرصيد/المبلغ.
  static List<Customer> _fromTables(
      Map<String, List<Map<String, Object?>>> tables,
      List<String> warnings) {
    // جدول العملاء: فيه اسم، ويفضل أن يكون اسمه دالًا
    String? customerTable;
    var bestScore = -1;
    tables.forEach((name, rows) {
      if (rows.isEmpty) return;
      final cols = rows.first.keys.map((k) => k.toLowerCase()).toSet();
      final hasName = _nameKeys.any(cols.contains);
      if (!hasName) return;
      var score = 1;
      final n = name.toLowerCase();
      if (n.contains('customer') ||
          n.contains('client') ||
          n.contains('عميل') ||
          n.contains('زبون')) {
        score += 3;
      }
      if (_phoneKeys.any(cols.contains)) score += 1;
      if (score > bestScore) {
        bestScore = score;
        customerTable = name;
      }
    });

    final customers = <Customer>[];
    final byOldId = <String, Customer>{};
    if (customerTable != null) {
      for (final row in tables[customerTable]!) {
        final name = _pick(row, _nameKeys)?.toString().trim() ?? '';
        if (name.isEmpty) continue;
        final c = Customer(
          id: _newId(),
          name: name,
          phone: _pick(row, _phoneKeys)?.toString().trim() ?? '',
        );
        customers.add(c);
        final oldId = _pick(row, _idKeys)?.toString();
        if (oldId != null) byOldId[oldId] = c;
        // رصيد جاهز في جدول العملاء نفسه إن لم توجد حركات لاحقًا
        final bal = _entryFromRow(row, balanceOnly: true);
        if (bal != null && _num(_pick(row, _amountKeys)) == null) {
          c.entries.add(bal);
        }
      }
    }

    // جداول الحركات: فيها مبلغ وربط بعميل
    var attached = 0;
    tables.forEach((name, rows) {
      if (name == customerTable || rows.isEmpty) return;
      final cols = rows.first.keys.map((k) => k.toLowerCase()).toSet();
      final hasAmount =
          _amountKeys.any(cols.contains) || _balanceKeys.any(cols.contains);
      if (!hasAmount) return;
      for (final row in rows) {
        final entry = _entryFromRow(row);
        if (entry == null) continue;
        Customer? target;
        final cid = _pick(row, _customerIdKeys)?.toString();
        if (cid != null) target = byOldId[cid];
        if (target == null) {
          final name2 = _pick(row, _nameKeys)?.toString().trim() ?? '';
          if (name2.isNotEmpty) {
            for (final c in customers) {
              if (_norm(c.name) == _norm(name2)) {
                target = c;
                break;
              }
            }
            target ??= Customer(
                id: _newId(),
                name: name2,
                phone: _pick(row, _phoneKeys)?.toString().trim() ?? '');
            if (!customers.contains(target)) customers.add(target);
          }
        }
        if (target == null) continue;
        // إن كان عنده رصيد منقول وحركات حقيقية، الحركات تكفي
        target.entries.removeWhere(
            (e) => e.note == 'رصيد منقول من التطبيق القديم');
        target.entries.add(entry);
        attached++;
      }
    });
    if (attached == 0 && customers.every((c) => c.entries.isEmpty)) {
      warnings.add('وجدنا العملاء دون حركات أو أرصدة واضحة في الملف؛ '
          'سيُستوردون بأسمائهم وأرقامهم فقط.');
    }
    for (final c in customers) {
      c.entries.sort((a, b) => a.date.compareTo(b.date));
    }
    return customers;
  }

  static List<Map<String, Object?>> _parseCsv(String text) {
    final lines = text
        .split(RegExp(r'\r?\n'))
        .where((l) => l.trim().isNotEmpty)
        .toList();
    if (lines.isEmpty) return [];
    final delimiter = lines.first.contains(';')
        ? ';'
        : (lines.first.contains('\t') ? '\t' : ',');
    List<String> splitLine(String line) {
      final out = <String>[];
      final buf = StringBuffer();
      var quoted = false;
      for (var i = 0; i < line.length; i++) {
        final ch = line[i];
        if (ch == '"') {
          if (quoted && i + 1 < line.length && line[i + 1] == '"') {
            buf.write('"');
            i++;
          } else {
            quoted = !quoted;
          }
        } else if (ch == delimiter && !quoted) {
          out.add(buf.toString().trim());
          buf.clear();
        } else {
          buf.write(ch);
        }
      }
      out.add(buf.toString().trim());
      return out;
    }

    final headers = splitLine(lines.first);
    final rows = <Map<String, Object?>>[];
    for (final line in lines.skip(1)) {
      final cells = splitLine(line);
      final row = <String, Object?>{};
      for (var i = 0; i < headers.length && i < cells.length; i++) {
        row[headers[i]] = cells[i];
      }
      rows.add(row);
    }
    return rows;
  }
}
