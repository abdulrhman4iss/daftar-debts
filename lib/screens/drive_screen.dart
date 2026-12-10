import 'package:flutter/material.dart';
import '../models/customer.dart';
import '../services/backup_service.dart';
import '../widgets/backup_countdown_card.dart';

/// جوجل درايف: حالة الربط والعدّاد اليومي وتصدير النسخة.
class DriveScreen extends StatelessWidget {
  const DriveScreen({super.key, required this.customers});
  final List<Customer> customers;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('جوجل درايف')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          const BackupCountdownCard(),
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Icon(Icons.cloud_outlined,
                        size: 32, color: Theme.of(context).colorScheme.primary),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text('حالة الربط: غير مربوط بعد',
                          style: TextStyle(
                              fontSize: 17, fontWeight: FontWeight.w800)),
                    ),
                  ]),
                  const SizedBox(height: 10),
                  const Text(
                    'الهدف: نسخة احتياطية تلقائية يوميًا الساعة 1:00 ليلًا '
                    'إلى Google Drive حق صاحب المحل، مع إشعار قبلها وبعدها. '
                    'الربط الحقيقي بحساب صاحب المحل يأتي في المرحلة التالية؛ '
                    'حتى ذلك الحين تقدر تصدّر النسخة الآن وتشاركها أو تحفظها '
                    'في درايف يدويًا.',
                    style: TextStyle(height: 1.6),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: () => BackupService.exportBackup(customers),
            icon: const Icon(Icons.cloud_upload_outlined),
            label: const Text('حفظ نسخة احتياطية الآن'),
          ),
          const SizedBox(height: 10),
          const Text(
            'عدد الزبائن في النسخة الحالية سيظهر داخل ملف النسخة عند التصدير.',
            style: TextStyle(color: Colors.grey, fontSize: 12.5),
          ),
        ],
      ),
    );
  }
}
