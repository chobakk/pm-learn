// Draws every page to PNG files: flutter test test/shots_test.dart --dart-define=OUT=/tmp/shots
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pmlearn/learn.dart';
import 'package:pmlearn/main.dart';
import 'package:pmlearn/store.dart';
import 'package:pmlearn/test.dart';
import 'package:pmlearn/ui.dart';
import 'package:pmlearn/wbs.dart';

import 'fonts.dart';

const out = String.fromEnvironment('OUT');

void main() {
  setUpAll(() async { TestWidgetsFlutterBinding.ensureInitialized(); Once.gap = 0; await fonts(); await app.load(); });
  for (final (name, size, dark, text) in [('360', const Size(360, 760), false, 16), ('dark', const Size(412, 900), true, 16), ('320', const Size(320, 640), false, 19)]) {
    testWidgets(name, (t) async {
      t.view.physicalSize = size * 2; t.view.devicePixelRatio = 2; t.view.padding = const FakeViewPadding(top: 48);
      addTearDown(t.view.reset);
      app.restore('');
      app.s['theme'] = dark ? 'dark' : 'light'; app.s['size'] = text;
      for (final l in app.les.take(17)) { app.read[l.id] = 1; }
      for (final (i, c) in app.cards.take(90).indexed) { app.boxes[c.f] = [i % 6, 20000 + (i % 9 == 0 ? 0 : 9000)]; }
      app.exams.addAll([[1, 62.5], [2, 71.0]]);
      app.wrong[app.qs[3].z[0]] = 1;
      await t.pumpWidget(RepaintBoundary(key: const ValueKey('all'), child: const PmApp()));
      await t.pumpAndSettle();
      var n = 0;
      Future<void> shot(String s) async {
        await t.pumpAndSettle();
        if (out.isEmpty) return;
        final r = t.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('all')));
        await t.runAsync(() async { final i = await r.toImage(pixelRatio: 1.5); final b = await i.toByteData(format: ui.ImageByteFormat.png); File('$out/$name-${'${n++}'.padLeft(2, '0')}-$s.png')..createSync(recursive: true)..writeAsBytesSync(b!.buffer.asUint8List()); });
      }
      Future<void> page(Widget w, String s, [List<double> at = const [0]]) async {
        final nav = t.state<NavigatorState>(find.byType(Navigator).first);
        nav.push(MaterialPageRoute(builder: (_) => w));
        await t.pumpAndSettle();
        for (final y in at) { if (y > 0) { t.state<ScrollableState>(find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).last).position.moveTo(y * 1.0); } await shot('$s${y == 0 ? '' : '-${y.round()}'}'); }
        nav.pop(); await t.pumpAndSettle();
      }
      await shot('home');
      await t.drag(find.byType(Scrollable).first, const Offset(0, -500)); await shot('home2');
      await t.tap(find.text('دیسیپلین‌ها').last); await shot('disc');
      await t.tap(find.bySemanticsLabel(RegExp('^Piping ')).first); await shot('disc-open');
      await t.tap(find.text('فلش‌کارت').last); await shot('cards');
      await t.tap(find.text('آزمون').last); await shot('tests');
      await t.tap(find.text('تمرین').last); await shot('drill');
      await page(const Search(), 'search0');
      await page(const Search(first: 'PR'), 'search', [0, 700, 2600]);
      await page(LessonPage(app.les[30]), 'lesson-q');
      await page(LessonPage(app.les[3]), 'lesson', [0, 600, 1300]);
      await page(LessonPage(() { app.read[app.les[45].id] = 1; return app.les[45]; }()), 'lesson-d', [0, 600, 1300]);
      await page(Session(app.cards.take(5).toList()), 'card');
      await page(Quiz('آزمون', app.qs.take(3).toList()), 'quiz');
      app.startExam(); await page(const Exam(), 'exam', [0, 600]);
      final (e, m) = app.finishExam(); await page(Result(e, m), 'result', [0, 500]);
      await page(Item(app.wbs.rows[1][3]), 'item', [0, 500]);
      await page(const Files(), 'files'); await page(const Settings(), 'settings');
      app.android = true; app.version = '2.0.0'; app.onUp({'s': 'ready', 'v': '2.1.0', 'mb': '14.2 MB', 'notes': 'خط اول\nخط دوم'});
      await page(const About(), 'about', [0, 500]);
      await page(const Must(), 'must'); await page(const FeedbackPage(), 'feedback');
      app.android = false;
    });
  }
}
