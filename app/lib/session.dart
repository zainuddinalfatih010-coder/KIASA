import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

typedef Json = Map<String, dynamic>;

/// The one thing Kirana brings up, most pressing first.
enum Signal { obstacle, plan, approval, proof }

const _origin = String.fromEnvironment(
  'KIASA_ORIGIN',
  defaultValue: 'http://127.0.0.1:18761',
);
// The web build is always served by the service it talks to.
final base = kIsWeb ? Uri.base.origin : _origin;

class Appointment {
  final String subject, site, instruction;
  final int version;
  final DateTime local;
  Appointment(Json order)
    : subject = order['subject'],
      site = order['site'],
      instruction = order['text'],
      version = order['version'],
      local = DateTime.parse(order['visit'])
          .toUtc()
          .add(const Duration(hours: 7));
}

final _isoDay = RegExp(r'\b(\d{4})-(\d{2})-(\d{2})\b');

/// "2026-12-14" as "14 Des 2026", wherever it stands in a sentence.
String plainDates(String text) => text.replaceAllMapped(_isoDay, (m) {
  const names = 'Jan Feb Mar Apr Mei Jun Jul Agu Sep Okt Nov Des';
  final month = int.parse(m[2]!);
  return month < 1 || month > 12
      ? m[0]!
      : '${int.parse(m[3]!)} ${names.split(' ')[month - 1]} ${m[1]}';
});

class Record {
  final String component, subject, author, origin, id;
  final Json payload;
  final String? label, at;
  final List<Json> lines;
  String get summary => lines.map((i) => i['value']).join(' · ');

  /// Answers with their questions. "Ya" alone says nothing in a list.
  String get brief {
    final all = [for (final i in lines) '${i['label']}: ${i['value']}'];
    return all.length < 3
        ? all.join(' · ')
        : '${all.take(2).join(' · ')} · ${all.length - 2} lainnya';
  }

  Record(Json data)
    : lines = [
        for (final i in (data['lines'] as List? ?? []).cast<Json>())
          {...i, 'value': plainDates('${i['value']}')},
      ],
      component = data['component'],
      subject = data['subject'],
      author = data['by'],
      origin = data['origin'],
      id = data['id'],
      label = data['label'],
      at = data['at'],
      payload = data['payload'];
}

class Session extends ChangeNotifier {
  final _http = http.Client();
  String? _token, error, operation;
  String subject = 'P-02';
  void selectSubject(String id) {
    if (current == null || id == 'M-01') return;
    if (own && episode(id) == null) return;
    subject = id;
    notify();
  }

  String accessError(Object e) => e == 401
      ? 'Sesi berakhir. Silakan masuk kembali.'
      : e == 403
      ? 'Izin akses berubah. Data disembunyikan.'
      : 'Koneksi terputus. Masuk kembali untuk memeriksa status.';
  Json? _current;
  Json? get current => _current;
  set current(Json? value) {
    _current = value;
    // Someone she removed, or a case that began again, leaves nobody selected.
    if (value?['subjects'] != null && episode(subject) == null) subject = first;
    // Her first questions stand under every page that was still open.
    if (value?['start'] == true && !closed) {
      nav.currentState?.popUntil((r) => r.isFirst);
    }
  }

  /// First data she is still filling in. Only on this phone, until she saves.
  Object? draft;

  /// The proposal whose reading steps she has already watched.
  String? watched;
  bool busy = false, waking = false;
  int _generation = 0;
  Timer? timer;
  bool closed = false;
  final nav = GlobalKey<NavigatorState>();
  Json get data => current!;
  Appointment get appointment => Appointment(data['order']);

  /// A visit exists only after a facility has recorded one.
  bool get scheduled => current?['order'] != null;

  /// Who writes the first visit, and what they need from her before that.
  String get booking => current?['consent'] == true
      ? 'Dokter di puskesmas yang mencatatnya.'
      : 'Puskesmas bisa mencatatnya setelah kamu beri izin berbagi.';

  /// Her own first data instead of the sample case, and whether it is still open.
  bool get own => current?['own'] == true;
  bool get starting => current?['start'] == true;
  List<Json> get subjects =>
      (current?['subjects'] as List? ?? []).cast<Json>().toList();
  List<Json> get children => [
    for (final p in subjects)
      if (p['kind'] == 'child') p,
  ];
  bool get pregnant => episode('P-02') != null;
  bool get onChild => isChild(subject);
  bool isChild(String id) => episode(id)?['kind'] == 'child' || id == 'C-01';

  /// What opens first: a pregnancy, else the youngest child.
  String get first {
    if (pregnant || children.isEmpty) return 'P-02';
    String born(Json c) => c['born'] ?? '';
    return children.reduce(
      (a, b) => born(b).compareTo(born(a)) > 0 ? b : a,
    )['id'];
  }

  /// Forms name a part of the family. These are the people who play it here.
  List<String> playing(Iterable<String> parts) => !own
      ? parts.toList()
      : [
          for (final part in parts)
            for (final p in subjects)
              if (part ==
                  switch (p['kind']) {
                    'mother' => 'M-01',
                    'child' => 'C-01',
                    _ => p['state'] == 'open' ? 'P-02' : 'P-01',
                  })
                p['id'] as String,
        ];
  String name(String id) => switch (id) {
    'M-01' => own ? 'Ibu' : 'Sari · Ibu',
    'P-02' => own ? 'Kehamilan ini' : 'Kehamilan kedua',
    'P-01' => 'Kehamilan pertama',
    _ => episode(id)?['name'] ?? 'Anak',
  };
  Iterable<Record> get records {
    final all = (data['records'] as List).cast<Json>();
    final old = all.map((r) => r['supersedes']).whereType<String>().toSet();
    return all
        .where(
          (r) =>
              !old.contains(r['id']) &&
              data['controls']?[r['id']]?['archived'] != true,
        )
        .map(Record.new);
  }

  Json? episode(String id) => subjects.where((r) => r['id'] == id).firstOrNull;
  DateTime? get asOf => utcDay(data['asOf']);
  static DateTime? utcDay(String? value) =>
      value == null ? null : DateTime.tryParse('${value}T00:00:00Z');

  /// Days of pregnancy today, or null while she does not know.
  int? get age {
    final p = episode('P-02');
    final at = utcDay(p?['datedAt']);
    if (at == null || asOf == null) {
      return data['week'] == null ? null : data['week'] * 7 + data['days'];
    }
    return (p!['datedDays'] as int) + asOf!.difference(at).inDays;
  }

  int? monthsAt(String id, DateTime? at) {
    return monthsFrom(utcDay(episode(id)?['born']), at);
  }

  static int? monthsFrom(DateTime? birth, DateTime? at) {
    if (birth == null || at == null || at.isBefore(birth)) return null;
    final delta = 12 * (at.year - birth.year) + at.month - birth.month;
    final last = DateTime.utc(at.year, at.month + 1, 0).day;
    return delta - (at.day < birth.day.clamp(1, last) ? 1 : 0);
  }

  Future<Json> snapshot(String path, Json body, int rev) async {
    final stamp = _generation;
    try {
      final result = await post(path, {
        'rev': rev,
        ...body,
      }, limit: const Duration(seconds: 40));
      if (stamp != _generation || current?['rev'] != rev) throw 409;
      return result;
    } catch (e) {
      if (stamp == _generation) {
        if (e == 409) {
          await refresh();
        } else if (e != 422 && e != 503) {
          clear(accessError(e));
        }
      }
      rethrow;
    }
  }

  void notify() {
    if (!closed) notifyListeners();
  }

  /// What Kirana should bring up now, or null when nothing waits.
  Signal? get signal {
    final d = current;
    if (d == null || d['actor'] != 'sari' || d['consent'] != true) return null;
    if (!scheduled) return null;
    if ((d['verifications'] as List?)?.isNotEmpty == true) return null;
    if (d['attendance'] != null) return Signal.proof;
    if (d['pending'] != null) return Signal.approval;
    if (d['obstacle']?['pending'] == true) return Signal.obstacle;
    // The demo clock decides whether the visit is still ahead.
    final day = asOf, visit = appointment.local;
    final ahead =
        day == null ||
        !DateTime.utc(visit.year, visit.month, visit.day).isBefore(day);
    return (d['receipts'] as List).isEmpty && ahead ? Signal.plan : null;
  }

  /// Cancelled by her. Kirana waits for a press or for something new.
  bool held = false;

  /// "Nanti saja": the proposal stays ready, but is not brought up again.
  final _later = <bool>{};
  bool get _again => current?['obstacle'] != null;
  bool get later => signal == Signal.approval && _later.contains(_again);
  void snooze() {
    _later.add(_again);
    notify();
  }

  /// Prepares a proposal unasked. Nothing in it runs before she approves it.
  Future<void> tend({String? scenario}) async {
    final d = current;
    if (d == null || busy || held) return;
    final now = signal;
    if (now != Signal.plan && now != Signal.obstacle) return;
    final ok = await _send(
      'draft',
      now == Signal.obstacle
          ? null
          : {
              'scenario': d['family'] == true && scenario != 'alone'
                  ? 'together'
                  : 'alone',
            },
    );
    // Another device may have been first. Its proposal is shown instead.
    if (!ok && current != null && signal == Signal.approval) {
      error = null;
      notify();
    }
  }

  /// Replaces a proposal that is still waiting, for a new choice or after 15 minutes.
  Future<void> redraft({String? scenario}) async {
    if (busy || current?['pending'] == null) return;
    final same = scenario ?? _scenario;
    if (!await _send('discard')) return;
    held = false;
    await tend(scenario: same);
  }

  String? get _scenario => current?['pending']?['plan']?['scenario'];
  int? _refusal;

  /// The service refuses an approval after this moment.
  bool get expired {
    final until = current?['pending']?['plan']?['expires'];
    return until is int && until <= DateTime.now().millisecondsSinceEpoch;
  }

  Future<List<Json>>? _catalog;

  /// Kept once it has arrived, so the index also opens without a connection.
  Future<List<Json>> catalog() => _catalog ??= _fetchCatalog();
  Future<List<Json>> _fetchCatalog() async {
    try {
      final response = await _http
          .get(Uri.parse('$base/catalog'))
          .timeout(const Duration(seconds: 8));
      if (response.statusCode != 200) throw response.statusCode;
      return (jsonDecode(utf8.decode(response.bodyBytes)) as List).cast<Json>();
    } catch (_) {
      _catalog = null;
      rethrow;
    }
  }

  /// Waits for a sleeping demo server. A free host can need about a minute to start.
  Future<bool> wake({Duration limit = const Duration(seconds: 90)}) async {
    final watch = Stopwatch()..start();
    while (!closed && watch.elapsed < limit) {
      try {
        final r = await _http
            .get(Uri.parse('$base/health'))
            .timeout(const Duration(seconds: 12));
        if (r.statusCode == 200) return true;
      } catch (_) {
        // Not reachable yet.
      }
      if (!waking) {
        waking = true;
        notify();
      }
      await Future<void>.delayed(const Duration(seconds: 2));
    }
    return false;
  }

  Future<Json> post(
    String path,
    Json body, {
    Duration limit = const Duration(seconds: 16),
  }) async {
    final res = await _http
        .post(
          Uri.parse('$base/$path'),
          headers: {
            'content-type': 'application/json',
            if (_token != null) 'authorization': 'Bearer $_token',
          },
          body: jsonEncode(body),
        )
        .timeout(limit);
    if (res.statusCode != 200) throw res.statusCode;
    return jsonDecode(utf8.decode(res.bodyBytes)) as Json;
  }

  /// Opens a visitor's own example file again. Only in memory: closing the app forgets it.
  final _files = <String, String>{};

  /// The judges' link carries this after the hash, which a browser never sends along.
  final _judge = kIsWeb
      ? RegExp(r'^/?juri=([A-Za-z0-9]{16,64})$')
            .firstMatch(Uri.base.fragment)
            ?.group(1)
      : null;

  /// The examples that need no password: a mother without data, a private copy
  /// of Sari's case, and Dimas in that same copy.
  static const examples = {'baru', 'contoh', 'dimas'};
  Future<void> visit(String example) => login(example, '', sample: true);

  /// Whether this visitor came in without a password.
  bool visiting = false;

  /// Leaves this example and opens another one.
  Future<void> swap(String example) {
    logout();
    return visit(example);
  }

  /// Names this file at the clinic. Every visitor without a password has one.
  String? get code {
    final c = current?['code'];
    return c is String && c.length == 8
        ? '${c.substring(0, 4)}-${c.substring(4)}'
        : null;
  }

  Future<void> login(
    String actor,
    String password, {
    bool sample = false,
  }) async {
    if (busy) return;
    final stamp = ++_generation;
    // Dimas looks into the copy that Sari already opened.
    final file = actor == 'dimas' ? 'contoh' : actor;
    busy = true;
    error = null;
    notify();
    try {
      final awake = await wake();
      waking = false;
      if (!awake) throw 503;
      final r = await post(
        'login',
        sample && examples.contains(actor)
            ? {
                'actor': file,
                'key': ?_files[file],
                if (file == 'contoh') 'judge': ?_judge,
                if (actor == 'dimas') 'as': actor,
              }
            : {'actor': actor, 'password': password},
      );
      if (stamp != _generation) return;
      if (r['key'] case final String key) _files[file] = key;
      visiting = sample;
      _token = r['token'];
      current = r['data'];
      timer = Timer.periodic(const Duration(seconds: 4), (_) => refresh());
    } catch (e) {
      error = e == 401
          ? 'Akun atau kata sandi belum sesuai.'
          : e == 429
          ? 'Terlalu banyak percobaan. Coba lagi nanti.'
          : e == 503
          ? 'Layanan demo belum siap. Coba lagi sebentar.'
          : accessError(e);
    } finally {
      busy = waking = false;
      notify();
    }
    if (stamp == _generation && current != null) {
      expired ? await redraft() : await tend();
    }
  }

  void clear([String? message]) {
    _generation++;
    timer?.cancel();
    _token = null;
    operation = null;
    held = false;
    _later.clear();
    subject = 'P-02';
    current = null;
    error = message;
    busy = false;
    if (!closed) nav.currentState?.popUntil((r) => r.isFirst);
    notify();
  }

  void logout() {
    draft = null;
    unawaited(post('logout', {}).then<void>((_) {}).catchError((Object _) {}));
    clear();
  }

  bool _syncing = false;
  Future<void> refresh() async {
    if (busy || _syncing || _token == null) return;
    final stamp = _generation;
    _syncing = true;
    try {
      final ask = {'rev': data['rev']};
      const limit = Duration(seconds: 6);
      Json r;
      try {
        r = await post('state', ask, limit: limit);
      } catch (e) {
        // One retry for a dropped connection. Every refusal still clears the screen.
        if (e is int || _generation != stamp) rethrow;
        r = await post('state', ask, limit: limit);
      }
      if (_generation == stamp && !busy && r['rev'] > data['rev']) {
        current = r;
        notify();
      }
    } catch (e) {
      if (stamp == _generation && !busy) {
        clear(accessError(e));
      }
    } finally {
      _syncing = false;
    }
  }

  /// These void a waiting proposal on the service without being about the plan.
  static const _side = {
    'record',
    'correct',
    'archive',
    'visibility',
    'household',
  };
  Future<bool> change(String action, [dynamic payload, int? expected]) async {
    final waiting = current?['pending'] != null, scenario = _scenario;
    final ok = await _send(action, payload, expected);
    if (!ok) {
      // An unchanged proposal that the service refuses is older than 15
      // minutes, whatever the clock of this phone says.
      if (action == 'approve' &&
          _refusal == 409 &&
          current?['rev'] == expected &&
          current?['pending']?['digest'] == payload['digest']) {
        await redraft();
        if (signal == Signal.approval) {
          error = 'Usulan lama kedaluwarsa. Periksa yang baru.';
          notify();
        }
      }
      return false;
    }
    if (action == 'discard') held = true;
    if (action == 'draft' || action == 'approve') held = false;
    if (action == 'obstacle' || action == 'reset') {
      held = false;
      if (action != 'obstacle') {
        _later.clear();
        subject = first;
      }
      await tend();
    } else if (waiting && _side.contains(action)) {
      await tend(scenario: scenario);
    }
    return true;
  }

  Future<bool> _send(String action, [dynamic payload, int? expected]) async {
    if (busy || current == null) return false;
    final stamp = _generation;
    operation = action;
    busy = true;
    error = null;
    _refusal = null;
    notify();
    try {
      final r = await post('change', {
        'action': action,
        'data': payload,
        'rev': expected ?? data['rev'],
      }, limit: const Duration(seconds: 40));
      if (stamp != _generation) return false;
      current = r;
      return true;
    } catch (e) {
      if (stamp != _generation) return false;
      if (e == 409 || e == 422 || e == 429) {
        _refusal = e as int;
        error = e == 429
            ? 'Terlalu banyak permintaan. Tunggu satu menit.'
            : e == 409
            ? 'Data berubah. Periksa kembali.'
            : 'Isian belum sesuai.';
        try {
          final r = await post('state', {});
          if (stamp == _generation) current = r;
        } catch (_) {
          if (stamp == _generation) clear('Masuk kembali.');
        }
      } else {
        clear(accessError(e));
      }
      return false;
    } finally {
      if (stamp == _generation) {
        operation = null;
        busy = false;
        notify();
      }
    }
  }

  @override
  void dispose() {
    closed = true;
    clear();
    _http.close();
    super.dispose();
  }
}
