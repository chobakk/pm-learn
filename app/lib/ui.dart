/// Colours, text and the few shared pieces of the interface.
library;

import 'dart:math';

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'logic.dart';
import 'store.dart';

const steel = Color(0xFF16203A), steel2 = Color(0xFF26345A), onSteel = Color(0xFFF2F5FB), dimSteel = Color(0xFFA9B6D3);
const vest = Color(0xFFFF7A2E), onVest = Color(0xFF241003);      // the orange of a site vest: the one accent
/// Section colours: the level colours of the PMS workbook.
const secColor = [Color(0xFF9DB7B4), Color(0xFF7587BD), Color(0xFFB5BAC4), Color(0xFFB8DA8D), Color(0xFFF7A67B), Color(0xFF4ED5C7), Color(0xFFE0788D), Color(0xFFD9B44A)];

class Pal {
  final Color bg, card, soft, ink, mut, line, accent, ok, okb, bad, badb;
  const Pal(this.bg, this.card, this.soft, this.ink, this.mut, this.line, this.accent, this.ok, this.okb, this.bad, this.badb);
  static const light = Pal(Color(0xFFEBEEF3), Color(0xFFFFFFFF), Color(0xFFE4E9F1), Color(0xFF18202F), Color(0xFF556074), Color(0x1F18202F), Color(0xFFB3430A), Color(0xFF17694A), Color(0xFFDDF1E7), Color(0xFFA82742), Color(0xFFFBE4E9));
  static const dark = Pal(Color(0xFF0E131E), Color(0xFF181F2E), Color(0xFF242D40), Color(0xFFECF0F8), Color(0xFFA3AEC3), Color(0x24ECF0F8), Color(0xFFFF9A5E), Color(0xFF7ADBAC), Color(0xFF15332A), Color(0xFFFF9FB1), Color(0xFF3F1F2A));
  static Pal of(BuildContext c) => Theme.of(c).brightness == Brightness.dark ? dark : light;
}

ThemeData theme(Brightness b) {
  final p = b == Brightness.dark ? Pal.dark : Pal.light;
  TextStyle t(double s, [FontWeight w = FontWeight.w400, double h = 1.75]) => TextStyle(fontSize: s, fontWeight: w, height: h, color: p.ink, letterSpacing: 0);
  final radius = RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));
  return ThemeData(
    brightness: b, fontFamily: 'Vazirmatn', scaffoldBackgroundColor: p.bg, splashFactory: InkSparkle.splashFactory,
    colorScheme: ColorScheme.fromSeed(seedColor: steel2, brightness: b, surface: p.bg, onSurface: p.ink, primary: vest, onPrimary: onVest, error: p.bad, outline: p.line),
    textTheme: TextTheme(bodyLarge: t(16), bodyMedium: t(16), bodySmall: t(13.5, FontWeight.w400, 1.6).copyWith(color: p.mut), labelLarge: t(16, FontWeight.w700), titleLarge: t(19, FontWeight.w700, 1.6), titleMedium: t(17, FontWeight.w700, 1.6)),
    appBarTheme: AppBarThemeData(backgroundColor: p.bg, surfaceTintColor: Colors.transparent, foregroundColor: p.ink, centerTitle: false, titleTextStyle: t(18, FontWeight.w700, 1.4).copyWith(fontFamily: 'Vazirmatn')),
    filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(backgroundColor: vest, foregroundColor: onVest, minimumSize: const Size.fromHeight(54), shape: radius, padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10), textStyle: const TextStyle(fontFamily: 'Vazirmatn', fontSize: 16, fontWeight: FontWeight.w700, height: 1.5))),
    navigationBarTheme: NavigationBarThemeData(backgroundColor: p.card, surfaceTintColor: Colors.transparent, indicatorColor: vest, height: 72,
        iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(size: 23, color: s.contains(WidgetState.selected) ? onVest : p.mut)),
        labelTextStyle: WidgetStateProperty.resolveWith((s) => TextStyle(fontFamily: 'Vazirmatn', fontSize: 12, height: 1.5, letterSpacing: 0, fontWeight: s.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500, color: s.contains(WidgetState.selected) ? p.ink : p.mut))),
  );
}

void go(BuildContext c, Widget page) => Navigator.push(c, MaterialPageRoute(builder: (_) => page));
bool still(BuildContext c) => MediaQuery.disableAnimationsOf(c);

/// Text from the content files, with its **bold**, `code` and equations. A short equation stays on one line.
class T extends StatelessWidget {
  final String s;
  final TextStyle? style;
  final TextAlign? align;
  const T(this.s, {super.key, this.style, this.align});
  @override Widget build(BuildContext context) => Text.rich(TextSpan(children: [for (final x in inline(s)) TextSpan(text: x.t.replaceAllMapped(RegExp('\u2066[^\u2069]{1,26}\u2069'), (m) => m[0]!.contains(RegExp('[=×÷+−]')) ? m[0]!.replaceAll(' ', '\u00a0') : m[0]!), style: TextStyle(fontWeight: x.bold ? FontWeight.w700 : null, backgroundColor: x.code ? Pal.of(context).soft : null))]), style: style, textAlign: align);
}

/// Plain surface. Lists give the space around it.
class Box extends StatelessWidget {
  final Widget child;
  final Color? color;
  final VoidCallback? onTap;
  final EdgeInsets pad;
  const Box({super.key, required this.child, this.color, this.onTap, this.pad = const EdgeInsets.all(16)});
  @override Widget build(BuildContext context) {
    final p = Pal.of(context);
    return Padding(padding: const EdgeInsets.only(bottom: 12), child: Material(color: color ?? p.card, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: color == null ? p.line : Colors.transparent)), clipBehavior: Clip.antiAlias,
        child: InkWell(onTap: onTap, child: Padding(padding: pad, child: SizedBox(width: double.infinity, child: child)))));
  }
}

/// A row that opens something: a leading colour or icon, a name, a note and a chevron.
class Go extends StatelessWidget {
  final String t;
  final String? sub;
  final Widget? lead;
  final VoidCallback onTap;
  const Go(this.t, {super.key, this.sub, this.lead, required this.onTap});
  @override Widget build(BuildContext context) => Box(onTap: onTap, pad: const EdgeInsets.symmetric(horizontal: 16, vertical: 12), child: Row(children: [
    if (lead != null) ...[lead!, const SizedBox(width: 12)],
    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [T(t, style: const TextStyle(fontWeight: FontWeight.w500, height: 1.6)), if (sub != null) T(sub!, style: Theme.of(context).textTheme.bodySmall)])),
    Icon(Icons.chevron_right, color: Pal.of(context).mut),
  ]));
}
class Dot extends StatelessWidget {
  final String sec;
  const Dot(this.sec, {super.key});
  @override Widget build(BuildContext context) => Container(width: 6, height: 32, decoration: BoxDecoration(color: secColor[app.secNo(sec)], borderRadius: BorderRadius.circular(3)));
}

class Head extends StatelessWidget {
  final String s;
  const Head(this.s, {super.key});
  @override Widget build(BuildContext context) => Padding(padding: const EdgeInsets.only(top: 16, bottom: 10), child: Semantics(header: true, child: T(s, style: Theme.of(context).textTheme.titleMedium)));
}
class Mut extends StatelessWidget {
  final String s;
  const Mut(this.s, {super.key});
  @override Widget build(BuildContext context) => T(s, style: Theme.of(context).textTheme.bodySmall);
}

/// Quiet button next to a FilledButton.
class Soft extends StatelessWidget {
  final String t;
  final VoidCallback? onTap;
  final Color? color, ink;
  const Soft(this.t, {super.key, this.onTap, this.color, this.ink});
  @override Widget build(BuildContext context) {
    final p = Pal.of(context);
    return FilledButton(style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10), backgroundColor: color ?? p.soft, foregroundColor: ink ?? p.ink, disabledBackgroundColor: color ?? p.soft, disabledForegroundColor: ink ?? p.ink), onPressed: onTap, child: MediaQuery.withClampedTextScaling(maxScaleFactor: 1.5, child: T(t, align: TextAlign.center)));
  }
}

class Bar extends StatelessWidget {
  final double v;
  final Color? color, track;
  final double h;
  const Bar(this.v, {super.key, this.color, this.track, this.h = 8});
  @override Widget build(BuildContext context) => ExcludeSemantics(child: ClipRRect(borderRadius: BorderRadius.circular(h / 2), child: Container(height: h, color: track ?? Pal.of(context).soft, alignment: AlignmentDirectional.centerStart,
      child: TweenAnimationBuilder(tween: Tween(begin: 0.0, end: v.clamp(0.0, 1.0)), duration: Duration(milliseconds: still(context) ? 0 : 700), curve: Curves.easeOutCubic, builder: (_, x, _) => FractionallySizedBox(widthFactor: x, heightFactor: 1, child: ColoredBox(color: color ?? vest))))));
}

/// Formulas keep left-to-right order.
class Formula extends StatelessWidget {
  final String s;
  const Formula(this.s, {super.key});
  @override Widget build(BuildContext context) => Container(width: double.infinity, margin: const EdgeInsets.symmetric(vertical: 8), padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10), decoration: BoxDecoration(color: steel, borderRadius: BorderRadius.circular(12)),
      child: Text(s, textDirection: TextDirection.ltr, textAlign: TextAlign.left, style: const TextStyle(color: onSteel, fontSize: 14.5, height: 1.7, fontWeight: FontWeight.w500)));
}

class Tbl extends StatelessWidget {
  final List<List<String>> rows;
  final bool head;
  const Tbl(this.rows, {super.key, this.head = true});
  @override Widget build(BuildContext context) {
    final p = Pal.of(context), n = rows.map((r) => r.length).reduce(max), base = DefaultTextStyle.of(context).style.merge(const TextStyle(fontSize: 14, height: 1.6)), scale = MediaQuery.textScalerOf(context);
    double wide(String s, bool bold) { final t = TextPainter(text: TextSpan(text: s, style: base.copyWith(fontWeight: bold ? FontWeight.w700 : null)), textDirection: TextDirection.rtl, textScaler: scale)..layout(); final w = t.width; t.dispose(); return w + 19; }
    // the narrowest width that breaks no word, and the width of the text on one line
    final low = List.filled(n, 0.0), full = List.filled(n, 0.0);
    for (final (i, r) in rows.indexed) {
      for (final (c, x) in r.indexed) {
        final t = inline(x).map((s) => s.t).join(), b = head && i == 0 || x.contains('**');
        full[c] = max(full[c], wide(t, b));
        for (final w in t.split(' ')) { low[c] = max(low[c], wide(w, b)); }
      }
    }
    double sum(List<double> a) => a.fold(0, (x, y) => x + y);
    return Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: LayoutBuilder(builder: (_, box) {
      final free = box.maxWidth - sum(low), more = sum(full) - sum(low), k = free <= 0 ? 0.0 : more <= 0 ? 0.0 : free / more;
      final w = [for (var c = 0; c < n; c++) low[c] + (full[c] - low[c]) * k + (free > 0 && more <= 0 ? free / n : 0)];
      return ClipRRect(borderRadius: BorderRadius.circular(12), child: SingleChildScrollView(scrollDirection: Axis.horizontal, child: Table(
        columnWidths: {for (var i = 0; i < n; i++) i: FixedColumnWidth(w[i])}, border: TableBorder(horizontalInside: BorderSide(color: p.line)),
        children: [for (final (i, r) in rows.indexed) TableRow(decoration: BoxDecoration(color: head && i == 0 ? steel : p.soft.withValues(alpha: .45)), children: [
          for (var c = 0; c < n; c++) Padding(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7), child: T(c < r.length ? RegExp('[A-Za-z]').hasMatch(r[c]) ? iso(r[c]) : r[c] : '', style: TextStyle(fontSize: 14, height: 1.6, color: head && i == 0 ? onSteel : null, fontWeight: head && i == 0 ? FontWeight.w700 : null)))])],
      )));
    }));
  }
}

/// The body of a lesson.
class Body extends StatelessWidget {
  final List<String> lines;
  const Body(this.lines, {super.key});
  @override Widget build(BuildContext context) {
    final p = Pal.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [for (final (i, b) in blocks(lines).indexed) switch (b.k) {
      'f' => Formula(b.a[0]),
      'h' => Padding(padding: EdgeInsets.only(top: i == 0 ? 0 : 14, bottom: 4), child: Semantics(header: true, child: T(b.a[0], style: Theme.of(context).textTheme.titleMedium))),
      't' => Tbl(b.rows, head: b.head),
      'p' => Padding(padding: const EdgeInsets.only(bottom: 8), child: T(b.a[0])),
      _ => Column(children: [for (final x in b.a) Padding(padding: const EdgeInsets.only(bottom: 6), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (b.k == 'u') Padding(padding: const EdgeInsetsDirectional.only(top: 11, end: 10), child: Container(width: 6, height: 6, decoration: BoxDecoration(color: p.accent, borderRadius: BorderRadius.circular(1.5)))),
        Expanded(child: T(x)),
      ]))]),
    }]);
  }
}

/// One entrance: a short fade and rise, a little later for each item.
class Rise extends StatelessWidget {
  final Widget child;
  final int i;
  const Rise(this.i, {super.key, required this.child});
  @override Widget build(BuildContext context) {
    if (still(context)) return child;
    final int d = 60 * min(i, 6);
    return TweenAnimationBuilder(tween: Tween(begin: 0.0, end: 1.0), duration: Duration(milliseconds: 340 + d), curve: Interval(d / (340 + d), 1, curve: Curves.easeOutCubic),
        builder: (_, x, c) => Opacity(opacity: x, child: Transform.translate(offset: Offset(0, 16 * (1 - x)), child: c)), child: child);
  }
}

/// A page above the tabs: title bar, scrolling content and an optional button bar that stays at the bottom.
class Pg extends StatelessWidget {
  final String title;
  final List<Widget> children;
  final Widget? bottom;
  final List<Widget>? actions;
  final ScrollController? ctl;
  const Pg(this.title, {super.key, required this.children, this.bottom, this.actions, this.ctl});
  @override Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: MediaQuery.withClampedTextScaling(maxScaleFactor: 1.1, child: DefaultTextStyle.merge(softWrap: true, maxLines: 2, style: const TextStyle(height: 1.3), child: T(title))), actions: actions),
    body: ListView(controller: ctl, padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: children),
    bottomNavigationBar: bottom == null ? null : Material(color: Pal.of(context).card, child: SafeArea(top: false, child: Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 12), child: bottom))),
  );
}

/// The four options of a question. done: show which one is right.
class Options extends StatelessWidget {
  final Map q;
  final int? pick;
  final bool done;
  final ValueChanged<int>? onPick;
  const Options(this.q, {super.key, this.pick, this.done = false, this.onPick});
  @override Widget build(BuildContext context) {
    final p = Pal.of(context);
    return Column(children: [for (final (i, o) in (q['o'] as List).cast<String>().indexed) () {
      final right = done && i == q['a'], bad = done && i == pick && !right, sel = !done && i == pick;
      final ink = right ? p.ok : bad ? p.bad : p.ink, fade = done && !right && !bad;
      return Padding(padding: const EdgeInsets.only(bottom: 10), child: Semantics(button: !done, selected: sel, child: AnimatedOpacity(opacity: fade ? .7 : 1, duration: const Duration(milliseconds: 200), child: Material(
        color: right ? p.okb : bad ? p.badb : p.card, animationDuration: const Duration(milliseconds: 200),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: right || bad ? ink : sel ? vest : p.line, width: right || bad || sel ? 2 : 1)), clipBehavior: Clip.antiAlias,
        child: InkWell(onTap: done || onPick == null ? null : () { HapticFeedback.selectionClick(); onPick!(i); }, child: ConstrainedBox(constraints: const BoxConstraints(minHeight: 56), child: Padding(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10), child: Row(children: [
          Container(width: 28, height: 28, alignment: Alignment.center, decoration: BoxDecoration(color: right || bad ? ink : sel ? vest : p.soft, borderRadius: BorderRadius.circular(8)),
              child: right ? Icon(Icons.check, size: 18, color: p.card) : bad ? Icon(Icons.close, size: 18, color: p.card) : ExcludeSemantics(child: Text('الف ب ج د'.split(' ')[i], textScaler: TextScaler.noScaling, style: TextStyle(fontSize: 13, height: 1.2, fontWeight: FontWeight.w700, color: sel ? onVest : p.mut)))),
          const SizedBox(width: 12),
          Expanded(child: RegExp('[\u0600-\u06ff]').hasMatch(o) ? T(o) : Text(ltr(o))),
          if (right || bad) Padding(padding: const EdgeInsetsDirectional.only(start: 8), child: Text(right ? 'درست' : 'انتخاب شما', style: TextStyle(fontSize: 13, color: ink, fontWeight: FontWeight.w700))),
        ])))),
      ))));
    }()]);
  }
}

/// What the answer means, after a question.
class Why extends StatelessWidget {
  final bool ok;
  final List<Widget> children;
  const Why(this.ok, {super.key, required this.children});
  @override Widget build(BuildContext context) {
    final p = Pal.of(context);
    return Semantics(liveRegion: true, child: Rise(0, child: Box(color: ok ? p.okb : p.badb, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(ok ? 'درست است' : 'اشتباه بود', style: TextStyle(fontWeight: FontWeight.w700, color: ok ? p.ok : p.bad)), ...children]))));
  }
}

/// A big figure that counts up once.
class Count extends StatelessWidget {
  final double v;
  final String Function(double) say;
  final TextStyle style;
  const Count(this.v, this.say, {super.key, required this.style});
  @override Widget build(BuildContext context) => Semantics(label: say(v), child: ExcludeSemantics(child: TweenAnimationBuilder(tween: Tween(begin: 0.0, end: v), duration: Duration(milliseconds: still(context) ? 0 : 900), curve: Curves.easeOutCubic, builder: (_, x, _) => Text(say(x), style: style))));
}

/// Drops the second half of a double tap: it would hit what the first tap has just drawn at the same place.
class Once extends SingleChildRenderObjectWidget {
  static final _age = Stopwatch()..start();
  /// For buttons that are meant to be tapped fast (next question of the exam).
  static void free() => _age..reset()..stop();
  static int gap = 350;      // tests set 0: they tap faster than a person
  const Once({super.key, super.child});
  @override RenderObject createRenderObject(BuildContext context) => _Once();
}
class _Once extends RenderProxyBox {
  Offset down = Offset.zero, at = Offset.infinite;
  bool shut = false;
  @override bool hitTest(BoxHitTestResult r, {required Offset position}) {
    shut = Once._age.isRunning && Once._age.elapsedMilliseconds < Once.gap && (position - at).distance < 40;
    if (!shut) super.hitTest(r, position: position);
    r.add(BoxHitTestEntry(this, position));
    return true;
  }
  @override void handleEvent(PointerEvent e, BoxHitTestEntry entry) {
    if (e is PointerDownEvent) down = e.position;
    if (e is PointerUpEvent && !shut && (e.position - down).distance < 18) { at = e.position; Once._age..reset()..start(); }
  }
}
