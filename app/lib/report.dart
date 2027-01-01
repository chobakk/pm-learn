/// Reports to the developer's manager app: that the app is used, crashes and feedback; and what it answers: block, forced update, announcements.
/// The format is version 1 of the reporting contract. While reportUrl is empty nothing is sent, kept or shown. Failures are silent.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

// Not secret: they can only submit reports. For a test: flutter build apk --dart-define=REPORT_URL=... --dart-define=REPORT_APIKEY=...
const reportUrl = String.fromEnvironment('REPORT_URL', defaultValue: 'https://ezlmbhfqbwkiylagylrj.supabase.co/rest/v1/rpc/report');
const reportApiKey = String.fromEnvironment('REPORT_APIKEY', defaultValue: 'sb_publishable_vIugnWSfIbBjua8WKs13rg_tmnWfXIT');
const reportApp = 'pmlearn';
const reportAppKey = 'pmlearn_75c6938dfd865ac41dbe0982';

typedef News = ({Object id, String title, String body});

final report = Report();

class Report extends ChangeNotifier {
  static const _ch = MethodChannel('pm');
  String url = reportUrl, apiKey = reportApiKey;      // tests put their own server here
  Duration every = const Duration(minutes: 2);
  bool live = false;      // false: no address, or not on a phone
  Map _phone = {};
  Map<String, dynamic> _s = _fresh('');
  static Map<String, dynamic> _fresh(String device) => {'device': device, 'blocked': false, 'shown': [], 'feedback': [], 'crash': [], 'draft': ['', '']};
  Timer? _beats;

  /* the latest answer */
  bool get blocked => live && _s['blocked'];
  bool required = false, skip = false;      // skip: the update could not be installed and the user went on, until the next start
  String message = '';
  List<News> news = [];

  String get device => _phone['device'] ?? '';
  List<String> get draft => (_s['draft'] as List).cast();
  set draft(List<String> x) { _s['draft'] = x; _save(); }

  Future<void> load() async {
    live = false;
    if (url.isEmpty) return;
    try { _phone = await _ch.invokeMapMethod<String, dynamic>('report') ?? {}; } catch (_) { return; }
    if (device.isEmpty) return;
    _s = _fresh(device);
    try {
      final j = jsonDecode(_phone['s'] ?? '');
      // what Android restored from the backup of another phone does not count: that phone may have been blocked
      if (j is Map && j['device'] == device) {
        _s['blocked'] = j['blocked'] == true;
        for (final k in ['feedback', 'crash']) { if (j[k] is List) _s[k] = [for (final x in j[k]) if (x is Map && x['id'] is String && x['data'] is Map) x]; }
        if (j['shown'] is List) _s['shown'] = j['shown'];
        if (j['draft'] case [String _, String _]) _s['draft'] = j['draft'];
      }
    } on FormatException { /* nothing saved yet */ }
    live = true;
    try { final c = jsonDecode(_phone['crash'] ?? ''); _crash(c['error'], c['stack'], '${c['version'] ?? _phone['version']}', 'android'); } catch (_) { /* Java did not crash */ }
  }
  void _save() { if (live) unawaited(_ch.invokeMethod('keep', jsonEncode(_s))); }

  /* when to send: open at the start, beat while the app is on the screen */
  void open() { if (live) { unawaited(_tell('open')); _run(); } }
  void show() { if (live) { unawaited(_tell('beat')); _run(); } }
  void hide() => _beats?.cancel();
  void _run() { _beats?.cancel(); _beats = Timer.periodic(every, (_) => _tell('beat')); }

  Future<void> _tell(String type) async {
    final r = await post(type);
    if (r?['ok'] != true) return;
    final b = r!['blocked'], u = r['update'], a = r['announcements'];
    if (b is bool && b != _s['blocked']) { _s['blocked'] = b; _save(); }
    required = u is Map && u['required'] == true;
    message = u is Map ? _fa(u['message']) : '';
    news = [if (a is List) for (final x in a) if (x is Map && x['id'] != null && !_s['shown'].contains(x['id'])) (id: x['id'], title: _fa(x['title']), body: _fa(x['body']))];
    notifyListeners();
    if (type != 'open') return;
    for (final k in ['feedback', 'crash']) { for (final x in [..._s[k]]) { if (await _deliver(k, x) == null) return; } }
  }
  /// The Persian text, or else the English one.
  static String _fa(Object? t) => t is! Map ? '' : [t['fa'], t['en']].whereType<String>().map((x) => x.trim()).firstWhere((x) => x.isNotEmpty, orElse: () => '');
  void read(News n) { news.remove(n); _s['shown'].add(n.id); _save(); }

  /// True: sent, false: refused for good, null: stays in the queue.
  Future<bool?> _deliver(String type, Map item) async {
    final r = await post(type, item), ok = r?['ok'] == true;
    if (!ok && r?['error'] != 'bad_request') return null;
    (_s[type] as List).removeWhere((x) => x['id'] == item['id']);
    _save();
    return ok;
  }
  Map _keep(String type, Map data, int max) {
    final l = _s[type] as List, x = {'id': _uuid(), 'data': data};
    l.add(x);
    if (l.length > max) l.removeRange(0, l.length - max);
    _save();
    return x;
  }

  Future<bool> feedback(String text, String contact) async {
    _s['draft'] = ['', ''];
    return await _deliver('feedback', _keep('feedback', {'text': _cut(text.trim(), 4000), if (contact.trim().isNotEmpty) 'contact': _cut(contact.trim(), 200)}, 20)) == true;
  }

  /// Keeps the crash; the next start sends it.
  void crash(Object e, StackTrace? stack) {
    final type = '${e.runtimeType}';
    var say = type;
    try { final m = '$e'.split('\n').first; say = m.startsWith(type) ? m : '$type: $m'; } catch (_) { /* the type is enough */ }      // the other lines can hold the user's data
    _crash(say, '${stack ?? ''}', '${_phone['version']}');
  }
  /// [version] is the one that crashed: an update can come before the next start.
  void _crash(String error, String stack, String version, [String? where]) {
    if (!live) return;
    final d = {'error': _cut(clean(error), 300), 'stack': _cut(clean(stack), 8000), 'version': _cut(version, 40), 'where': ?where};
    if (!(_s['crash'] as List).any((x) => mapEquals(x['data'], d))) _keep('crash', d, 5);      // a page that fails at every frame is one crash
  }

  Future<Map?> post(String type, [Map? item]) async {
    final c = HttpClient();
    try {
      return await () async {
        final body = utf8.encode(jsonEncode({
          'v': 1, 'app': reportApp, 'key': reportAppKey, 'type': type, 'device': device, 'name': _cut(_phone['name'], 80), 'platform': 'android', 'os': _cut(_phone['os'], 60),
          'version': _cut(_phone['version'], 40), 'lang': 'fa', ...?item,
        }));
        final q = await c.postUrl(Uri.parse(url));
        q.headers..set('apikey', apiKey)..set('Content-Type', 'application/json')..contentLength = body.length;
        q.add(body);
        final a = await q.close();
        if (a.statusCode == 400) return {'error': 'bad_request'};      // it will never be accepted
        final j = a.statusCode == 200 ? jsonDecode(await utf8.decodeStream(a)) : null;
        return j is Map ? j : null;
      }().timeout(const Duration(seconds: 10));
    } catch (_) { return null; } finally { c.close(force: true); }
  }
}

/// The server refuses U+0000 and half an emoji.
String _cut(String s, int n) => String.fromCharCodes(s.runes.where((r) => r != 0).take(n));
String _uuid() {
  final r = Random.secure(), b = [for (var i = 0; i < 16; i++) r.nextInt(256)];
  b[6] = b[6] & 15 | 64; b[8] = b[8] & 63 | 128;
  final h = [for (final x in b) x.toRadixString(16).padLeft(2, '0')].join();
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
}

/// Puts * in place of quoted text, addresses, emails, file paths and long numbers. package:pmlearn/x.dart is a place in the code and stays.
String clean(String s) => [
  r'''"[^"\n]*("|$)|'[^'\n]*('|$)|`[^`\n]*(`|$)|«[^»\n]*(»|$)|“[^”\n]*(”|$)|‘[^’\n]*(’|$)''',      // a quote that is not closed ends with the line
  r'\w+://[^\s)]+',
  r'[^\s@(]+@[^\s@)]+',
  r'(?<![\w:/\\.])(?:[A-Za-z]:[\\/]|~?[\\/]|\.{1,2}[\\/])(?=\S)[^\n:(),;]*',      // to the next mark, because names can have spaces
  r'(?<![\w:/\\.-])[\w.-]+(?:[\\/][\w.-]+)+',
  r'[0-9۰-۹٠-٩]{5,}',
].fold(s, (t, re) => t.replaceAll(RegExp(re, multiLine: true), '*'));
