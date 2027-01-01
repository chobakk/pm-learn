import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'learn.dart';
import 'logic.dart' show fa;
import 'report.dart';
import 'store.dart';
import 'test.dart';
import 'ui.dart';
import 'wbs.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* { yield LicenseEntryWithLineBreaks(['Vazirmatn'], await rootBundle.loadString('assets/fonts/FONT-LICENSE.txt')); });
  await report.load();
  if (report.live) {
    final print = FlutterError.onError;
    FlutterError.onError = (d) { print?.call(d); if (!d.silent) report.crash(d.exception, d.stack); };
    PlatformDispatcher.instance.onError = (e, s) { report.crash(e, s); return false; };
  }
  report.open();
  await app.load();
  runApp(const PmApp());
  opened();
}

void opened() {
  app.look();
  AppLifecycleListener(onShow: () { app.look(); report.show(); }, onHide: report.hide);      // every return to the screen
}

final _light = theme(Brightness.light), _dark = theme(Brightness.dark);      // one object each: a new one at every save would fade the whole app for 200 ms
class PmApp extends StatelessWidget {
  const PmApp({super.key});
  @override Widget build(BuildContext context) => ListenableBuilder(listenable: Listenable.merge([app, report]), builder: (_, _) => MaterialApp(
    title: 'کنترل پروژه', debugShowCheckedModeBanner: false, locale: const Locale('fa'), supportedLocales: const [Locale('fa')], localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: _light, darkTheme: _dark, themeMode: switch (app.s['theme']) { 'light' => ThemeMode.light, 'dark' => ThemeMode.dark, _ => ThemeMode.system },
    // the text size of the app multiplies the size set in the phone
    builder: (c, child) { final m = MediaQuery.of(c); return MediaQuery(data: m.copyWith(textScaler: TextScaler.linear((m.textScaler.scale(16) / 16 * app.s['size'] / 16).clamp(.8, 2))), child: report.blocked ? const Blocked() : Once(child: child!)); },
    home: const Shell(),
  ));
}

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override State<Shell> createState() => _ShellState();
}
class _ShellState extends State<Shell> {
  int tab = 0;
  final seen = {0};      // a tab is built when it is first opened and then keeps its place
  @override void initState() { super.initState(); app.addListener(_calm); report.addListener(_calm); }
  @override void dispose() { app.removeListener(_calm); report.removeListener(_calm); super.dispose(); }
  @override void didChangeDependencies() { super.didChangeDependencies(); ModalRoute.isCurrentOf(context); _calm(); }      // also when the page or dialog above closes
  /// What the app has to say waits for a calm moment: one of the tabs on top, no exam, no drill.
  void _calm() => WidgetsBinding.instance..ensureVisualUpdate()..addPostFrameCallback((_) async {
    if (!mounted || tab == 4 || app.examRuns || ModalRoute.of(context)?.isCurrent != true) return;
    if (report.required && !report.skip) {
      go(context, const Must());
    } else if (report.news.firstOrNull case final n?) {
      report.read(n);
      await sure(context, n.title, n.body, 'بستن', ask: false);
    } else if (app.ask) {
      app.asked();
      final x = app.got!;
      if (await sure(context, 'نسخه ${fa(x['v'])} آماده نصب است', [report.message, '${x['notes'] ?? ''}'.trim()].where((t) => t.isNotEmpty).join('\n\n'), 'نصب') && mounted) { go(context, const About()); app.install(); }
    }
  });
  void _tab(int i) { setState(() { tab = i; seen.add(i); }); _calm(); }
  @override Widget build(BuildContext context) => PopScope(canPop: tab == 0, onPopInvokedWithResult: (did, _) { if (!did) _tab(0); }, child: Scaffold(
    body: AnnotatedRegion(value: tab != 0 && Theme.of(context).brightness == Brightness.light ? SystemUiOverlayStyle.dark : SystemUiOverlayStyle.light, child: ListenableBuilder(listenable: app, builder: (_, _) => IndexedStack(index: tab, children: [
      // Home, Cards and Tests are not const: they must be built again when the progress changes
      // ignore: prefer_const_constructors
      for (final (i, w) in [() => Home(), () => const Disciplines(), () => Cards(), () => Tests(), () => const Drills()].indexed) seen.contains(i) ? w() : const SizedBox(),
    ]))),
    bottomNavigationBar: MediaQuery.withClampedTextScaling(maxScaleFactor: 1.05, child: NavigationBar(selectedIndex: tab, onDestinationSelected: _tab, destinations: const [
      NavigationDestination(icon: Icon(Icons.menu_book_outlined), selectedIcon: Icon(Icons.menu_book), label: 'درس‌ها'),
      NavigationDestination(icon: Icon(Icons.account_tree_outlined), selectedIcon: Icon(Icons.account_tree), label: 'دیسیپلین‌ها'),
      NavigationDestination(icon: Icon(Icons.style_outlined), selectedIcon: Icon(Icons.style), label: 'فلش‌کارت'),
      NavigationDestination(icon: Icon(Icons.fact_check_outlined), selectedIcon: Icon(Icons.fact_check), label: 'آزمون'),
      NavigationDestination(icon: Icon(Icons.calculate_outlined), selectedIcon: Icon(Icons.calculate), label: 'تمرین'),
    ])),
  ));
}
