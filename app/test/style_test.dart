import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:kiasa_slice/destinations.dart' show Sheet;
import 'package:kiasa_slice/main.dart';
import 'package:kiasa_slice/timeline.dart';
import 'package:kiasa_slice/warm.dart';

import 'consumer_test.dart' show fixture, boundary, plan;
import 'journey_test.dart' show JourneySession;

/// Set to `before` or `after` to save screens in evidence/style.
const folder = String.fromEnvironment('STYLE_SHOTS');

const families = {
  'Roboto': ['roboto-regular'],
  'Outfit': ['outfit-regular', 'outfit-medium', 'outfit-semibold'],
};

Future<void> loadFonts() async {
  for (final f in families.entries) {
    final font = FontLoader(f.key);
    for (final name in f.value) {
      font.addFont(
        File('assets/type/$name.ttf')
            .readAsBytes()
            .then((b) => ByteData.sublistView(b)),
      );
    }
    await font.load();
  }
  await (FontLoader('MaterialIcons')..addFont(
        File(
          '../.local/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
        ).readAsBytes().then((b) => ByteData.sublistView(b)),
      ))
      .load();
}

void main() {
  setUpAll(loadFonts);
  for (final (w, h, scale) in [
    (390, 844, 1.0),
    (320, 640, 1.3),
    (1280, 800, 1.0),
  ]) {
    testWidgets('Every restyled page and state $w', (t) async {
      final s = JourneySession();
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = Size(w.toDouble(), h.toDouble());
      debugDisableShadows = false;
      if (w == 390) t.view.padding = const FakeViewPadding(top: 36, bottom: 16);
      t.platformDispatcher.textScaleFactorTestValue = scale;
      t.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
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
      // Small text straight on the warm ground keeps 4.5:1, measured on the
      // colours that are really painted behind it.
      var read = 0;
      Future<void> readable(String name) async {
        final grounds = find.byWidgetPredicate(
          (e) => e is CustomPaint && e.painter is Warm,
        );
        for (final e in grounds.evaluate().toList()) {
          final box = e.renderObject! as RenderBox;
          final recorder = ui.PictureRecorder();
          (e.widget as CustomPaint).painter!.paint(Canvas(recorder), box.size);
          final width = box.size.width.ceil(), height = box.size.height.ceil();
          late ByteData px;
          await t.runAsync(() async {
            final image = await recorder.endRecording().toImage(width, height);
            px = (await image.toByteData())!;
            image.dispose();
          });
          for (final x
              in find
                  .descendant(
                    of: find.byWidget(e.widget),
                    matching: find.byType(RichText),
                  )
                  .evaluate()) {
            // A card, a button or a pill brings its own colour.
            var own = false;
            x.visitAncestorElements((a) {
              if (a == e) return false;
              final w = a.widget;
              own =
                  w is Panel ||
                  w is TabPanel ||
                  w is DecoratedBox ||
                  w is Material && w.type != MaterialType.transparency;
              return !own;
            });
            if (own) continue;
            final p = x.renderObject! as RenderParagraph;
            final text = p.text.toPlainText();
            TextStyle? style;
            p.text.visitChildren((s) {
              style = s.style ?? style;
              return style?.color == null;
            });
            style ??= p.text.style;
            if (style?.color == null ||
                style!.fontFamily == 'MaterialIcons' ||
                (style!.fontSize ?? 99) > 16.5) {
              continue;
            }
            final dark = <double>[];
            for (final a in p.getBoxesForSelection(
              TextSelection(baseOffset: 0, extentOffset: text.length),
            )) {
              final r = a.toRect().shift(
                p.localToGlobal(Offset.zero, ancestor: box),
              );
              for (var y = r.top.ceil(); y < r.bottom; y++) {
                for (var x = r.left.ceil(); x < r.right; x++) {
                  if (x < 0 || y < 0 || x >= width || y >= height) continue;
                  final i = (y * width + x) * 4;
                  dark.add(
                    Color.fromARGB(
                      255,
                      px.getUint8(i),
                      px.getUint8(i + 1),
                      px.getUint8(i + 2),
                    ).computeLuminance(),
                  );
                }
              }
            }
            if (dark.isEmpty) continue;
            dark.sort();
            final ratio =
                (dark.first + .05) / (style!.color!.computeLuminance() + .05);
            expect(ratio, greaterThanOrEqualTo(4.5), reason: '$name: $text $w');
            read++;
          }
        }
      }

      Future<void> take(String name) async {
        await t.pump(const Duration(milliseconds: 400));
        await t.pump(const Duration(milliseconds: 400));
        final err = t.takeException();
        expect(
          // Page scans come over the network, which the test host refuses.
          err is NetworkImageLoadException ? null : err,
          isNull,
          reason: '$name ${err is FlutterError ? err.toStringDeep() : ''}',
        );
        await readable(name);
        if (folder.isEmpty) return;
        await t.runAsync(() async {
          for (final e in find.byType(Image).evaluate().toList()) {
            await precacheImage((e.widget as Image).image, e);
          }
        });
        await t.pump();
        final box = t.renderObject<RenderRepaintBoundary>(find.byKey(boundary));
        await t.runAsync(() async {
          final image = await box.toImage(pixelRatio: 2);
          final png = await image.toByteData(format: ui.ImageByteFormat.png);
          await File('../evidence/style/$folder/$name-$w.png')
              .writeAsBytes(png!.buffer.asUint8List());
          image.dispose();
        });
      }

      Finder tab(int n) => find.byKey(ValueKey('tab$n'));
      Future<void> tap(Finder f) async {
        await t.ensureVisible(f.first);
        await t.pumpAndSettle();
        await t.tap(f.first);
        await t.pumpAndSettle();
      }

      Future<void> low() async {
        await t.drag(find.byType(Scrollable).first, const Offset(0, -3000));
        await t.pumpAndSettle();
      }

      await take('login');
      s
        ..waking = true
        ..busy = true
        ..notify();
      await take('login-waking');
      s
        ..waking = false
        ..busy = false
        ..error = s.accessError(503)
        ..notify();
      await take('login-offline');
      s
        ..error = 'Akun atau kata sandi belum sesuai.'
        ..notify();
      await take('login-refused');
      s.error = null;

      s.current = {
        'actor': 'dimas',
        'task': {'action': 'check_ride'},
        'reported': false,
      };
      s.notify();
      await take('dimas');
      s.data['reported'] = true;
      s.notify();
      await take('dimas-done');
      s.data['task'] = null;
      s.notify();
      await take('dimas-empty');

      s.current = fixture();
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
      s.notify();
      await take('home');
      await tap(tab(1));
      await take('calendar');
      s.data['events'] = [
        {
          'kind': 'consent',
          'category': 'consent',
          'enabled': true,
          'by': 'sari',
          'at': '2026-12-14T02:00:00Z',
        },
      ];
      await tap(tab(3));
      await take('health');
      await low();
      await take('health-end');
      await tap(find.bySemanticsLabel(RegExp('^Laboratorium')));
      await take('lab-empty');
      await tap(find.bySemanticsLabel('Berat badan'));
      await take('weight');
      await tap(find.bySemanticsLabel('Tekanan darah'));
      await take('pressure');
      await tap(find.text('Catat tekanan darah'));
      await take('form-pressure');
      s.nav.currentState!.pop();
      await t.pumpAndSettle();
      final records = s.data['records'], checks = s.data['verifications'];
      s.data['records'] = [
        ...records,
        for (final (id, test, label, value) in [
          ('hb', 'hb', 'Hemoglobin', '12.1 g/dL'),
          ('pr', 'protein', 'Protein urin · hasil tertulis', 'Negatif'),
        ])
          {
            'subject': 'P-02',
            'id': id,
            'component': 'K24-097-05',
            'by': 'ratih',
            'origin': 'clinician',
            'label': 'Daftar pemeriksaan laboratorium',
            'payload': {
              'encounter': 'ANC17',
              'test': test,
              if (id == 'hb') 'result': {'numeric': 12.1},
              if (id == 'hb') 'unit': 'g/dL',
            },
            'lines': [
              {'label': label, 'value': value},
            ],
          },
      ];
      s.data['verifications'] = [
        {
          'id': 'v',
          'observations': ['hb', 'pr'],
        },
      ];
      s.notify();
      await tap(find.bySemanticsLabel('Lab'));
      await take('lab');
      await tap(find.bySemanticsLabel('Kembali'));
      await take('health-verified');
      s.data['records'] = records;
      s.data['verifications'] = checks;
      s.data['permissions'] = <String, dynamic>{};
      s.data['registerAreas'] = {
        'growth': ['C-01', 'Pertumbuhan', 'Aruna'],
      };
      s.data['entries'] = <Map<String, dynamic>>[
        for (final (day, month, kg) in [
          ('2021-06-01', 6, 7.4),
          ('2022-12-01', 24, 11.4),
        ])
          {
            'subject': 'C-01',
            'area': 'growth',
            'origin': 'clinical_entry',
            'proof': {'by': 'mira'},
            'actual': '${day}T08:00:00+07:00',
            'site': 'Melati',
            'rows': [
              {
                'source': {
                  'ageMonths': month,
                  'weight': {'unit': 'kg', 'value': kg},
                },
                'title': 'Pengukuran berat badan',
                'lines': [],
              },
            ],
          },
      ];
      s.selectSubject('C-01');
      await t.pumpAndSettle();
      await take('child-health');
      await low();
      await take('child-health-end');
      await tap(find.text('Semua'));
      await take('journal');
      await low();
      await take('journal-end');
      await tap(find.text('Care Passport'));
      await take('passport-pick');
      await tap(find.text('Neonatus A'));
      await t.tap(find.text('Tinjau pilihan · 1'));
      await t.pumpAndSettle();
      await take('passport');
      s.nav.currentState!.pop();
      await t.pumpAndSettle();
      await tap(tab(0));
      await take('child-home');
      await low();
      await take('child-home-end');
      await tap(tab(4));
      await take('profile-child');
      s.selectSubject('P-01');
      await t.pumpAndSettle();
      await tap(tab(0));
      await take('birth-home');
      s.selectSubject('P-02');
      await t.pumpAndSettle();
      await tap(tab(4));
      await take('profile');
      await low();
      await take('profile-end');
      await tap(find.text('Panduan Buku KIA'));
      await take('book');
      await tap(find.bySemanticsLabel('Anak').last);
      await take('book-child');
      await tap(find.text('Daftar isi'));
      await take('book-index');
      await t.enterText(find.byType(TextField), 'grafik');
      await t.pumpAndSettle();
      await take('book-search');
      await tap(find.bySemanticsLabel('Tutup pencarian'));
      final book = await s.catalog();
      for (final (shot, id) in [
        ('page', '022-01'),
        ('page-form', '040-02'),
        ('page-chart', '107-01'),
      ]) {
        s.nav.currentState!.push(
          PageRouteBuilder<void>(
            pageBuilder: (_, _, _) =>
                Sheet(s, book.firstWhere((g) => g['id'] == 'K24-$id')),
          ),
        );
        await t.pumpAndSettle();
        await take(shot);
        await low();
        await take('$shot-end');
        s.nav.currentState!.pop();
        await t.pumpAndSettle();
      }
      s.nav.currentState!.pop();
      await t.pumpAndSettle();
      await low();
      await tap(find.text('Riwayat akses'));
      await take('privacy');
      await tap(find.bySemanticsLabel('Perubahan'));
      await take('privacy-changes');
      s.nav.currentState!.pop();
      await t.pumpAndSettle();
      await tap(find.text('Izin berbagi'));
      await take('permissions');
      s.nav.currentState!.pop();
      await t.pumpAndSettle();

      // Each step of one visit, and the page where it is approved.
      final d = s.data, issue = d['obstacle'], change = d['pending'];
      final receipts = d['receipts'];
      final first = {'plan': plan(7, false), 'digest': 'first'};
      Future<void> kirana(String name) async {
        s.notify();
        await take('kirana-$name');
      }

      await t.tap(tab(2));
      d
        ..['pending'] = null
        ..['receipts'] = []
        ..['obstacle'] = null;
      await kirana('1-start');
      s
        ..operation = 'draft'
        ..busy = true;
      await kirana('1-working');
      s
        ..operation = null
        ..busy = false
        ..error = 'Data berubah. Periksa kembali.';
      await kirana('1-error');
      s.error = null;
      d['pending'] = first;
      await kirana('2-proposal');
      await tap(find.text('Tinjau & setujui'));
      await take('review');
      await tap(find.text('Saya sudah meninjau perubahan ini.'));
      await take('review-ticked');
      await low();
      await take('review-end');
      s.nav.currentState!.pop();
      await t.pumpAndSettle();
      d
        ..['pending'] = null
        ..['receipts'] = receipts;
      await kirana('4-active');
      for (final (shot, name) in [
        ('obstacle', 'Ada kendala'),
        ('report', 'Laporkan kehadiran'),
      ]) {
        await tap(find.text(name));
        await take(shot);
        s.nav.currentState!.pop();
        await t.pumpAndSettle();
      }
      for (final (name, text) in [
        ('pressure', 'Tensiku terakhir?'),
        ('book', 'Apa yang kualami di trimester II?'),
        ('nothing', 'harga emas'),
        ('visit', 'Kapan kontrol berikutnya?'),
        ('amount', 'Catat tensi'),
        ('record', '121/77'),
        ('danger', 'Aku pusing dan pandangan kabur'),
        ('unsure', 'gigiku ngilu dan sakit'),
      ]) {
        if (find.byType(TextField).evaluate().isEmpty) {
          await tap(find.bySemanticsLabel('Tanya atau minta sesuatu'));
          await take('kirana-typing');
        }
        await t.enterText(find.byType(TextField), text);
        await t.pump();
        await t.tap(find.bySemanticsLabel('Kirim'));
        await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 60)),
        );
        await t.pumpAndSettle();
        await take('ask-$name');
      }
      await tap(find.bySemanticsLabel('Bantuan darurat 119'));
      await take('dialer');
      s.nav.currentState!.pop();
      await t.pumpAndSettle();
      await tap(find.bySemanticsLabel('Tutup jawaban'));
      d['obstacle'] = issue;
      await kirana('5-blocked');
      d['pending'] = change;
      await kirana('6-replan');
      await tap(find.text('Tinjau perubahan'));
      await take('change');
      await low();
      await take('change-end');
      s.nav.currentState!.pop();
      await t.pumpAndSettle();
      d
        ..['pending'] = null
        ..['obstacle'] = null
        ..['attendance'] = {'by': 'sari'};
      await kirana('7-reported');
      d['verifications'] = [
        {'id': 'x'},
      ];
      await kirana('8-verified');
      d
        ..['verifications'] = []
        ..['attendance'] = null
        ..['consent'] = false;
      await kirana('9-closed');
      expect(read, greaterThan(60));
      debugDisableShadows = true;
    });
  }
}
