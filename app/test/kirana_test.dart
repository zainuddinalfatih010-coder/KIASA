import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:kiasa_slice/destinations.dart';
import 'package:kiasa_slice/main.dart';
import 'package:kiasa_slice/session.dart';

import 'consumer_test.dart' show VisualSession, fixture, plan;

/// Answers like the service for the plan actions, and keeps what was sent.
class Service extends VisualSession {
  Service({
    this.receipts = 1,
    this.family = true,
    this.consent = true,
    this.pending = false,
    this.obstacle = false,
    this.attended = false,
    this.asOf_ = '2026-12-14',
    this.waited = Duration.zero,
  }) {
    state = fixture()
      ..['asOf'] = asOf_
      ..['family'] = family
      ..['consent'] = consent
      ..['receipts'] = [
        for (var i = 0; i < receipts; i++)
          {'approved': '2026-12-14', 'plan': plan(7, false)},
      ]
      ..['obstacle'] = obstacle ? {'pending': true, 'reason': 'ride'} : null
      ..['attendance'] = attended ? {'id': 'a'} : null
      ..['pending'] = pending ? make('together', waited) : null;
  }
  final int receipts;
  final bool family, consent, pending, obstacle, attended;
  final String asOf_;
  final Duration waited;
  late Json state;
  final sent = <(String, dynamic)>[];
  bool offline = false, beaten = false, refuse = false;
  int serial = 0;

  Json make(String scenario, [Duration age = Duration.zero]) => {
    'digest': 'd${++serial}',
    'plan': plan(10, scenario == 'again')
      ..['id'] = 'p$serial'
      ..['scenario'] = scenario
      ..['expires'] = DateTime.now()
          .add(const Duration(minutes: 15) - age)
          .millisecondsSinceEpoch,
  };
  List<String> get actions => [for (final s in sent) s.$1];

  @override
  Future<bool> wake({Duration limit = Duration.zero}) async => true;
  @override
  Future<Json> post(
    String path,
    Json body, {
    Duration limit = Duration.zero,
  }) async {
    if (offline) throw const SocketException('offline');
    if (path == 'login') return {'token': 't', 'data': Json.of(state)};
    if (path == 'state') return Json.of(state);
    if (path != 'change') return {'events': []};
    final action = body['action'] as String, data = body['data'];
    sent.add((action, data));
    if (body['rev'] != state['rev']) throw 409;
    final waiting = state['pending'];
    switch (action) {
      case 'draft':
        if (beaten) {
          state['pending'] = make('alone');
          state['rev']++;
          throw 409;
        }
        if (waiting != null || state['consent'] != true) throw 409;
        if ((state['obstacle'] != null) != (data == null)) throw 422;
        state['pending'] = make(data?['scenario'] ?? 'again');
      case 'discard':
        state['pending'] = null;
      case 'approve':
        if (refuse || data['digest'] != waiting?['digest']) {
          refuse = false;
          throw 409;
        }
        state['receipts'] = [
          ...state['receipts'],
          {'approved': 'now', 'plan': data['plan']},
        ];
        state['pending'] = null;
        state['obstacle']?['pending'] = false;
      case 'obstacle':
        state['obstacle'] = {'pending': true, 'reason': data};
        state['pending'] = null;
      case 'consent':
        state['consent'] = !state['consent'];
        state['pending'] = null;
      default:
        state['pending'] = null;
    }
    state['rev']++;
    return Json.of(state);
  }
}

Future<Service> open(Service s) async {
  await s.login('sari', '');
  s.timer?.cancel();
  addTearDown(s.dispose);
  return s;
}

void main() {
  group('Kirana starts by itself', () {
    test('a visit without a plan', () async {
      final s = await open(Service(receipts: 0));
      expect(s.sent.map((e) => (e.$1, e.$2['scenario'])), [
        ('draft', 'together'),
      ]);
      expect(s.signal, Signal.approval);
      expect(s.data['receipts'], isEmpty);
      // Asking again while one waits does nothing.
      await s.tend();
      expect(s.sent.length, 1);
    });
    test('alone when Dimas has no permission', () async {
      final s = await open(Service(receipts: 0, family: false));
      expect(s.sent.single.$2, {'scenario': 'alone'});
    });
    test('an obstacle left open', () async {
      final s = await open(Service(obstacle: true));
      expect(s.sent.single, ('draft', null));
    });
    test('an old proposal is prepared again, with her choice', () async {
      final s = Service(
        receipts: 0,
        pending: true,
        waited: const Duration(minutes: 16),
      );
      s.state['pending']['plan']['scenario'] = 'alone';
      await open(s);
      expect(s.actions, ['discard', 'draft']);
      expect(s.sent.last.$2, {'scenario': 'alone'});
      expect(s.expired, false);
    });
    for (final (name, s) in [
      ('a fresh proposal waits', Service(receipts: 0, pending: true)),
      ('the plan is active', Service()),
      ('sharing is off', Service(receipts: 0, consent: false)),
      ('attendance is reported', Service(attended: true)),
      ('the visit is past', Service(receipts: 0, asOf_: '2026-12-18')),
    ]) {
      test('nothing is sent when $name', () async {
        await open(s);
        expect(s.sent, isEmpty);
      });
    }
    test('Dimas never triggers it', () async {
      final s = Service(receipts: 0)..state['actor'] = 'dimas';
      await open(s);
      expect(s.sent, isEmpty);
    });
    test('another device was first', () async {
      final s = await open(Service(receipts: 0)..beaten = true);
      expect(s.actions, ['draft']);
      expect(s.signal, Signal.approval);
      expect(s.error, null);
    });
  });

  group('After her own changes', () {
    test('an obstacle is replanned unasked, approval stays hers', () async {
      final s = await open(Service());
      expect(await s.change('obstacle', 'ride', s.data['rev']), true);
      expect(s.actions, ['obstacle', 'draft']);
      expect(s.sent.last.$2, null);
      expect(s.signal, Signal.approval);
      expect(s.data['obstacle']['pending'], true);
      expect((s.data['receipts'] as List).length, 1);
      expect(s.actions, isNot(contains('approve')));
    });
    test('a record does not lose the waiting proposal', () async {
      final s = await open(Service(receipts: 0));
      await s.redraft(scenario: 'alone');
      await s.change('record', {}, s.data['rev']);
      expect(s.actions, ['draft', 'discard', 'draft', 'record', 'draft']);
      expect(s.sent.last.$2, {'scenario': 'alone'});
    });
    test('cancelling is respected until something new', () async {
      final s = await open(Service(receipts: 0));
      await s.change('discard', null, s.data['rev']);
      await s.tend();
      await s.change('record', {}, s.data['rev']);
      expect(s.actions, ['draft', 'discard', 'record']);
      expect(s.signal, Signal.plan);
      await s.change('draft', {'scenario': 'alone'}, s.data['rev']);
      expect(s.signal, Signal.approval);
    });
    test('turning consent off prepares nothing', () async {
      final s = await open(Service(receipts: 0));
      await s.change('consent', false, s.data['rev']);
      await s.tend();
      expect(s.actions, ['draft', 'consent']);
      expect(s.signal, null);
    });
    test('Nanti saja holds until a new proposal kind', () async {
      final s = await open(Service(receipts: 0));
      s.snooze();
      expect(s.later, true);
      await s.redraft(scenario: 'alone');
      expect(s.later, true);
      await s.change('approve', s.data['pending'], s.data['rev']);
      await s.change('obstacle', 'time', s.data['rev']);
      expect(s.signal, Signal.approval);
      expect(s.later, false);
    });
    test('a refused old approval brings a new proposal, never a yes', () async {
      final s = await open(Service(receipts: 0)..refuse = true);
      final old = s.data['pending'];
      expect(await s.change('approve', old, s.data['rev']), false);
      expect(s.actions, ['draft', 'approve', 'discard', 'draft']);
      expect(s.data['receipts'], isEmpty);
      expect(s.data['pending']['digest'], isNot(old['digest']));
      expect(s.error, contains('kedaluwarsa'));
    });
  });

  group('The question field', () {
    Future<Service> show(WidgetTester t, Service s) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(390, 844);
      t.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(() {
        t.view.reset();
        t.platformDispatcher.clearAccessibilityFeaturesTestValue();
      });
      s.current = Json.of(s.state);
      await t.pumpWidget(KiasaSlice(session: s));
      await t.pumpAndSettle();
      await t.tap(find.bySemanticsLabel('Kirana'));
      await t.pumpAndSettle();
      return s;
    }

    Future<void> type(WidgetTester t, String text) async {
      // A low screen keeps the field behind a round button.
      if (find.byType(TextField).evaluate().isEmpty) {
        await t.tap(find.bySemanticsLabel('Tanya atau minta sesuatu'));
        await t.pumpAndSettle();
      }
      await t.enterText(find.byType(TextField), text);
      await t.pump();
      await t.tap(find.bySemanticsLabel('Kirim'));
      // The catalog is read from a real file.
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 60)),
      );
      await t.pumpAndSettle();
    }

    testWidgets('answers from her records and the book', (t) async {
      final s = await show(t, Service());
      await type(t, 'Berapa tekanan darah terakhirku?');
      expect(find.textContaining('118/76'), findsOneWidget);
      expect(find.textContaining('30 Nov'), findsOneWidget);
      expect(find.text('Aturan tetap · tanpa AI'), findsOneWidget);
      for (final word in ['normal', 'tinggi', 'rendah', 'aman', 'baik']) {
        expect(find.textContaining(word), findsNothing, reason: word);
      }
      await type(t, 'Kapan kontrol berikutnya?');
      expect(find.text('Kamis, 17 Des · 09.00 WIB · Melati'), findsOneWidget);
      await type(t, 'Apa yang kualami di trimester II?');
      expect(find.textContaining('Hlm. 16'), findsWidgets);
      await type(t, 'harga emas');
      expect(find.text('Belum ketemu di Buku KIA.'), findsOneWidget);
      expect(s.sent, isEmpty);
      await t.tap(find.bySemanticsLabel('Tutup jawaban'));
      await t.pumpAndSettle();
      expect(find.text('Rencana aktif'), findsOneWidget);
    });

    testWidgets('saves a reading only after a press', (t) async {
      final s = await show(t, Service());
      await type(t, 'Catat tensi');
      expect(find.text('Berapa angka di alatmu?'), findsOneWidget);
      await type(t, '121 77');
      expect(find.text('Simpan laporan ini?'), findsOneWidget);
      expect(s.sent, isEmpty);
      await t.tap(find.text('Simpan laporan'));
      await t.pumpAndSettle();
      expect(s.sent.single.$1, 'record');
      expect(s.sent.single.$2, {
        'subject': 'P-02',
        'component': 'self-pressure',
        'payload': {'systolic': 121, 'diastolic': 77, 'unit': 'mmHg'},
      });
      expect(find.text('Laporan tersimpan'), findsOneWidget);
      expect(find.text('Simpan laporan'), findsNothing);
    });

    testWidgets('danger works offline and never rings', (t) async {
      final s = await show(t, Service()..offline = true);
      await type(t, 'Aku pusing dan pandangan kabur');
      final button = find.bySemanticsLabel('Telepon ambulans 119');
      expect(button, findsOneWidget);
      expect(find.text('“Pusing/sakit kepala berat”'), findsOneWidget);
      expect(
        t.getTopLeft(button).dy,
        lessThan(t.getTopLeft(find.text('“Pusing/sakit kepala berat”')).dy),
      );
      expect(find.textContaining('KIA, hlm. 17'), findsOneWidget);
      expect(find.text(unchecked), findsOneWidget);
      await t.tap(button);
      await t.pumpAndSettle();
      expect(find.text('Simulasi layar telepon HP'), findsOneWidget);
      expect(
        find.text('Simulasi demo. Tidak ada yang ditelepon.'),
        findsOneWidget,
      );
      expect(s.sent, isEmpty);
    });

    testWidgets('an unknown complaint is sent on, not calmed', (t) async {
      await show(t, Service());
      await type(t, 'gigiku ngilu dan sakit');
      expect(find.textContaining('Itu bukan berarti aman.'), findsOneWidget);
      expect(find.bySemanticsLabel('Telepon ambulans 119'), findsOneWidget);
    });

    testWidgets('119 stays on every profile', (t) async {
      for (final id in ['P-02', 'C-01', 'P-01']) {
        final s = Service();
        s.current = Json.of(s.state);
        s.subject = id;
        await t.pumpWidget(
          MaterialApp(
            home: Scaffold(body: Kirana(s, () {}, key: ValueKey(id))),
          ),
        );
        await t.pumpAndSettle();
        expect(find.bySemanticsLabel('Bantuan darurat 119'), findsOneWidget);
        await type(t, 'kejang');
        final first = t.widgetList<Text>(find.textContaining('hlm.')).first;
        expect(first.data, contains(id == 'C-01' ? 'hlm. 51' : 'hlm. 23'));
      }
    });
  });

  test('The app cannot open the phone dialer', () {
    final code = [
      for (final dir in ['lib', 'android/app/src'])
        for (final f in Directory(dir).listSync(recursive: true))
          if (f is File && RegExp(r'\.(dart|kt|java|xml)$').hasMatch(f.path))
            f.readAsStringSync(),
    ].join();
    for (final way in ['ACTION_DIAL', 'ACTION_CALL', 'CALL_PHONE', 'tel:']) {
      expect(code, isNot(contains(way)));
    }
  });
}
