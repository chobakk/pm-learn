import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:pmlearn/logic.dart';
import 'package:pmlearn/store.dart';
import 'package:pmlearn/wbs.dart';

String text(String s) => inline(s).map((x) => x.t).join();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(app.load);

  test('text', () {
    expect(text('پیشرفت 25% است'), 'پیشرفت ۲۵٪ است');
    expect(text('ردیف ${iso('Unit 91 & 92')} با 3 مورد'), 'ردیف ${iso('Unit 91 & 92')} با ۳ مورد');
    expect(text('فاز 2-2 و Unit 52'), 'فاز 2-2 و Unit 52');
    expect(text('نتیجه 0.30 × 0.04 = 0.012 شد'), 'نتیجه \u20660.30 × 0.04 = 0.012\u2069 شد');
    expect([for (final s in inline('**W.V%** سهم `TF = -7`')) (s.bold, s.code)], [(true, false), (false, false), (false, true)]);
    final b = blocks(['**تیتر**', '- الف', '- ب', '| a | b |', '| 1 | 2% |', r'$ x = 1', 'متن']);
    expect([for (final x in b) x.k], ['h', 'u', 't', 'f', 'p']);
    expect(b[2].head, true);
  });

  test('cards come back later when they are known', () {
    expect(grade(null, 2, 100), [1, 101]);
    expect(grade([1, 100], 2, 100), [2, 103]);
    expect(grade([5, 100], 2, 100), [5, 135]);
    expect(grade([3, 200], 2, 100), [3, 200]);
    expect(grade([4, 100], 0, 100), [0, 100]);
    expect(grade([4, 100], 1, 100), [4, 101]);
  });

  test('exam', () {
    app.restore('');
    app.startExam();
    final q = app.s['exam']['qs'] as List;
    expect(q.length, 40);
    expect({for (final x in q) x['q']}.length, 40);
    expect(mark(q, [for (final x in q) x['a']]).total, closeTo(100, 1e-9));
    expect(mark(q, List.filled(40, null)).total, 0);
    expect(mark(q, [for (final x in q) x['area'] == 0 ? x['a'] : null]).total, closeTo(30, 1e-9));
    for (final x in q) { expect(app.qs.firstWhere((y) => y.z[0] == x['q']).z[1][0], x['o'][x['a']]); }
  });

  test('drills: four different options, none broken', () {
    for (final k in drills.keys) {
      for (var i = 0; i < 2000; i++) {
        final d = drills[k]!();
        expect(d.o.toSet().length, 4, reason: '$k $d');
        expect('$d', isNot(matches(RegExp(r'NaN|Infinity|null|\.0(?!\d)'))));
        expect(d.o.any((x) => x.startsWith('-') || x.endsWith('%') && double.parse(x.replaceAll('%', '')) > 100), false, reason: '$k $d');
      }
    }
  });

  test('progress of version 1.1.0 is read, broken parts are dropped alone', () {
    app.restore('{"read":{"q1":1},"cards":{"x":[2,20816],"bad":[9]},"wrong":{"w":1},"exams":[[20816,62.5],[20817,70]],"exam":null,"theme":"dark","size":19}');
    expect(app.isRead(app.byId['q1']!), true);
    expect(app.boxes, {'x': [2, 20816]});
    expect((app.wrong.length, app.exams.length, app.s['theme'], app.s['size']), (1, 2, 'dark', 19));
    app.startExam();
    app.s['exam']['ans'][3] = 2;
    final j = jsonEncode(app.s);
    app.restore(j);
    expect(jsonEncode(app.s), j);
    app.s['exam']['qs'][0]['o'] = [];
    app.restore(jsonEncode(app.s));
    expect(app.s['exam'], null);
    expect(app.isRead(app.byId['q1']!), true);
    for (final x in ['', '{', '[]', 'null', '{"read":[],"cards":5}']) { app.restore(x); expect(app.done, 0); }
  });

  test('activities are exactly those of the workbooks', () {
    final f = File('ref/wbs.json');
    if (!f.existsSync()) return;      // the workbook data is not in the repository
    for (final (k, s) in (jsonDecode(f.readAsStringSync()) as List).indexed) {
      for (final (i, r) in (s['r'] as List).indexed) {
        final o = app.wbs.rows[k][i];
        expect((o.p?.i ?? -1) == r['p'] && o.n == r['n'] && (o.v - r['v']).abs() <= 1e-5 * r['v'] + 1e-12 && (o.f - r['f']).abs() <= 1e-5 * r['f'] + 1e-12 && (r['t'] == '' || o.t == r['t']), true, reason: '${s['s']} ${r['n']}');
      }
    }
  });

  test('search', () {
    expect(words('PipeRack&BridgeFoundation'), ' pipe rack bridge foundation ');
    expect(words('PIPERACK ۵۳'), ' pipe rack 53 ');
    final w = app.wbs;
    String names(String q) => w.find(q).recs.map((g) => '${g.rows[0].p!.t} ${g.rows[0].t}').join('|');
    for (final q in ['PR', 'Pipe Rack & Bridge', 'Pipe Rack Structure', 'پایپ‌رک', 'pump', 'شمع', 'PR-5301', 'junction box', 'hvac', 'میلگرد', 'P-5301', 'hydrotest', 'ارت', 'TK-20316 C', 'SS4007', 'پمپ یونیت 52', 'شمع‌ها', 'ایزوگام', 'exchangers']) { expect(w.find(q).recs, isNotEmpty, reason: q); }
    expect(names('PR'), names('پایپ رک'));
    expect(names('PR'), allOf(contains('Foundation'), contains('Structure'), contains('Pile')));
    expect(w.find('zzz').pms.length + w.find('و').recs.length + w.find('').recs.length, 0);
    expect(w.find('TK-20316 C').recs.every((g) => g.rows[0].up.any((x) => x.t.contains('TK-20316 C'))), true);
    expect(w.find('drum').pms.any((r) => r.up.any((x) => x.t.contains('Column & Tower'))), false);
    expect((wp(.182929), wp(1), wp(.0000123)), ('18.3%', '100%', '0.00123%'));
  });

  test('outline holds every row once per discipline, treemap fills its box', () {
    expect(app.lines.length, 15);
    expect(app.lines.fold(0.0, (s, x) => s + x.f), closeTo(1, .002));
    final open = <String>{};
    toggle(open, app.lines[0]);
    expect(open, contains('d${app.wbs.disc.indexOf('Civil Works')}'));
    toggle(open, app.lines[0]);
    final f = [for (final x in app.lines) x.f], r = squarify(f, const Rect.fromLTWH(0, 0, 328, 210));
    final t = f.reduce((a, b) => a + b);
    for (final (i, q) in r.indexed) { expect(q.width * q.height, closeTo(328 * 210 * f[i] / t, .01)); expect(q.left >= -.01 && q.top >= -.01 && q.right <= 328.01 && q.bottom <= 210.01, true); }
    for (var i = 0; i < r.length; i++) { for (var j = 0; j < i; j++) { final x = r[i].intersect(r[j]); expect(min(x.width, x.height), lessThan(.01)); } }
  });
}
