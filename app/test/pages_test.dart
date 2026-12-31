import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:kiasa_slice/destinations.dart' show pageList, pageName;
import 'package:kiasa_slice/main.dart';
import 'package:kiasa_slice/session.dart';
import 'package:kiasa_slice/warm.dart';

import 'consumer_test.dart' show boundary, fixture;
import 'journey_test.dart' show JourneySession;
import 'style_test.dart' show loadFonts;

/// Keeps what was sent, and can refuse it.
class PageSession extends JourneySession {
  final sent = <(String, Json)>[];
  bool refuse = false;
  @override
  Future<bool> change(String action, [dynamic data, int? rev]) async {
    sent.add((action, data ?? <String, dynamic>{}));
    if (refuse) {
      error = 'Belum tersimpan. Coba lagi.';
      notify();
      return false;
    }
    error = null;
    if (action == 'helperReport') this.data['reported'] = true;
    notify();
    return true;
  }
}

Json weighed(String day, int months, num kg) => {
  'subject': 'C-01',
  'area': 'growth',
  'origin': 'clinical_entry',
  'proof': {'by': 'mira'},
  'actual': '${day}T08:00:00+07:00',
  'site': 'Melati',
  'rows': [
    {
      'source': {
        'ageMonths': months,
        'weight': {'unit': 'kg', 'value': kg},
      },
      'page': '131',
      'title': 'Pengukuran berat badan',
      'lines': [],
    },
  ],
};

void main() {
  setUpAll(loadFonts);
  for (final (w, h, scale, keys) in [
    (390, 844, 1.0, 300.0),
    (320, 640, 1.3, 260.0),
  ]) {
    Future<PageSession> open(WidgetTester t, {Json? data}) async {
      final s = PageSession()..current = data ?? fixture();
      if (data == null) {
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
        s.data['registerAreas'] = {
          'growth': ['C-01', 'Tinjau pemantauan anak', 'Aruna'],
        };
        s.data['entries'] = [
          weighed('2021-01-01', 1, 4.3),
          weighed('2021-02-01', 2, 5.1),
          weighed('2021-04-01', 4, 6.4),
          weighed('2021-06-01', 6, 7.2),
          weighed('2022-12-01', 24, 11.4),
        ];
      }
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = Size(w.toDouble(), h.toDouble());
      if (w == 390) t.view.padding = const FakeViewPadding(top: 36, bottom: 16);
      t.platformDispatcher.textScaleFactorTestValue = scale;
      t.platformDispatcher.accessibilityFeaturesTestValue =
          FakeAccessibilityFeatures(disableAnimations: w == 320);
      debugDisableShadows = false;
      addTearDown(() {
        debugDisableShadows = true;
        s.dispose();
        t.view.reset();
        t.platformDispatcher.clearAllTestValues();
      });
      await t.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: KiasaSlice(session: s),
        ),
      );
      await t.pumpAndSettle();
      return s;
    }

    Future<void> take(WidgetTester t, String name) async {
      expect(t.takeException(), isNull, reason: '$name $w');
      if (const bool.fromEnvironment('PAGE_SHOTS')) {
        await t.runAsync(() async {
          for (final e in find.byType(Image).evaluate().toList()) {
            // Page scans come over the network, which the test host refuses.
            await precacheImage(
              (e.widget as Image).image,
              e,
              onError: (_, _) {},
            );
          }
        });
        await t.pump();
        final box = t.renderObject<RenderRepaintBoundary>(find.byKey(boundary));
        await t.runAsync(() async {
          final image = await box.toImage(pixelRatio: 2);
          final png = await image.toByteData(format: ui.ImageByteFormat.png);
          await File('../evidence/style/enam/$name-$w.png')
              .writeAsBytes(png!.buffer.asUint8List());
          image.dispose();
        });
      }
      debugDisableShadows = false;
    }

    Future<void> tap(WidgetTester t, Finder f) async {
      await t.ensureVisible(f.first);
      await t.pumpAndSettle();
      await t.tap(f.first);
      await t.pumpAndSettle();
    }

    void done() => debugDisableShadows = true;
    // The menu covers the lowest part of the screen.
    double menu(WidgetTester t) =>
        t.getTopLeft(find.byKey(const ValueKey('tab0'))).dy;

    testWidgets('Home of a child and of the first pregnancy $w', (t) async {
      final s = await open(t);
      s.selectSubject('C-01');
      await t.pumpAndSettle();
      expect(find.text('Catatan terakhir, 1 Des 2022'), findsOneWidget);
      expect(find.text('Berat badan 11,4 kg · Diverifikasi'), findsOneWidget);
      expect(
        t.getBottomLeft(find.text('Lihat kesehatan Aruna')).dy,
        lessThan(menu(t)),
      );
      await take(t, 'aruna-beranda');
      await tap(t, find.bySemanticsLabel('Pekan sebelumnya'));
      expect(find.text('Catatan 7 Des 2026'), findsOneWidget);
      expect(find.textContaining('kini 6 tahun'), findsOneWidget);
      expect(
        t.widget<Living>(find.byType(Living).first).past,
        isTrue,
        reason: 'another day looks different',
      );
      await take(t, 'aruna-beranda-lalu');
      await tap(t, find.text('Hari ini'));
      await t.ensureVisible(find.text('Kehamilan pertama'));
      await t.pumpAndSettle();
      expect(find.text('Lahir'), findsOneWidget);
      expect(find.text('24 bulan'), findsOneWidget);
      expect(find.text('Kini'), findsOneWidget);
      await take(t, 'aruna-beranda-bawah');
      s.data['asOf'] = '2022-06-01';
      s.notify();
      await t.pumpAndSettle();
      expect(find.text('24 bulan'), findsNothing);
      expect(find.text('Catatan terakhir, 1 Jun 2021'), findsOneWidget);
      await t.drag(find.byType(Scrollable).first, const Offset(0, 2000));
      await t.pumpAndSettle();
      await take(t, 'aruna-beranda-2022');
      s.data['asOf'] = '2026-12-14';
      s.notify();
      await t.pumpAndSettle();
      await tap(t, find.text('Buku KIA'));
      expect(find.textContaining('Anak · hlm. 131'), findsOneWidget);
      s.nav.currentState!.pop();
      await t.pumpAndSettle();
      await tap(t, find.text('Kehamilan pertama'));
      expect(s.subject, 'P-01');
      await t.drag(find.byType(Scrollable).first, const Offset(0, 2000));
      await t.pumpAndSettle();
      expect(find.text('Kehamilan pertama, lahir 1 Des 2020'), findsOneWidget);
      expect(
        find.text('Belum ada catatan layanan terverifikasi.'),
        findsOneWidget,
      );
      expect(find.text('Ilustrasi, bukan acuan medis'), findsOneWidget);
      expect(t.getBottomLeft(find.text('Lihat riwayat')).dy, lessThan(menu(t)));
      await take(t, 'kehamilan-pertama');
      await tap(t, find.text('Profil Aruna'));
      expect(s.subject, 'C-01');
      done();
    });

    testWidgets('Health of a child $w', (t) async {
      final s = await open(t);
      s.selectSubject('C-01');
      await t.pumpAndSettle();
      await tap(t, find.text('Lihat kesehatan Aruna'));
      expect(find.text('Aruna · 6 tahun'), findsOneWidget);
      expect(find.text('Berat badan terakhir'), findsOneWidget);
      expect(find.text('1 Des 2022 · 24 bulan'), findsOneWidget);
      expect(find.text('Hanya pengukuran terverifikasi'), findsOneWidget);
      await take(t, 'aruna-kesehatan');
      final graph = find.byKey(const ValueKey('measurement'));
      await t.ensureVisible(graph);
      await t.pumpAndSettle();
      await t.tapAt(t.getTopLeft(graph) + const Offset(13, 60));
      await t.pumpAndSettle();
      expect(find.text('1 Jan 2021 · 1 bulan'), findsOneWidget);
      expect(find.text('Berat badan terakhir'), findsNothing);
      await take(t, 'aruna-kesehatan-titik');
      await tap(t, find.text('Lihat pengukuran'));
      expect(find.text('dr. Ratih'), findsOneWidget);
      done();
    });

    testWidgets('Blood pressure sheet $w', (t) async {
      final s = await open(t);
      await tap(t, find.byKey(const ValueKey('tab3')));
      await tap(t, find.text('Catat tekanan darah'));
      final up = find.byKey(const ValueKey('systolic'));
      final low = find.byKey(const ValueKey('diastolic'));
      final save = find.text('Simpan laporan');
      await take(t, 'tekanan-darah');
      t.view.viewInsets = FakeViewPadding(bottom: keys);
      await t.pumpAndSettle();
      for (final f in [up, low, save]) {
        expect(f.hitTestable(), findsOneWidget);
        expect(t.getBottomLeft(f).dy, lessThanOrEqualTo(h - keys));
      }
      await take(t, 'tekanan-darah-papan-ketik');
      await t.enterText(up, '118');
      await t.testTextInput.receiveAction(TextInputAction.next);
      await t.pumpAndSettle();
      expect(t.widget<TextField>(low).focusNode!.hasFocus, isTrue);
      await t.tap(save);
      await t.pumpAndSettle();
      expect(find.text('Masukkan angka positif'), findsOneWidget);
      expect(s.sent, isEmpty);
      await take(t, 'tekanan-darah-salah');
      await t.enterText(low, '76');
      await t.pumpAndSettle();
      expect(find.text('Masukkan angka positif'), findsNothing);
      final handle = t.ensureSemantics();
      for (final name in ['Sistolik', 'Diastolik']) {
        final node = t.getSemantics(find.bySemanticsLabel(name).last);
        expect(node.getSemanticsData().flagsCollection.isTextField, isTrue);
      }
      handle.dispose();
      await take(t, 'tekanan-darah-benar');
      await t.tap(save);
      t.view.viewInsets = FakeViewPadding.zero;
      await t.pumpAndSettle();
      expect(s.sent.single.$1, 'record');
      expect(s.sent.single.$2['payload'], {
        'unit': 'mmHg',
        'systolic': 118,
        'diastolic': 76,
      });
      expect(find.text('Laporan mandiri tersimpan.'), findsOneWidget);
      done();
    });

    testWidgets('The one page of Dimas $w', (t) async {
      final s = await open(
        t,
        data: {
          'actor': 'dimas',
          'task': {'action': 'check_ride'},
          'reported': false,
        },
      );
      final button = find.text('Sudah saya cek');
      expect(button.hitTestable(), findsOneWidget);
      expect(find.byKey(const ValueKey('tab0')), findsNothing);
      await take(t, 'dimas');
      s
        ..busy = true
        ..notify();
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text('Mengirim…'), findsOneWidget);
      await take(t, 'dimas-mengirim');
      s
        ..busy = false
        ..refuse = true
        ..notify();
      await t.pumpAndSettle();
      await tap(t, button);
      expect(find.text('Belum tersimpan. Coba lagi.'), findsOneWidget);
      await take(t, 'dimas-gagal');
      s.refuse = false;
      await tap(t, button);
      expect(find.text('Pemeriksaan kendaraan dilaporkan.'), findsOneWidget);
      expect(button, findsNothing);
      await take(t, 'dimas-sudah');
      s.data['task'] = null;
      s.data['reported'] = false;
      s.notify();
      await t.pumpAndSettle();
      expect(find.text('Tidak ada tugas yang dibagikan.'), findsOneWidget);
      expect(button, findsNothing);
      await take(t, 'dimas-kosong');
      done();
    });

    testWidgets('Index of the book hides its codes $w', (t) async {
      final s = await open(t);
      final all = await s.catalog();
      await tap(t, find.byKey(const ValueKey('tab4')));
      await tap(t, find.text('Panduan Buku KIA'));
      await tap(t, find.text('Daftar isi'));
      final code = RegExp(r'\b(FRONT|KDT|BACK|VISUAL|A13)\b');
      final list = find.byType(CustomScrollView);
      final seen = <String>{};
      for (var i = 0; i < 400; i++) {
        for (final e in find.byType(RichText).evaluate()) {
          seen.add((e.widget as RichText).text.toPlainText());
        }
        final at = t.state<ScrollableState>(
          find.descendant(of: list, matching: find.byType(Scrollable)),
        );
        if (i == 0) await take(t, 'buku-daftar-isi');
        if (at.position.pixels >= at.position.maxScrollExtent) break;
        at.position.jumpTo(
          (at.position.pixels + 400).clamp(0, at.position.maxScrollExtent),
        );
        await t.pump();
      }
      expect(seen.where(code.hasMatch), isEmpty);
      expect(seen, contains('Halaman penerbit'));
      for (final g in all) {
        expect(seen, contains('${g['title']}'.split(' • ').first));
      }
      // Codes and numbers still find their page.
      await t.enterText(find.byType(TextField), 'kdt');
      await t.pumpAndSettle();
      expect(find.text('Halaman penerbit'), findsOneWidget);
      await tap(t, find.text('Halaman penerbit'));
      expect(
        find.text('Sumber 2024 · Belum diperiksa tenaga kesehatan'),
        findsOneWidget,
      );
      expect(find.textContaining(code), findsNothing);
      await take(t, 'buku-halaman-penerbit');
      done();
    });
  }

  test('Page names in words', () {
    expect(pageName('5'), 'hlm. 5');
    expect(pageName('FRONT'), 'Halaman depan');
    expect(pageList(['KDT', '5', '7']), 'hlm. 5, 7, halaman penerbit');
  });
}
