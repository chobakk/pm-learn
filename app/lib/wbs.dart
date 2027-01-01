/// The activities of the workbooks: discipline outline, sheets, one row, search results.
library;

import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'logic.dart';
import 'store.dart';
import 'ui.dart';

/* ---------- disciplines: a treemap of the weights above an outline like the grouped rows in Excel ---------- */
class Disciplines extends StatefulWidget {
  final int first;      // opened from a lesson: this discipline is open
  const Disciplines({super.key, this.first = -1});
  @override State<Disciplines> createState() => _DiscState();
}
class _DiscState extends State<Disciplines> {
  final open = <String>{};
  final ctl = ScrollController();
  final keys = [for (final _ in app.lines) GlobalKey()];
  @override void initState() {
    super.initState();
    if (widget.first >= 0) WidgetsBinding.instance.addPostFrameCallback((_) => pick(widget.first));
  }
  @override void dispose() { ctl.dispose(); super.dispose(); }

  void pick(int i) {
    setState(() { open.clear(); toggle(open, app.lines[i]); });
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      // the list is built lazily: a row that is not there yet is close to the top rows above it
      for (var n = 0; keys[i].currentContext == null && n < 12 && ctl.offset < ctl.position.maxScrollExtent; n++) { ctl.jumpTo(min(ctl.offset + 300, ctl.position.maxScrollExtent)); await WidgetsBinding.instance.endOfFrame; if (!mounted) return; }
      final c = keys[i].currentContext;
      if (c != null && c.mounted) Scrollable.ensureVisible(c, alignment: .12, duration: Duration(milliseconds: still(context) ? 0 : 450), curve: Curves.easeOutCubic);
    });
  }

  @override Widget build(BuildContext context) {
    final p = Pal.of(context), rows = <(Line, int, int)>[];      // line, level, number of its discipline
    void walk(Line x, int l, int d) { rows.add((x, l, d)); if (open.contains(x.id)) { for (final y in x.sub) { walk(y, l + 1, d); } } }
    for (final (i, x) in app.lines.indexed) { walk(x, 0, i); }
    return CustomScrollView(controller: ctl, slivers: [
      SliverPadding(padding: EdgeInsets.fromLTRB(16, widget.first >= 0 ? 4 : MediaQuery.paddingOf(context).top + 12, 16, 12), sliver: SliverList.list(children: [
        if (widget.first < 0) Row(children: [Expanded(child: Semantics(header: true, child: Text('دیسیپلین‌ها', style: Theme.of(context).textTheme.titleLarge))), const WbsHelp()]),
        const Mut('اندازه هر خانه، وزن آن دیسیپلین در کل پروژه است. روی خانه یا ردیف بزنید تا فعالیت‌ها باز شود.'),
        const SizedBox(height: 10),
        LayoutBuilder(builder: (_, c) => _Treemap(Size(c.maxWidth, 210), app.lines.indexWhere((x) => open.contains(x.id)), pick)),
      ])),
      SliverPersistentHeader(pinned: true, delegate: _Head(MediaQuery.textScalerOf(context).scale(40).clamp(40, 64) + (widget.first >= 0 ? 0 : MediaQuery.paddingOf(context).top), widget.first >= 0 ? 0 : MediaQuery.paddingOf(context).top, p)),
      SliverList.builder(itemCount: rows.length, itemBuilder: (_, i) { final (x, l, d) = rows[i]; return KeyedSubtree(key: l == 0 ? keys[d] : ValueKey(i), child: _Line(x, l, open.contains(x.id), () => setState(() => toggle(open, x)))); }),
      SliverPadding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 32), sliver: SliverList.list(children: [
        if (open.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 12), child: Soft('بستن همه', onTap: () => setState(open.clear))),
        const How(),
        Go('همه ردیف‌های ۱۲ شیت', sub: 'خرید متریال، ذخیره (Contingency) و تحویل نهایی هم آنجاست', lead: Icon(Icons.table_chart_outlined, color: p.mut), onTap: () => go(context, const Files())),
      ])),
    ]);
  }


}

class _Head extends SliverPersistentHeaderDelegate {
  final double h, top;
  final Pal p;
  _Head(this.h, this.top, this.p);
  @override double get maxExtent => h;
  @override double get minExtent => h;
  @override Widget build(BuildContext context, double o, bool over) => Container(height: h, padding: EdgeInsets.only(top: over || o > 0 ? top : top), color: p.bg, child: Container(color: steel, child: _cells(const Padding(padding: EdgeInsets.only(left: 12), child: _H('Activity')), const _H('UOM'), const _H('W.V'), const _H('W.F'))));
  @override bool shouldRebuild(_Head o) => o.h != h || o.p != p;
}
class _H extends StatelessWidget {
  final String t;
  const _H(this.t);
  @override Widget build(BuildContext context) => Text(t, style: const TextStyle(color: onSteel, fontSize: 13, fontWeight: FontWeight.w700, height: 1.4));
}
/// The four columns, left to right like the workbook.
Widget _cells(Widget a, Widget b, Widget c, Widget d) => MediaQuery.withClampedTextScaling(maxScaleFactor: 1.15, child: Directionality(textDirection: TextDirection.ltr, child: Row(children: [Expanded(child: a), SizedBox(width: 40, child: Center(child: b)), SizedBox(width: 58, child: Center(child: c)), SizedBox(width: 58, child: Center(child: d))])));

class _Line extends StatelessWidget {
  final Line x;
  final int l;
  final bool on;
  final VoidCallback tap;
  const _Line(this.x, this.l, this.on, this.tap);
  @override Widget build(BuildContext context) {
    final p = Pal.of(context), sub = x.sub.isNotEmpty, top = l == 0, ink = top ? onSteel : p.ink;
    Widget num(String s) => FittedBox(fit: BoxFit.scaleDown, child: Text(s, style: TextStyle(color: ink, fontSize: 13, height: 1.5, fontWeight: top ? FontWeight.w700 : FontWeight.w500)));
    return Semantics(button: sub, expanded: sub ? on : null, child: Material(color: top ? steel2 : x.file ? p.soft : p.card, child: InkWell(
      onTap: sub ? tap : x.m.isEmpty ? null : () => go(context, Item(x.r!)), onLongPress: x.r == null ? null : () => go(context, Item(x.r!)),
      child: Container(constraints: const BoxConstraints(minHeight: 50), decoration: BoxDecoration(border: Border(bottom: BorderSide(color: top ? steel : p.line), left: BorderSide(color: top ? Colors.transparent : secColor[(l - 1) % 8], width: top ? 0 : 5))), padding: const EdgeInsets.symmetric(vertical: 7),
        child: _cells(
          Padding(padding: EdgeInsets.only(left: 6.0 + min(l, 6) * 9, right: 4), child: Row(children: [
            SizedBox(width: 24, child: sub ? Icon(on ? Icons.remove_circle_outline : Icons.add_circle_outline, size: 19, color: top ? vest : p.accent) : null),
            const SizedBox(width: 6),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(iso(x.t), style: TextStyle(color: ink, fontSize: 14, height: 1.45, fontWeight: top || x.file ? FontWeight.w700 : FontWeight.w500)),
              if (x.m.isNotEmpty && !top) SizedBox(width: double.infinity, child: Directionality(textDirection: TextDirection.rtl, child: T(x.m, style: TextStyle(fontSize: 12.5, height: 1.55, color: p.mut)))),
            ])),
          ])),
          Text(x.u, textAlign: TextAlign.center, style: TextStyle(fontSize: 11.5, height: 1.4, color: p.mut)), num(x.v == null ? '' : wp(x.v!)), num(x.f > 1.005 ? '' : wp(x.f))),
      ),
    )));
  }
}

/// Squarified treemap: the area of a tile is the weight of the discipline.
class _Treemap extends StatelessWidget {
  final Size s;
  final int on;
  final ValueChanged<int> pick;
  const _Treemap(this.s, this.on, this.pick);
  @override Widget build(BuildContext context) {
    final f = [for (final x in app.lines) x.f], r = squarify(f, Offset.zero & s);
    return SizedBox.fromSize(size: s, child: Directionality(textDirection: TextDirection.ltr, child: Stack(children: [for (final (i, x) in app.lines.indexed) () {
      final q = r[i].deflate(1.5), sel = i == on, bg = sel ? vest : Color.lerp(const Color(0xFF5A6D9E), steel, i / (r.length - 1))!, big = q.width > 58 && q.height > 40;
      if (q.width <= 0 || q.height <= 0) return const SizedBox();
      return Positioned.fromRect(rect: q, child: Semantics(button: true, selected: sel, label: '${x.t} ${wp(x.f)}', onTap: () => pick(i), child: ExcludeSemantics(child: Material(color: bg, borderRadius: BorderRadius.circular(min(8, q.shortestSide / 3)), clipBehavior: Clip.antiAlias, child: InkWell(onTap: () => pick(i),
        child: !big ? null : Padding(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6), child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Flexible(child: Text(x.t.replaceFirst(RegExp(r' \(.*| & Demob.*'), ''), maxLines: q.height > 70 && q.width > 90 ? 2 : 1, overflow: TextOverflow.ellipsis, textScaler: TextScaler.noScaling, style: TextStyle(fontSize: 12, height: 1.3, fontWeight: FontWeight.w500, color: sel ? onVest : onSteel))),
          if (q.height > 52) Text(wp(x.f), textScaler: TextScaler.noScaling, style: TextStyle(fontSize: q.width > 110 && q.height > 80 ? 24 : 14, height: 1.2, fontWeight: FontWeight.w900, color: sel ? onVest : onSteel)),
        ])))))));
    }()])));
  }
}
/// Tiles for weights in falling order.
List<Rect> squarify(List<double> f, Rect box) {
  final out = <Rect>[];
  var left = f.fold(0.0, (a, b) => a + b), i = 0;
  while (i < f.length) {
    final k = box.width * box.height / left, side = box.shortestSide;
    double worst(int n) { final row = f.sublist(i, i + n), s = row.fold(0.0, (a, b) => a + b) * k, d = s / side; return row.map((x) { final e = x * k / d; return max(e / d, d / e); }).reduce(max); }
    var n = 1;
    while (i + n < f.length && worst(n + 1) <= worst(n)) { n++; }
    final sum = f.sublist(i, i + n).fold(0.0, (a, b) => a + b), d = sum * k / side;
    var at = 0.0;
    for (final x in f.sublist(i, i + n)) {
      final e = side * x / sum;
      out.add(box.width >= box.height ? Rect.fromLTWH(box.left, box.top + at, d, e) : Rect.fromLTWH(box.left + at, box.top, e, d));
      at += e;
    }
    box = box.width >= box.height ? Rect.fromLTRB(box.left + d, box.top, box.right, box.bottom) : Rect.fromLTRB(box.left, box.top + d, box.right, box.bottom);
    left -= sum;
    i += n;
  }
  return out;
}

/* ---------- shared pieces ---------- */
class Fold extends StatefulWidget {
  final Widget title;
  final List<Widget> Function() children;
  final bool open;
  const Fold(this.title, this.children, {super.key, this.open = false});
  @override State<Fold> createState() => _FoldState();
}
class _FoldState extends State<Fold> {
  late bool on = PageStorage.maybeOf(context)?.readState(context, identifier: widget.key ?? this) as bool? ?? widget.open;
  @override Widget build(BuildContext context) => Box(pad: EdgeInsets.zero, child: Column(children: [
    Semantics(button: true, expanded: on, child: InkWell(onTap: () => setState(() { on = !on; if (widget.key != null) PageStorage.maybeOf(context)?.writeState(context, on, identifier: widget.key); }), child: Padding(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13), child: Row(children: [Expanded(child: widget.title), const SizedBox(width: 8), AnimatedRotation(turns: on ? .5 : 0, duration: const Duration(milliseconds: 200), child: Icon(Icons.expand_more, color: Pal.of(context).mut))])))),
    if (on) Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: widget.children())),
  ]));
}
class How extends StatelessWidget {
  const How({super.key});
  @override Widget build(BuildContext context) => Fold(const Text('فرمول‌ها و معنی WV و WF', style: TextStyle(fontWeight: FontWeight.w700)), () => const [
    T('**W.V%** سهم فعالیت از ردیف بالادست خودش است. جمع WV فرزندهای یک ردیف 100% می‌شود.'), SizedBox(height: 8),
    T('**W.F%** سهم فعالیت از کل فایل است. در PMS-Overall یعنی کل پروژه، و در فایل پیمانکار یعنی کل محدوده همان پیمانکار.'),
    Formula('WF = WV × WF(parent)\nProgress(item) = Σ( WV × Done / Estimate )\nEffect on total = WF × Progress(item)'),
  ], key: const ValueKey('how'));
}

class PathText extends StatelessWidget {
  final Wr r;
  const PathText(this.r, {super.key});
  @override Widget build(BuildContext context) => SizedBox(width: double.infinity, child: Text([app.wbs.files[r.k].s, ...r.up.skip(1).map((x) => x.t)].join(' › '), textDirection: TextDirection.ltr, textAlign: TextAlign.left, style: Theme.of(context).textTheme.bodySmall));
}
class RowTile extends StatelessWidget {
  final Wr r;
  final bool path;
  const RowTile(this.r, {super.key, this.path = false});
  @override Widget build(BuildContext context) => Box(onTap: () => go(context, Item(r)), pad: const EdgeInsets.symmetric(horizontal: 16, vertical: 12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Text(iso(r.t), style: const TextStyle(fontWeight: FontWeight.w700, height: 1.6)),
    Text('${ltr('WV ${wp(r.v)}')}   ${ltr('WF ${wp(r.f)}')}', style: TextStyle(fontSize: 14.5, height: 1.6, color: Pal.of(context).accent, fontWeight: FontWeight.w500)),
    if (path) PathText(r),
  ]));
}

/// Activities with unit, WV and WF; the bar is the WV. hit: names that were searched for.
class Acts extends StatelessWidget {
  final List<Wr> rs;
  final Set<String> hit;
  const Acts(this.rs, {super.key, this.hit = const {}});
  @override Widget build(BuildContext context) {
    final p = Pal.of(context), top = rs.map((r) => r.v).fold(0.0, max), sm = Theme.of(context).textTheme.bodySmall!;
    Widget n(String s, {bool b = false}) => Container(width: 62, padding: const EdgeInsetsDirectional.only(start: 6), child: FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerEnd, child: Text(ltr(s), style: b ? sm : TextStyle(fontSize: 14, height: 1.6, fontWeight: FontWeight.w500, color: p.ink))));
    return MediaQuery.withClampedTextScaling(maxScaleFactor: 1.15, child: Column(children: [
      Padding(padding: const EdgeInsets.only(top: 8, bottom: 4), child: Row(children: [Expanded(child: Text('فعالیت', style: sm)), n('W.V', b: true), n('W.F', b: true)])),
      for (final r in rs) Semantics(button: r.c.isNotEmpty, child: InkWell(onTap: () => go(context, Item(r)), child: Container(decoration: BoxDecoration(color: hit.contains(r.s) ? vest.withValues(alpha: .16) : null, border: Border(top: BorderSide(color: p.line))), padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4), child: Column(children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text.rich(TextSpan(children: [TextSpan(text: iso(r.t), style: TextStyle(fontWeight: FontWeight.w700, color: r.c.isEmpty ? null : p.accent)), if (r.u.isNotEmpty) TextSpan(text: '  ${ltr(r.u)}', style: TextStyle(fontSize: 13, color: p.mut))]), style: const TextStyle(fontSize: 15, height: 1.6)),
            if (r.m.isNotEmpty) T(r.m, style: sm),
          ])), n(wp(r.v)), n(wp(r.f)),
        ]),
        const SizedBox(height: 6),
        Bar(top > 0 ? r.v / top : 0, h: 4, color: p.accent.withValues(alpha: .75)),
      ])))),
    ]));
  }
}
/// The formula of the heaviest activity with the numbers of the file, and what is wrong in the file.
class Sums extends StatelessWidget {
  final Wr r;
  const Sums(this.r, {super.key});
  @override Widget build(BuildContext context) {
    final c = r.c.reduce((a, b) => b.f > a.f || b.f == a.f && b.v > a.v ? b : a), tot = r.c.fold(0.0, (s, x) => s + x.v), off = (c.v * r.f - c.f).abs() > .02 * c.f;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Formula('WF = WV × WF(parent)\n${c.t}: ${wp(c.v)} × ${wp(r.f)} = ${wp(c.v * r.f)}'),
      if (off) Mut('در خود فایل ${ltr(wp(c.f))} نوشته شده و با این ضرب یکی نیست.'),
      if (r.f == 0) const Mut('WF این مورد در فایل صفر است؛ فقط WV آن قابل استفاده است.'),
      if ((tot - 1).abs() > .005) Mut('جمع WV این ردیف‌ها در فایل ${ltr(wp(tot))} است، نه ${ltr('100%')}.'),
    ]);
  }
}
class RecipeCard extends StatelessWidget {
  final Recipe g;
  final bool open;
  const RecipeCard(this.g, {super.key, this.open = false});
  @override Widget build(BuildContext context) {
    final r = g.rows[0], o = g.rows.skip(1).toList(), p = Pal.of(context);
    String name(Wr x) => x.p?.p != null ? '${x.p!.t} › ${x.t}' : x.t;
    return Fold(key: key, open: open, Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(iso(name(r)), style: const TextStyle(fontWeight: FontWeight.w700, height: 1.6)), Mut('${r.c.length} فعالیت، ${app.wbs.files[r.k].t.split(':')[0]}')]), () => [
      if (r.m.isNotEmpty) T(r.m),
      PathText(r), Acts(r.c, hit: g.hit), Sums(r),
      TextButton(onPressed: () => go(context, Item(r)), child: Text('WF برای ${iso(r.t)} حساب شده است', style: TextStyle(fontFamily: 'Vazirmatn', fontSize: 14, color: p.accent))),
      if (o.isNotEmpty) ...[Mut('همین فعالیت‌ها و وزن‌ها در ${o.length} مورد دیگر:'), const SizedBox(height: 6), _Others([for (final x in o) (x, place(x))])],
    ]);
  }
}
class _Others extends StatefulWidget {
  final List<(Wr, String)> a;
  const _Others(this.a);
  @override State<_Others> createState() => _OthersState();
}
class _OthersState extends State<_Others> {
  bool all = false;
  @override Widget build(BuildContext context) {
    final p = Pal.of(context);
    Widget chip(String t, VoidCallback f, {Color? c}) => ActionChip(label: Text(t), onPressed: f, backgroundColor: p.soft, side: BorderSide.none, labelStyle: TextStyle(fontFamily: 'Vazirmatn', fontSize: 13.5, height: 1.5, color: c ?? p.ink), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)));
    return Wrap(spacing: 6, children: [for (final (r, t) in all ? widget.a : widget.a.take(8)) chip(iso(t), () => go(context, Item(r))), if (!all && widget.a.length > 8) chip('${fa(widget.a.length - 8)} مورد دیگر', () => setState(() => all = true), c: p.accent)]);
  }
}

/* ---------- sheets and one row ---------- */
class Files extends StatelessWidget {
  const Files({super.key});
  @override Widget build(BuildContext context) => Pg('فعالیت‌ها، WV و WF', children: [
    const How(),
    for (final (k, f) in app.wbs.files.indexed) Go(f.t, sub: '${app.wbs.rows[k].length} ردیف', lead: Icon(k == 0 ? Icons.account_tree_outlined : Icons.table_chart_outlined, color: Pal.of(context).mut), onTap: () => go(context, Item(app.wbs.rows[k][0]))),
  ]);
}
class Item extends StatelessWidget {
  final Wr r;
  const Item(this.r, {super.key});
  @override Widget build(BuildContext context) {
    final f = app.wbs.files[r.k], p = Pal.of(context);
    Widget big(String t, double v, String of) => Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(t, style: const TextStyle(color: dimSteel, fontSize: 14)), FittedBox(child: Count(v, (x) => x == v ? wp(v) : wp(double.parse(x.toStringAsPrecision(3))), style: const TextStyle(color: onSteel, fontSize: 32, height: 1.4, fontWeight: FontWeight.w900))), Text(of, style: const TextStyle(color: dimSteel, fontSize: 13, height: 1.5))]));
    return Pg(iso(r.t), children: [
      PathText(r), const SizedBox(height: 10),
      Box(color: steel, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (r.m.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 12), child: T(r.m, style: const TextStyle(color: onSteel, fontWeight: FontWeight.w500))),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [big('W.V', r.v, r.p == null ? '' : 'از ${iso(r.p!.t)}'), const SizedBox(width: 16), big('W.F', r.f, r.k == 0 ? 'از کل پروژه' : 'از کل فایل پیمانکار')]),
        const SizedBox(height: 10), Bar(r.v, track: steel2),
      ])),
      if (r.p != null) Go(iso(r.p!.t), sub: 'ردیف بالادست', lead: Icon(Icons.arrow_upward, color: p.mut), onTap: () => go(context, Item(r.p!))),
      Mut('${r.u.isEmpty ? '' : 'واحد: ${ltr(r.u)}. '}شیت ${iso(f.s)}، ردیف ${r.n} در Excel${f.swap ? '. در این شیت عنوان ستون‌های W.V و W.F جابه‌جاست و اینجا درست نشان داده شده است.' : ''}'),
      const SizedBox(height: 12),
      if (r.c.isNotEmpty) Box(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Acts(r.c), Sums(r)])),
      const How(),
    ]);
  }
}

class WbsHelp extends StatelessWidget {
  const WbsHelp({super.key});
  @override Widget build(BuildContext context) => IconButton(tooltip: 'راهنما', icon: Icon(Icons.help_outline, color: Pal.of(context).mut), onPressed: () => _help(context));
  void _help(BuildContext context) => showModalBottomSheet(context: context, showDragHandle: true, isScrollControlled: true, backgroundColor: Pal.of(context).card, builder: (_) => SafeArea(child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 24), child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Head('راهنمای ستون‌ها'),
    T('W.V گروه‌ها سهم آن گروه از همین دیسیپلین در کل پروژه است. W.V ردیف‌های زیر آن عدد خود Excel است، یعنی سهم از ردیف بالادست در همان یونیت.'), SizedBox(height: 10),
    T('ردیف‌های با نام پیمانکار، ریز فعالیت‌های همان پیمانکار است و WF آن‌ها نسبت به فایل همان پیمانکار است.'), SizedBox(height: 10),
    T('شمع‌هایی که پیمانکار زیر عنوان Civil نوشته، هم در Civil Works و هم در Piling دیده می‌شود.'),
  ]))));
}
