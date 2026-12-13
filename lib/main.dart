import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'app/theme.dart';
import 'screens/splash_screen.dart';
import 'services/backup_scheduler.dart';
import 'services/notification_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await loadThemeMode();
  await NotificationService.init(requestPermission: true);
  await NotificationService.scheduleDailyBackupReminder();
  await initBackupScheduler();
  WidgetsBinding.instance.addObserver(_BackupResumeObserver());
  runApp(const DaftarApp());
}

/// عند عودة التطبيق للواجهة: تعويض نسخة 22:30 إن فاتت أثناء إغلاقه
/// أو تأجيل النظام لها ليلًا، دون انتظار فتح بارد جديد.
class _BackupResumeObserver with WidgetsBindingObserver {
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      maybeCatchUpBackup().ignore();
    }
  }
}

class DaftarApp extends StatelessWidget {
  const DaftarApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeModeNotifier,
      builder: (_, mode, __) => MaterialApp(
        title: 'دفتر الديون',
        debugShowCheckedModeBanner: false,
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        theme: daftarTheme(Brightness.light),
        darkTheme: daftarTheme(Brightness.dark),
        themeMode: mode,
        home: const SplashScreen(),
      ),
    );
  }
}
