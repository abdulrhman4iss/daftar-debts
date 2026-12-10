import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/recurring.dart';

/// حفظ قوالب التكرار التلقائي محليًا على الجهاز.
class RecurringService {
  static const _key = 'daftar_recurring_v1';

  static Future<List<RecurringTemplate>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List;
      return list
          .map((e) =>
              RecurringTemplate.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> save(List<RecurringTemplate> templates) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _key, jsonEncode(templates.map((t) => t.toJson()).toList()));
  }
}
