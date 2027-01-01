/// Home, search, lessons and flashcards.
library;

import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'logic.dart';
import 'store.dart';
import 'test.dart';
import 'ui.dart';
import 'wbs.dart';

/* ---------- home ---------- */
class Home extends StatefulWidget {
  const Home({super.key});
  @override State<Home> createState() => _HomeState();
}
class _HomeState extends State<Home> {
  @override Widget build(BuildContext context) {
    final p = Pal.of(context), n = app.done, total = app.les.length;
    return ListView(padding: EdgeInsets.zero, children: [
      Hero2(n: n, total: total),
      Padding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 24), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Semantics(button: true, child: Material(color: p.card, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: p.line)), clipBehavior: Clip.antiAlias,
          child: InkWell(onTap: () => go(context, const Search()), child: Padding(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13), child: Row(children: [Icon(Icons.search, color: p.mut), const SizedBox(width: 10), const Expanded(child: Mut('جستجو: PR، شمع، TK-20316، Float'))]))))),
        const Head('برنامه یادگیری'),
        Material(color: p.card, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: p.line)), clipBehavior: Clip.antiAlias, child: Column(children: [
          for (final (i, s) in app.secs.indexed) ...[if (i > 0) Divider(height: 1, color: p.line), _section(context, i, s, total)],
        ])),
        const SizedBox(height: 12),
        Go('همه فعالیت‌های ۱۲ شیت PMS', sub: 'با WV و WF', lead: Icon(Icons.table_chart_outlined, color: p.mut), onTap: () => go(context, const Files())),
      ])),
    ]);
  }

  /// One section is a summary bar of a Gantt chart: its place and length are its share of all lessons.
  Widget _section(BuildContext context, int i, Sec s, int total) {
    final p = Pal.of(context), a = app.of(s.id).toList(), n = a.where(app.isRead).length, before = app.les.indexOf(a.first), on = app.open == s.id;
    return Column(children: [
      Semantics(button: true, expanded: on, child: InkWell(onTap: () => setState(() => app.open = on ? null : s.id), child: Padding(padding: const EdgeInsets.fromLTRB(16, 14, 16, 14), child: Column(children: [
        Row(children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [T(s.t, style: const TextStyle(fontWeight: FontWeight.w700, height: 1.6)), Mut(s.sub)])),
          Mut('${fa(n)} از ${fa(a.length)}'),
          AnimatedRotation(turns: on ? .5 : 0, duration: const Duration(milliseconds: 200), child: Icon(Icons.expand_more, color: p.mut)),
        ]),
        const SizedBox(height: 10),
        ExcludeSemantics(child: LayoutBuilder(builder: (_, c) => Container(height: 12, decoration: BoxDecoration(color: p.soft.withValues(alpha: .6), borderRadius: BorderRadius.circular(3)), alignment: AlignmentDirectional.centerStart,
          child: Padding(padding: EdgeInsetsDirectional.only(start: c.maxWidth * before / total), child: Container(width: c.maxWidth * a.length / total, decoration: BoxDecoration(color: secColor[i].withValues(alpha: .38), borderRadius: BorderRadius.circular(3)), alignment: AlignmentDirectional.centerStart,
            child: FractionallySizedBox(widthFactor: n / a.length, heightFactor: 1, child: DecoratedBox(decoration: BoxDecoration(color: secColor[i], borderRadius: BorderRadius.circular(3))))))))),
      ])))),
      AnimatedSize(duration: Duration(milliseconds: still(context) ? 0 : 260), curve: Curves.easeOutCubic, alignment: Alignment.topCenter, child: !on ? const SizedBox(width: double.infinity) : Column(children: [
        for (final l in a) LesTile(l),
        const SizedBox(height: 8),
      ])),
    ]);
  }
}
class LesTile extends StatelessWidget {
  final Lesson l;
  const LesTile(this.l, {super.key});
  @override Widget build(BuildContext context) {
    final p = Pal.of(context), r = app.isRead(l);
    return Semantics(button: true, child: InkWell(onTap: () => go(context, LessonPage(l)), child: Padding(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11), child: Row(children: [
      Container(width: 24, height: 24, decoration: BoxDecoration(color: r ? secColor[app.secNo(l.sec)] : null, border: r ? null : Border.all(color: p.mut.withValues(alpha: .5), width: 1.5), borderRadius: BorderRadius.circular(7)), child: r ? const Icon(Icons.check, size: 17, color: onVest, semanticLabel: 'یاد گرفتم') : null),
      const SizedBox(width: 12),
      Expanded(child: T(l.t, style: const TextStyle(height: 1.6))),
    ]))));
  }
}

/// The learner's progress on an S-curve, the chart of every progress report.
class Hero2 extends StatelessWidget {
  final int n, total;
  const Hero2({super.key, required this.n, required this.total});
  @override Widget build(BuildContext context) {
    final due = app.due.length, next = app.next;
    Widget icon(IconData i, String say, Widget page) => IconButton(onPressed: () => go(context, page), tooltip: say, icon: Icon(i, color: onSteel));
    return AnnotatedRegion(value: SystemUiOverlayStyle.light, child: Container(color: steel, padding: EdgeInsets.fromLTRB(20, MediaQuery.paddingOf(context).top + 8, 20, 20), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(child: Semantics(header: true, child: const Text('یادگیری کنترل پروژه', style: TextStyle(color: onSteel, fontSize: 17, fontWeight: FontWeight.w700)))),
        icon(Icons.system_update_alt, 'درباره برنامه و به‌روزرسانی', const About()), icon(Icons.tune, 'تنظیمات', const Settings()),
      ]),
      SizedBox(height: 176, child: Stack(children: [
        Positioned.fill(child: ExcludeSemantics(child: TweenAnimationBuilder(tween: Tween(begin: 0.0, end: n / total), duration: Duration(milliseconds: still(context) ? 0 : 1200), curve: Curves.easeInOutCubic, builder: (_, x, _) => CustomPaint(painter: SCurve(x))))),
        PositionedDirectional(top: 4, end: 0, child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          MediaQuery.withClampedTextScaling(maxScaleFactor: 1, child: Count(100 * n / total, (x) => '${fa(x.round())}٪', style: const TextStyle(color: onSteel, fontSize: 60, fontWeight: FontWeight.w900, height: 1.25))),
          Text('${fa(n)} از ${fa(total)} درس', style: const TextStyle(color: dimSteel, height: 1.5)),
        ])),
      ])),
      const SizedBox(height: 14),
      FilledButton(onPressed: () => go(context, LessonPage(next)), child: Row(children: [const Icon(Icons.play_arrow), const SizedBox(width: 8), Expanded(child: T('${n == total ? 'مرور' : n > 0 ? 'ادامه' : 'شروع'}: ${next.t}'))])),
      if (due > 0) Padding(padding: const EdgeInsets.only(top: 8), child: TextButton.icon(onPressed: () => go(context, Session(shuffled(app.due))), icon: const Icon(Icons.style_outlined, color: onSteel, size: 20), label: Text('مرور ${fa(due)} فلش‌کارت امروز', style: const TextStyle(color: onSteel, fontFamily: 'Vazirmatn', fontSize: 15, height: 1.6, fontWeight: FontWeight.w500)))),
    ])));
  }
}
class SCurve extends CustomPainter {
  final double x;
  SCurve(this.x);
  @override void paint(Canvas c, Size s) {
    Offset at(double t) => Offset(s.width * t, s.height - 8 - (s.height - 24) * (t * t * (3 - 2 * t)));
    Path path(double to) { final p = Path()..moveTo(0, at(0).dy); for (var i = 1; i <= 60; i++) { final o = at(to * i / 60); p.lineTo(o.dx, o.dy); } return p; }
    final grid = Paint()..color = const Color(0x14FFFFFF)..strokeWidth = 1;
    for (var i = 0; i <= 8; i++) { c.drawLine(Offset(s.width * i / 8, 0), Offset(s.width * i / 8, s.height), grid); }
    for (var i = 0; i <= 4; i++) { c.drawLine(Offset(0, s.height * i / 4), Offset(s.width, s.height * i / 4), grid); }
    final plan = Paint()..color = const Color(0xFF6F80AB)..style = PaintingStyle.stroke..strokeWidth = 2.5..strokeCap = StrokeCap.round;
    for (final m in path(1).computeMetrics()) { for (var d = 0.0; d < m.length; d += 11) { c.drawPath(m.extractPath(d, d + 5), plan); } }
    if (x > 0) {
      c.drawPath(path(x)..lineTo(at(x).dx, s.height)..lineTo(0, s.height)..close(), Paint()..color = const Color(0x2EFF7A2E));
      c.drawPath(path(x), Paint()..color = vest..style = PaintingStyle.stroke..strokeWidth = 5..strokeCap = StrokeCap.round..strokeJoin = StrokeJoin.round);
    }
    c.drawCircle(at(x), 9, Paint()..color = onSteel);
    c.drawCircle(at(x), 5, Paint()..color = vest);
  }
  @override bool shouldRepaint(SCurve o) => o.x != x;
}

/* ---------- search ---------- */
class Search extends StatefulWidget {
  final String first;
  const Search({super.key, this.first = ''});
  @override State<Search> createState() => _SearchState();
}
class _SearchState extends State<Search> {
  late final ctl = TextEditingController(text: widget.first);
  late String q = widget.first;
  bool all = false;
  Timer? wait;
  // the search text of all lessons takes 0.3 s on a slow phone: made one lesson at a time while the user types
  @override void initState() { super.initState(); () async { for (final l in app.les) { l.text; await Future<void>.delayed(Duration.zero); } }(); }
  @override void dispose() { wait?.cancel(); ctl.dispose(); super.dispose(); }
  void set(String x) { wait?.cancel(); setState(() { q = x; all = false; }); }

  @override Widget build(BuildContext context) {
    final p = Pal.of(context), k = plain(q);
    return Scaffold(
      appBar: AppBar(titleSpacing: 0, title: TextField(controller: ctl, autofocus: widget.first.isEmpty, textInputAction: TextInputAction.search, style: TextStyle(fontSize: 17, color: p.ink, height: 1.5), onSubmitted: set,
          decoration: const InputDecoration(hintText: 'تجهیز، فعالیت، دیسیپلین یا درس', border: InputBorder.none), onChanged: (x) { wait?.cancel(); wait = Timer(const Duration(milliseconds: 180), () => set(x)); }),
        actions: [ValueListenableBuilder(valueListenable: ctl, builder: (_, v, _) => v.text.isEmpty ? const SizedBox() : IconButton(tooltip: 'پاک کردن', icon: const Icon(Icons.close), onPressed: () { ctl.clear(); set(''); }))]),
      body: k.isEmpty ? _ideas(context) : _results(k),
    );
  }

  Widget _ideas(BuildContext context) => ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
    const Mut('هر کلمه‌ای از فایل‌ها، فارسی یا انگلیسی. فعالیت‌های لازم با WV، WF، معنی و فرمول می‌آید.'),
    const SizedBox(height: 12),
    Wrap(spacing: 8, runSpacing: 8, children: [for (final x in ['PR', 'شمع', 'پمپ یونیت 52', 'TK-20316', 'هیدروتست', 'سینی کابل', 'HVAC', 'رنگ', 'آرماتور', 'Junction Box'])
      ActionChip(label: Text(x), labelStyle: TextStyle(fontFamily: 'Vazirmatn', fontSize: 15, height: 1.5, color: Pal.of(context).ink), backgroundColor: Pal.of(context).card, side: BorderSide(color: Pal.of(context).line), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          onPressed: () { ctl.text = x; FocusScope.of(context).unfocus(); set(x); })]),
  ]);

  Widget _results(String k) {
    final r = [for (final l in app.les) if (l.text.contains(k)) l], inT = [for (final l in r) if (k.length > 2 && plain(l.t).contains(k)) l], rest = [for (final l in r) if (!inT.contains(l)) l];
    final Found f = k.length > 1 || RegExp('[pvechrf]').hasMatch(k) ? app.wbs.find(q) : (pms: [], recs: []);
    final n = all ? 1 << 30 : 8;
    Widget les(List<Lesson> a) => Box(pad: const EdgeInsets.symmetric(vertical: 6), child: Column(children: [for (final l in a) LesTile(l)]));
    final w = <Widget Function()>[
      if (inT.isNotEmpty) ...[() => const Head('درس'), () => les(inT)],
      if (f.pms.isNotEmpty || f.recs.isNotEmpty) ...[
        () => Head('فعالیت‌های لازم'),
        () => Mut(f.recs.isEmpty ? 'فایل‌های پیمانکاران برای این مورد ریز فعالیت ندارند.' : '${fa(f.recs.length)} مجموعه در فایل پیمانکاران'),
        () => const SizedBox(height: 10),
        for (final (i, g) in f.recs.take(n).indexed) () => RecipeCard(g, open: i == 0, key: ValueKey('$k$i')),
        if (f.pms.isNotEmpty) ...[
          () => const Head('جای آن در PMS کل پروژه'),
          () => Box(child: T('${f.pms.length} ردیف، جمع WF: **${ltr(wp(sumF(f.pms)))}** از کل پروژه')),
          for (final x in f.pms.take(n)) () => RowTile(x, path: true),
        ],
        if (f.recs.length > n || f.pms.length > n) () => Soft('نمایش همه نتیجه‌ها', onTap: () => setState(() => all = true)),
        () => const SizedBox(height: 12),
        () => const How(),
      ],
      if (rest.isNotEmpty) ...[() => const Head('درس‌های دیگری که این عبارت را دارند'), () => les(rest)],
    ];
    if (w.isEmpty) return const Padding(padding: EdgeInsets.all(24), child: Mut('چیزی پیدا نشد. کلمه کوتاه‌تر یا معادل انگلیسی را امتحان کنید.'));
    return ListView.builder(key: ValueKey(k), keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag, padding: const EdgeInsets.fromLTRB(16, 4, 16, 32), itemCount: w.length, itemBuilder: (_, i) => w[i]());
  }
}

/* ---------- a lesson ---------- */
class LessonPage extends StatefulWidget {
  final Lesson l;
  const LessonPage(this.l, {super.key});
  @override State<LessonPage> createState() => _LessonState();
}
class _LessonState extends State<LessonPage> {
  late bool shown = app.isRead(widget.l);
  @override void initState() { super.initState(); app.open = widget.l.sec; }
  @override Widget build(BuildContext context) {
    final l = widget.l, p = Pal.of(context), sec = app.sec(l.sec), read = app.isRead(l), nx = app.after(l), c = secColor[app.secNo(l.sec)];
    Widget lab(IconData i, String t, Color c) => Padding(padding: const EdgeInsets.only(bottom: 6), child: Row(children: [Icon(i, size: 19, color: c), const SizedBox(width: 8), Expanded(child: Text(t, style: TextStyle(fontWeight: FontWeight.w700, color: c, fontSize: 15)))]));
    Widget part(int i, Widget lab, String s, {Color? color}) => Rise(i, child: Box(color: color, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [lab, T(s)])));
    void open(Lesson x) => Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => LessonPage(x)));
    return Pg(l.t,
      bottom: !shown ? FilledButton(onPressed: () => setState(() => shown = true), child: const Text('نمایش پاسخ'))
          : read ? (nx == null ? null : FilledButton(onPressed: () => open(nx), child: T('درس بعد: ${nx.t}', align: TextAlign.center)))
          : FilledButton(onPressed: () { HapticFeedback.lightImpact(); app.setRead(l, true); nx == null ? Navigator.pop(context) : open(nx); }, child: const Text('یاد گرفتم')),
      children: [
        Box(color: c, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(sec.t, style: const TextStyle(color: Color(0xCC1A2236), fontSize: 13.5, fontWeight: FontWeight.w500)), T(l.q, style: const TextStyle(fontSize: 19, height: 1.65, fontWeight: FontWeight.w700, color: Color(0xFF10182A)))])),
        if (!shown) const Padding(padding: EdgeInsets.symmetric(horizontal: 4), child: Mut('اول خودتان مثل جلسه آزمون بلند یا روی کاغذ جواب بدهید، بعد پاسخ را ببینید.')),
        if (shown) ...[
          part(0, lab(Icons.bolt, 'پاسخ کوتاه برای آزمون', p.accent), l.s),
          Rise(1, child: Box(child: Body(l.b))),
          part(2, lab(Icons.construction, 'مثال', p.ok), l.e, color: p.okb),
          part(3, lab(Icons.error_outline, 'دقت کنید', p.bad), l.m, color: p.badb),
          Go('${l.qs.length} سؤال چهارگزینه‌ای این درس', lead: Icon(Icons.fact_check_outlined, color: p.mut), onTap: () => go(context, Quiz(l.t, l.qs))),
          Go('${l.cards.length} فلش‌کارت این درس', lead: Icon(Icons.style_outlined, color: p.mut), onTap: () => go(context, Session(l.cards))),
          if (l.disc != null) Go('همه فعالیت‌های ${ltr(l.disc!)}', sub: 'مثل فایل Excel', lead: Icon(Icons.account_tree_outlined, color: p.mut), onTap: () => go(context, Scaffold(appBar: AppBar(title: const Text('دیسیپلین‌ها'), actions: const [WbsHelp()]), body: Disciplines(first: app.lines.indexWhere((x) => x.t == l.disc))))),
          if (read) TextButton(onPressed: () { app.setRead(l, false); Navigator.pop(context); }, child: Text('برگرداندن به «نیاز به مرور»', style: TextStyle(fontFamily: 'Vazirmatn', fontSize: 15, color: p.mut))),
        ],
      ]);
  }
}

/* ---------- flashcards ---------- */
class Cards extends StatelessWidget {
  const Cards({super.key});
  @override Widget build(BuildContext context) {
    final due = app.due, fresh = app.fresh, by = List.filled(7, 0);
    for (final c in app.cards) { by[app.box(c) + 1]++; }
    final top = by.reduce(max), known = by[4] + by[5] + by[6];
    return ListView(padding: EdgeInsets.fromLTRB(16, MediaQuery.paddingOf(context).top + 12, 16, 24), children: [
      Semantics(header: true, child: Text('فلش‌کارت', style: Theme.of(context).textTheme.titleLarge)),
      const SizedBox(height: 10),
      Box(color: steel, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${fa(known)} از ${fa(app.cards.length)} کارت را خوب بلدید', style: const TextStyle(color: onSteel, fontSize: 18, fontWeight: FontWeight.w700)),
        const SizedBox(height: 14),
        // the seven boxes of the spaced repetition, from "new" to "back in 35 days"
        MediaQuery.withClampedTextScaling(maxScaleFactor: 1, child: SizedBox(height: 132, child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [for (final (i, n) in by.indexed) Expanded(child: Semantics(label: '${i == 0 ? 'جدید' : 'جعبه $i'}: $n کارت', child: ExcludeSemantics(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 3), child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
          FittedBox(child: Text(fa(n), style: const TextStyle(color: onSteel, fontSize: 13, height: 1.5))),
          TweenAnimationBuilder(tween: Tween(begin: 0.0, end: n / top), duration: Duration(milliseconds: still(context) ? 0 : 700), curve: Curves.easeOutCubic, builder: (_, x, _) => Container(height: 4 + 76 * x, decoration: BoxDecoration(color: i == 0 ? const Color(0xFF52628C) : Color.lerp(const Color(0xFFFFD2B5), vest, (i - 1) / 5), borderRadius: BorderRadius.circular(4)))),
          const SizedBox(height: 4),
          FittedBox(child: Text(['جدید', 'امروز', '۱ روز', '۳ روز', '۷ روز', '۱۶ روز', '۳۵ روز'][i], style: const TextStyle(color: dimSteel, fontSize: 12, height: 1.5))),
        ])))))]))),
        const SizedBox(height: 16),
        if (due.isNotEmpty) FilledButton(onPressed: () => go(context, Session(shuffled(due))), child: Text('مرور ${fa(due.length)} کارت امروز')),
        if (due.isNotEmpty && fresh.isNotEmpty) const SizedBox(height: 8),
        if (fresh.isNotEmpty) due.isEmpty ? FilledButton(onPressed: () => go(context, Session(fresh.take(15).toList())), child: const Text('یادگیری ۱۵ کارت جدید')) : Soft('یادگیری ۱۵ کارت جدید', color: steel2, ink: onSteel, onTap: () => go(context, Session(fresh.take(15).toList()))),
      ])),
      const Mut('کارتی که بلد باشید دیرتر برمی‌گردد. کارتی که بلد نباشید همان جلسه تکرار می‌شود.'),
      const Head('کارت‌های یک بخش'),
      for (final s in app.secs) () { final a = [for (final c in app.cards) if (c.l.sec == s.id) c]; return Go(s.t, sub: '${a.length} کارت', lead: Dot(s.id), onTap: () => go(context, Session(shuffled(a)))); }(),
    ]);
  }
}

/// One round of cards: tap to turn, then swipe or press a button.
class Session extends StatefulWidget {
  final List<Fc> cards;
  const Session(this.cards, {super.key});
  @override State<Session> createState() => _SessionState();
}
class _SessionState extends State<Session> with TickerProviderStateMixin {
  late final a = widget.cards.toList();
  late final total = a.length;
  final again = <Fc>{};
  int know = 0;
  double dx = 0;
  late final flip = AnimationController(vsync: this, duration: const Duration(milliseconds: 420)), fly = AnimationController(vsync: this, duration: const Duration(milliseconds: 240));
  bool get open => flip.value > .5;
  @override void dispose() { flip.dispose(); fly.dispose(); super.dispose(); }

  void turn() { if (fly.isAnimating) return; HapticFeedback.selectionClick(); if (still(context)) { flip.value = open ? 0 : 1; } else { open ? flip.reverse() : flip.forward(); } setState(() {}); }

  Future<void> rate(int g) async {
    if (fly.isAnimating || a.isEmpty) return;
    HapticFeedback.lightImpact();
    if (!still(context)) {
      // the card leaves towards the button: forgot is on the right, knew on the left
      final from = dx, to = (g == 0 ? 1.4 : g == 2 ? -1.4 : 0) * MediaQuery.sizeOf(context).width;
      void step() => setState(() => dx = from + (to - from) * Curves.easeIn.transform(fly.value));
      fly.addListener(step);
      await fly.forward(from: 0);
      fly.removeListener(step);
      if (!mounted) return;
    }
    final c = a.removeAt(0);
    app.boxes[c.f] = grade(app.boxes[c.f], g, today());
    if (g == 0) {
      a.insert(min(4, a.length), c);
      again.add(c);
    } else if (g == 2 && !again.contains(c)) { know++; }
    app.save();
    fly.value = 0;
    flip.value = 0;
    setState(() => dx = 0);
  }

  @override Widget build(BuildContext context) {
    final p = Pal.of(context);
    if (a.isEmpty) return Pg('فلش‌کارت', bottom: FilledButton(onPressed: () => Navigator.pop(context), child: const Text('بازگشت')), children: [
      Box(color: steel, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('تمام شد', style: TextStyle(color: dimSteel)), Count(know.toDouble(), (x) => '${fa(x.round())} از ${fa(total)}', style: const TextStyle(color: onSteel, fontSize: 44, height: 1.4, fontWeight: FontWeight.w900)), const Text('کارت را همان بار اول بلد بودید', style: TextStyle(color: onSteel))])),
    ]);
    final c = a.first, w = MediaQuery.sizeOf(context).width;
    return Scaffold(
      appBar: AppBar(title: T('${a.length} کارت مانده')),
      body: SafeArea(child: Padding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 16), child: Column(children: [
        Bar(1 - a.length / max(total, a.length)),
        const SizedBox(height: 20),
        Expanded(child: Stack(children: [
          if (a.length > 1) Positioned.fill(top: 14, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 14), child: DecoratedBox(decoration: BoxDecoration(color: p.soft, borderRadius: BorderRadius.circular(24))))),
          Positioned.fill(bottom: 14, child: GestureDetector(
            onTap: turn,
            onHorizontalDragUpdate: (d) { if (open && !fly.isAnimating) setState(() => dx += d.delta.dx); },
            onHorizontalDragEnd: (d) { if (!open || fly.isAnimating) return; final v = d.primaryVelocity ?? 0; dx.abs() > w * .28 || v.abs() > 700 && v.sign == dx.sign ? rate(dx > 0 ? 0 : 2) : setState(() => dx = 0); },
            onHorizontalDragCancel: () => setState(() => dx = 0),
            child: Transform.translate(offset: Offset(dx, 0), child: Transform.rotate(angle: dx / w * .12, child: AnimatedBuilder(animation: flip, builder: (_, _) {
              final t = flip.value, back = t > .5;
              return Transform(alignment: Alignment.center, transform: Matrix4.identity()..setEntry(3, 2, .0011)..rotateY(pi * (back ? t - 1 : t)), child: _face(context, c, back));
            }))),
          )),
        ])),
        const SizedBox(height: 14),
        ListenableBuilder(listenable: flip, builder: (_, _) => open ? Row(children: [
          Expanded(child: Soft('بلد نبودم', color: p.badb, ink: p.bad, onTap: () => rate(0))), const SizedBox(width: 8),
          Expanded(child: Soft('سخت بود', onTap: () => rate(1))), const SizedBox(width: 8),
          Expanded(child: Soft('بلد بودم', color: p.okb, ink: p.ok, onTap: () => rate(2))),
        ]) : FilledButton(onPressed: turn, child: const Text('نمایش پاسخ'))),
      ]))),
    );
  }

  Widget _face(BuildContext context, Fc c, bool back) {
    final p = Pal.of(context), sec = app.sec(c.l.sec), col = secColor[app.secNo(c.l.sec)], fg = back ? p.ink : const Color(0xFF10182A);
    final say = dx > 24 ? 'بلد نبودم' : dx < -24 ? 'بلد بودم' : '';
    return Semantics(button: true, child: Container(width: double.infinity, height: double.infinity, padding: const EdgeInsets.all(22), decoration: BoxDecoration(color: back ? p.card : col, borderRadius: BorderRadius.circular(24), border: Border.all(color: back ? p.line : Colors.transparent)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(say.isNotEmpty ? say : back ? 'پاسخ' : sec.t, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: say.isEmpty ? (back ? p.mut : const Color(0xCC1A2236)) : dx > 0 ? p.bad : p.ok)),
      Expanded(child: Center(child: SingleChildScrollView(child: Column(children: [Semantics(liveRegion: true, child: T(back ? c.b : c.f, align: TextAlign.center, style: TextStyle(color: fg, fontSize: back ? 19 : 24, height: 1.7, fontWeight: back ? FontWeight.w500 : FontWeight.w900))),
      if (back) TextButton(onPressed: () => go(context, LessonPage(c.l)), child: T('درس: ${c.l.t}', style: TextStyle(fontFamily: 'Vazirmatn', fontSize: 14, color: p.accent))),
      ])))),
    ])));
  }
}
