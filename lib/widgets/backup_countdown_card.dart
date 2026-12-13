import 'dart:async';
import 'package:flutter/material.dart';
import '../app/theme.dart';
import '../services/backup_alarm_service.dart';

/// بطاقة عدّاد حي للنسخ الاحتياطي اليومي القادم الساعة 22:30.
/// منبّه دقيق يكتب الملف مباشرة، وتنبيه ثانوي 22:00.
class BackupCountdownCard extends StatefulWidget {
  const BackupCountdownCard({super.key});
  @override
  State<BackupCountdownCard> createState() => _BackupCountdownCardState();
}

class _BackupCountdownCardState extends State<BackupCountdownCard> {
  Timer? _timer;
  Duration _left = Duration.zero;

  @override
  void initState() {
    super.initState();
    _tick();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  void _tick() {
    final now = DateTime.now();
    final next = BackupAlarmService.nextBackupTime(now);
    if (mounted) setState(() => _left = next.difference(now));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final h = _left.inHours;
    final m = _left.inMinutes % 60;
    final s = _left.inSeconds % 60;
    String two(int v) => v.toString().padLeft(2, '0');
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF6D3B16), Color(0xFF263238), Color(0xFF102027)],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.22),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: daftarOrange.withValues(alpha: 0.22),
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(Icons.cloud_upload_outlined,
                color: Color(0xFFFFB74D), size: 28),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'النسخ الاحتياطي اليومي',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 3),
                Text(
                  'القادم الليلة 10:30 — بعد $h ساعة و$m دقيقة',
                  style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.82),
                      fontSize: 13),
                ),
              ],
            ),
          ),
          Text(
            '${two(h)}:${two(m)}:${two(s)}',
            textDirection: TextDirection.ltr,
            style: const TextStyle(
              color: Color(0xFFFFB74D),
              fontSize: 17,
              fontWeight: FontWeight.w800,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
