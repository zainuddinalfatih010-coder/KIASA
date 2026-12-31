import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'style_test.dart' show loadFonts;

import 'package:kiasa_slice/main.dart';
import 'package:kiasa_slice/destinations.dart' show Kirana, origin;
import 'package:kiasa_slice/session.dart';

import 'consumer_test.dart' show VisualSession, fixture, boundary;

import 'package:kiasa_slice/timeline.dart';
import 'package:kiasa_slice/warm.dart';

class JourneySession extends VisualSession {
  @override
  Future<bool> wake({Duration limit = Duration.zero}) async => true;
  @override
  Future<Json> post(
    String path,
    Json body, {
    Duration limit = Duration.zero,
  }) async {
    if (path == 'login') return {'token': 'test-session', 'data': fixture()};
    if (path == 'state') throw const SocketException('offline');
    if (path == 'privacy') {
      return {
        'access': [
          {
            'at': '2026-12-17T02:00:00Z',
            'actor': 'ratih',
            'route': 'state',
            'rev': 10,
            'areas': [],
          },
        ],
      };
    }
    return {
      'events': [
        // One reviewed answer, named as the service names it.
        {
          'id': 'cell',
          'date': '2026-12-25',
          'self': false,
          'title': 'Telaah satu jawaban · Neonatus A • hari 1–9, napas, aktivitas, kulit, hisap, kejang, suhu dan paraf',
          'proof': 'mira',
          'at': '2026-12-25T13:24:00Z',
          'basis': 'Telaah',
          'by': 'ratih',
          'site': 'Melati',
          'lines': [
            {
              'label': 'K24-042-01',
              'value': 'Telaah satu jawaban · Neonatus A • hari 1–9, napas, aktivitas, kulit, hisap, kejang, suhu dan paraf',
            },
            {'label': 'Hari', 'value': '1'},
            {'label': 'Pernapasan', 'value': 'Belum tahu'},
          ],
        },
        for (final title in [
          'Pengukuran berat badan',
          'Asuhan awal',
          'Saat lahir',
        ])
          {
            'id': title,
            'date': title.startsWith('Pengukuran')
                ? '2022-12-01'
                : '2020-12-01',
            'self': false,
            'title': title,
            'proof': title != 'Asuhan awal' ? 'mira' : null,
            'at': '2026-12-17T02:00:00Z',
            'basis': 'Layanan',
            'by': 'ratih',
            'site': 'Melati',
            'lines': [
              if (title == 'Saat lahir') ...[
                {'label': 'Berat badan', 'value': '3.1 kg'},
                {'label': 'Panjang badan', 'value': '49 cm'},
              ] else if (title.startsWith('Pengukuran'))
                {'label': 'Berat badan', 'value': '11.4 kg'}
              else
                {'label': 'Layanan', 'value': 'IMD'},
            ],
          },
      ],
    };
  }
}

void main() {
  test(
    'Connection loss clears the profile until fresh authentication',
    () async {
      final s = JourneySession();
      addTearDown(s.dispose);
      await s.login('sari', '');
      s.selectSubject('C-01');
      await s.refresh();
      expect(s.current, isNull);
      expect(s.subject, 'P-02');
      await s.login('sari', '');
      expect(s.current, isNotNull);
      expect(s.error, isNull);
    },
  );

  setUpAll(loadFonts);
  for (final w in [320, 390]) {
    testWidgets('Episode, journal and passport $w', (t) async {
      final s = JourneySession()..current = fixture();
      s.data['subjects'] = [
        {
          'id': 'P-01',
          'state': 'birthReported',
          'kind': 'pregnancy',
          'birth': 'B-01',
          'weeks': 39,
        },
        {
          'id': 'P-02',
          'kind': 'pregnancy',
          'state': 'open',
          'datedAt': '2026-12-12',
          'datedDays': 169,
        },
        {
          'id': 'C-01',
          'name': 'Aruna',
          'parent': 'P-01',
          'kind': 'child',
          'born': '2020-12-01',
          'birth': 'B-01',
        },
      ];
      s.data['registerAreas'] = {
        'growth': ['C-01', 'Pertumbuhan', 'Aruna'],
      };
      s.data['entries'] = [
        {
          'subject': 'C-01',
          'area': 'growth',
          'origin': 'clinical_entry',
          'proof': {'by': 'mira'},
          'actual': '2022-12-01T08:00:00+07:00',
          'site': 'Melati',
          'rows': [
            {
              'source': {
                'ageMonths': 24,
                'weight': {'unit': 'kg', 'value': 11.4},
              },
              'title': 'Pengukuran berat badan',
              'lines': [],
            },
          ],
        },
      ];
      s.data['events'] = [];
      expect(s.monthsAt('C-01', DateTime.utc(2022, 11, 30)), 23);
      expect(s.monthsAt('C-01', DateTime.utc(2022, 12, 1)), 24);
      expect(s.monthsAt('C-01', DateTime.utc(2020, 11, 30)), null);
      expect(s.age, 171);
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = Size(w.toDouble(), w == 320 ? 640 : 844);
      t.platformDispatcher.textScaleFactorTestValue = w == 320 ? 1.3 : 1;
      t.platformDispatcher.accessibilityFeaturesTestValue =
          FakeAccessibilityFeatures(disableAnimations: w == 320);
      addTearDown(() {
        s.dispose();
        t.view.reset();
        t.platformDispatcher.clearTextScaleFactorTestValue();
        t.platformDispatcher.clearAccessibilityFeaturesTestValue();
      });
      await t.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: KiasaSlice(session: s),
        ),
      );
      await t.runAsync(() async {
        for (final name in ['wordmark.webp']) {
          await precacheImage(
            AssetImage('assets/kelopak/$name'),
            t.element(find.byType(KelopakHome)),
          );
        }
      });
      await t.pumpAndSettle();
      Future<void> tap(Finder f) async {
        await t.ensureVisible(f.first);
        await t.pumpAndSettle();
        await t.tap(f.first);
        await t.pumpAndSettle();
      }

      Future<void> take(String name) async {
        expect(t.takeException(), isNull);
        if (!const bool.fromEnvironment('JOURNEY_SHOTS')) return;
        final box = t.renderObject<RenderRepaintBoundary>(find.byKey(boundary));
        await t.runAsync(() async {
          for (final e in find.byType(Image).evaluate().toList()) {
            await precacheImage((e.widget as Image).image, e);
          }
        });
        await t.pumpAndSettle();
        await t.runAsync(() async {
          final image = await box.toImage();
          final png = await image.toByteData(format: ui.ImageByteFormat.png);
          await File('../evidence/journey/after/$name-$w.png')
              .writeAsBytes(png!.buffer.asUint8List());
          image.dispose();
        });
      }

      t.widget<Timeline>(find.byType(Timeline)).onChanged(178);
      await t.pumpAndSettle();
      expect(t.widget<Timeline>(find.byType(Timeline)).actual, 171);
      expect(
        find.textContaining('7 hari lagi · kini 24 minggu 3 hari'),
        findsOneWidget,
      );
      await take('ahead');
      t.widget<Timeline>(find.byType(Timeline)).onChanged(88);
      await t.pumpAndSettle();
      expect(
        find.textContaining('83 hari lalu · kini 24 minggu 3 hari'),
        findsOneWidget,
      );
      await take('week12');
      t.widget<Timeline>(find.byType(Timeline)).onChanged(171);
      await t.pumpAndSettle();
      expect(find.textContaining('hari lalu'), findsNothing);
      await take('home');
      await tap(find.byKey(const ValueKey('tab1')));
      await take('calendar');
      await tap(find.byKey(const ValueKey('tab0')));
      await tap(find.byKey(const ValueKey('tab3')));
      await take('health');
      await tap(find.byKey(const ValueKey('tab4')));
      await take('profile');
      await t.drag(find.text('Sedang dilihat'), const Offset(0, -2000));
      await t.pumpAndSettle();
      await take('privacy');
      await tap(find.byKey(const ValueKey('tab0')));
      await tap(find.textContaining('Halo, Sari'));
      await tap(find.text('Kehamilan pertama'));
      await take('birth');
      await tap(find.textContaining('Profil Aruna'));
      await take('child');
      // The portrait shows a six year old and stands for no other age.
      Finder portrait() =>
          find.byWidgetPredicate((e) => e is Living && e.look.art == Art.aruna);
      expect(portrait(), findsOneWidget);
      expect(find.text('Ilustrasi, bukan foto'), findsOneWidget);
      // An unknown birth date shows words, never a guessed painting.
      final aruna = s.episode(s.subject)!, known = aruna['born'];
      aruna.remove('born');
      s.notify();
      await t.pumpAndSettle();
      expect(find.text('Usia belum tersedia'), findsOneWidget);
      expect(portrait(), findsNothing);
      expect(find.text('Tanpa ilustrasi'), findsOneWidget);
      await take('missing');
      aruna['born'] = known;
      s.notify();
      await t.pumpAndSettle();
      // A past day never looks like today and says when nothing was recorded.
      await tap(find.bySemanticsLabel('Pekan sebelumnya'));
      expect(find.text('Hari ini'), findsOneWidget);
      expect(find.text('Catatan 7 Des 2026'), findsOneWidget);
      expect(find.textContaining('Tidak ada catatan layanan'), findsOneWidget);
      await take('past');
      await tap(find.text('Hari ini'));
      expect(find.text('Catatan terakhir, 1 Des 2022'), findsOneWidget);
      s.data['asOf'] = '2022-06-01';
      s.notify();
      await t.pumpAndSettle();
      expect(find.text('18 bulan'), findsOneWidget);
      expect(find.text('24 bulan'), findsNothing);
      expect(portrait(), findsNothing);
      expect(
        find.byWidgetPredicate(
          (e) => e is Living && e.look.art == Art.aruna12Bulan,
        ),
        findsOneWidget,
      );
      expect(find.text('Ilustrasi, bukan foto'), findsOneWidget);
      await take('hpk');
      s.data['asOf'] = '2021-06-10';
      s.notify();
      await t.pumpAndSettle();
      await take('infant');
      s.data['asOf'] = '2026-12-14';
      s.notify();
      await t.pumpAndSettle();
      await tap(find.text('24 bulan'));
      expect(find.text('Melati · Terverifikasi'), findsOneWidget);
      await tap(find.text('Buka jurnal  ›'));
      expect(find.text('Jejak kesehatan'), findsOneWidget);
      s.nav.currentState!.pop();
      await t.pumpAndSettle();
      await tap(find.text('Lihat kesehatan Aruna'));
      await tap(find.text('Care Passport'));
      await take('journal');
      await tap(find.text('Care Passport'));
      await tap(find.text('Saat lahir'));
      await tap(find.text('Tinjau pilihan · 1'));
      await take('preview');
      expect(find.text('Asuhan awal'), findsNothing);
      expect(find.text('Simpan PDF').hitTestable(), findsOneWidget);
      expect(find.textContaining('C-01'), findsNothing);
      expect(find.text('49 cm'), findsOneWidget);
      expect(find.text('Diverifikasi · Bidan Mira'), findsOneWidget);
      s.data['rev'] = 11;
      s.notify();
      await t.pumpAndSettle();
      expect(find.text('Simpan PDF'), findsNothing);
    });
  }

  for (final family in [true, false]) {
    testWidgets('Kirana sends one fixed scenario, companion $family', (
      t,
    ) async {
      final s = ScenarioSession()..current = fixture();
      s.data
        ..['family'] = family
        ..['receipts'] = []
        ..['obstacle'] = null
        ..['pending'] = null;
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(390, 844);
      addTearDown(t.view.reset);
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ListenableBuilder(
              listenable: s,
              builder: (_, _) => Kirana(s, () {}),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      // The question field never writes a plan. Only a fixed scenario is sent.
      expect(find.byType(TextField), findsOneWidget);
      if (family) {
        await t.tap(find.text('Sendiri'));
        await t.pumpAndSettle();
      }
      await t.ensureVisible(find.text('Susun rencana'));
      await t.tap(find.text('Susun rencana'));
      await t.pumpAndSettle();
      expect(s.sent.single.$1, 'draft');
      expect(s.sent.single.$2, {'scenario': 'alone'});
      expect(t.takeException(), isNull);
    });
  }

  test('The age of a child born on a leap day', () {
    final s = JourneySession()
      ..current = {
        'subjects': [
          {'id': 'C', 'kind': 'child', 'born': '2024-02-29'},
        ],
      };
    addTearDown(s.dispose);
    // The last day before and the first day of 24 months.
    expect(s.monthsAt('C', DateTime.utc(2026, 2, 27)), 23);
    expect(s.monthsAt('C', DateTime.utc(2026, 3, 1)), 24);
    expect(s.monthsAt('C', DateTime.utc(2024, 2, 28)), null);
  });

  for (final w in [320, 390]) {
    testWidgets('Every Kirana state reads differently $w', (t) async {
      final s = JourneySession()..current = fixture();
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = Size(w.toDouble(), w == 320 ? 640 : 844);
      t.platformDispatcher.textScaleFactorTestValue = w == 320 ? 1.3 : 1;
      t.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(() {
        s.dispose();
        t.view.reset();
        t.platformDispatcher.clearTextScaleFactorTestValue();
        t.platformDispatcher.clearAccessibilityFeaturesTestValue();
      });
      s.data['subjects'] = [
        {'id': 'P-01', 'kind': 'pregnancy', 'birth': 'B-01', 'weeks': 39},
        {
          'id': 'P-02',
          'kind': 'pregnancy',
          'datedAt': '2026-12-12',
          'datedDays': 169,
        },
        {
          'id': 'C-01',
          'name': 'Aruna',
          'parent': 'P-01',
          'kind': 'child',
          'born': '2020-12-01',
          'birth': 'B-01',
        },
      ];
      await t.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: KiasaSlice(session: s),
        ),
      );
      await t.pumpAndSettle();
      Future<void> take(String name) async {
        s.notify();
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
        if (!const bool.fromEnvironment('JOURNEY_SHOTS')) return;
        await t.runAsync(() async {
          for (final e in find.byType(Image).evaluate().toList()) {
            await precacheImage((e.widget as Image).image, e);
          }
        });
        await t.pumpAndSettle();
        final box = t.renderObject<RenderRepaintBoundary>(find.byKey(boundary));
        await t.runAsync(() async {
          final image = await box.toImage();
          final png = await image.toByteData(format: ui.ImageByteFormat.png);
          await File('../evidence/journey/language/$name-$w.png')
              .writeAsBytes(png!.buffer.asUint8List());
          image.dispose();
        });
      }

      Future<void> low() async {
        await t.drag(
          find.byType(SingleChildScrollView).first,
          const Offset(0, -2000),
        );
        await t.pumpAndSettle();
      }

      final d = s.data, issue = d['obstacle'], draft = d['pending'];
      final receipts = d['receipts'];
      await t.tap(find.byKey(const ValueKey('tab2')));
      d
        ..['pending'] = null
        ..['receipts'] = []
        ..['obstacle'] = null;
      await take('kirana-1-start');
      expect(find.textContaining('Belum ada yang jalan'), findsNothing);
      d['pending'] = draft;
      await take('kirana-2-proposal');
      expect(
        find.text('Belum ada yang jalan sebelum kamu setujui.'),
        findsOneWidget,
      );
      expect(find.text('Belum disetujui'), findsOneWidget);
      expect(find.byType(Tick), findsNothing);
      expect(find.text('Aturan tetap · tanpa AI'), findsOneWidget);
      draft['plan']['provider'] = 'gemini-3.5-flash-lite';
      await take('kirana-3-live');
      expect(find.textContaining('AI langsung'), findsOneWidget);
      expect(find.textContaining('tanpa AI'), findsNothing);
      draft['plan']['provider'] = 'rules';
      d
        ..['pending'] = null
        ..['receipts'] = receipts;
      await take('kirana-4-active');
      expect(find.text('Disetujui'), findsOneWidget);
      expect(find.byType(Tick), findsNWidgets(3));
      expect(find.bySemanticsLabel(RegExp('Disetujui')), findsNWidgets(3));
      expect(find.textContaining('Belum ada yang jalan'), findsNothing);
      d['obstacle'] = issue;
      await take('kirana-5-blocked');
      expect(find.byType(Tick), findsNothing);
      d
        ..['obstacle'] = null
        ..['helperReport'] = {'by': 'dimas'}
        ..['attendance'] = {'by': 'sari'};
      await take('kirana-6-reported');
      expect(find.text('Dilaporkan selesai'), findsOneWidget);
      expect(find.text('Menunggu verifikasi'), findsOneWidget);
      d['verifications'] = [
        {'id': 'x'},
      ];
      await take('kirana-7-verified');
      expect(find.text('Kunjungan terverifikasi'), findsOneWidget);
      d
        ..['verifications'] = []
        ..['attendance'] = null
        ..['consent'] = false;
      await take('kirana-8-closed');
      expect(find.byType(Tick), findsNothing);
      d['consent'] = true;
      await t.tap(find.byKey(const ValueKey('tab3')));
      await take('health');
      await low();
      await take('health-end');
      await t.tap(find.byKey(const ValueKey('tab4')));
      await take('profile');
      await low();
      await take('profile-end');
      s.selectSubject('C-01');
      await t.tap(find.byKey(const ValueKey('tab3')));
      await take('health-child');
      s.selectSubject('P-02');
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('tab2')));
      d
        ..['pending'] = draft
        ..['obstacle'] = issue;
      await take('kirana-9-replan');
      await t.ensureVisible(find.text('Tinjau perubahan'));
      await t.pumpAndSettle();
      await t.tap(find.text('Tinjau perubahan'));
      await take('review');
    });
  }

  test('No page shows internal names or version numbers', () {
    final jargon = RegExp(
      r"[ ·(]v\$|sintetis|terversi|proyeksi|ORD-|ANC17|SHA-|\bserver\b",
      caseSensitive: false,
    );
    for (final f in Directory('lib').listSync().whereType<File>()) {
      for (final (i, l) in f.readAsLinesSync().indexed) {
        if (l.trimLeft().startsWith('//')) continue;
        for (final m in RegExp(r"'([^']*)'").allMatches(l)) {
          expect(
            jargon.hasMatch(m[1]!),
            isFalse,
            reason: '${f.path}:${i + 1} ${m[1]}',
          );
        }
      }
    }
  });

  test('Draft source is never presented as live when rules wrote it', () {
    expect(origin({'provider': 'rules'}), 'Aturan tetap · tanpa AI');
    expect(
      origin({'provider': 'gemini-3.5-flash-lite'}),
      'AI langsung · Gemini 3.5 Flash-Lite',
    );
    expect(
      origin({'provider': 'gemma-4-26b-a4b-it'}),
      'AI langsung · Gemma 4 26B',
    );
  });
}

class ScenarioSession extends VisualSession {
  final sent = <(String, dynamic)>[];
  @override
  Future<bool> change(String action, [dynamic payload, int? expected]) async {
    sent.add((action, payload));
    return true;
  }
}
