import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiasa_slice/destinations.dart';
import 'package:kiasa_slice/growth_data.dart';
import 'package:kiasa_slice/main.dart';
import 'package:kiasa_slice/petal_dock.dart';
import 'package:kiasa_slice/session.dart';
import 'package:kiasa_slice/turns.dart';
import 'package:kiasa_slice/warm.dart';
import 'package:material_ui/material_ui.dart';

import 'consumer_test.dart' show boundary;
import 'begin_test.dart' show Mother;
import 'kirana_test.dart' show Service;
import 'style_test.dart' show loadFonts;

Future<void> shot(WidgetTester t, String name) async {
  if (!const bool.fromEnvironment('TUMBUH_SHOTS')) return;
  final box = t.renderObject<RenderRepaintBoundary>(find.byKey(boundary));
  await t.runAsync(() async {
    final image = await box.toImage(pixelRatio: 2);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    await File('../evidence/style/tumbuh/$name.png')
        .writeAsBytes(png!.buffer.asUint8List());
    image.dispose();
  });
}

void main() {
  setUpAll(loadFonts);

  Future<void> show(
    WidgetTester t,
    Session s, {
    double w = 390,
    double h = 844,
    double scale = 1,
    bool calm = true,
    bool login = true,
  }) async {
    t.view
      ..physicalSize = Size(w, h)
      ..devicePixelRatio = 1;
    t.platformDispatcher
      ..textScaleFactorTestValue = scale
      ..accessibilityFeaturesTestValue = FakeAccessibilityFeatures(
        disableAnimations: calm,
      );
    addTearDown(() {
      s.dispose();
      t.view.reset();
      t.platformDispatcher.clearAllTestValues();
    });
    if (login) {
      await s.login('sari', '');
      s.timer?.cancel();
    }
    await t.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: KiasaSlice(session: s),
      ),
    );
    final c = t.element(find.byType(Scaffold).first);
    await t.runAsync(() async {
      for (final a in Art.values) {
        await precacheImage(AssetImage(a.asset), c);
        if (a.unborn) await precacheImage(ExactAssetImage(a.asset), c);
      }
    });
    await t.pumpAndSettle();
  }

  /// Sari, dated 24 weeks 3 days on 14 December.
  Service sari({String day = '2026-12-14', int age = 171}) {
    final s = Service(receipts: 0, pending: true, asOf_: day);
    s.state['subjects'] = [
      {
        'id': 'P-02',
        'kind': 'pregnancy',
        'datedAt': '2026-12-14',
        'datedDays': age,
      },
    ];
    return s;
  }

  Finder card() => find.byType(GrowthCard);
  String said(WidgetTester t) => t.getSemantics(card()).label;
  Art? big(WidgetTester t) =>
      (t.widgetList<Living>(find.byType(Living)).toList()
            ..sort((a, b) => b.radius.compareTo(a.radius)))
          .first
          .look
          .art;

  test('Every week has its notes, its icons and three pictures', () {
    final from = jsonDecode(
      File('../fixtures/tumbuh-data.json').readAsStringSync(),
    );
    expect(jsonDecode(growthNotes), from, reason: 'run scripts/tumbuh.py');
    expect(Week.all.keys, [for (var w = 4; w <= 40; w++) w]);
    for (final w in Week.all.values) {
      expect(w.days, hasLength(w.number == 40 ? 1 : 7));
      expect(w.changes, isNotEmpty);
      expect(w.weight == null, w.number < 14);
      if (w.weight == null) expect(w.alike, isNotNull);
      for (final n in [...w.days, ...w.changes]) {
        expect(growthMarks, contains(n.icon));
      }
      for (final size in ['', '2.0x/', '3.0x/']) {
        final name = '${w.number}'.padLeft(2, '0');
        expect(
          File('assets/hangat/${size}minggu_$name.webp').existsSync(),
          isTrue,
        );
        expect(Art.week(w.number)!.asset, 'assets/hangat/minggu_$name.webp');
      }
    }
    expect(
      Week.all[24]!.sources,
      'NHS, Perinatology.com, Mayo Clinic, dan Cleveland Clinic',
    );
    expect(Week.all[9]!.sources, 'NHS dan Cleveland Clinic');
    final files = Directory('assets/hangat')
        .listSync(recursive: true)
        .map((f) => f.uri.pathSegments.last);
    expect(
      files.where((f) => RegExp(r'^minggu_\d\.webp$').hasMatch(f)),
      isEmpty,
    );
    expect(files, isNot(contains('minggu_5.webp')));
  });

  for (final (day, art, title, end) in [
    (
      '2026-12-14',
      Art.minggu24,
      'Kulitnya masih tipis dan berkerut',
      'Hari ke-4 dari 7, 4 hari ke minggu 25.',
    ),
    (
      '2026-12-17',
      Art.minggu24,
      'Besok masuk minggu 25',
      'Hari ke-7 dari 7, 1 hari ke minggu 25.',
    ),
    (
      '2026-12-18',
      Art.minggu25,
      'Panjangnya sekitar 34,6 cm',
      'Hari ke-1 dari 7, 7 hari ke minggu 26.',
    ),
  ]) {
    testWidgets('Sari on $day', (t) async {
      await show(t, sari(day: day));
      expect(big(t), art);
      expect(said(t), startsWith('Tumbuh minggu ini. $title. '));
      expect(said(t), endsWith(end));
    });
  }

  testWidgets('The edges of a pregnancy, for Sari and for a new mother', (
    t,
  ) async {
    for (final (age, art, has) in [
      (27, Art.minggu03, false),
      (28, Art.minggu04, true),
      (279, Art.minggu39, true),
      (280, Art.minggu40, true),
      (285, Art.minggu40, false),
    ]) {
      final s = sari(age: age);
      await show(t, s);
      expect(big(t), art, reason: '$age');
      expect(card(), has ? findsOneWidget : findsNothing, reason: '$age');
      if (age == 27) expect(find.text('Tanpa ilustrasi'), findsNothing);
      if (age == 280) {
        expect(said(t), contains('Hari ini perkiraan lahirnya'));
        expect(said(t), isNot(contains('dari 7')));
      }
      if (age == 285) {
        expect(
          find.textContaining('Lewat', findRichText: true),
          findsOneWidget,
        );
        expect(find.text('Ilustrasi, bukan acuan medis'), findsOneWidget);
      }
      await t.pumpWidget(const SizedBox());
    }
    final s = Mother();
    await s.visit('baru');
    await s.change('household', {
      'pregnancy': {'basis': 'unknown'},
      'children': [],
    });
    s.timer?.cancel();
    await show(t, s, login: false);
    for (final (age, has) in [
      (null, false),
      (27, false),
      (28, true),
      (285, false),
    ]) {
      await s.change('household', {
        'pregnancy': age == null
            ? {'basis': 'unknown'}
            : {
                'basis': 'due',
                'due': DateTime.utc(
                  2026,
                  12,
                  14 + 280 - age,
                ).toIso8601String().substring(0, 10),
              },
        'children': [],
      });
      await t.pumpAndSettle();
      expect(card(), has ? findsOneWidget : findsNothing, reason: '$age');
    }
  });

  testWidgets('A chosen day brings its own picture and note', (t) async {
    await show(t, sari());
    for (var i = 0; i < 4; i++) {
      await t.tap(find.bySemanticsLabel('Sehari berikutnya'));
      await t.pumpAndSettle();
    }
    expect(big(t), Art.minggu25);
    expect(said(t), startsWith('Tumbuh minggu 25. Panjangnya sekitar 34,6 cm'));
    await t.ensureVisible(card());
    await t.pumpAndSettle();
    await t.tap(card());
    await t.pumpAndSettle();
    expect(find.text('Minggu 25'), findsOneWidget);
    expect(find.text('1 minggu lagi'), findsOneWidget);
  });

  for (final (w, h, scale) in [
    (390.0, 844.0, 1.0),
    (320.0, 640.0, 1.0),
    (320.0, 640.0, 1.3),
  ]) {
    final tag = '${w.round()}${scale == 1 ? '' : '-besar'}';
    testWidgets('Home and Tumbuh at $w, $scale', (t) async {
      final reader = t.ensureSemantics();
      debugDisableShadows = false;
      addTearDown(() => debugDisableShadows = true);
      await show(t, sari(), w: w, h: h, scale: scale);
      // The main button stays in reach without scrolling.
      await shot(t, 'beranda-$tag');
      final button = t.getRect(find.text('Tinjau usulan Kirana'));
      expect(
        button.bottom,
        lessThan(t.getRect(find.byKey(const ValueKey('tab0'))).top),
      );
      await t.ensureVisible(card());
      await t.drag(
        find.byType(SingleChildScrollView).first,
        const Offset(0, -40),
      );
      await t.pumpAndSettle();
      await shot(t, 'beranda-kartu-$tag');
      await t.tap(card());
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      expect(find.byType(Growth), findsOneWidget);
      expect(find.text('Minggu 24'), findsOneWidget);
      expect(find.text('Minggu ini'), findsOneWidget);
      expect(find.text('30 cm'), findsOneWidget);
      expect(find.text('kepala ke tumit'), findsOneWidget);
      expect(find.text('670 gram'), findsOneWidget);
      expect(
        find.text('Kira-kira sepanjang jagung. Tiap bayi berbeda.'),
        findsOneWidget,
      );
      expect(find.textContaining(Week.lead), findsOneWidget);
      expect(
        find.bySemanticsLabel(
          'Ilustrasi bayi di minggu 24. Bukan acuan medis.',
        ),
        findsOneWidget,
      );
      expect(
        t.getSemantics(find.bySemanticsLabel('Minggu 25')),
        isSemantics(isButton: true, hasSelectedState: true, isSelected: false),
      );
      expect(
        t.getSemantics(find.bySemanticsLabel('Minggu 24').first),
        isSemantics(isButton: true, isSelected: true),
      );
      expect(
        t.getSize(find.bySemanticsLabel('Minggu 25')).shortestSide,
        greaterThanOrEqualTo(48),
      );
      await shot(t, 'tumbuh-24-$tag');
      await t.drag(
        find.byType(SingleChildScrollView).last,
        const Offset(0, -900),
      );
      await t.pumpAndSettle();
      await shot(t, 'tumbuh-24-bawah-$tag');
      await t.drag(
        find.byType(SingleChildScrollView).last,
        const Offset(0, 900),
      );
      await t.pumpAndSettle();

      // Every week fits, and the row always rests on one.
      final row = t
          .widget<ListView>(find.byKey(const ValueKey('minggu')))
          .controller!;
      for (var n = 4; n <= 40; n++) {
        row.jumpTo((n - 4) * w / 5);
        await t.pumpAndSettle();
        expect(t.takeException(), isNull, reason: '$n');
        expect(find.text('Minggu $n'), findsOneWidget);
        expect(big(t), Art.week(n));
        if (n == 9) {
          expect(find.text('15 minggu lalu'), findsOneWidget);
          expect(find.text('stroberi'), findsOneWidget);
          expect(find.text('kira-kira sebesar'), findsOneWidget);
          expect(
            find.text('Angkanya perkiraan. Tiap bayi berbeda.'),
            findsOneWidget,
          );
        }
        if (n == 37) expect(find.text('13 minggu lagi'), findsOneWidget);
        if (const [4, 9, 37, 40].contains(n)) await shot(t, 'tumbuh-$n-$tag');
      }
      await t.fling(
        find.byKey(const ValueKey('minggu')),
        const Offset(200, 0),
        900,
      );
      await t.pumpAndSettle();
      final rest = row.offset / (w / 5);
      expect((rest - rest.round()).abs(), lessThan(.02));
      expect(find.text('Minggu ${rest.round() + 4}'), findsOneWidget);
      await t.tap(find.bySemanticsLabel('Kembali'));
      await t.pumpAndSettle();
      expect(find.byType(Growth), findsNothing);
      expect(find.byType(PetalDock), findsOneWidget);
      debugDisableShadows = true;
      reader.dispose();
    });
  }

  /// Asset names now drawn in bubbles, with how much of them shows.
  Map<String, double> seenNow(WidgetTester t) {
    final all = <String, double>{};
    for (final e in find.byType(Image).evaluate()) {
      final image = (e.widget as Image).image;
      final name = image is AssetImage ? image.assetName : '';
      if (!name.contains('minggu_') && !name.contains('bayi')) continue;
      var o = 1.0;
      e.visitAncestorElements((a) {
        if (a.widget case final Opacity w) o *= w.opacity;
        return true;
      });
      if (o > 0) all[name] = o;
    }
    return all;
  }

  testWidgets('The sign-in baby is gone before week 24 comes', (t) async {
    final s = sari();
    await show(t, s, calm: false, login: false);
    expect(seenNow(t).keys, ['assets/hangat/bayi.webp']);
    await s.login('sari', '');
    s.timer?.cancel();
    final seen = <String>{};
    for (var ms = 0; ms < 1200; ms += 10) {
      await t.pump(const Duration(milliseconds: 10));
      final now = seenNow(t).keys.toSet();
      expect(now.length, lessThanOrEqualTo(1), reason: '$ms $now');
      seen.addAll(now);
      if (ms % 100 == 0) await shot(t, 'login-${'$ms'.padLeft(4, '0')}');
    }
    expect(seen, {'assets/hangat/bayi.webp', 'assets/hangat/minggu_24.webp'});
    await t.pumpAndSettle();
    expect(seenNow(t).keys, ['assets/hangat/minggu_24.webp']);
  });

  testWidgets('The page grows out of its card and weeks follow each other', (
    t,
  ) async {
    await show(t, sari(), calm: false);
    await t.ensureVisible(card());
    await t.pumpAndSettle();
    await t.tap(card());
    await t.pump();
    for (final ms in [80, 160, 240, 400]) {
      await t.pump(Duration(milliseconds: ms == 80 ? 80 : 80));
      await shot(t, 'gerak-buka-$ms');
      expect(t.takeException(), isNull);
    }
    expect(find.byKey(const ValueKey('terbang-gambar-P-02')), findsOneWidget);
    await t.pumpAndSettle();
    await t.tap(find.bySemanticsLabel('Minggu 25'));
    final large = <Art?>{};
    for (var ms = 0; ms < 600; ms += 10) {
      await t.pump(const Duration(milliseconds: 10));
      expect(seenNow(t).length, lessThanOrEqualTo(1), reason: '$ms');
      large.add(big(t));
      if (ms % 100 == 0) await shot(t, 'gerak-minggu-${'$ms'.padLeft(3, '0')}');
    }
    expect(find.text('Minggu 25'), findsOneWidget);
    // Weeks that only pass by are never loaded large.
    await t.fling(
      find.byKey(const ValueKey('minggu')),
      const Offset(-300, 0),
      2500,
    );
    large.clear();
    for (var i = 0; i < 300; i++) {
      await t.pump(const Duration(milliseconds: 16));
      large.add(big(t));
    }
    await t.pumpAndSettle();
    large.add(big(t));
    expect(large, hasLength(2));
    await t.tap(find.bySemanticsLabel('Kembali'));
    await t.pumpAndSettle();
    expect(find.byType(Motion), findsWidgets);
    expect(big(t), Art.minggu24);
  });
}
