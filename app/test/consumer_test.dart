import 'dart:io';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'style_test.dart' show loadFonts;

import 'package:kiasa_slice/main.dart';
import 'package:kiasa_slice/session.dart';
import 'package:kiasa_slice/destinations.dart';
import 'package:kiasa_slice/kelopak.dart';

import 'book_index.dart';

const capture = bool.fromEnvironment('PRODUCT_SHOTS');
const movie = bool.fromEnvironment('PRODUCT_MOTION');

class VisualSession extends Session {
  @override
  Future<List<Json>> catalog() async =>
      jsonDecode(bookIndex.readAsStringSync()).cast<Json>();
}

Json plan(int version, bool change) => {
  'id': 'plan$version',
  'version': version,
  'provider': 'rules',
  'familyVersion': 2,
  'reason': change ? 'ride' : null,
  'tasks': [
    {
      'owner': 'sari',
      'action': change ? 'confirm_and_ask_transport' : 'confirm_time',
    },
    {'owner': 'dimas', 'action': change ? 'check_alternative' : 'check_ride'},
  ],
  'schedule': {
    'at': change ? '2026-12-16T08:00:00+07:00' : '2026-12-16T20:00:00+07:00',
  },
};
Json fixture() {
  final bp = [
    [110, 70],
    [114, 72],
    [108, 68],
    [116, 76],
    [112, 72],
    [118, 76],
  ];
  return {
    'actor': 'sari',
    'name': 'Sari Lestari',
    'age': 29,
    'week': 24,
    'asOf': '2026-12-14',
    'days': 3,
    'rev': 10,
    'consent': true,
    'family': true,
    'familyVersion': 2,
    'subjects': [
      {'id': 'P-01', 'weeks': 39},
      {'id': 'C-01', 'name': 'Aruna'},
    ],
    'order': {
      'subject': 'P-02',
      'site': 'Melati',
      'text': 'Konfirmasi waktu kunjungan dan catat kendala perjalanan.',
      'version': 2,
      'visit': '2026-12-17T09:00:00+07:00',
    },
    'receipts': [
      {'approved': '2026-12-14', 'plan': plan(7, false)},
    ],
    'obstacle': {'pending': true, 'reason': 'ride'},
    'pending': {'digest': 'fixture', 'plan': plan(10, true)},
    'verifications': [],
    'records': [
      {
        'subject': 'P-02',
        'id': 'bp',
        'component': 'self-pressure',
        'by': 'sari',
        'origin': 'self_report',
        'payload': {'systolic': 112, 'diastolic': 72, 'unit': 'mmHg'},
      },
    ],
    'history': [
      for (int i = 0; i < 6; i++)
        {
          'date': ['10 Agu', '7 Sep', '5 Okt', '2 Nov', '16 Nov', '30 Nov'][i],
          'pressure': {'systolic': bp[i][0], 'diastolic': bp[i][1]},
          'kg': [52.4, 53.6, 55, 56.4, 57.3, 58.1][i],
          'by': 'ratih',
        },
    ],
  };
}

const boundary = ValueKey('screen');
int seq = 0;
Future<void> shot(WidgetTester t, String name, {bool frame = false}) async {
  if (frame ? !movie : !capture) return;
  final box = t.renderObject<RenderRepaintBoundary>(find.byKey(boundary));
  await t.runAsync(() async {
    final image = await box.toImage(pixelRatio: frame ? 1 : 2);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    await File(
      frame
          ? '../.local/review/product-frames/${seq++}.png'
          : '../evidence/kelopak-flutter/$name.png',
    ).writeAsBytes(png!.buffer.asUint8List());
    image.dispose();
  });
}

Future<void> frames(WidgetTester t, int count) async {
  if (movie) {
    for (int i = 0; i < count; i++) {
      await t.pump(const Duration(microseconds: 33333));
      await shot(t, '', frame: true);
    }
  }
  await t.pumpAndSettle();
}

void main() {
  testWidgets('verified visit choices follow the reported window', (t) async {
    final s = VisualSession()..current = fixture();
    final g = (await s.catalog()).firstWhere((g) => g['id'] == 'K24-040-02');
    s.data['eventChoices'] = [
      for (final id in ['1', '2'])
        {
          'id': id,
          'subject': 'C-01',
          'component': g['id'],
          'axis': id,
          'label': 'Kunjungan uji $id',
        },
    ];
    await t.pumpWidget(MaterialApp(home: Sheet(s, g)));
    await t.pumpAndSettle();
    Future<void> pick(String label) async {
      final finder = find.text(label).last;
      await t.ensureVisible(finder);
      await t.pumpAndSettle();
      await t.tap(finder);
      await t.pumpAndSettle();
    }

    await pick('Kolom kunjungan pada buku');
    await pick('0–6 jam');
    expect(find.text('Tautkan kunjungan terverifikasi'), findsNothing);
    await pick('Layanan dilaporkan');
    await pick('Ya');
    await pick('Tautkan kunjungan terverifikasi');
    expect(find.text('Kunjungan uji 2'), findsNothing);
    await pick('Kunjungan uji 1');
    await pick('Kolom kunjungan pada buku');
    await pick('6–48 jam');
    expect(find.text('Kunjungan uji 1'), findsNothing);
    await pick('Tautkan kunjungan terverifikasi');
    expect(find.text('Kunjungan uji 2'), findsOneWidget);
  });
  setUpAll(loadFonts);
  for (final (w, h, scale) in [
    (390, 844, 1.0),
    (320, 640, 1.3),
    (360, 780, 1.0),
    (412, 915, 1.3),
  ]) {
    testWidgets('consumer $w × $scale', (t) async {
      final main = w == 390;
      final session = VisualSession();
      final old = debugDisableShadows;
      debugDisableShadows = false;
      t.view.devicePixelRatio = 2;
      t.view.physicalSize = Size(w * 2, h * 2);
      t.view.padding = FakeViewPadding(
        top: main ? 0 : 44,
        bottom: main ? 0 : 58,
      );
      t.platformDispatcher.textScaleFactorTestValue = scale;
      t.platformDispatcher.accessibilityFeaturesTestValue =
          FakeAccessibilityFeatures(disableAnimations: w == 320);
      addTearDown(() {
        session.dispose();
        debugDisableShadows = old;
        t.view.reset();
        t.platformDispatcher.clearTextScaleFactorTestValue();
        t.platformDispatcher.clearAccessibilityFeaturesTestValue();
      });
      await t.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: KiasaSlice(session: session),
        ),
      );
      final context = t.element(find.byType(SignIn));
      await t.runAsync(() async {
        for (final name in ['wordmark.webp']) {
          await precacheImage(AssetImage('assets/kelopak/$name'), context);
        }
      });
      Future<void> take(String n) async {
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
        if (main ||
            w == 320 &&
                [
                  'approval',
                  'health',
                  'kirana',
                  'book',
                  'daily-form',
                  'growth',
                ].contains(n)) {
          await shot(t, main ? n : 'narrow-$n');
        }
      }

      Future<void> tap(Finder f, {bool ensure = false, int ticks = 0}) async {
        if (ensure) {
          await t.ensureVisible(f);
          await t.pumpAndSettle();
        }
        await t.tap(f);
        await frames(t, main ? ticks : 0);
      }

      Finder tab(int n) => find.byKey(ValueKey('tab$n'));
      await take('login');
      session.current = fixture();
      session.notify();
      await t.pumpAndSettle();
      if (main && movie) {
        await frames(t, 12);
        await tap(tab(1), ticks: 24);
        await tap(tab(0), ticks: 22);
        session.current!["pending"] = null;
        session.notify();
      }
      await tap(tab(2), ticks: 20);
      if (main) {
        final data = session.data;
        final proposal = movie ? fixture()['pending'] : data['pending'],
            original = data['receipts'],
            issue = data['obstacle'];
        if (!movie) {
          data['pending'] = null;
          data['receipts'] = [];
          data['obstacle'] = null;
          session.notify();
          await take('start');
          data['pending'] = {'plan': plan(7, false), 'digest': 'draft'};
          session.notify();
          await take('draft');
          await tap(find.text('Tinjau & setujui'));
          await take('first-review');
          session.nav.currentState!.pop();
          await t.pumpAndSettle();
          data['pending'] = null;
          data['receipts'] = original;
          session.notify();
          await take('active');
          await tap(find.text('Ada kendala'));
          await take('obstacle');
          session.nav.currentState!.pop();
          await t.pumpAndSettle();
          data['obstacle'] = issue;
          session.notify();
          await take('blocked');
        }
        session.operation = 'draft';
        session.busy = true;
        session.notify();
        if (!movie) await t.pump(const Duration(milliseconds: 300));
        await shot(t, 'processing');
        if (movie) {
          for (int i = 0; i < 20; i++) {
            await t.pump(const Duration(microseconds: 33333));
            await shot(t, '', frame: true);
          }
        }
        session.operation = null;
        session.busy = false;
        data['pending'] = proposal;
        session.notify();
        await frames(t, 32);
      }
      await take('kirana');
      if (main) {
        await frames(t, 12);
      }
      await tap(find.text('Tinjau perubahan'), ensure: !main, ticks: 22);
      await take('approval');
      expect(find.text('08.00 WIB'), findsOneWidget);
      await tap(
        find.text('Saya sudah meninjau perubahan ini.'),
        ensure: true,
        ticks: 13,
      );
      await take('consent');
      if (main && !movie) {
        session.current!['rev'] = 11;
        session.notify();
        await t.pumpAndSettle();
        expect(find.text('Setujui 2 tugas & 1 pengingat'), findsNothing);
        await take('stale');
        session.current!['rev'] = 10;
        session.notify();
        await t.pumpAndSettle();
      }
      session.nav.currentState!.pop();
      await frames(t, main ? 18 : 0);
      if (main && !movie) {
        session.current!['pending'] = null;
        session.current!['obstacle']['pending'] = false;
        session.notify();
        await take('adapted');
        await tap(find.text('Laporkan kehadiran'));
        await take('report');
        session.nav.currentState!.pop();
        await t.pumpAndSettle();
      }
      await tap(tab(3), ticks: 18);
      await take('health');
      expect(find.textContaining('118/76'), findsOneWidget);
      expect(find.textContaining('30 Nov · Catatan fasilitas'), findsWidgets);
      await tap(
        find.bySemanticsLabel(RegExp('^Tekanan darah, 118/76')),
        ensure: true,
      );
      await take('pressure');
      final graph = find.byKey(const ValueKey('measurement'));
      expect(graph, findsOneWidget);
      expect(t.getSemantics(graph).getSemanticsData().value, contains('118'));
      final drag = await t.startGesture(t.getCenter(graph));
      for (int i = 0; i < 10; i++) {
        await drag.moveBy(const Offset(-9, 0));
        await t.pump(const Duration(milliseconds: 33));
        if (main) await shot(t, '', frame: true);
      }
      await drag.up();
      await frames(t, main ? 13 : 0);
      await take('scrub');
      await tap(find.bySemanticsLabel('Berat badan'), ticks: 16);
      await take('weight');
      if (!movie) {
        await tap(find.text('Lab'));
        await take('empty');
        await tap(find.bySemanticsLabel('Tekanan darah'));
        await tap(find.text('Catat tekanan darah'), ensure: true);
        await take('record');
        session.nav.currentState!.pop();
        await t.pumpAndSettle();
      }
      await tap(tab(4), ticks: 17);
      await take('profile');
      await tap(find.text('Aruna'), ensure: !main, ticks: 18);
      expect(session.subject, 'C-01');
      await take('child');
      if (!movie) {
        session.data['registerAreas'] = {
          'growth': ['C-01', 'Pertumbuhan', 'Aruna'],
        };
        session.data['entries'] = <Json>[
          for (final (month, kg) in [
            (1, 4.3),
            (2, 5.1),
            (4, 6.4),
            (6, 7.2),
            (7, 8.0),
          ])
            {
              'subject': 'C-01',
              'area': 'growth',
              'actual': '2025-0$month-01T09:30:00+07:00',
              if (month != 7) 'proof': {'by': 'mira'},
              'rows': [
                {
                  'source': {
                    'ageMonths': month,
                    'metric': 'Berat badan',
                    'measure': {'unit': 'kg', 'value': kg},
                  },
                },
              ],
            },
        ];
        session.notify();
        await tap(tab(3));
        await Scrollable.ensureVisible(t.element(graph), alignment: .65);
        await take('growth');
        expect(t.getSemantics(graph).getSemanticsData().value, contains('7.2'));
        expect(find.textContaining('8,0'), findsNothing);
        await t.tapAt(t.getTopLeft(graph) + const Offset(26, 65));
        await t.pumpAndSettle();
        expect(t.getSemantics(graph).getSemanticsData().value, contains('4.3'));
        session.data.remove('entries');
        session.data.remove('registerAreas');
        session.notify();
        await tap(tab(4));
      }
      await tap(find.text('Kehamilan kedua'), ensure: true, ticks: 17);
      await tap(find.text('Panduan Buku KIA'), ensure: !main, ticks: 22);
      await take('book');
      await tap(find.text('Anak'), ticks: 18);
      await take('book-child');
      if (!movie && (main || w == 320)) {
        await tap(find.text('Catatan mandiri'), ensure: true);
        await tap(find.text('TTD / MMS'), ensure: true);
        await t.ensureVisible(find.text('Simpan laporan'));
        await t.pumpAndSettle();
        await tap(find.text('Bulan ke-'), ensure: true);
        await tap(find.text('2').last, ensure: true);
        await t.enterText(find.byType(TextFormField).first, '2026-02-30');
        await t.pumpAndSettle();
        expect(find.textContaining('tanggal yang valid'), findsOneWidget);
        await t.enterText(find.byType(TextFormField).first, '2026-02-28');
        await tap(find.text('Diminum'), ensure: true);
        await tap(find.text('Ya').last, ensure: true);
        await t.ensureVisible(find.text('Simpan laporan'));
        await t.pumpAndSettle();
        await take('daily-form');
        session.nav.currentState!.pop();
        await t.pumpAndSettle();
      }
      session.nav.currentState!.pop();
      await t.pumpAndSettle();
      await tap(find.text('Izin berbagi'), ensure: true);
      await take('permissions');
      session.clear('Izin akses berubah. Data disembunyikan.');
      await take('lost');
      expect(find.text('Sari Lestari'), findsNothing);
      expect(find.byType(Target), findsWidgets);
      if (main) {
        session.error = session.accessError(503);
        session.notify();
        await take('offline');
        session.current = {
          'actor': 'dimas',
          'task': {'action': 'check_ride'},
          'reported': false,
        };
        session.error = null;
        session.notify();
        await take('helper');
      }
      if (main && movie) debugPrint('Frame count $seq');
    });
  }
}
