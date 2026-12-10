import 'dart:async';
import 'backup_service.dart';
import 'store.dart';

Timer? _timer;

/// ويب: مؤقّت داخل الصفحة حتى 1:00 ليلًا + تعويض عند الفتح.
Future<void> initBackupScheduler() async {
  await _catchUpIfMissed();
  _armTimer();
}

void _armTimer() {
  _timer?.cancel();
  final now = DateTime.now();
  var next = DateTime(now.year, now.month, now.day, 1);
  if (!next.isAfter(now)) next = next.add(const Duration(days: 1));
  _timer = Timer(next.difference(now), () async {
    await _runBackup();
    _armTimer();
  });
}

Future<void> _catchUpIfMissed() async {
  final now = DateTime.now();
  final todayOneAm = DateTime(now.year, now.month, now.day, 1);
  if (now.isBefore(todayOneAm)) return;
  final last = await BackupService.lastBackupAt();
  if (last == null || last.isBefore(todayOneAm)) await _runBackup();
}

Future<void> _runBackup() async {
  try {
    final customers = await Store.load();
    await BackupService.saveDatedBackup(customers);
  } catch (_) {}
}
