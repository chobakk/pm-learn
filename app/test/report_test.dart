// The reports against a small server that plays the manager app.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pmlearn/learn.dart';
import 'package:pmlearn/main.dart';
import 'package:pmlearn/report.dart';
import 'package:pmlearn/store.dart';
import 'package:pmlearn/test.dart';
import 'package:pmlearn/ui.dart';

const dev = 'ab3bab36fedf3e99585057a189e0421cc0725530d45b9f6a5128e2764453f1e5';

void main() {
  final b = TestWidgetsFlutterBinding.ensureInitialized();
  late HttpServer srv;
  late Object Function(Map) answer;
  final got = <Map>[], heads = <HttpHeaders>[];
  String? saved, native;
  var status = 200;
  List of(String type) => got.where((x) => x['type'] == type).toList();
  Future<void> until(bool Function() ok) async { for (var i = 0; i < 300 && !ok(); i++) { await Future<void>.delayed(const Duration(milliseconds: 10)); } expect(ok(), true); }
  Future<Report> start([String? url]) async {
    final r = Report()..url = url ?? 'http://127.0.0.1:${srv.port}/r'..apiKey = 'pub';
    await r.load(); r.open(); addTearDown(r.hide);
    return r;
  }

  setUp(() async {
    Once.gap = 0;
    HttpOverrides.global = null;      // the test binding refuses every request
    got.clear(); heads.clear(); saved = native = null; status = 200;
    answer = (_) => {'ok': true, 'blocked': false, 'update': null, 'announcements': []};
    srv = await HttpServer.bind('127.0.0.1', 0);
    srv.listen((q) async {
      final x = jsonDecode(await utf8.decodeStream(q)) as Map;
      heads.add(q.headers); got.add(x);
      q.response.statusCode = status; q.response.write(jsonEncode(answer(x))); await q.response.close();
    });
    b.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('pm'), (c) async {
      if (c.method == 'keep') { saved = c.arguments; native = null; }
      return c.method == 'report' ? {'device': dev, 'name': 'samsung SM-A546E', 'os': 'Android 15', 'version': '2.0.0', 's': saved ?? '', 'crash': native} : c.method == 'version' ? '2.0.0' : null;
    });
  });
  tearDown(() => srv.close(force: true));

  test('open, then beats only while the app is on the screen', () async {
    final r = Report()..url = 'http://127.0.0.1:${srv.port}/r'..apiKey = 'pub'..every = const Duration(milliseconds: 100);
    await r.load(); r.open();
    await until(() => of('beat').length > 1);
    expect(got.first, {'v': 1, 'app': 'pmlearn', 'key': reportAppKey, 'type': 'open', 'device': dev, 'name': 'samsung SM-A546E', 'platform': 'android', 'os': 'Android 15', 'version': '2.0.0', 'lang': 'fa'});
    expect((heads.first.value('apikey'), heads.first.value('content-type'), heads.first.value('authorization')), ('pub', 'application/json', null));
    r.hide(); await Future<void>.delayed(const Duration(milliseconds: 200));
    final n = got.length; await Future<void>.delayed(const Duration(milliseconds: 300)); expect(got.length, n);
    r.show(); r.hide(); await until(() => got.length == n + 1);
    expect(of('open').length, 1);
  });

  test('without an address nothing is sent, kept or shown', () async {
    final r = await start('');
    r.crash(StateError('x'), StackTrace.current); r.show(); r.hide();
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect((r.live, r.blocked, got.length, saved), (false, false, 0, null));
  });

  test('block: remembered offline, not touched by a refusal, lifted by a good answer, not copied to another phone', () async {
    answer = (_) => {'ok': true, 'blocked': true};
    var r = await start(); await until(() => r.blocked);
    r = await start('http://127.0.0.1:1/'); await Future<void>.delayed(const Duration(milliseconds: 200)); expect(r.blocked, true);
    answer = (_) => {'ok': false, 'error': 'unknown_app', 'blocked': false};
    r = await start(); await until(() => got.length == 2); await Future<void>.delayed(const Duration(milliseconds: 100)); expect(r.blocked, true);
    final keep = saved;
    saved = jsonEncode({...jsonDecode(keep!), 'device': 'other'}); r = Report()..url = 'x'; await r.load(); expect(r.blocked, false);
    saved = keep; answer = (_) => {'ok': true, 'blocked': false};
    r = await start(); expect(r.blocked, true); await until(() => !r.blocked);
  });
  test('a refusal or a dead server never blocks or forces', () async {
    answer = (_) => {'ok': false, 'error': 'busy', 'blocked': true, 'update': {'required': true}};
    var r = await start(); await until(() => got.isNotEmpty); await Future<void>.delayed(const Duration(milliseconds: 100)); expect((r.blocked, r.required), (false, false));
    answer = (_) => 'not an object';
    r = await start(); await until(() => got.length == 2); expect((r.blocked, r.required), (false, false));
    final dead = 'http://127.0.0.1:${srv.port}/r'; await srv.close(force: true); r = await start(dead); await r.post('beat'); expect((r.live, r.blocked), (true, false));
  });

  test('forced update, message in the other language, each announcement once', () async {
    answer = (_) => {'ok': true, 'blocked': false, 'update': {'latest': '9.0.0', 'required': true, 'message': {'en': 'Faster.'}}, 'announcements': [{'id': 12, 'title': {'en': 'Closed', 'fa': 'تعطیل'}, 'body': {'fa': null, 'en': 'Friday'}}]};
    var r = await start(); await until(() => r.required);
    expect((r.message, r.news.single.title, r.news.single.body), ('Faster.', 'تعطیل', 'Friday'));
    r.read(r.news.single); r.show(); await until(() => got.length == 2); await Future<void>.delayed(const Duration(milliseconds: 100)); expect(r.news, isEmpty);
    r.hide(); r = await start(); expect(r.required, false); await until(() => r.required); expect(r.news, isEmpty);
    answer = (_) => {'ok': true, 'blocked': false, 'update': null}; r.show(); await until(() => !r.required); expect(r.message, '');
  });

  test('feedback and crashes wait for the next good open; the same id again until the server has it', () async {
    final up = answer;
    answer = (x) => x['type'] == 'open' ? up(x) : {'ok': false, 'error': 'busy'};
    var r = await start(); await until(() => got.isNotEmpty);
    expect(await r.feedback(' سلام ', ''), false);
    r.crash(const FormatException('bad "secret"', 'the whole input'), StackTrace.fromString('#0  App.load (package:pmlearn/store.dart:45)'));
    r.crash(const FormatException('bad "secret"', 'the whole input'), StackTrace.fromString('#0  App.load (package:pmlearn/store.dart:45)'));
    native = jsonEncode({'error': 'java.lang.IllegalStateException', 'stack': 'at com.chobakk.pmlearn.Main.a(Main.java:12)', 'version': '1.9.0'});
    expect(of('crash'), isEmpty);
    final id = of('feedback').single['id'];
    expect(id, matches(RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$')));
    r.hide(); answer = (x) => x['type'] == 'crash' && x['data']['where'] == null ? {'ok': false, 'error': 'bad_request'} : up(x);
    r = await start(); await until(() => of('crash').length == 2 && (jsonDecode(saved!)['crash'] as List).isEmpty);
    expect(of('feedback').last['id'], id); expect(of('feedback').last['data'], {'text': 'سلام'});
    expect(of('crash').first['data'], {'error': 'FormatException: bad *', 'stack': '#0  App.load (package:pmlearn/store.dart:45)', 'version': '2.0.0'});
    expect(of('crash').last['data'], {'error': 'java.lang.IllegalStateException', 'stack': 'at com.chobakk.pmlearn.Main.a(Main.java:12)', 'version': '1.9.0', 'where': 'android'});
    expect(jsonDecode(saved!)['feedback'], isEmpty);
    expect(await r.feedback('x', 'me@x.com'), true);
  });
  test('a feedback that the server answers with 400 is dropped; U+0000 is not sent', () async {
    final r = await start(); await until(() => got.isNotEmpty);
    status = 400; expect(await r.feedback('a\u0000b', ''), false);
    expect(got.last['data'], {'text': 'ab'}); expect(jsonDecode(saved!)['feedback'], isEmpty);
    status = 500; expect(await r.feedback('c', ''), false); expect(jsonDecode(saved!)['feedback'].length, 1);
  });
  test('the queues keep the newest 20 and 5', () async {
    final r = await start('http://127.0.0.1:1/');
    for (var i = 0; i < 25; i++) { await r.feedback('$i', ''); r.crash(StateError('no $i'), null); }
    final s = jsonDecode(saved!);
    expect((s['feedback'].length, s['feedback'].last['data']['text'], s['crash'].length, s['crash'].last['data']['error']), (20, '24', 5, 'StateError: Bad state: no 24'));
  });

  Future<void> begin(WidgetTester t, {String? url}) async {
    t.view.physicalSize = const Size(1080, 2280); t.view.devicePixelRatio = 3; addTearDown(t.view.reset);
    app.up = {}; app.got = null; app.ask = false;
    report..url = url ?? 'http://127.0.0.1:${srv.port}/r'..required = false..skip = false..news = [];
    addTearDown(() { report.url = ''; report.live = false; report.hide(); });
    await t.runAsync(() async { await app.load(); await report.load(); });
    await t.pumpWidget(const PmApp()); await t.pumpAndSettle();
  }
  Future<void> tell(WidgetTester t, String type) async { await t.runAsync(() async { final n = got.length; type == 'open' ? report.open() : report.show(); await until(() => got.length > n); await Future<void>.delayed(const Duration(milliseconds: 100)); report.hide(); }); await t.pumpAndSettle(); }

  testWidgets('on the screen: announcement, forced update with a way out, block', (t) async {
    answer = (_) => {'ok': true, 'blocked': false, 'update': {'latest': '9.0.0', 'required': true, 'message': {'fa': '<b>سریع‌تر</b>'}}, 'announcements': [{'id': 1, 'title': {'fa': 'خبر'}, 'body': {'fa': '**متن**'}}]};
    await begin(t);
    go(t.element(find.byType(Hero2)), Quiz('آزمون', app.qs.take(2).toList())); await t.pumpAndSettle();
    await tell(t, 'open'); expect(find.byType(Must), findsNothing); expect(find.byType(AlertDialog), findsNothing);
    await t.binding.handlePopRoute(); await t.pumpAndSettle();
    expect(find.byType(Must), findsOneWidget); expect(find.text('<b>سریع‌تر</b>'), findsOneWidget);
    await t.binding.handlePopRoute(); await t.pumpAndSettle(); expect(find.byType(Must), findsOneWidget);
    expect(find.text('فعلاً ادامه می‌دهم'), findsNothing);
    app.onUp({'s': 'ready', 'v': '9.0.0', 'mb': '1 MB'}); app.onUp({'s': 'err', 'm': 'cancel'}); await t.pumpAndSettle(); expect(find.text('فعلاً ادامه می‌دهم'), findsNothing);
    app.onUp({'s': 'err', 'm': 'GitHub 503'}); await t.pumpAndSettle();
    await t.tap(find.text('فعلاً ادامه می‌دهم')); await t.pumpAndSettle();
    expect(find.byType(Must), findsNothing); expect(find.text('خبر'), findsOneWidget); expect(find.text('**متن**'), findsOneWidget);
    await t.tap(find.text('بستن')); await t.pumpAndSettle(); await tell(t, 'beat'); expect(find.text('خبر'), findsNothing); expect(find.byType(Must), findsNothing);
    report.skip = false; await tell(t, 'beat'); expect(find.byType(Must), findsOneWidget);
    await t.pump(const Duration(seconds: 31)); expect(find.text('فعلاً ادامه می‌دهم'), findsOneWidget);
    answer = (_) => {'ok': true, 'blocked': false, 'update': null}; await tell(t, 'beat'); expect(find.byType(Must), findsNothing); expect(find.byType(Hero2), findsOneWidget);
    answer = (_) => {'ok': true, 'blocked': true}; await tell(t, 'beat');
    expect(find.textContaining('مسدود شده است'), findsOneWidget); expect(find.textContaining('ab3bab36'), findsOneWidget); expect(find.byType(Hero2), findsNothing);
    answer = (_) => {'ok': true, 'blocked': false}; await tell(t, 'beat'); expect(find.byType(Hero2), findsOneWidget);
  });

  testWidgets('feedback: the button, the unsent text, sent and waiting', (t) async {
    final field = find.byType(TextField);
    Future<void> about() async { go(t.element(find.byType(Hero2)), const About()); await t.pumpAndSettle(); await t.scrollUntilVisible(find.textContaining('نام دستگاه'), 200, scrollable: find.byType(Scrollable).last); await t.drag(find.byType(Scrollable).last, const Offset(0, -400)); await t.pumpAndSettle(); }
    Future<void> send() async { await t.runAsync(() async { await t.tap(find.text('ارسال')); await Future<void>.delayed(const Duration(milliseconds: 300)); }); await t.pumpAndSettle(); }
    await begin(t, url: ''); await about();
    expect(find.text('ارسال بازخورد'), findsNothing);
    await begin(t); await t.binding.handlePopRoute(); await t.pumpAndSettle(); await about();
    await t.tap(find.text('ارسال بازخورد')); await t.pumpAndSettle();
    await t.enterText(field.first, 'خوب است'); await t.pump(); await t.binding.handlePopRoute(); await t.pumpAndSettle();
    await t.tap(find.text('ارسال بازخورد')); await t.pumpAndSettle(); expect(find.text('خوب است'), findsOneWidget);
    answer = (_) => {'ok': false, 'error': 'busy'}; await send(); expect(find.text('وقتی آنلاین شوید ارسال می‌شود'), findsOneWidget);
    await t.tap(find.text('بستن')); await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50))); await t.pumpAndSettle(); expect(find.byType(FeedbackPage), findsNothing);
    await t.tap(find.text('ارسال بازخورد')); await t.pumpAndSettle(); expect(find.text('خوب است'), findsNothing);
    await t.enterText(field.first, 'باز هم'); await t.pump(); answer = (_) => {'ok': true}; await send(); expect(find.text('ارسال شد'), findsOneWidget);
    expect(got.last['data'], {'text': 'باز هم'}); expect(jsonDecode(saved!)['feedback'].length, 1);
  });

  test('clean', () {
    for (final (a, z) in [
      ('open /data/user/0/My Files/a b.pdf: failed', 'open *: failed'), (r'C:\Users\Ali Reza\x.txt, no', '*, no'), ('at docs/secret.txt now', 'at * now'), (r'..\a\b.txt', '*'), ('see file:///sdcard/x y', 'see * y'),
      ('mail ali@x.com now', 'mail * now'), ('type \'Null\' of "a b" and «علی» “x”', 'type * of * and * *'), ('open "not closed\nnext', 'open *\nnext'), ('call 09121234567 or ۰۹۱۲۳۴۵ 1234', 'call * or * 1234'),
      ('#1  X.y (package:flutter/src/a.dart:120:5)', '#1  X.y (package:flutter/src/a.dart:120:5)'), ('dart:io/file_impl.dart', 'dart:io/file_impl.dart'),
    ]) { expect(clean(a), z); }
  });
}
