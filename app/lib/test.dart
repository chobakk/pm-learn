/// Quizzes, the mock exam and the number drills.
library;

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'learn.dart';
import 'logic.dart';
import 'report.dart';
import 'store.dart';
import 'ui.dart';

const _tone = [Color(0xFFFF7A2E), Color(0xFFB8DA8D), Color(0xFF4ED5C7), Color(0xFF9FB1E6)];      // the four parts of the exam
String _pts(double x) => fa(n0(double.parse(x.toStringAsFixed(1)))).replaceFirst('.', '٫');

/// Scrolls to the explanation that has just appeared under the options.
void _show(GlobalKey k) => WidgetsBinding.instance.addPostFrameCallback((_) { final c = k.currentContext; if (c != null) Scrollable.ensureVisible(c, alignment: 1, duration: const Duration(milliseconds: 250), alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd); });

class Tests extends StatelessWidget {
  const Tests({super.key});
  @override Widget build(BuildContext context) {
    final last = app.exams.reversed.take(5).map((x) => _pts((x[1] as num).toDouble())).join('، '), w = app.wrongQs, p = Pal.of(context);
    return ListView(padding: EdgeInsets.fromLTRB(16, MediaQuery.paddingOf(context).top + 12, 16, 24), children: [
      Semantics(header: true, child: Text('آزمون', style: Theme.of(context).textTheme.titleLarge)),
      const SizedBox(height: 10),
      Box(color: steel, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('آزمون شبیه‌سازی', style: TextStyle(color: onSteel, fontSize: 20, fontWeight: FontWeight.w900)),
        const Text('۴۰ سؤال، ۶۰ دقیقه، با وزن فرم ارزیابی', style: TextStyle(color: dimSteel)),
        const SizedBox(height: 14),
        ExcludeSemantics(child: ClipRRect(borderRadius: BorderRadius.circular(6), child: SizedBox(height: 18, child: Row(children: [for (final (i, a) in areas.indexed) Expanded(flex: a.w, child: Container(margin: EdgeInsetsDirectional.only(start: i == 0 ? 0 : 2), color: _tone[i]))])))),
        const SizedBox(height: 10),
        for (final (i, a) in areas.indexed) Row(children: [Container(width: 10, height: 10, decoration: BoxDecoration(color: _tone[i], borderRadius: BorderRadius.circular(3))), const SizedBox(width: 10), Expanded(child: Text(a.t, style: const TextStyle(color: onSteel, fontSize: 14.5))), Text(fa(a.w), style: const TextStyle(color: onSteel, fontWeight: FontWeight.w700))]),
        const SizedBox(height: 14),
        FilledButton(onPressed: () { if (app.s['exam'] == null) app.startExam(); go(context, const Exam()); }, child: Text(app.s['exam'] == null ? 'شروع آزمون' : 'ادامه آزمون نیمه‌کاره')),
        if (last.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text('نمره‌های اخیر: $last', style: const TextStyle(color: dimSteel, fontSize: 14))),
      ])),
      if (w.isNotEmpty) Go('مرور ${w.length} سؤال اشتباه', lead: Icon(Icons.replay, color: p.bad), onTap: () => go(context, Quiz('مرور اشتباه‌ها', shuffled(w)))),
      Go('۱۰ سؤال تصادفی', sub: 'از همه بخش‌ها', lead: Icon(Icons.shuffle, color: p.mut), onTap: () => go(context, Quiz('۱۰ سؤال تصادفی', shuffled(app.qs).take(10).toList()))),
      const Head('سؤال‌های یک بخش'),
      for (final s in app.secs) () { final a = [for (final x in app.qs) if (x.l.sec == s.id) x]; return Go(s.t, sub: '${a.length} سؤال', lead: Dot(s.id), onTap: () => go(context, Quiz(s.t, shuffled(a)))); }(),
    ]);
  }
}

class Quiz extends StatefulWidget {
  final String title;
  final List<Qz> qs;
  const Quiz(this.title, this.qs, {super.key});
  @override State<Quiz> createState() => _QuizState();
}
class _QuizState extends State<Quiz> {
  late final a = [for (final x in widget.qs) x.make()];
  final why = GlobalKey();
  int i = 0, ok = 0;
  int? pick;
  void _pick(int v) {
    final q = a[i];
    setState(() { pick = v; ok += v == q['a'] ? 1 : 0; });
    app.note(q, v == q['a']);
    app.save();
    _show(why);
  }
  @override Widget build(BuildContext context) {
    if (i >= a.length) return Pg(widget.title, bottom: FilledButton(onPressed: () => Navigator.pop(context), child: const Text('بازگشت')), children: [
      Box(color: steel, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Count(ok.toDouble(), (x) => '${fa(x.round())} از ${fa(a.length)}', style: const TextStyle(color: onSteel, fontSize: 52, height: 1.4, fontWeight: FontWeight.w900)), Bar(ok / a.length, track: steel2), const SizedBox(height: 12), Text(ok == a.length ? 'همه را درست جواب دادید' : 'سؤال‌های اشتباه در بخش آزمون برای مرور نگه داشته شد', style: const TextStyle(color: onSteel))])),
    ]);
    final q = a[i], l = app.byId[q['les']]!;
    return Pg(widget.title, bottom: pick == null ? null : FilledButton(onPressed: () => setState(() { i++; pick = null; }), child: Text(i + 1 < a.length ? 'سؤال بعد' : 'دیدن نتیجه')), children: [
      Row(children: [Expanded(child: Bar(i / a.length)), const SizedBox(width: 12), Mut('${i + 1} از ${a.length}')]),
      const SizedBox(height: 12),
      KeyedSubtree(key: ValueKey(i), child: Rise(0, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(padding: const EdgeInsets.only(bottom: 16), child: T(q['q'], style: Theme.of(context).textTheme.titleLarge)),
        Options(q, pick: pick, done: pick != null, onPick: _pick),
      ]))),
      if (pick != null) KeyedSubtree(key: why, child: Why(pick == q['a'], children: [T(q['why'])])),
      if (pick != null) Go(l.t, sub: 'درس مربوط', lead: Dot(l.sec), onTap: () => go(context, LessonPage(l))),
    ]);
  }
}

/* ---------- mock exam ---------- */
class Exam extends StatefulWidget {
  const Exam({super.key});
  @override State<Exam> createState() => _ExamState();
}
class _ExamState extends State<Exam> {
  late final Map x = app.s['exam'];
  late final Timer tick;
  final top = ScrollController();
  int get left => ((x['end'] - DateTime.now().millisecondsSinceEpoch) / 1000).round();
  @override void initState() {
    super.initState();
    tick = Timer.periodic(const Duration(seconds: 1), (_) => left <= 0 ? finish() : setState(() {}));
    if (left <= 0) WidgetsBinding.instance.addPostFrameCallback((_) => finish());
  }
  @override void dispose() { tick.cancel(); top.dispose(); super.dispose(); }
  void finish() {
    if (!mounted || app.s['exam'] == null) return;
    tick.cancel();
    final (e, m) = app.finishExam();
    // the time can end while a dialog is open above this page
    Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => Result(e, m)), (r) => r.isFirst);
  }
  void at(int i) { x['i'] = i % (x['qs'] as List).length; app.save(); setState(() {}); top.jumpTo(0); Once.free(); }
  Future<void> end() async {
    final n = (x['ans'] as List).where((a) => a == null).length;
    if (await sure(context, 'پایان آزمون', n > 0 ? '${fa(n)} سؤال بی‌جواب مانده است.' : 'همه سؤال‌ها را جواب داده‌اید.', 'پایان و دیدن نمره')) finish();
  }
  @override Widget build(BuildContext context) {
    final p = Pal.of(context), i = x['i'] as int, qs = x['qs'] as List, ans = x['ans'] as List, s = left < 0 ? 0 : left;
    return Pg('سؤال ${i + 1} از ${qs.length}', ctl: top,
      actions: [Semantics(label: '${fa(s ~/ 60)} دقیقه مانده', child: ExcludeSemantics(child: Container(margin: const EdgeInsetsDirectional.only(end: 16), padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3), decoration: BoxDecoration(color: s < 300 ? p.badb : p.soft, borderRadius: BorderRadius.circular(9)),
          child: Text(ltr(fa('${s ~/ 60}:${'${s % 60}'.padLeft(2, '0')}')), style: TextStyle(fontWeight: FontWeight.w700, fontFeatures: const [FontFeature.tabularFigures()], color: s < 300 ? p.bad : p.ink)))))],
      bottom: Row(children: [Expanded(child: Soft('قبلی', onTap: () => at(i - 1))), const SizedBox(width: 8), Expanded(child: FilledButton(onPressed: () => at(i + 1), child: const Text('بعدی')))]),
      children: [
        Bar(ans.where((a) => a != null).length / qs.length), const SizedBox(height: 16),
        Padding(padding: const EdgeInsets.only(bottom: 16), child: T(qs[i]['q'], style: Theme.of(context).textTheme.titleLarge)),
        Options(qs[i], pick: ans[i], onPick: (v) { ans[i] = v; app.save(); setState(() {}); }),
        const SizedBox(height: 10),
        Wrap(spacing: 6, runSpacing: 6, children: [for (var k = 0; k < qs.length; k++) Semantics(button: true, label: 'سؤال ${fa(k + 1)}${ans[k] != null ? '، جواب داده شده' : ''}', selected: k == i, onTap: () => at(k), child: ExcludeSemantics(child: InkWell(onTap: () => at(k), borderRadius: BorderRadius.circular(10),
          child: Container(width: 48, height: 48, alignment: Alignment.center, decoration: BoxDecoration(color: ans[k] != null ? vest : p.card, borderRadius: BorderRadius.circular(10), border: Border.all(color: k == i ? p.ink : p.line, width: k == i ? 2 : 1)), child: Text(fa(k + 1), textScaler: TextScaler.noScaling, style: TextStyle(fontSize: 14, height: 1.4, color: ans[k] != null ? onVest : p.ink))))))]),
        const SizedBox(height: 20),
        Soft('پایان آزمون', onTap: end),
      ]);
  }
}

class Result extends StatelessWidget {
  final Map x;
  final Mark m;
  const Result(this.x, this.m, {super.key});
  @override Widget build(BuildContext context) {
    final p = Pal.of(context), qs = x['qs'] as List, ans = x['ans'] as List;
    // shortcut: the 60/80 limits are ours, the evaluation form gives no numbers; change them when the unit sets its own
    final v = m.total >= 80 ? 'آمادگی نسبی برای انجام مستقل وظایف' : m.total >= 60 ? 'قابل واگذاری کار با نظارت' : 'نیازمند آموزش بیشتر';
    return Pg('نتیجه آزمون', bottom: FilledButton(onPressed: () => Navigator.pop(context), child: const Text('بازگشت')), children: [
      Box(color: steel, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Count(m.total, _pts, style: const TextStyle(color: onSteel, fontSize: 68, height: 1.3, fontWeight: FontWeight.w900)),
        const Text('از ۱۰۰', style: TextStyle(color: dimSteel)),
        Text(v, style: const TextStyle(color: onSteel, fontWeight: FontWeight.w700)),
        const SizedBox(height: 14),
        for (final (i, a) in m.by.indexed) ...[Row(children: [Expanded(child: Text(a.t, style: const TextStyle(color: onSteel, fontSize: 14.5))), Text('${_pts(a.pts)} از ${fa(a.w)}', style: const TextStyle(color: onSteel, fontWeight: FontWeight.w700, fontSize: 14.5))]), Padding(padding: const EdgeInsets.only(top: 2, bottom: 10), child: Bar(a.ok / a.n, color: _tone[i], track: steel2))],
      ])),
      const Mut('مرزهای ۶۰ و ۸۰ پیشنهاد این برنامه است؛ فرم ارزیابی عددی تعیین نکرده است.'),
      const Head('پاسخ‌ها'),
      for (final (i, q) in qs.indexed) () {
        final ok = ans[i] == q['a'], c = ok ? p.ok : p.bad;
        return Box(onTap: () => go(context, Pg('سؤال ${i + 1}', children: [Padding(padding: const EdgeInsets.only(bottom: 16), child: T(q['q'], style: Theme.of(context).textTheme.titleLarge)), Options(q, pick: ans[i], done: true), Box(child: T(q['why'])), Go(app.byId[q['les']]!.t, sub: 'درس مربوط', lead: Dot(app.byId[q['les']]!.sec), onTap: () => go(context, LessonPage(app.byId[q['les']]!)))])),
          pad: const EdgeInsets.all(12), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Padding(padding: const EdgeInsets.only(top: 3), child: Icon(ok ? Icons.check_circle : ans[i] == null ? Icons.remove_circle_outline : Icons.cancel, color: c, size: 21, semanticLabel: ok ? 'درست' : ans[i] == null ? 'بی‌جواب' : 'اشتباه')), const SizedBox(width: 10), Expanded(child: T(q['q'], style: const TextStyle(fontSize: 15)))]));
      }(),
    ]);
  }
}

Future<bool> sure(BuildContext context, String t, String s, String yes, {bool bad = false, bool ask = true}) async => await showDialog<bool>(context: context, builder: (c) { final p = Pal.of(c); return AlertDialog(backgroundColor: p.card, scrollable: true, title: Text(t, style: Theme.of(c).textTheme.titleLarge), content: Text(s), actions: [
  Row(children: [if (ask) ...[Expanded(child: Soft('انصراف', onTap: () => Navigator.pop(c, false))), const SizedBox(width: 8)], Expanded(child: bad ? Soft(yes, color: p.badb, ink: p.bad, onTap: () => Navigator.pop(c, true)) : FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(yes, textAlign: TextAlign.center)))]),
]); }) ?? false;

/* ---------- number drills ---------- */
class Drills extends StatefulWidget {
  const Drills({super.key});
  @override State<Drills> createState() => _DrillsState();
}
class _DrillsState extends State<Drills> {
  String type = '';
  int n = 0, ok = 0;
  int? pick;
  late Drill d;
  late Map q;
  final why = GlobalKey(), top = ScrollController();
  @override void initState() { super.initState(); make(); }
  @override void dispose() { top.dispose(); super.dispose(); }
  void make() { d = drills[type.isEmpty ? shuffled(drills.keys).first : type]!(); q = mkq([d.q, d.o, d.why]); pick = null; }
  @override Widget build(BuildContext context) {
    final p = Pal.of(context);
    return ListView(controller: top, padding: EdgeInsets.fromLTRB(16, MediaQuery.paddingOf(context).top + 12, 16, 24), children: [
      Row(children: [Expanded(child: Semantics(header: true, child: Text('تمرین عددی', style: Theme.of(context).textTheme.titleLarge))), if (n > 0) Mut('$ok درست از $n')]),
      const SizedBox(height: 8),
      SizedBox(height: MediaQuery.textScalerOf(context).scale(48).clamp(48, 72), child: ListView(scrollDirection: Axis.horizontal, children: [for (final k in ['', ...drills.keys]) Padding(padding: const EdgeInsetsDirectional.only(end: 8), child: ChoiceChip(
        label: Text(k.isEmpty ? 'همه' : k), selected: k == type, showCheckmark: false, onSelected: (_) => setState(() { type = k; make(); }), backgroundColor: p.card, selectedColor: vest, side: BorderSide(color: k == type ? vest : p.line), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        labelStyle: TextStyle(fontFamily: 'Vazirmatn', fontSize: 14, height: 1.5, fontWeight: FontWeight.w500, color: k == type ? onVest : p.ink)))])),
      const SizedBox(height: 14),
      KeyedSubtree(key: ObjectKey(q), child: Rise(0, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        T(d.q, style: Theme.of(context).textTheme.titleLarge), if (d.tab.isNotEmpty) Body(d.tab), const SizedBox(height: 14),
        Options(q, pick: pick, done: pick != null, onPick: (v) { setState(() { pick = v; n++; if (v == q['a']) ok++; }); _show(why); }),
      ]))),
      if (pick != null) Column(key: why, crossAxisAlignment: CrossAxisAlignment.stretch, children: [Why(pick == q['a'], children: [Formula(d.why), if (d.more.isNotEmpty) T(d.more)]), FilledButton(onPressed: () { setState(make); top.jumpTo(0); }, child: const Text('تمرین بعد'))])
      else const Mut('اعداد فرضی است و هر بار عوض می‌شود.'),
    ]);
  }
}

/* ---------- settings, about and updates ---------- */
class Settings extends StatelessWidget {
  const Settings({super.key});
  @override Widget build(BuildContext context) {
    Widget row(String k, List<(Object, String)> o) => Row(children: [for (final (i, (v, t)) in o.indexed) ...[if (i > 0) const SizedBox(width: 8), Expanded(child: () { final on = app.s[k] == v; return MergeSemantics(child: Semantics(selected: on, child: Soft(t, color: on ? vest : null, ink: on ? onVest : null, onTap: () { app.s[k] = v; app.save(); }))); }())]]);
    return ListenableBuilder(listenable: app, builder: (_, _) => Pg('تنظیمات', children: [
      const Head('ظاهر'), row('theme', const [('', 'مثل گوشی'), ('light', 'روشن'), ('dark', 'تیره')]),
      const Head('اندازه متن'), row('size', const [(14, 'کوچک'), (16, 'معمولی'), (19, 'بزرگ')]),
      const Head('پیشرفت'), Soft('پاک کردن همه پیشرفت من', onTap: () async { if (await sure(context, 'پاک کردن پیشرفت', 'درس‌های یادگرفته، فلش‌کارت‌ها و نمره‌ها پاک می‌شود و برنمی‌گردد.', 'پاک کردن', bad: true)) { app.reset(); if (context.mounted) Navigator.pop(context); } }),
      const Head('برنامه'), Go('درباره برنامه و به‌روزرسانی', lead: Icon(Icons.system_update_alt, color: Pal.of(context).mut), onTap: () => go(context, const About())),
    ]));
  }
}

/// The state of the update and its button, on the page About and on the page of a forced update.
class Updates extends StatelessWidget {
  final String go;
  const Updates({super.key, this.go = 'بررسی نسخه جدید'});
  @override Widget build(BuildContext context) => ListenableBuilder(listenable: Listenable.merge([app, report]), builder: (_, _) {
    final x = app.up, s = x['s'], busy = s == 'dl' || s == 'check' || s == 'inst', p = ((x['p'] ?? 0) as num).toInt();
    final say = switch (s) {
      'last' => 'همین نسخه، آخرین نسخه است.', 'none' => 'هنوز نسخه‌ای در GitHub نیست یا مخزن عمومی نشده است.', 'wait' => 'اندروید برای نصب از شما تأیید می‌خواهد.',
      'perm' => 'در صفحه بازشده، نصب از این برنامه را مجاز کنید؛ بعد که برگردید، نصب ادامه پیدا می‌کند.', 'check' => 'در حال بررسی', 'inst' => 'در حال آماده کردن نصب', 'dl' => 'در حال دانلود: ${fa(p)}٪',
      'err' => x['m'] == 'cancel' ? 'نصب را لغو کردید.' : x['m'] == 'perm' ? 'اجازه نصب از این برنامه داده نشد.' : 'انجام نشد: ${ltr('${x['m']}')}', 'ready' => 'نسخه ${fa(x['v'])} دانلود شده و آماده نصب است (${ltr(x['mb'] ?? '')}).', _ => 'نسخه جدید هر بار که برنامه باز می‌شود خودکار بررسی و دانلود می‌شود.',
    };
    return Box(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Semantics(liveRegion: true, child: T(say)), if (busy) Padding(padding: const EdgeInsets.only(top: 10), child: s == 'dl' ? Bar(p / 100) : LinearProgressIndicator(color: vest, backgroundColor: Pal.of(context).soft)),
        if (app.got != null && report.message.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(report.message)),
        if (s == 'ready' && '${x['notes'] ?? ''}'.trim().isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Body([for (final l in '${x['notes']}'.split('\n')) if (l.trim().isNotEmpty) l])),
        if (app.android && !busy) Padding(padding: const EdgeInsets.only(top: 14), child: app.got != null ? FilledButton(onPressed: app.install, child: const Text('نصب')) : FilledButton(onPressed: app.check, child: Text(go))),
        if (app.android) Padding(padding: const EdgeInsets.only(top: 8), child: Soft('صفحه GitHub در مرورگر', onTap: app.web)),
    ]));
  });
}

class About extends StatelessWidget {
  const About({super.key});
  @override Widget build(BuildContext context) => ListenableBuilder(listenable: app, builder: (_, _) {
    return Pg('درباره برنامه', children: [
      Box(color: steel, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('یادگیری کنترل پروژه', style: TextStyle(color: onSteel, fontSize: 21, fontWeight: FontWeight.w900)), Text(app.android ? 'نسخه ${fa(app.version)}' : 'نسخه آزمایشی', style: const TextStyle(color: dimSteel)), const SizedBox(height: 14),
        Wrap(spacing: 28, runSpacing: 10, children: [for (final (n, t) in [(app.les.length, 'درس'), (app.cards.length, 'فلش‌کارت'), (app.qs.length, 'سؤال'), (app.wbs.rows.fold(0, (a, r) => a + r.length), 'ردیف فعالیت')]) Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(fa(n), style: const TextStyle(color: onSteel, fontSize: 26, height: 1.4, fontWeight: FontWeight.w900)), Text(t, style: const TextStyle(color: dimSteel, fontSize: 14))])]),
      ])),
      const Head('به‌روزرسانی از GitHub'),
      const Updates(),
      const Head('محتوا'),
      const Box(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        T('27 درس اول، سؤال‌های آزمون ارزیابی کارشناسان واحد برنامه‌ریزی و کنترل پروژه است. درس‌های بعد، فایل PMS فاز 2-2، مهارت‌های مدیر پروژه و فعالیت‌های هر دیسیپلین را پوشش می‌دهد.'), SizedBox(height: 8),
        T('وزن‌های بخش دیسیپلین‌ها از گزارش روزانه 25 Dec 2026 و فایل‌های FPS، IGC و MSA است. نرخ‌ها و مثال‌های دیگر آموزشی است. قرارداد و پروسیجر مصوب پروژه همیشه مقدم است.'), SizedBox(height: 8),
        Mut('برنامه بدون اینترنت کار می‌کند؛ اینترنت برای به‌روزرسانی و گزارش زیر است. پیشرفت شما روی همین گوشی می‌ماند. قلم Vazirmatn با مجوز OFL.'),
      ])),
      const Head('گزارش به سازنده'),
      const Box(child: T('این برنامه نام دستگاه، یک کد دستگاه، نسخه برنامه و زمان آخرین استفاده را برای سازنده می‌فرستد. اگر برنامه از کار بیفتد، یک گزارش فنی خطا هم ارسال می‌شود. اطلاعات خود شما ارسال نمی‌شود.')),
      if (report.live) Soft('ارسال بازخورد', onTap: () => go(context, const FeedbackPage())),
      TextButton(onPressed: () => showLicensePage(context: context), child: Text('مجوزهای نرم‌افزاری', style: TextStyle(fontFamily: 'Vazirmatn', fontSize: 14, color: Pal.of(context).mut))),
    ]);
  });
}

/* ---------- what the developer's manager app can ask for ---------- */
/// The update that the developer requires. It lets the user go on when the update cannot be downloaded or installed.
class Must extends StatefulWidget {
  const Must({super.key});
  @override State<Must> createState() => _MustState();
}
class _MustState extends State<Must> {
  bool free = false;
  late final Timer slow;
  @override void initState() { super.initState(); slow = Timer(const Duration(seconds: 30), () { if (app.got == null) setState(() => free = true); }); app.addListener(_up); report.addListener(_gone); }
  @override void dispose() { slow.cancel(); app.removeListener(_up); report.removeListener(_gone); super.dispose(); }
  void _up() { final s = app.up['s']; if (s == 'last' || s == 'none' || s == 'err' && app.up['m'] != 'cancel') setState(() => free = true); }
  void _gone() { if (!report.required) _close(); }
  void _close() { if (mounted && ModalRoute.of(context)!.isCurrent) Navigator.pop(context); }
  @override Widget build(BuildContext context) => PopScope(canPop: false, onPopInvokedWithResult: (did, _) { if (!did) SystemNavigator.pop(); }, child: Scaffold(body: SafeArea(child: ListView(padding: const EdgeInsets.fromLTRB(16, 32, 16, 32), children: [
    Semantics(header: true, child: Text('به‌روزرسانی لازم است', style: Theme.of(context).textTheme.titleLarge)), const SizedBox(height: 8),
    const Text('برای ادامه کار، نسخه جدید برنامه را نصب کنید. پیشرفت شما حفظ می‌شود.'), if (app.got == null && report.message.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(report.message)), const SizedBox(height: 16),
    const Updates(go: 'به‌روزرسانی'),
    if (free) Soft('فعلاً ادامه می‌دهم', onTap: () { report.skip = true; _close(); }),
  ]))));
}

class Blocked extends StatelessWidget {
  const Blocked({super.key});
  @override Widget build(BuildContext context) => Scaffold(body: SafeArea(child: Center(child: SingleChildScrollView(padding: const EdgeInsets.all(32), child: Column(children: [
    Icon(Icons.block, size: 56, color: Pal.of(context).bad), const SizedBox(height: 16),
    Text('این دستگاه توسط سازنده مسدود شده است.', textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleLarge), const SizedBox(height: 8),
    Mut('کد دستگاه: ${ltr(report.device.substring(0, 8))}'),
  ])))));
}

class FeedbackPage extends StatefulWidget {
  const FeedbackPage({super.key});
  @override State<FeedbackPage> createState() => _FeedbackState();
}
class _FeedbackState extends State<FeedbackPage> {
  late final text = TextEditingController(text: report.draft[0]), contact = TextEditingController(text: report.draft[1]);
  bool busy = false;
  @override void dispose() { if (!busy) report.draft = [text.text, contact.text]; text.dispose(); contact.dispose(); super.dispose(); }      // what was not sent is still here next time
  Future<void> send() async {
    setState(() => busy = true);
    final ok = await report.feedback(text.text, contact.text);
    if (!mounted) return;
    await sure(context, ok ? 'ارسال شد' : 'وقتی آنلاین شوید ارسال می‌شود', ok ? 'از بازخورد شما ممنونیم.' : 'بازخورد شما روی گوشی نگه داشته شد.', 'بستن', ask: false);
    if (mounted) Navigator.pop(context);
  }
  @override Widget build(BuildContext context) {
    final p = Pal.of(context);
    Widget field(TextEditingController c, String say, int lines, int max) => Padding(padding: const EdgeInsets.only(bottom: 12), child: TextField(controller: c, enabled: !busy, minLines: lines, maxLines: lines + 6, maxLength: max, onChanged: (_) => setState(() {}),
      decoration: InputDecoration(labelText: say, alignLabelWithHint: true, filled: true, fillColor: p.card, border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)))));
    return Pg('ارسال بازخورد', bottom: FilledButton(onPressed: busy || text.text.trim().isEmpty ? null : send, child: Text(busy ? 'در حال ارسال' : 'ارسال')), children: [
      const SizedBox(height: 8), field(text, 'بازخورد شما', 5, 4000), field(contact, 'راه تماس با شما (اختیاری)', 1, 200),
    ]);
  }
}
