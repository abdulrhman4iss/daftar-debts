import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../app/format.dart';
import '../app/theme.dart';
import '../models/customer.dart';
import '../services/backup_service.dart';
import '../services/notification_service.dart';
import '../services/sms_service.dart';
import '../services/store.dart';
import '../services/update_service.dart';
import '../widgets/customer_dialogs.dart';
import '../widgets/entry_dialog.dart';
import '../widgets/glass_nav.dart';
import '../widgets/menu_actions.dart';
import 'customer_screen.dart';
import 'customers_screen.dart';
import 'dashboard_screen.dart';
import 'backup_list_screen.dart';
import 'recurring_screen.dart';
import 'reports_screen.dart';
import 'settings_screen.dart';
import 'stats_screen.dart';

/// الهيكل الرئيسي: تنقل بالسحب يمين/يسار مثل إنستغرام +
/// شريط أيقونات زجاجي شفاف + قائمة جانبية.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<Customer> customers = [];
  bool loading = true;
  bool _backupPageOpen = false;
  bool _pendingBackupOpen = false;
  int index = 0;
  final _pageController = PageController();

  static const _items = [
    GlassNavItem(Icons.home_outlined, Icons.home_rounded, 'الرئيسية'),
    GlassNavItem(Icons.people_outline, Icons.people_rounded, 'العملاء'),
    GlassNavItem(
        Icons.bar_chart_outlined, Icons.bar_chart_rounded, 'الإحصائيات'),
    GlassNavItem(
        Icons.settings_outlined, Icons.settings_rounded, 'الإعدادات'),
  ];

  @override
  void initState() {
    super.initState();
    // الضغط على إشعار النسخ الاحتياطي يفتح صفحة النسخ والاسترجاع.
    NotificationService.onBackupNotificationTap = _openBackupPage;
    Store.load().then((v) {
      if (mounted) {
        setState(() {
          customers = v;
          loading = false;
        });
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          if (_pendingBackupOpen ||
              NotificationService.consumePendingBackupRoute()) {
            _pendingBackupOpen = false;
            _openBackupPage();
          } else {
            UpdateService.checkOnStartup(context);
          }
        });
      }
    });
  }

  @override
  void dispose() {
    if (NotificationService.onBackupNotificationTap == _openBackupPage) {
      NotificationService.onBackupNotificationTap = null;
    }
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    await Store.save(customers);
    if (mounted) setState(() {});
  }

  void _goTo(int i) {
    _pageController.animateToPage(
      i,
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _openCustomer(Customer c) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CustomerScreen(customer: c, onChanged: _save),
      ),
    );
    if (mounted) setState(() {});
  }

  Future<void> _addCustomer() async {
    await showCustomerDialog(context, onSave: (c) async {
      setState(() => customers.add(c));
      await _save();
      final r = await SmsService.notifyNewCustomer(context, c);
      final msg = SmsService.feedback(r, c.name);
      if (msg != null && mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(msg)));
      }
    });
  }


  Future<void> _quickAddAmount() async {
    if (customers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('أضف عميلًا أولًا ثم أضف مبلغًا له')),
      );
      await _addCustomer();
      return;
    }
    final sorted = [...customers]..sort((a, b) => a.name.compareTo(b.name));
    final customer = await showModalBottomSheet<Customer>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 4, 20, 8),
            child: Text('إضافة مبلغ — اختر العميل',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          ),
          Flexible(
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: sorted.length,
              itemBuilder: (_, i) => ListTile(
                leading: const Icon(Icons.person_outline,
                    color: daftarDeepOrange),
                title: Text(sorted[i].name,
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text('المبلغ المتبقي: ${fmt(sorted[i].balance)}'),
                onTap: () => Navigator.pop(ctx, sorted[i]),
              ),
            ),
          ),
          const SizedBox(height: 8),
        ]),
      ),
    );
    if (customer == null || !mounted) return;
    final entry = await showEntryDialog(context,
        allowTypeChoice: true, customerName: customer.name);
    if (entry != null) {
      setState(() => customer.entries.add(entry));
      HapticFeedback.lightImpact();
      await _save();
      final r = await SmsService.notifyEntry(context, customer, entry);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(SmsService.feedback(r, customer.name) ??
                  'تمت إضافة المبلغ إلى ${customer.name} ✅')),
        );
      }
    }
  }

  void _openBackupPage() {
    if (!mounted || _backupPageOpen) return;
    if (loading) {
      // الواجهة لم تجهز بعد؛ يُفتح بعد تحميل البيانات.
      _pendingBackupOpen = true;
      return;
    }
    _backupPageOpen = true;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => BackupListScreen(
          customers: customers,
          onImport: (restored) async {
            setState(() => customers = restored);
            await _save();
          },
        ),
      ),
    ).then((_) => _backupPageOpen = false);
  }

  void _openReport(ReportKind kind) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ReportsScreen(customers: customers, kind: kind),
      ),
    );
  }

  Future<void> _exitApp() async {
    final sure = await confirmDialog(
      context,
      title: 'خروج؟',
      message: 'بياناتك محفوظة على الجهاز، تقدر ترجع أي وقت.',
      confirmLabel: 'خروج',
    );
    if (!sure || !mounted) return;
    if (kIsWeb) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('على الموقع: أغلق الصفحة للخروج')),
      );
    } else {
      await SystemNavigator.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Scaffold(
        body: DaftarBackground(
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    }
    final pages = [
      DashboardScreen(
        customers: customers,
        onOpenCustomer: _openCustomer,
        onAddCustomer: _addCustomer,
        onSeeAllCustomers: () => _goTo(1),
      ),
      CustomersScreen(
        customers: customers,
        onOpenCustomer: _openCustomer,
        onChanged: _save,
      ),
      StatsScreen(customers: customers),
      SettingsScreen(
        customers: customers,
        onImport: (restored) async {
          setState(() => customers = restored);
          await _save();
        },
      ),
    ];
    return Scaffold(
      drawer: _drawer(context),
      body: DaftarBackground(
        child: Stack(
        children: [
          SafeArea(
            bottom: false,
            child: Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
                child: Row(children: [
                  Builder(
                    builder: (ctx) => IconButton(
                      icon: const Icon(Icons.menu_rounded),
                      tooltip: 'القائمة',
                      onPressed: () => Scaffold.of(ctx).openDrawer(),
                    ),
                  ),
                  const Spacer(),
                  ValueListenableBuilder<ThemeMode>(
                    valueListenable: themeModeNotifier,
                    builder: (_, mode, __) => IconButton(
                      icon: Icon(mode == ThemeMode.dark
                          ? Icons.light_mode_outlined
                          : Icons.dark_mode_outlined),
                      tooltip: 'الوضع الليلي/النهاري',
                      onPressed: () => setThemeMode(
                          mode == ThemeMode.dark
                              ? ThemeMode.light
                              : ThemeMode.dark),
                    ),
                  ),
                ]),
              ),
              Expanded(
                child: PageView(
                  controller: _pageController,
                  onPageChanged: (i) => setState(() => index = i),
                  children: pages,
                ),
              ),
            ]),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: GlassNav(index: index, items: _items, onTap: _goTo),
          ),
        ],
        ),
      ),
    );
  }

  Widget _drawer(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    Widget tile(IconData icon, String label, VoidCallback onTap) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        child: Material(
          color: (dark ? Colors.white : Colors.white)
              .withValues(alpha: dark ? 0.07 : 0.55),
          borderRadius: BorderRadius.circular(18),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () {
              Navigator.pop(context);
              onTap();
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              child: Row(children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [daftarOrange, daftarDeepOrange],
                      begin: Alignment.topRight,
                      end: Alignment.bottomLeft,
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: Colors.white, size: 19),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(label,
                      style: const TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 15)),
                ),
                Icon(Icons.chevron_left_rounded,
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withValues(alpha: 0.45)),
              ]),
            ),
          ),
        ),
      );
    }

    Widget section(String label) => Padding(
          padding: const EdgeInsets.fromLTRB(22, 16, 22, 6),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(label,
                style: TextStyle(
                    color: daftarDeepOrange,
                    fontWeight: FontWeight.w900,
                    fontSize: 13)),
          ),
        );

    return Drawer(
      backgroundColor: Colors.transparent,
      elevation: 0,
      width: 330,
      child: ClipRRect(
        borderRadius:
            const BorderRadius.horizontal(left: Radius.circular(32)),
        child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: dark
                    ? [
                        const Color(0xFF122127),
                        const Color(0xFF0D171C),
                      ]
                    : [
                        const Color(0xFFEAF3F2),
                        const Color(0xFFF7FAF9),
                      ],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              border: Border(
                left: BorderSide(
                  color: dark ? Colors.white.withValues(alpha: 0.12) : const Color(0xFFD5E3E1),
                ),
              ),
            ),
            child: SafeArea(
              child: Column(children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 6),
                  child: Row(children: [
                    const DaftarLogo(size: 58),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('دفتر الديون',
                              style: TextStyle(
                                  fontSize: 21, fontWeight: FontWeight.w900)),
                          Text('إدارة حسابات العملاء بسهولة',
                              style:
                                  TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13)),
                        ],
                      ),
                    ),
                  ]),
                ),
                Expanded(
                  child: RepaintBoundary(
                    child: ListView(
                    cacheExtent: 700,
                    physics: const ClampingScrollPhysics(),
                    padding: const EdgeInsets.only(bottom: 10),
                    children: [
                      section('الرئيسية'),
                      tile(Icons.home_rounded, 'الرئيسية', () => _goTo(0)),
                      tile(Icons.people_rounded, 'العملاء', () => _goTo(1)),
                      tile(Icons.add_circle_rounded, 'إضافة مبلغ',
                          _quickAddAmount),
                      section('التقارير'),
                      tile(
                          Icons.summarize_outlined,
                          'تقرير - إجمالي المبالغ',
                          () => _openReport(ReportKind.totals)),
                      tile(
                          Icons.receipt_long_outlined,
                          'تقرير - تفاصيل كل المبالغ',
                          () => _openReport(ReportKind.details)),
                      tile(
                          Icons.calendar_month_outlined,
                          'تقرير - إجمالي المبالغ شهريًا',
                          () => _openReport(ReportKind.monthly)),
                      tile(
                          Icons.category_outlined,
                          'تقرير - إجمالي التصنيفات',
                          () => _openReport(ReportKind.categories)),
                      tile(
                          Icons.swap_horiz_rounded,
                          'تقرير - حركة الحسابات',
                          () => _openReport(ReportKind.accounts)),
                      tile(Icons.autorenew_rounded, 'التكرار التلقائي', () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => RecurringScreen(
                                customers: customers, onChanged: _save),
                          ),
                        ).then((_) {
                          if (mounted) setState(() {});
                        });
                      }),
                      section('النسخ الاحتياطي'),
                      tile(Icons.backup_outlined, 'اعمل نسخة احتياطية الآن',
                          () async {
                        final r = await BackupService.saveDatedBackup(
                            customers,
                            requestPermission: true,
                            manual: true);
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                          content: Text(r.ok
                              ? 'حُفظت النسخة ${r.fileName}'
                                  '${r.localPath != null ? '\n${r.localPath}' : ''}'
                              : '⚠️ تعذر حفظ النسخة — جرّب مجددًا'),
                        ));
                        // بعد النسخ: انتقال تلقائي إلى صفحة DB
                        // وفتح مجموعة تاريخ اليوم.
                        if (r.ok) {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => BackupListScreen(
                                customers: customers,
                                initialDate: DateTime.now(),
                                onImport: (restored) async {
                                  setState(() => customers = restored);
                                  await _save();
                                },
                              ),
                            ),
                          );
                        }
                      }),
                      tile(Icons.cloud_download_outlined,
                          'استرجاع قاعدة البيانات', () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => BackupListScreen(
                              customers: customers,
                              onImport: (restored) async {
                                setState(() => customers = restored);
                                await _save();
                              },
                            ),
                          ),
                        );
                      }),
                      tile(Icons.folder_open_outlined,
                          'ملفات قاعدة البيانات — DB/ديون', () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => BackupListScreen(
                              customers: customers,
                              onImport: (restored) async {
                                setState(() => customers = restored);
                                await _save();
                              },
                            ),
                          ),
                        );
                      }),
                      section('البرنامج'),
                      tile(Icons.settings_rounded, 'إعدادات', () => _goTo(3)),
                      tile(Icons.support_agent_outlined, 'للتواصل والدعم',
                          () => showFeedbackDialog(context)),
                      tile(Icons.info_outline_rounded, 'حول البرنامج',
                          () => showAboutDaftar(context)),
                      tile(Icons.exit_to_app_rounded, 'خروج', _exitApp),
                    ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 4, 18, 16),
                  child: Text(
                      '© issa • نسخة ${UpdateService.currentVersion}',
                      style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12)),
                ),
              ]),
            ),
          ),
        ),
    );
  }
}
