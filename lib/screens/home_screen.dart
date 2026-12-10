import 'package:flutter/material.dart';
import '../app/theme.dart';
import '../models/customer.dart';
import '../services/backup_service.dart';
import '../services/store.dart';
import '../services/update_service.dart';
import '../widgets/customer_dialogs.dart';
import '../widgets/glass_nav.dart';
import 'customer_screen.dart';
import 'customers_screen.dart';
import 'dashboard_screen.dart';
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
  int index = 0;
  final _pageController = PageController();

  static const _items = [
    GlassNavItem(Icons.home_outlined, Icons.home_rounded, 'الرئيسية'),
    GlassNavItem(Icons.people_outline, Icons.people_rounded, 'الزبائن'),
    GlassNavItem(
        Icons.bar_chart_outlined, Icons.bar_chart_rounded, 'الإحصائيات'),
    GlassNavItem(
        Icons.settings_outlined, Icons.settings_rounded, 'الإعدادات'),
  ];

  @override
  void initState() {
    super.initState();
    Store.load().then((v) {
      if (mounted) {
        setState(() {
          customers = v;
          loading = false;
        });
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) UpdateService.checkOnStartup(context);
        });
      }
    });
  }

  @override
  void dispose() {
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
    await showCustomerDialog(context, onSave: (c) {
      setState(() => customers.add(c));
      _save();
    });
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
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
      body: Stack(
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
    );
  }

  Widget _drawer(BuildContext context) {
    Widget tile(IconData icon, String label, VoidCallback onTap) => ListTile(
          leading: Icon(icon, color: daftarDeepOrange),
          title: Text(label,
              style: const TextStyle(fontWeight: FontWeight.w700)),
          onTap: () {
            Navigator.pop(context);
            onTap();
          },
        );
    return Drawer(
      child: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
            child: Row(children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Image.asset('assets/logo.png',
                    width: 54, height: 54, fit: BoxFit.cover),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('دفتر الديون',
                        style: TextStyle(
                            fontSize: 20, fontWeight: FontWeight.w900)),
                    Text('ديون المحل في جيبك',
                        style: TextStyle(color: Colors.grey, fontSize: 13)),
                  ],
                ),
              ),
            ]),
          ),
          const Divider(),
          tile(Icons.home_rounded, 'الرئيسية', () => _goTo(0)),
          tile(Icons.people_rounded, 'الزبائن', () => _goTo(1)),
          tile(Icons.bar_chart_rounded, 'الإحصائيات', () => _goTo(2)),
          tile(Icons.cloud_upload_outlined, 'النسخ الاحتياطي الآن',
              () => BackupService.exportBackup(customers)),
          tile(Icons.settings_rounded, 'الإعدادات والملاحظات',
              () => _goTo(3)),
          const Spacer(),
          const Padding(
            padding: EdgeInsets.all(18),
            child: Text('© issa • نسخة 0.2.0',
                style: TextStyle(color: Colors.grey, fontSize: 12)),
          ),
        ]),
      ),
    );
  }
}
