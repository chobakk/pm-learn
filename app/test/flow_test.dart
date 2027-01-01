// Uses the app like a person: tabs, lesson, cards, quiz, exam, search, outline.
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pmlearn/learn.dart';
import 'package:pmlearn/logic.dart' show today;
import 'package:pmlearn/main.dart';
import 'package:pmlearn/store.dart';
import 'package:pmlearn/test.dart';
import 'package:pmlearn/ui.dart';
import 'package:pmlearn/wbs.dart';

import 'fonts.dart';

void main() {
  final sent = <MethodCall>[];
  setUpAll(() async { TestWidgetsFlutterBinding.ensureInitialized(); Once.gap = 0; await fonts(); });
  setUp(() async {
    final b = TestWidgetsFlutterBinding.ensureInitialized();
    sent.clear();
    b.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('pm'), (c) async { sent.add(c); return switch (c.method) { 'version' => '2.0.0', 'get' => '{"read":{"q1":1}}', _ => null }; });
    await app.load();
  });
  Future<void> start(WidgetTester t) async { t.view.physicalSize = const Size(1080, 2280); t.view.devicePixelRatio = 3; addTearDown(t.view.reset); await t.pumpWidget(const PmApp()); await t.pumpAndSettle(); }
  final list = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).hitTestable();
  Future<void> tap(WidgetTester t, Finder f) async { if (f.evaluate().isEmpty) await t.scrollUntilVisible(f, 200, scrollable: list.last); await t.ensureVisible(f.first); await t.pumpAndSettle(); await t.tap(f.first); await t.pumpAndSettle(); }
  Map saved() => jsonDecode(sent.lastWhere((c) => c.method == 'put').arguments);

  testWidgets('lesson: answer hidden, learned, saved, next', (t) async {
    await start(t);
    expect(app.done, 1);
    await tap(t, find.textContaining('ادامه: '));
    expect(find.text('پاسخ کوتاه برای آزمون'), findsNothing);
    await tap(t, find.text('نمایش پاسخ'));
    expect(find.text('پاسخ کوتاه برای آزمون'), findsOneWidget);
    await tap(t, find.text('یاد گرفتم'));
    expect(saved()['read'], {'q1': 1, app.les[1].id: 1});
    expect(t.widget<LessonPage>(find.byType(LessonPage)).l, app.les[2]);
  });

  testWidgets('cards: turn, buttons, swipe', (t) async {
    await start(t);
    await tap(t, find.text('فلش‌کارت'));
    await tap(t, find.text('یادگیری ۱۵ کارت جدید'));
    await tap(t, find.text('نمایش پاسخ')); await tap(t, find.text('بلد بودم'));
    expect(app.boxes[app.cards[0].f], [1, today() + 1]);
    await tap(t, find.text('نمایش پاسخ')); await tap(t, find.text('بلد نبودم'));
    expect(app.boxes[app.cards[1].f], [0, today()]);
    await tap(t, find.text('نمایش پاسخ'));
    await t.drag(find.text('پاسخ'), const Offset(-250, 0)); await t.pumpAndSettle();
    expect(app.boxes[app.cards[2].f], [1, today() + 1]);
    await tap(t, find.text('نمایش پاسخ'));
    await t.drag(find.text('پاسخ'), const Offset(40, 0), warnIfMissed: false); await t.pumpAndSettle();
    expect(app.boxes[app.cards[3].f], null);
  });

  testWidgets('quiz: a wrong answer is kept and leaves when it is answered right', (t) async {
    await start(t);
    await tap(t, find.text('آزمون')); await tap(t, find.text('۱۰ سؤال تصادفی'));
    var o = t.widget<Options>(find.byType(Options));
    o.onPick!((o.q['a'] + 1) % 4); await t.pumpAndSettle();
    expect(app.wrongQs.single.z[0], o.q['q']);
    expect(find.text('اشتباه بود'), findsOneWidget);
    for (var i = 0; i < 9; i++) { await tap(t, find.text('سؤال بعد')); o = t.widget<Options>(find.byType(Options)); o.onPick!(o.q['a']); await t.pumpAndSettle(); }
    await tap(t, find.text('دیدن نتیجه'));
    expect(find.text('۹ از ۱۰'), findsOneWidget);
    await tap(t, find.text('بازگشت'));
    await tap(t, find.textContaining('سؤال اشتباه'));
    o = t.widget<Options>(find.byType(Options)); o.onPick!(o.q['a']); await t.pumpAndSettle();
    expect(app.wrongQs, isEmpty);
  });

  testWidgets('exam: kept when left, finished with a question, marked', (t) async {
    await start(t);
    await tap(t, find.text('آزمون')); await tap(t, find.text('شروع آزمون'));
    t.widget<Options>(find.byType(Options)).onPick!(1); await t.pump();
    await tap(t, find.text('بعدی'));
    expect(find.text('سؤال ۲ از ۴۰'), findsOneWidget);
    await t.binding.handlePopRoute(); await t.pumpAndSettle();
    await tap(t, find.text('ادامه آزمون نیمه‌کاره'));
    expect(find.text('سؤال ۲ از ۴۰'), findsOneWidget);
    await tap(t, find.text('پایان آزمون')); await tap(t, find.text('انصراف'));
    expect(app.s['exam'], isNotNull);
    for (final (i, q) in (app.s['exam']['qs'] as List).indexed) { app.s['exam']['ans'][i] = q['a']; }
    await tap(t, find.text('پایان آزمون')); await tap(t, find.text('پایان و دیدن نمره'));
    expect(find.byType(Result), findsOneWidget); expect(find.text('۱۰۰'), findsOneWidget);
    expect((app.exams.length, app.s['exam']), (1, null));
    await tap(t, find.text('بازگشت'));
    app.startExam(); app.s['exam']['end'] = 0; await t.pumpAndSettle();
    await tap(t, find.text('ادامه آزمون نیمه‌کاره'));
    expect(find.byType(Result), findsOneWidget);
  });

  testWidgets('disciplines: list and treemap open the activities, Back goes to the first tab', (t) async {
    await start(t);
    await tap(t, find.text('دیسیپلین‌ها'));
    await tap(t, find.descendant(of: find.byType(SliverList), matching: find.textContaining('Electrical')));
    expect(find.textContaining('Electrical Cabling'), findsWidgets);
    t.state<ScrollableState>(list.last).position.jumpTo(0); await t.pumpAndSettle();
    await tap(t, find.bySemanticsLabel(RegExp(r'^HVAC ')));
    expect(find.textContaining('HVAC'), findsWidgets);
    expect(find.textContaining('Electrical Cabling'), findsNothing);
    await t.binding.handlePopRoute(); await t.pumpAndSettle();
    expect(find.byType(Hero2).hitTestable(), findsOneWidget);
  });

  testWidgets('search: typed text gives activities; a row opens and Back returns to the same place', (t) async {
    await start(t);
    await tap(t, find.textContaining('جستجو'));
    await t.enterText(find.byType(TextField), 'PR'); await t.pump(const Duration(seconds: 1)); await t.pumpAndSettle();
    expect(find.byType(RecipeCard), findsWidgets);
    await t.drag(list.last, const Offset(0, -300)); await t.pumpAndSettle();
    final s = t.state<ScrollableState>(list.last), y = s.position.pixels;
    expect(y, greaterThan(100));
    await t.tap(find.descendant(of: find.byType(Acts), matching: find.byType(InkWell)).hitTestable().first); await t.pumpAndSettle();
    expect(find.byType(Item), findsOneWidget);
    await t.binding.handlePopRoute(); await t.pumpAndSettle();
    expect(s.position.pixels, y);
    await t.enterText(find.byType(TextField), 'zzzz'); await t.pump(const Duration(seconds: 1));
    expect(find.textContaining('چیزی پیدا نشد'), findsOneWidget);
  });

  Future<void> up(WidgetTester t, Map x) async { await t.binding.defaultBinaryMessenger.handlePlatformMessage('pm', const StandardMethodCodec().encodeMethodCall(MethodCall('up', jsonEncode(x))), (_) {}); await t.pump(); await t.pump(const Duration(seconds: 1)); }
  const ready = {'s': 'ready', 'v': '2.1.0', 'mb': '20.1 MB', 'notes': 'یک\nدو', 'ask': true};

  testWidgets('update states', (t) async {
    await start(t);
    await tap(t, find.byTooltip('درباره برنامه و به‌روزرسانی'));
    await t.tap(find.text('بررسی نسخه جدید')); await t.pump();
    expect((sent.last.method, sent.last.arguments), ('check', true));
    await up(t, {'s': 'dl', 'p': 40}); expect(find.textContaining('۴۰٪'), findsOneWidget);
    await up(t, ready);
    await t.tap(find.text('نصب')); await t.pump();
    expect(sent.last.method, 'install');
    await up(t, {'s': 'err', 'm': 'cancel'}); expect(find.text('نصب'), findsOneWidget);
    await up(t, {'s': 'err', 'm': 'no space'}); expect(find.text('بررسی نسخه جدید'), findsOneWidget);
    await up(t, {...ready, 'ask': false, 'quiet': true}); expect(find.textContaining('no space'), findsOneWidget); expect(find.text('نصب'), findsOneWidget);
    await up(t, {'s': 'last', 'v': '2.0.0'}); expect(find.text('نصب'), findsNothing);
  });

  testWidgets('update: checked at every open and return, asked once and only in a calm moment', (t) async {
    await start(t); opened();
    int n(String m) => sent.where((c) => c.method == m).length;
    Future<void> away() async { for (final s in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) { t.binding.handleAppLifecycleStateChanged(s); } await t.pumpAndSettle(); }
    expect((n('check'), sent.last.arguments), (1, false));
    await away(); expect(n('check'), 2);
    final question = find.text('نسخه ۲.۱.۰ آماده نصب است');
    await tap(t, find.text('آزمون')); await tap(t, find.text('۱۰ سؤال تصادفی'));
    await up(t, {...ready, 'quiet': true}); expect(question, findsNothing);
    app.startExam(); await t.binding.handlePopRoute(); await t.pumpAndSettle(); expect(question, findsNothing);      // the clock of the exam still runs
    app.s['exam'] = null; await t.tap(find.text('تمرین')); await t.pumpAndSettle(); expect(question, findsNothing);
    await t.tap(find.text('درس‌ها')); await t.pumpAndSettle(); expect(question, findsOneWidget); expect(n('asked'), 1);
    await tap(t, find.text('انصراف'));
    await away(); await up(t, {...ready, 'ask': false, 'quiet': true}); await t.pumpAndSettle(); expect(question, findsNothing);
    await up(t, ready); await t.pumpAndSettle(); await t.tap(find.text('نصب')); await t.pump(); await t.pump(const Duration(seconds: 1));      // the next launch
    expect(n('install'), 1); expect(find.byType(About), findsOneWidget);
  });

  testWidgets('settings: theme, size and reset with a question', (t) async {
    await start(t);
    await tap(t, find.byTooltip('تنظیمات'));
    await tap(t, find.text('تیره')); expect(Theme.of(t.element(find.byType(Settings))).brightness, Brightness.dark);
    await tap(t, find.text('بزرگ')); expect(saved()['size'], 19);
    await tap(t, find.text('پاک کردن همه پیشرفت من')); await tap(t, find.text('انصراف')); expect(app.done, 1);
    await tap(t, find.text('پاک کردن همه پیشرفت من')); await tap(t, find.text('پاک کردن')); expect(app.done, 0); expect(find.byType(Settings), findsNothing);
    expect(saved()['theme'], 'dark');
  });

  testWidgets('a double tap does not act on what the first tap has just drawn', (t) async {
    await start(t);
    Once.gap = 350; addTearDown(() => Once.gap = 0);
    await tap(t, find.textContaining('ادامه: '));
    final at = t.getCenter(find.text('نمایش پاسخ'));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
    await t.tapAt(at); await t.pumpAndSettle(); await t.tapAt(at); await t.pumpAndSettle();
    expect(app.done, 1); expect(find.text('یاد گرفتم'), findsOneWidget);
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
    await t.tapAt(at); await t.pumpAndSettle();
    expect(app.done, 2);
    app.startExam(); go(t.element(find.byType(LessonPage)), const Exam()); await t.pumpAndSettle();
    final n = t.getCenter(find.text('بعدی')); await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
    for (var i = 0; i < 5; i++) { await t.tapAt(n); await t.pump(const Duration(milliseconds: 60)); }
    expect(app.s['exam']['i'], 5);
    await t.pumpAndSettle();
  });

  testWidgets('exam and drills start every question at the top', (t) async {
    await start(t);
    t.view.physicalSize = const Size(1080, 1500);
    app.startExam(); go(t.element(find.byType(Hero2)), const Exam()); await t.pumpAndSettle();
    final s = t.state<ScrollableState>(list.last).position..jumpTo(200); await t.pump();
    await tap(t, find.text('بعدی')); expect(s.pixels, 0);
    app.s['exam'] = null; await t.pumpWidget(const SizedBox());
  });
}
