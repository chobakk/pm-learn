/// Content, saved progress and the bridge to Android (Main.java).
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'logic.dart';

class Lesson {
  final String id, sec, t, q, s, e, m;
  final String? disc;
  final List<String> b;
  final List<Fc> cards = [];
  final List<Qz> qs = [];
  late final String text = plain([t, q, s, e, m, ...b, for (final c in cards) ...[c.f, c.b]].join(' '));      // for the search
  Lesson(Map j) : id = j['id'], sec = j['sec'], t = j['t'], q = j['Q'], s = j['S'], e = j['E'], m = j['M'], disc = j['D'], b = (j['B'] as List).cast() {
    for (final c in j['c']) { cards.add(Fc(c[0], c[1], this)); }
    for (final z in j['z']) { qs.add(Qz(z, this)); }
  }
}
class Fc { final String f, b; final Lesson l; Fc(this.f, this.b, this.l); }
class Qz { final List z; final Lesson l; Qz(this.z, this.l); Map<String, dynamic> make([int? area]) => mkq(z, {'les': l.id, 'area': ?area}); }
typedef Sec = ({String id, String t, String sub});

final app = App();

class App extends ChangeNotifier {
  static const _ch = MethodChannel('pm');
  late List<Sec> secs;
  late List<Lesson> les;
  late Map<String, Lesson> byId;
  late List<Fc> cards;
  late List<Qz> qs;
  late Wbs wbs;
  late List<Line> lines;
  bool android = false;
  String version = '';
  /// The same JSON object, under the same keys, as version 1.1.0: progress survives the update.
  Map<String, dynamic> s = _fresh();
  static Map<String, dynamic> _fresh() => {'read': <String, dynamic>{}, 'cards': <String, dynamic>{}, 'wrong': <String, dynamic>{}, 'exams': [], 'exam': null, 'theme': '', 'size': 16};

  Future<void> load() async {
    Future<dynamic> json(String f) async => jsonDecode(utf8.decode((await rootBundle.load('assets/$f')).buffer.asUint8List()));
    final d = await json('data.json');
    secs = [for (final x in d['secs']) (id: x['id'], t: x['t'], sub: x['sub'])];
    les = [for (final x in d['les']) Lesson(x)];
    byId = {for (final l in les) l.id: l};
    cards = [for (final l in les) ...l.cards];
    qs = [for (final l in les) ...l.qs];
    wbs = Wbs(await json('wbs.json'));
    lines = outline(wbs);
    var saved = '';
    try {
      version = await _ch.invokeMethod<String>('version') ?? '';
      saved = await _ch.invokeMethod<String>('get') ?? '';
      android = true;
      _ch.setMethodCallHandler((c) async { if (c.method == 'up') onUp(jsonDecode(c.arguments as String)); });
    } on MissingPluginException { /* a browser or a test: progress stays in memory */ }
    restore(saved);
  }

  /// Unreadable parts are dropped one by one, so that one bad value never costs the rest of the progress.
  void restore(String json) {
    s = _fresh();
    Object? j;
    try { j = jsonDecode(json); } on FormatException { return; }
    if (j is! Map) return;
    for (final k in ['read', 'cards', 'wrong']) { if (j[k] is Map) s[k] = Map<String, dynamic>.from(j[k]); }
    (s['cards'] as Map).removeWhere((_, c) => c is! List || c.length != 2 || c[0] is! int || c[0] < 0 || c[0] > 5 || c[1] is! int);
    if (j['exams'] is List) s['exams'] = [for (final x in j['exams']) if (x is List && x.length == 2 && x[1] is num) x];
    final x = j['exam'];
    if (x is Map && x['qs'] is List && x['ans'] is List && x['i'] is int && x['end'] is int && (x['ans'] as List).length == (x['qs'] as List).length && x['i'] >= 0 && x['i'] < (x['qs'] as List).length
        && (x['ans'] as List).every((a) => a == null || a is int) && (x['qs'] as List).every((q) => q is Map && q['q'] is String && q['why'] is String && const [0, 1, 2, 3].contains(q['a']) && const [0, 1, 2, 3].contains(q['area']) && q['o'] is List && (q['o'] as List).length == 4 && (q['o'] as List).every((o) => o is String) && byId.containsKey(q['les']))) { s['exam'] = x; }
    if (['', 'light', 'dark'].contains(j['theme'])) s['theme'] = j['theme'];
    if ([14, 16, 19].contains(j['size'])) s['size'] = j['size'];
  }

  void save() {
    notifyListeners();
    if (android) unawaited(_ch.invokeMethod('put', jsonEncode(s)));
  }

  Map get read => s['read'];
  Map get boxes => s['cards'];
  Map get wrong => s['wrong'];
  List get exams => s['exams'];
  int get done => les.where(isRead).length;
  bool isRead(Lesson l) => read[l.id] != null;
  void setRead(Lesson l, bool on) { on ? read[l.id] = 1 : read.remove(l.id); save(); }
  late String? open = next.sec;      // the section that is open on the home page
  Lesson get next => les.where((l) => !isRead(l)).firstOrNull ?? les.first;
  Lesson? after(Lesson l) => les.elementAtOrNull(les.indexOf(l) + 1);
  Sec sec(String id) => secs.firstWhere((x) => x.id == id);
  int secNo(String id) => secs.indexWhere((x) => x.id == id);
  Iterable<Lesson> of(String sec) => les.where((l) => l.sec == sec);

  int box(Fc c) => boxes[c.f]?[0] ?? -1;
  List<Fc> get due { final t = today(); return [for (final c in cards) if (boxes[c.f] != null && boxes[c.f][1] <= t) c]; }
  List<Fc> get fresh => [for (final c in cards) if (boxes[c.f] == null) c];
  List<Qz> get wrongQs => [for (final x in qs) if (wrong[x.z[0]] != null) x];
  void note(Map q, bool ok) => ok ? wrong.remove(q['q']) : wrong[q['q']] = 1;

  /// The clock of the exam runs on when its page is closed.
  bool get examRuns => s['exam'] != null && s['exam']['end'] > DateTime.now().millisecondsSinceEpoch;
  void startExam() {
    s['exam'] = {'qs': [for (final (i, a) in areas.indexed) ...shuffled(qs.where((x) => a.s.contains(x.l.sec))).take(a.n).map((x) => x.make(i))], 'ans': List<int?>.filled(areas.fold(0, (s, a) => s + a.n), null), 'i': 0,
      'end': DateTime.now().millisecondsSinceEpoch + 3600000};
    save();
  }
  /// Marks the exam, keeps the score and returns the exam with its mark.
  (Map, Mark) finishExam() {
    final x = s['exam'] as Map, m = mark(x['qs'], x['ans']);
    for (final (i, q) in (x['qs'] as List).indexed) { if (x['ans'][i] != null) note(q, x['ans'][i] == q['a']); }
    exams.add([today(), m.total]);
    s['exam'] = null;
    save();
    return (x, m);
  }
  void reset() { final f = _fresh(); for (final k in ['read', 'cards', 'wrong', 'exams', 'exam']) { s[k] = f[k]; } save(); }

  /* updates: every answer of Main.java is {s: state, ...}; got = the answer about the downloaded file, when it can be installed */
  Map up = {};
  Map? got;
  bool ask = false;      // the question to install waits for a calm moment (Shell)
  void onUp(Map x) {
    final s = x['s'];
    if (s == 'ready') { got = x; ask = x['ask'] == true; }
    else if (s == 'last' || s == 'none' || s == 'err' && x['m'] != 'cancel' && x['m'] != 'perm') { got = null; ask = false; }      // the file must be looked up again
    if (!(x['quiet'] == true && up['s'] == 'err')) up = x;      // an automatic check does not wipe an error that the user has not read yet
    notifyListeners();
  }
  /// At every open and every return to the app: checks and downloads without a word, and answers only when the file is ready.
  void look() { if (android) _ch.invokeMethod('check', false); }
  void check() { onUp({'s': 'check'}); _ch.invokeMethod('check', true); }
  void asked() { ask = false; _ch.invokeMethod('asked'); }
  void install() { ask = false; onUp({'s': 'inst'}); _ch.invokeMethod('install'); }
  void web() => _ch.invokeMethod('web');
}
