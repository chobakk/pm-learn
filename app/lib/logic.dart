/// Pure logic, no widgets: text rendering, spaced repetition, exam marking, number drills, WBS search. Tested by test/logic_test.dart.
library;

import 'dart:math';

String fa(Object s) => '$s'.replaceAllMapped(RegExp(r'\d'), (m) => '۰۱۲۳۴۵۶۷۸۹'[int.parse(m[0]!)]);

/// Whole numbers without ".0".
String n0(num x) => x == x.roundToDouble() ? '${x.round()}' : '$x';

/// One name on its own line direction, so that English names and Persian text do not scramble each other.
String iso(String t) => RegExp('[\u0600-\u06ff]').hasMatch(t) ? '\u2067$t\u2069' : ltr(t);
String ltr(String t) => '\u2066$t\u2069';

class Seg {
  final String t;
  final bool bold, code;
  const Seg(this.t, {this.bold = false, this.code = false});
}

final _run = RegExp(r'[A-Za-z0-9۰-۹(−+Σ](?:(?!\. )[A-Za-z0-9۰-۹Σ .٫٬,+\-−×÷=()%٪/_])*[A-Za-z0-9۰-۹%٪)]');
final _plain = RegExp(r'(?<![A-Za-z0-9\-_/.&#])(?<![A-Za-z] )\d+(?:\.\d+)?(?![A-Za-z0-9\-_/])');
int _count(String s, String c) => c.allMatches(s).length;
Iterable<(String, bool)> _split(String s, RegExp re) sync* {
  var at = 0;
  for (final m in re.allMatches(s)) {
    yield (s.substring(at, m.start), false);
    yield (m[0]!, true);
    at = m.end;
  }
  yield (s.substring(at), false);
}

/// Persian text with English terms and equations: equations keep left-to-right order, plain numbers get Persian digits.
List<Seg> inline(String s) {
  final out = StringBuffer();
  for (final (p, code) in _split(s.replaceAll('←', '\u200f←\u200f'), RegExp('`[^`]+`|\u2066[^\u2069]*\u2069'))) {
    if (code && p[0] != '`') { out.write(p); continue; }      // a name or number already marked as English stays as it is
    if (code) {
      out.write('\u0003${ltr(p.substring(1, p.length - 1))}\u0004');
      continue;
    }
    final q = p.replaceAllMapped(_run, (m) {
      var r = m[0]!, head = '', tail = '';
      while (r.endsWith(')') && _count(r, ')') > _count(r, '(')) { r = r.substring(0, r.length - 1); tail = ')$tail'; }
      while (r.startsWith('(') && _count(r, '(') > _count(r, ')')) { r = r.substring(1); head += '('; }
      return head + (RegExp(r'[=×÷+−]|[A-Za-z]%$').hasMatch(r) ? '\u0001$r\u0002' : r) + tail;
    });
    for (final (x, eq) in _split(q, RegExp('\u0001[^\u0002]*\u0002'))) {
      out.write(eq ? ltr(x.substring(1, x.length - 1))
          : x.replaceAllMapped(RegExp(r'(\bNo\.|[A-Za-z] %)(?![A-Za-z0-9])'), (m) => '${m[1]}\u200e').replaceAllMapped(_plain, (m) => fa(m[0]!).replaceFirst('.', '٫')).replaceAll(RegExp('(?<=[۰-۹])%'), '٪'));
    }
  }
  final segs = <Seg>[];
  var bold = false;
  for (final (p, code) in _split('$out', RegExp('\u0003[^\u0004]*\u0004'))) {
    if (code) { segs.add(Seg(p.substring(1, p.length - 1), bold: bold, code: true)); continue; }
    final parts = p.split('**');
    for (var i = 0; i < parts.length; i++) {
      if (i > 0) bold = !bold;
      if (parts[i].isNotEmpty) segs.add(Seg(parts[i], bold: bold));
    }
  }
  return segs;
}

/// Lesson lines -> blocks: f formula, h heading, p text, u list, n numbered list, t table (first row is the head when [head]).
typedef Block = ({String k, List<String> a, List<List<String>> rows, bool head});
List<Block> blocks(List<String> lines) {
  final out = <Block>[];
  var i = 0;
  List<String> take(String p) { final a = <String>[]; while (i < lines.length && lines[i].startsWith(p)) { a.add(lines[i++]); } return a; }
  void add(String k, List<String> a) => out.add((k: k, a: a, rows: const [], head: false));
  while (i < lines.length) {
    final l = lines[i];
    if (l.startsWith(r'$ ')) { add('f', [l.substring(2)]); i++; }
    else if (l.startsWith('- ')) { final a = take('- '); add(RegExp('^- [۰-۹]').hasMatch(a[0]) ? 'n' : 'u', [for (final x in a) x.substring(2)]); }
    else if (l.startsWith('|')) {
      final r = [for (final x in take('|')) [for (final c in x.trim().replaceAll(RegExp(r'^\||\|$'), '').split('|')) c.trim()]];
      out.add((k: 't', a: const [], rows: r, head: !RegExp(r'[\d۰-۹][٪%]$').hasMatch(r[0].last)));      // a first row that ends in a percentage is data
    }
    else { final h = RegExp(r'^\*\*(.+)\*\*$').firstMatch(l); add(h == null ? 'p' : 'h', [h == null ? l : h[1]!]); i++; }
  }
  return out;
}

final rnd = Random();
List<T> shuffled<T>(Iterable<T> a) => a.toList()..shuffle(rnd);

/// [question, [correct, wrong x3], why] -> shuffled question. A map, because an unfinished exam is saved as JSON (same keys as version 1.1.0).
Map<String, dynamic> mkq(List z, [Map<String, dynamic> extra = const {}]) {
  final o = shuffled((z[1] as List).cast<String>());
  return {'q': z[0], 'o': o, 'a': o.indexOf(z[1][0]), 'why': z[2], ...extra};
}

/// Leitner boxes: days until a card comes back.
const gap = [0, 1, 3, 7, 16, 35];
int today() { final d = DateTime.now(); return DateTime.utc(d.year, d.month, d.day).millisecondsSinceEpoch ~/ 86400000; }
/// c = [box, due day]; g = 0 forgot, 1 hard, 2 knew
List grade(List? c, int g, int day) {
  if (g == 2 && c != null && c[1] > day) return c;      // extra practice before the due day does not move the card up
  final b = c == null ? 0 : c[0] as int, box = g == 0 ? 0 : g == 1 ? max(1, b) : min(5, b + 1);
  return [box, day + (g == 1 ? 1 : gap[box])];
}

/// The mock exam follows the evaluation form: 30 theory, 25 disciplines, 25 PMS/reporting, 20 Excel/analysis.
const areas = [
  (t: 'دانش تئوری و مفاهیم پایه', w: 30, n: 12, s: ['s1', 's4']),
  (t: 'شناخت پروژه و دیسیپلین‌ها', w: 25, n: 10, s: ['s2', 's8']),
  (t: 'شناخت PMS و گزارش‌دهی', w: 25, n: 10, s: ['s3']),
  (t: 'مهارت Excel و تحلیل اطلاعات', w: 20, n: 8, s: ['s5', 's6']),
];
typedef Mark = ({List<({String t, int w, int ok, int n, double pts})> by, double total});
Mark mark(List qs, List ans) {
  final by = [for (var i = 0; i < areas.length; i++) () {
    final m = [for (var k = 0; k < qs.length; k++) if (qs[k]['area'] == i) qs[k]['a'] == ans[k]], ok = m.where((x) => x).length;
    return (t: areas[i].t, w: areas[i].w, ok: ok, n: m.length, pts: m.isEmpty ? 0.0 : areas[i].w * ok / m.length);
  }()];
  return (by: by, total: by.fold(0.0, (s, x) => s + x.pts));
}

/* Number drills: every wrong option is a real mistake, not a random number */
int ri(int a, int b, [int st = 1]) => a + st * rnd.nextInt((b - a) ~/ st + 1);
double r2(num x) => double.parse(x.toStringAsFixed(2));
List<String> opts(num right, List<num> wrong, [String unit = '']) {
  final o = [r2(right)];
  for (final w in wrong.map(r2)) { if (o.length < 4 && w >= 0 && !o.contains(w)) o.add(w); }
  for (var k = 1; o.length < 4; k++) {
    num w = right != 0 ? right * (1 + (unit.isNotEmpty ? -.15 : .15) * k) : k;
    w = right == right.round() && right > 1 ? w.roundToDouble() : r2(w);
    if (!o.contains(w)) o.add(w.toDouble());
  }
  return [for (final x in o) n0(x) + unit];
}
typedef Drill = ({String q, List<String> tab, List<String> o, String why, String more});
Drill _d(String q, List<String> o, String why, {List<String> tab = const [], String more = ''}) => (q: q, tab: tab, o: o, why: why, more: more);
T _pick<T>(List<T> a) => a[rnd.nextInt(a.length)];
final Map<String, Drill Function()> drills = {
  'پیشرفت وزنی': () {
    final w = [ri(10, 40, 5), ri(10, 30, 5), ri(5, 25, 5)];
    w.add(100 - w[0] - w[1] - w[2]);
    if (w[3] < 5) return drills['پیشرفت وزنی']!();
    final p = [for (final _ in w) ri(0, 100, 10)], n = shuffled(['شمع‌کوبی', 'فونداسیون', 'سازه فلزی', 'لوله‌کشی', 'نصب تجهیز', 'کابل‌کشی']);
    final s = [for (var i = 0; i < 4; i++) w[i] * p[i]].reduce((a, b) => a + b) / 100, avg = p.reduce((a, b) => a + b) / 4;
    return _d('پیشرفت وزنی این بسته چند درصد است؟', opts(s, [avg, 100 - s, s / 4], '%'), '${[for (var i = 0; i < 4; i++) '${w[i]}×${n0(p[i] / 100)}'].join(' + ')} = ${n0(r2(s))}%',
        tab: ['| فعالیت | وزن | واقعی |', for (var i = 0; i < 4; i++) '| ${n[i]} | ${w[i]} | ${p[i]}% |']);
  },
  'SPI و انحراف': () {
    final pl = ri(20, 90, 5), ac = ri(10, pl + 10, 5), d = (ac - pl).abs();
    return _d('برنامه تجمعی $pl٪ و واقعی $ac٪ است. SPI چقدر است؟', opts(ac / pl, [pl / ac, d / 100, 1 - d / 100]), 'SPI = $ac / $pl = ${n0(r2(ac / pl))}',
        more: 'انحراف: $d واحد درصد ${ac < pl ? 'عقب‌تر از برنامه' : ac > pl ? 'جلوتر از برنامه' : 'یعنی مطابق برنامه'}');
  },
  'اولویت انحراف': () {
    List<({String l, int w, int p, int a})> r;
    do {
      r = [for (final l in ['A', 'B', 'C', 'D']) () { final p = ri(20, 90, 10); return (l: l, w: ri(5, 45, 5), p: p, a: max(0, p - ri(0, 50, 10))); }()];
    } while ({for (final x in r) x.w * (x.p - x.a)}.length < 4);
    final s = r.toList()..sort((x, y) => y.w * (y.p - y.a) - x.w * (x.p - x.a));
    return _d('کدام فعالیت بیشترین اثر منفی را روی پیشرفت کل دارد؟', [for (final x in s) x.l], [for (final x in r) '${x.l}: ${x.w}×${n0(r2((x.p - x.a) / 100))} = ${n0(r2(x.w * (x.p - x.a) / 100))}'].join('\n'),
        tab: ['| فعالیت | وزن | برنامه | واقعی |', for (final x in r) '| ${x.l} | ${x.w} | ${x.p}% | ${x.a}% |']);
  },
  'مدت پروژه و شناوری': () {
    final a = ri(2, 9), b = ri(8, 20), c = ri(2, b - 1), d = ri(2, 9), t = a + b + d, q = 'A=$a روز، سپس B=$b و C=$c روز به‌صورت موازی، سپس D=$d روز.';
    return rnd.nextBool()
        ? _d('$q مدت پروژه چند روز است؟', opts(t, [a + c + d, a + b + c + d, a + b]), 'A-B-D = $a + $b + $d = $t')
        : _d('$q Total Float فعالیت C چند روز است؟', opts(b - c, [0, b, c, t - c]), 'TF(C) = $b − $c = ${b - c}');
  },
  'EVM': () {
    final bac = ri(1000, 5000, 500), ev = bac * ri(2, 7) / 10, cpi = _pick([.8, 1.25, .5, 1.0]), ac = ev / cpi;
    return _d('BAC=$bac، EV=${n0(ev)} و AC=${n0(r2(ac))} است. با ادامه عملکرد فعلی، EAC چقدر است؟', opts(bac / cpi, [bac * cpi, bac, ac + bac - ev, bac - ac]),
        'CPI = ${n0(ev)} / ${n0(r2(ac))} = ${n0(cpi)}\nEAC = $bac / ${n0(cpi)} = ${n0(r2(bac / cpi))}');
  },
  'Inch-Dia': () {
    final s = shuffled([2, 4, 6, 8, 10, 12, 16, 24]), n = [ri(3, 15), ri(3, 15)], t = s[0] * n[0] + s[1] * n[1];
    return _d('${n[0]} سرجوش ${s[0]} اینچ و ${n[1]} سرجوش ${s[1]} اینچ روی هم چند Inch-Dia است؟', opts(t, [n[0] + n[1], s[0] + s[1], (s[0] + s[1]) * (n[0] + n[1])]), '${n[0]}×${s[0]} + ${n[1]}×${s[1]} = $t');
  },
  'برآورد نیرو': () {
    final m = ri(5, 40), d = ri(5, 20, 5), r = _pick([100, 150, 200, 250]), t = m * d * r / 1000;
    return _d('${n0(t)} تن آرماتور باید در $d روز بسته شود. اگر هر نفر روزی $r کیلوگرم ببندد، چند نفر لازم است؟ (نرخ فرضی)', opts(m, [m * d, (m / d).ceil(), m * 2, m + d]), '${n0(r2(t * 1000))} / ($r × $d) = $m');
  },
  'Front و Remain': () {
    final e = ri(500, 2000, 100), g = e - ri(100, 300, 50), n = g - ri(50, 150, 10), f = rnd.nextBool();
    return _d('Estimate برابر $e، نقشه دریافتی $g و انجام‌شده $n مترمکعب است. ${f ? 'Front' : 'Remain'} چقدر است؟', opts(f ? g - n : e - n, [f ? e - n : g - n, e - g, n]), f ? 'Front = $g − $n = ${g - n}' : 'Remain = $e − $n = ${e - n}');
  },
};

/* ---- WBS of the workbooks (assets/wbs.json, made by tools/build_data.py): rows, tree and activity search */
const _fold = {'آ': 'ا', 'أ': 'ا', 'إ': 'ا', 'ؤ': 'و', 'ئ': 'ی', 'ي': 'ی', 'ى': 'ی', 'ك': 'ک'};
final _foldRe = RegExp('[${_fold.keys.join()}]|[\u0300-\u036f\u064b-\u065f]|[۰-۹٠-٩]');
String _norm(String s) => s.toLowerCase().replaceAllMapped(_foldRe, (m) { final c = m[0]!, u = c.codeUnitAt(0); return _fold[c] ?? (u >= 0x660 && u <= 0x669 || u >= 0x6f0 ? '${u & 15}' : ''); });
/// File text or query -> words: PipeRack&BridgeFoundation and PR-5301 become " pipe rack bridge foundation " and " pr 5301 ".
String words(String s) => ' ${_norm(s.replaceAllMapped(RegExp('([a-z])([A-Z])'), (m) => '${m[1]} ${m[2]}'))
    .replaceAllMapped(RegExp(r'([a-z])(?=\d)|(\d)(?=[a-z])'), (m) => '${m[0]} ').replaceAll(RegExp('[^a-z0-9\u0621-\u06cc]+'), ' ')
    .replaceAll(RegExp(r'\b(pip) ?e? ?rack'), 'pipe rack').replaceAllMapped(RegExp(r'\b(ss|cr|bd|rib|sh) (\d\d) (\d\d)\b'), (m) => '${m[1]} ${m[2]}${m[3]}').trim()} ';
/// Same key for the spellings people type in the lessons' text: half-space, آ/ا, Arabic ي/ك, any digits.
String plain(String s) => _norm(s).replaceAll(RegExp(r'[\u200c\s*`]+'), '').replaceAll('٫', '.').replaceAll('٪', '%');

/// One line per idea: what people type (file words, tag letters, Persian) | what the files call it; "pr#" = the tag letters before a number; /x/ = a pattern.
const _say = r"""pipe rack,pr,پایپ رک,پایپرک|pipe rack,pr#
bridge,br,پل|bridge,br#
sleeper,اسلیپر|sleeper
tank,tanks,tk,مخزن,مخازن|tank ,tanks,tk#
pump,p,پمپ|pump,p#
v|v#
drum,vessel,درام|drum,/ v (?!5205|5308|58(?:02|09|13|17)|59(?:08|09|11)|79(?:01|06)|[68]6(?:05|10|12)|6805)\d\d/
exchanger,heat exchanger,e,مبدل|exchanger,e#
compressor,c,کمپرسور|compressor,c#
heater,furnace,h,کوره,هیتر|heater,h#
reactor,r,راکتور|reactor,r#
filter,f,فیلتر|filter,f#
package,me,پکیج|/ package(?! accessories)/,me#
st|st#
silencer,si|silencer,si#
ejector,ej,اژکتور|ejector,ej#
mixer,mx,میکسر|mixer,mix cer,mx#
column tower,tower,برج|tower
equipment structure,sts,سازه تجهیز|equipment structure,sts#
shelter,sh,سایبان|shelter,sh#
substation,ss,پست برق|substation,ss#
control room,cr,اتاق کنترل|control room,cr#
building,bd,ساختمان|building,bd#
rib|rib#
manhole,mh,منهول|manhole,mh
catch basin,cb|catch basin,cb
valve pit,vp|valve pit,vp
foundation,fnd,فونداسیون,پی|foundation,fnd,footing
footing,فوتینگ|footing
pedestal,پدستال|pedestal
piling,pile,شمع,شمع کوبی|pil
pile driving,driving,کوبش,کوبش شمع|driving
concrete,بتن,بتن ریزی|concret
curing,کیورینگ|curing
rebar,reinforcement,آرماتور,ارماتور,آرماتوربندی,آرماتور بندی,ارماتور بندی,میلگرد|rebar,reinforc
formwork,form work,shuttering,قالب,قالب بندی|formwork,form work,forming,framework
excavation,خاکبرداری,خاک برداری,حفاری,گودبرداری|excavat
backfill,back filling,بک فیل,خاکریزی,خاک ریزی|backfill,back fill
grouting,grout,گروت,گروت ریزی,گروتینگ|grout
anchor bolt,انکربولت,انکر بولت|anchor bolt,ancherbolt,ancher bolt
steel structure,سازه فلزی,اسکلت فلزی|steel structure,structure erection,rack erection,structural
structure,سازه|structure
erection|erection
structure erection,نصب سازه|structure erection,rack erection
bolting,پیچ|bolt
welding,weld,جوش,جوشکاری|weld
hydrotest,hydro test,hydrotesting,هیدروتست|hydrotest,hydrostatic,hydro test
ndt|ndt
painting,paint,رنگ,رنگ آمیزی|paint,primer,coat
sandblast,sand blast,سندبلاست,سند بلاست|sandblast,sand blast
insulation,عایق,عایق کاری|insulat
piping,pipe,لوله کشی,لوله|/ pip(?:e|ing)(?! rack)/
ug,u g,لوله زیرزمینی|ug,u g
ag,a g,لوله روزمینی|ag,a g
cable gallery,گالری کابل|cable gallery
cable,cabling,کابل,کابل کشی|/ cabl(?!e gallery)/
cable tray,tray,سینی,سینی کابل|tray
junction box,jb,جعبه تقسیم|junction box,jb
lighting,روشنایی|lighting
earthing,ارت,ارتینگ|earthing,earthling
electrical,electric,برق|electri,electeri
instrument,instrumentation,ابزار دقیق|instrument
f g,fire gas,اعلام حریق|f g
civil,سیویل|civil
hvac,تهویه|hvac
duct,کانال هوا|duct
architectural,معماری|architect
plaster,گچ,گچ کاری|plaster
wall,دیوار|wall
floor,کف,کف سازی|floor
roof,سقف|roof
door,درب,در و پنجره,پنجره|door,window
column,ستون|column
beam,تیر|beam
shell,بدنه مخزن|shell
nozzle,نازل|nozzle
road,paving,جاده,راه سازی|road,paving
mobilization,mobilisation,تجهیز کارگاه|mobili
handover,hand over,تحویل|handover,hand over
commissioning,راه اندازی|commission,commisioning
alignment,هم محوری|align
qc,کنترل کیفیت|qc
unit,یونیت,واحد|unit
isogam,ایزوگام|isogam
tile,کاشی|tile,tiling
fence,فنس,حصار|fence,fencing
generator,ژنراتور|generator
bottom plate,کف مخزن|bottom plate""";
typedef Term = List<Pattern>;
final List<(String, Term)> _ideas = [
  for (final l in _say.split('\n')) () {
    final i = l.indexOf('|');
    final Term find = [for (final y in l.substring(i + 1).split(','))
      y.startsWith('/') ? RegExp(y.substring(1, y.length - 1))
      : y.endsWith('#') ? RegExp(' ${y.substring(0, y.length - 1)} \\d${y.length < 3 ? '\\d' : ''}')      // one letter needs two digits: C1 in "E-6601 A1/B1/C1" is no compressor
      : ' $y'];
    return [for (final x in l.substring(0, i).split(',')) for (final v in [x, if (RegExp(r'[a-z]{4}$').hasMatch(x)) '${x}s']) (words(v), find)];
  }(),
].expand((x) => x).toList()..sort((a, b) => b.$1.length - a.$1.length);

/// Query -> terms; a term is a list of alternatives. Words of 1-2 letters match whole words, longer ones match the start of a word.
List<Term> terms(String query) {
  var q = words(query);
  final all = q, out = <Term>[];
  while (q.trim().isNotEmpty) {
    final tag = RegExp(r'^ ([a-z]{1,4}) (\d{4,5}) ').firstMatch(q);
    if (tag != null) { out.add([' ${tag[1]} ${tag[2]} ']); q = q.substring(tag.end - 1); continue; }
    final say = _ideas.where((x) => q.startsWith(x.$1) && (x.$1.length > 3 || x.$1 == all)).firstOrNull;      // one letter is an equipment type only when it is the whole search: TK-20316 C
    if (say != null) { out.add(say.$2); q = q.substring(say.$1.length - 1); continue; }
    final w = q.trim().split(' ').first;
    q = q.substring(w.length + 1);
    if (!RegExp(r'^(and|of|for|the|و|برای|در|activity|activities|فعالیت|های|ها|ی|ای)$').hasMatch(w)) {
      out.add([RegExp(r'^[a-z]{1,2}$|^\d{1,3}$').hasMatch(w) ? ' $w ' : ' ${w.length > 4 ? w.replaceAll(RegExp(r's$'), '') : w}']);
    }
  }
  return out;
}
bool _fits(Term t, String s) => t.any((a) => s.contains(a));

class Wr {
  final int i, k, name, mean, n, d;      // i row, k file, n Excel row, d discipline
  final Wr? p;
  final String t, m, u, s;      // s: the name as search words
  final double v, f;      // W.V and W.F as fractions
  final c = <Wr>[];
  Wr(this.i, this.k, this.name, this.mean, this.n, this.d, this.p, this.t, this.m, this.u, this.s, this.v, this.f);
  /// The names from the top of the file down to this row.
  List<Wr> get up { final a = <Wr>[]; for (Wr? r = this; r != null; r = r.p) { a.add(r); } return a.reversed.toList(); }
}
typedef Recipe = ({List<Wr> rows, Set<String> hit, bool full});
typedef Found = ({List<Wr> pms, List<Recipe> recs});

class Wbs {
  final List<({String s, String t, bool swap})> files;
  final List<String> disc;
  final List<(String, List<(String, List<Wr>)>)> groups;      // discipline -> its groups in PMS-Overall, heaviest first
  final List<List<Wr>> rows;
  final List<String> _nw, _mw;
  Wbs._(this.files, this.disc, this.groups, this.rows, this._nw, this._mw);

  factory Wbs(Map raw) {
    final n = (raw['n'] as List).cast<String>(), m = (raw['m'] as List).cast<String>(), mi = (raw['mi'] as List).cast<int>(), u = (raw['u'] as List).cast<String>();
    final rows = <List<Wr>>[], nw = n.map(words).toList();
    for (final (k, w) in (raw['w'] as List).indexed) {
      final rs = <Wr>[], r = w['r'] as List;
      for (var j = 0; j < r.length; j += 7) {
        final p = r[j] as int, x = r[j + 1] as int;
        final o = Wr(rs.length, k, x, mi[x], r[j + 5], r[j + 6], p < 0 ? null : rs[p], n[x], m[mi[x]], u[r[j + 2]], nw[x], (r[j + 3] as num).toDouble(), (r[j + 4] as num).toDouble());
        o.p?.c.add(o);
        rs.add(o);
      }
      rows.add(rs);
    }
    return Wbs._([for (final w in raw['w']) (s: w['s'], t: w['t'], swap: w['swap'] == 1)], (raw['d'] as List).cast(),
        [for (final g in raw['g']) (g[0] as String, [for (final x in g[1]) (x[0] as String, [for (final i in x[1]) rows[0][i]])])], rows, nw, m.map(words).toList());
  }

  /// pms: rows of PMS-Overall; recs: rows of the contractors with the same activities, hit = names that were searched for. The top row of a file never matches.
  Found find(String query) {
    final ts = terms(query);
    if (ts.isEmpty) return (pms: [], recs: []);
    int bits(List<String> w, int i, {bool persian = false}) { var b = 0; for (final (j, t) in ts.indexed) { if ((!persian || t[0] is String && RegExp('[\u0621-\u06cc]').hasMatch(t[0] as String)) && _fits(t, w[i])) b |= 1 << j; } return b; }
    final byName = List.filled(_nw.length, -1), byMean = List.filled(_mw.length, -1), full = (1 << ts.length) - 1;
    final top = <(Wr, bool)>[];
    for (final rs in rows) {
      final seen = List.filled(rs.length, 0), inside = List.filled(rs.length, false);      // terms found in the row or above it; a row above is already a result
      for (final r in rs) {
        if (r.p == null) continue;
        if (byName[r.name] < 0) byName[r.name] = bits(_nw, r.name);
        if (byMean[r.mean] < 0) byMean[r.mean] = bits(_mw, r.mean, persian: true);
        final b = byName[r.name] | byMean[r.mean], a = seen[r.p!.i] | b, up = inside[r.p!.i], ok = b != 0 && a == full;
        if (ok && !up) top.add((r, b == full));
        seen[r.i] = a;
        inside[r.i] = up || ok;
      }
    }
    final g = <String, ({List<Wr> rows, Set<String> hit, List<bool> full})>{};
    for (final (r, whole) in top) {
      if (r.k == 0) continue;
      void add(Wr x, [String? hit]) {
        final e = g.putIfAbsent([for (final c in x.c) '${c.s}|${c.u}|${c.v.toStringAsFixed(3)}'].join(','), () => (rows: [], hit: {}, full: []));
        if (!e.rows.contains(x)) e.rows.add(x);
        if (hit != null) e.hit.add(hit);
        if (whole) e.full.add(true);
      }
      if (r.c.isEmpty) { add(r.p!, r.s); continue; }
      void walk(Wr x) { if (x.c.any((c) => c.c.isEmpty)) add(x); for (final c in x.c) { if (c.c.isNotEmpty) walk(c); } }
      walk(r);
    }
    int by(num a, num b) => a.compareTo(b);
    final recs = [for (final e in g.values) (rows: _stable(e.rows, (a, b) => by(b.f, a.f)), hit: e.hit, full: e.full.isNotEmpty)];
    int f(bool x) => x ? 1 : 0;
    return (pms: [for (final x in _stable([for (final x in top) if (x.$1.k == 0) x], (a, b) => f(a.$2) != f(b.$2) ? f(b.$2) - f(a.$2) : by(b.$1.f, a.$1.f))) x.$1],
        recs: _stable(recs, (a, b) => f(a.full) != f(b.full) ? f(b.full) - f(a.full) : b.rows.length - a.rows.length));
  }
}
/// List.sort is not stable in Dart; equal rows must stay in file order.
List<T> _stable<T>(List<T> a, int Function(T, T) by) {
  final x = a.indexed.toList()..sort((p, q) { final c = by(p.$2, q.$2); return c != 0 ? c : p.$1 - q.$1; });
  return [for (final e in x) e.$2];
}

double sumF(Iterable<Wr> a) => a.fold(0.0, (s, x) => s + x.f);
/// A weight as a percentage with 3 significant digits.
String wp(double x) => '${n0(double.parse((x * 100).toStringAsPrecision(3)))}%';

/// The place of a row that is shown out of its tree: unit, building, tag.
String place(Wr r) {
  final a = [for (final x in r.up.skip(1)) if (x == r) x.t else if (!RegExp('^(construction|civil|unit 40)', caseSensitive: false).hasMatch(x.t)) x.t.replaceAllMapped(RegExp(r'^(Unit [\d/&]+( & \d+)?).*'), (m) => m[1]!)];
  final b = [for (final (i, t) in a.indexed) if (i + 1 == a.length || t != a[i + 1]) t];
  return b.skip(max(0, b.length - 3)).join(' › ');
}

/// One line of the Excel-like outline: a discipline, a group of rows or a workbook row.
class Line {
  final String id, t, m, u;
  final double? v;
  final double f;
  final Wr? r;
  final bool file;
  final List<Line> Function() _sub;
  late final List<Line> sub = _sub();
  Line(this.id, this.t, this.f, this._sub, {this.m = '', this.u = '', this.v, this.r, this.file = false});
  factory Line.row(Wr r, [String? t]) => Line('${r.k}.${r.i}', t ?? r.t, r.f, () => [for (final c in r.c) Line.row(c)], m: r.m, u: r.u, v: r.v, r: r);
}
/// Discipline > group > unit > tag, then the contractor sheets down to the last activity.
List<Line> outline(Wbs w) => [for (final (d, gs) in w.groups) () {
  final n = w.disc.indexOf(d), f = gs.fold(0.0, (s, g) => s + sumF(g.$2));
  return Line('d$n', d, f, () => [
    for (final (i, (t, rs)) in gs.indexed)
      Line('d${n}g$i', t, sumF(rs), () => [for (final r in rs) Line.row(r, place(r))], m: rs[0].t.toLowerCase() == t.toLowerCase() ? rs[0].m : '', v: sumF(rs) / f),
    for (final (k, rows) in w.rows.indexed) if (k > 0) ...() {
      final rs = [for (final r in rows) if (r.d == n && r.p?.d != n) r];
      return [if (rs.isNotEmpty) Line('d${n}s$k', w.files[k].t, sumF(rs), () => [for (final r in rs) Line.row(r, place(r))], file: true)];
    }(),
  ]);
}()];
/// Opens or closes a line. A line with one single child opens it as well, down to the first real choice.
void toggle(Set<String> open, Line x) {
  if (open.remove(x.id)) return;
  open.add(x.id);
  while (x.sub.length == 1 && x.sub[0].sub.isNotEmpty) { x = x.sub[0]; open.add(x.id); }
}
