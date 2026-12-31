import 'package:flutter_test/flutter_test.dart';
import 'package:kiasa_slice/destinations.dart';
import 'package:kiasa_slice/ask.dart' show lookup;
import 'package:kiasa_slice/kelopak.dart' show Glyph, K;
import 'package:kiasa_slice/main.dart';
import 'package:kiasa_slice/petal_dock.dart';
import 'package:kiasa_slice/session.dart';
import 'package:kiasa_slice/timeline.dart' show TabPanel;
import 'package:kiasa_slice/warm.dart';
import 'package:material_ui/material_ui.dart';

import 'consumer_test.dart' show boundary, shot;
import 'kirana_test.dart' show Service;
import 'style_test.dart' show loadFonts;

DateTime _at(String day) => DateTime.parse('${day}T00:00:00Z');
String _iso(DateTime d) => d.toIso8601String().substring(0, 10);

/// The account without data, answered like household.cjs does.
class Mother extends Service {
  Mother({super.asOf_}) : super(receipts: 0) {
    state = {...state, ..._empty()};
  }
  Json? kept;
  List<Json> visits = [];
  int? down;
  Json _empty() => {
    'actor': 'sari',
    'own': true,
    'start': true,
    'name': 'Ibu baru',
    'rm': 'Akun contoh',
    'age': null,
    'week': null,
    'days': null,
    'order': null,
    'pending': null,
    'obstacle': null,
    'attendance': null,
    'consent': false,
    'family': false,
    'ancScope': false,
    'permissions': <String, dynamic>{},
    'versions': [],
    'history': [],
    'receipts': [],
    'events': [],
    'entries': [],
    'records': [],
    'reports': [],
    'subjects': [
      {'id': 'M-01', 'kind': 'mother', 'name': 'Ibu baru'},
    ],
  };
  @override
  Future<Json> post(
    String path,
    Json body, {
    Duration limit = Duration.zero,
  }) async {
    if (path == 'login') {
      expect(body['actor'], 'baru');
      expect(body.containsKey('password'), isFalse);
      return super.post(path, body, limit: limit);
    }
    if (path == 'journal') return {'events': visits};
    if (path == 'privacy') {
      return {
        'access': [
          {
            'actor': 'sari',
            'route': 'login',
            'at': '2026-12-14T03:00:00.000Z',
            'rev': 1,
            'subject': null,
            'records': 0,
            'entries': 0,
            'areas': [],
          },
        ],
      };
    }
    if (path != 'change') return super.post(path, body, limit: limit);
    if (down != null) throw down!;
    sent.add((body['action'], body['data']));
    if (body['action'] == 'reset') {
      kept = null;
      state = {...state, ..._empty()};
    } else {
      final d = kept = body['data'] as Json;
      final p = d['pregnancy'] as Json?;
      final now = _at(state['asOf']);
      final days = switch (p?['basis']) {
        'due' => 280 - _at(p!['due']).difference(now).inDays,
        'age' =>
          p!['weeks'] * 7 + p['days'] + now.difference(_at(p['on'])).inDays,
        _ => null,
      };
      var n = 0;
      state = {
        ...state,
        ..._empty(),
        'start': false,
        'week': days == null ? null : days ~/ 7,
        'days': days == null ? null : days % 7,
        'subjects': [
          {'id': 'M-01', 'kind': 'mother', 'name': 'Ibu baru'},
          if (p != null)
            {
              'id': 'P-02',
              'kind': 'pregnancy',
              'parent': 'M-01',
              'state': 'open',
              ...p,
              'datedAt': days == null ? null : p['on'] ?? state['asOf'],
              'datedDays': p['basis'] == 'age'
                  ? p['weeks'] * 7 + p['days']
                  : days,
            },
          for (final c in d['children'])
            {
              'id': c['id'] ?? 'C-0${++n}',
              'kind': 'child',
              'parent': 'M-01',
              ...c as Json,
            },
        ],
      };
    }
    state['rev']++;
    return Json.of(state);
  }
}

void main() {
  setUpAll(loadFonts);
  final asOf = _at('2026-12-14');

  Future<Mother> open(
    WidgetTester t, {
    double w = 390,
    double h = 844,
    double scale = 1,
    bool calm = true,
    double foot = 0,
    String day = '2026-12-14',
    Json? have,
    bool login = true,
  }) async {
    final s = Mother(asOf_: day);
    t.view
      ..physicalSize = Size(w, h)
      ..devicePixelRatio = 1
      ..viewPadding = FakeViewPadding(bottom: foot)
      ..padding = FakeViewPadding(bottom: foot);
    t.platformDispatcher
      ..textScaleFactorTestValue = scale
      ..accessibilityFeaturesTestValue = FakeAccessibilityFeatures(
        disableAnimations: calm,
      );
    addTearDown(() {
      s.dispose();
      t.view.reset();
      t.platformDispatcher
        ..clearTextScaleFactorTestValue()
        ..clearAccessibilityFeaturesTestValue();
    });
    if (login) {
      await s.visit('baru');
      s.timer?.cancel();
      if (have != null) await s.change('household', have);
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
      }
      await precacheImage(const AssetImage('${K.folder}wordmark.webp'), c);
    });
    await t.pumpAndSettle();
    return s;
  }

  FixedExtentScrollController wheel(WidgetTester t, int i) =>
      t
              .widgetList<ListWheelScrollView>(find.byType(ListWheelScrollView))
              .elementAt(i)
              .controller!
          as FixedExtentScrollController;
  Future<void> rest(WidgetTester t) async {
    await t.pump(const Duration(milliseconds: 1000));
    await t.pumpAndSettle();
  }

  Future<void> date(WidgetTester t, DateTime d, int first) async {
    wheel(t, 2).jumpToItem(d.year - first);
    await t.pump();
    wheel(t, 1).jumpToItem(d.month - 1);
    await t.pump();
    wheel(t, 0).jumpToItem(d.day - 1);
    await rest(t);
  }

  Future<void> tap(WidgetTester t, String text) async {
    await t.tap(find.text(text).last);
    await t.pumpAndSettle();
    expect(t.takeException(), isNull, reason: text);
  }

  bool ready(WidgetTester t, String label) =>
      t
          .widget<InkWell>(
            find
                .ancestor(of: find.text(label), matching: find.byType(InkWell))
                .first,
          )
          .onTap !=
      null;
  Finder says(String text) => find.textContaining(text, findRichText: true);
  Art? big(WidgetTester t) {
    final all = t.widgetList<Living>(find.byType(Living)).toList()
      ..sort((a, b) => b.radius.compareTo(a.radius));
    return all.first.look.art;
  }

  Json due(int days, [String now = '2026-12-14']) => {
    'pregnancy': {
      'basis': 'due',
      'due': _iso(_at(now).add(Duration(days: 280 - days))),
    },
    'children': [],
  };
  Json child(String born, [String name = 'Aruna']) => {
    'pregnancy': null,
    'children': [
      {'name': name, 'born': born},
    ],
  };

  for (final (w, h, scale) in [(390.0, 844.0, 1.0), (320.0, 640.0, 1.3)]) {
    final tag = w == 390 ? '' : '-320';
    testWidgets('Her first data, $w at $scale', (t) async {
      final s = await open(t, w: w, h: h, scale: scale);
      expect(find.byType(PetalDock), findsNothing);
      await shot(t, 'awal-1-siapa$tag');
      expect(ready(t, 'Lanjut'), isFalse);
      await tap(t, 'Aku sedang hamil');
      await tap(t, 'Anakku sudah lahir');
      await shot(t, 'awal-2-siapa-dua$tag');
      await tap(t, 'Lanjut');
      expect(says('Putar sampai tanggalnya pas.'), findsOneWidget);
      expect(ready(t, 'Lanjut'), isFalse);
      await shot(t, 'awal-3-tanggal-kosong$tag');

      await date(t, _at('2027-04-02'), 2026);
      expect(big(t), Art.minggu24);
      expect(says('Ini perkiraan. Ilustrasinya'), findsOneWidget);
      expect(ready(t, 'Lanjut'), isTrue);
      await shot(t, 'awal-4-tanggal$tag');
      // Too far, passed a little, passed long ago.
      await date(t, _at('2027-10-10'), 2026);
      expect(says('Lebih dari 40 minggu lagi'), findsOneWidget);
      expect(ready(t, 'Lanjut'), isFalse);
      await shot(t, 'awal-4-jauh$tag');
      await date(t, _at('2026-12-09'), 2026);
      expect(says('Perkiraannya sudah lewat.'), findsOneWidget);
      expect(ready(t, 'Lanjut'), isTrue);
      await shot(t, 'awal-4-lewat$tag');
      // The whole message stands inside its box, also the part to press.
      final words = t.getRect(says('Perkiraannya sudah lewat.'));
      final box = t.getRect(
        find
            .ancestor(
              of: says('Perkiraannya sudah lewat.'),
              matching: find.byType(Container),
            )
            .first,
      );
      expect(words.top, greaterThanOrEqualTo(box.top));
      expect(words.bottom, lessThanOrEqualTo(box.bottom));
      await date(t, _at('2026-11-04'), 2026);
      expect(says('Tanggalnya sudah lama lewat.'), findsOneWidget);
      expect(says('Anakku sudah lahir'), findsOneWidget);
      expect(ready(t, 'Lanjut'), isFalse);

      await tap(t, w == 390 ? 'Umur hamil' : 'Umur');
      expect(says('Putar sampai umur waktu diperiksa.'), findsOneWidget);
      wheel(t, 0).jumpToItem(24);
      wheel(t, 1).jumpToItem(3);
      wheel(t, 2).jumpToItem(4);
      await rest(t);
      expect(says('Perkiraan lahir 29 Maret 2027.'), findsOneWidget);
      await shot(t, 'awal-5-umur$tag');
      wheel(t, 0).jumpToItem(40);
      await rest(t);
      expect(says('Lebih dari 40 minggu. Cek umurnya.'), findsOneWidget);
      expect(ready(t, 'Lanjut'), isFalse);
      await tap(t, 'Belum tahu');
      expect(says('Tanyakan waktu kontrol, lalu isi'), findsOneWidget);
      expect(ready(t, 'Lanjut'), isTrue);
      await shot(t, 'awal-6-belum-tahu$tag');
      await tap(t, w == 390 ? 'Perkiraan lahir' : 'Tanggal');
      await date(t, _at('2027-04-02'), 2026);
      await tap(t, 'Lanjut');

      // The child: a name that is typed while the page moves for the keyboard.
      expect(says('Putar sampai tanggal lahirnya pas.'), findsOneWidget);
      await shot(t, 'awal-7-anak-kosong$tag');
      await date(t, _at('2026-12-20'), 2018);
      expect(says('Tanggalnya belum sampai.'), findsOneWidget);
      await date(t, _at('2020-12-01'), 2018);
      expect(says('Tinggal nama panggilannya.'), findsOneWidget);
      expect(big(t), Art.aruna);
      await t.tap(find.byType(TextField));
      await t.pump();
      t.view.viewInsets = FakeViewPadding(bottom: h < 700 ? 250 : 290);
      await t.pumpAndSettle();
      for (final part in ['A', 'Ar', 'Aruna']) {
        t.testTextInput.updateEditingValue(TextEditingValue(text: part));
        await t.pumpAndSettle();
        expect(t.testTextInput.isVisible, isTrue, reason: part);
      }
      expect(find.text('Simpan nama'), findsOneWidget);
      final b = t.getRect(find.text('Simpan nama'));
      expect(b.bottom, lessThan(h - (h < 700 ? 250 : 290)));
      await shot(t, 'awal-8-ketik$tag');
      await tap(t, 'Simpan nama');
      t.view.viewInsets = FakeViewPadding.zero;
      await t.pumpAndSettle();
      expect(says('Aruna lahir 1 Desember 2020.'), findsOneWidget);
      await shot(t, 'awal-9-anak$tag');
      await tap(t, 'Lanjut');

      expect(find.text('Hamil 24 minggu 3 hari'), findsOneWidget);
      expect(find.text('Aruna, 6 tahun'), findsOneWidget);
      await shot(t, 'awal-10-cek$tag');
      await tap(t, 'Tambah anak');
      await date(t, _at('2024-02-29'), 2018);
      await t.enterText(find.byType(TextField), 'Bima 2');
      await rest(t);
      expect(says('pakai huruf saja'), findsOneWidget);
      expect(ready(t, 'Lanjut'), isFalse);
      await t.enterText(find.byType(TextField), 'Bima');
      await rest(t);
      expect(says('Bima lahir 29 Februari 2024.'), findsOneWidget);
      // The 29th becomes the 28th in a year that has none.
      wheel(t, 2).jumpToItem(2023 - 2018);
      await rest(t);
      expect(t.takeException(), isNull);
      expect(says('Bima lahir 28 Februari 2023.'), findsOneWidget);
      await tap(t, 'Lanjut');
      expect(find.text('Bima, 3 tahun 9 bulan'), findsOneWidget);
      await shot(t, 'awal-11-cek-tiga$tag');

      // A refused save keeps everything she entered.
      s.down = 409;
      await tap(t, 'Masuk ke Beranda');
      expect(find.text('Bima, 3 tahun 9 bulan'), findsOneWidget);
      expect(s.error, isNotNull);
      expect(find.text(s.error!), findsOneWidget);
      await shot(t, 'awal-12-gagal$tag');
      // Without a connection she signs in again and finds it all there.
      s.down = 500;
      await tap(t, 'Masuk ke Beranda');
      expect(find.byType(SignIn), findsOneWidget);
      s.down = null;
      await s.visit('baru');
      s.timer?.cancel();
      await t.pumpAndSettle();
      for (var i = 0; i < 4; i++) {
        await tap(t, 'Lanjut');
        if (find.text('Sudah benar?').evaluate().isNotEmpty) break;
      }
      expect(find.text('Hamil 24 minggu 3 hari'), findsOneWidget);
      expect(find.text('Bima, 3 tahun 9 bulan'), findsOneWidget);
      await tap(t, 'Masuk ke Beranda');
      expect(s.sent.last.$1, 'household');
      expect(s.sent.last.$2, {
        'pregnancy': {'basis': 'due', 'due': '2027-04-02'},
        'children': [
          {'name': 'Aruna', 'born': '2020-12-01'},
          {'name': 'Bima', 'born': '2023-02-28'},
        ],
      });
      expect(find.byType(PetalDock), findsOneWidget);
      expect(find.byType(Begin), findsNothing);
      expect(find.text('Belum ada jadwal kontrol'), findsOneWidget);
      expect(big(t), Art.minggu24);
      await shot(t, 'awal-13-beranda$tag');
      s.selectSubject('C-02');
      await t.pumpAndSettle();
      expect(find.text('Catatan Bima tampil di sini.'), findsOneWidget);
      await shot(t, 'awal-14-beranda-anak$tag');
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('Back goes one step and keeps what she entered', (t) async {
    final s = await open(t);
    await tap(t, 'Aku sedang hamil');
    await tap(t, 'Lanjut');
    await date(t, _at('2027-04-02'), 2026);
    await tap(t, 'Lanjut');
    expect(find.text('Sudah benar?'), findsOneWidget);
    Future<void> back() async {
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
    }

    await back();
    expect(find.text('Kapan perkiraan lahirnya?'), findsOneWidget);
    expect(wheel(t, 1).selectedItem, 3);
    await back();
    expect(find.text('Siapa yang mau dicatat?'), findsOneWidget);
    // "Ubah" goes there and straight back.
    await tap(t, 'Lanjut');
    await tap(t, 'Lanjut');
    await tap(t, 'Ubah');
    await tap(t, 'Lanjut');
    expect(find.text('Sudah benar?'), findsOneWidget);
    await back();
    await back();
    await back();
    expect(find.byType(SignIn), findsOneWidget);
    expect((s.draft, s.current), (null, null));
  });

  testWidgets('A passed date can become a child', (t) async {
    final s = await open(t);
    await tap(t, 'Aku sedang hamil');
    await tap(t, 'Lanjut');
    await date(t, _at('2026-12-05'), 2026);
    await t.tap(says('Anakku sudah lahir'));
    await t.pumpAndSettle();
    expect(find.text('Kapan anakmu lahir?'), findsOneWidget);
    await date(t, _at('2026-12-05'), 2018);
    await t.enterText(find.byType(TextField), 'Bima');
    await rest(t);
    await tap(t, 'Lanjut');
    expect(find.text('Bima, 9 hari'), findsOneWidget);
    await tap(t, 'Masuk ke Beranda');
    expect(s.sent.last.$2['pregnancy'], isNull);
    expect(s.subject, 'C-01');
    expect(big(t), Art.arunaLahir);
  });

  testWidgets('The bubble on Home follows every age', (t) async {
    final s = await open(t, have: due(171));
    for (final (days, art, text) in [
      (0, Art.minggu00, '0 minggu 0 hari'),
      (13, Art.minggu00, '1 minggu 6 hari'),
      (14, Art.minggu02, '2 minggu 0 hari'),
      (3 * 7 + 6, Art.minggu03, '3 minggu 6 hari'),
      (4 * 7, Art.minggu04, '4 minggu 0 hari'),
      (15 * 7, Art.minggu15, '15 minggu'),
      (24 * 7 + 3, Art.minggu24, '24 minggu'),
      (39 * 7 + 6, Art.minggu39, '39 minggu 6 hari'),
      (280, Art.minggu40, '40 minggu 0 hari'),
      (285, Art.minggu40, 'Lewat 5 hari'),
    ]) {
      await s.change('household', due(days));
      await rest(t);
      expect(big(t), art, reason: '$days');
      expect(
        t.getSemantics(find.byKey(const ValueKey('arc'))).value,
        contains(text),
      );
      await shot(t, 'umur-hamil-$days');
      expect(t.takeException(), isNull);
    }
    await s.change('household', {
      'pregnancy': {'basis': 'unknown'},
      'children': [],
    });
    await rest(t);
    expect(find.text('Umur belum diisi'), findsOneWidget);
    await shot(t, 'umur-hamil-belum');
    for (final (born, art) in [
      ('2026-12-10', Art.arunaLahir),
      ('2026-08-10', Art.aruna4Bulan),
      ('2026-03-10', Art.aruna9Bulan),
      ('2025-12-10', Art.aruna12Bulan),
      ('2024-12-10', Art.aruna2Tahun),
      ('2023-12-10', Art.aruna3Tahun),
      ('2022-12-10', Art.aruna4Tahun),
      ('2020-12-01', Art.aruna),
      ('2019-10-01', Art.anak7Tahun),
      ('2014-10-01', Art.anak10Tahun),
    ]) {
      await s.change('household', child(born));
      await rest(t);
      expect(big(t), art, reason: born);
      await shot(t, 'umur-anak-$born');
      expect(t.takeException(), isNull);
    }
  });

  testWidgets('Profile changes one date and adds a child', (t) async {
    final s = await open(t, have: due(171));
    await t.tap(find.byKey(const ValueKey('tab4')));
    await t.pumpAndSettle();
    await shot(t, 'profil-1');
    await tap(t, 'Ubah');
    expect(find.text('Ubah perkiraan lahir'), findsOneWidget);
    expect(wheel(t, 0).selectedItem, 1);
    await shot(t, 'profil-2-ubah');
    await date(t, _at('2027-06-07'), 2026);
    await tap(t, 'Simpan');
    expect(s.age, 280 - _at('2027-06-07').difference(asOf).inDays);
    expect(find.byType(Begin), findsNothing);
    await t.ensureVisible(find.text('Tambah anak'));
    await t.pumpAndSettle();
    await tap(t, 'Tambah anak');
    await date(t, _at('2020-12-01'), 2018);
    await t.enterText(find.byType(TextField), 'Aruna');
    await rest(t);
    await tap(t, 'Simpan');
    expect(s.children.single['name'], 'Aruna');
    expect(s.pregnant, isTrue);
    await shot(t, 'profil-3-dua');
  });

  testWidgets('Every tab and page opens without a visit', (t) async {
    for (final have in [
      due(171),
      due(36 * 7),
      child('2020-12-01'),
      {
        'pregnancy': {'basis': 'unknown'},
        'children': [],
      },
    ]) {
      final s = await open(t, w: 320, h: 640, scale: 1.3, have: have);
      final kind = '${s.subject}${s.age}';
      for (final i in [1, 2, 3, 4, 0]) {
        await t.tap(find.byKey(ValueKey('tab$i')));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull, reason: '$kind tab $i');
        await shot(t, 'tab-$kind-$i');
      }
      openBook(t.element(find.byType(PetalDock)), s);
      await t.pumpAndSettle();
      expect(t.takeException(), isNull, reason: '$kind book');
      await shot(t, 'tab-$kind-buku');
      expect(says('Catatan minggu ke-24'), findsNothing);
      if (s.pregnant) {
        final lead = switch (s.age) {
          null => 'Perawatan harian ibu hamil',
          > 196 => 'Perubahan pada trimester III',
          _ => 'Perubahan pada trimester II',
        };
        expect(find.text(lead), findsOneWidget);
      }
      expect(s.actions.toSet(), {'household'});
      await t.pumpWidget(const SizedBox());
    }
  });

  testWidgets('Her pages are as complete as those of Sari', (t) async {
    Finder icon(String title) => find.descendant(
      of: find.ancestor(of: find.text(title), matching: find.byType(InkWell)),
      matching: find.byWidgetPredicate(
        (w) => w is Icon || w is Glyph || w is Picture,
      ),
    );
    for (final (have, name, chip) in [
      (due(171), 'hamil', 'Trimester II?'),
      (due(220), 'akhir', 'Trimester III?'),
      (child('2020-12-01'), 'anak', 'Imunisasi?'),
      (
        {
          'pregnancy': {'basis': 'unknown'},
          'children': [],
        },
        'belum',
        'Perawatan harian?',
      ),
    ]) {
      for (final (w, h, scale) in [(390.0, 844.0, 1.0), (320.0, 640.0, 1.3)]) {
        final tag = w == 390 ? name : '$name-320';
        final s = await open(t, w: w, h: h, scale: scale, have: have);
        Future<void> go(int i) async {
          await t.tap(find.byKey(ValueKey('tab$i')));
          await t.pumpAndSettle();
        }

        await shot(t, 'lengkap-$tag-0');
        for (final title in [
          s.onChild ? 'Jurnal Aruna' : 'Jurnal ibu',
          'Care Passport',
          if (s.onChild) 'Buku KIA',
        ]) {
          expect(icon(title), findsWidgets, reason: '$tag $title');
        }
        await t.ensureVisible(find.text('Care Passport'));
        await t.pumpAndSettle();
        await shot(t, 'lengkap-$tag-0b');
        await go(1);
        expect(icon('Buku KIA'), findsWidgets, reason: tag);
        await shot(t, 'lengkap-$tag-1');
        await go(2);
        expect(find.text('Belum ada jadwal kontrol'), findsOneWidget);
        // Every offer leads somewhere.
        final offers = [
          if (!s.onChild) 'Catat tekanan darah',
          'Baca Buku KIA',
          'Siapkan Care Passport',
        ];
        for (final title in offers) {
          expect(icon(title), findsWidgets, reason: '$tag $title');
        }
        await shot(t, 'lengkap-$tag-2');
        if (w == 390) expect(find.text(chip), findsOneWidget);
        await t.ensureVisible(find.text('Siapkan Care Passport'));
        await t.pumpAndSettle();
        await t.tap(find.text('Siapkan Care Passport'));
        await t.pumpAndSettle();
        expect(find.text('Belum ada jadwal kontrol'), findsNothing);
        // No records yet, so the page leads to where they begin.
        expect(icon('Belum ada catatan'), findsWidgets, reason: tag);
        await shot(t, 'lengkap-$tag-passport');
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
        await go(3);
        await shot(t, 'lengkap-$tag-3');
        expect(t.takeException(), isNull, reason: tag);
        await t.pumpWidget(const SizedBox());
      }
    }
  });

  testWidgets('A visit the clinic books reaches every page of a new mother', (
    t,
  ) async {
    for (final (w, h, scale) in [(390.0, 844.0, 1.0), (320.0, 640.0, 1.3)]) {
      final tag = w == 390 ? 'jadwal' : 'jadwal-320';
      final s = await open(t, w: w, h: h, scale: scale, have: due(171));
      Future<void> go(int i) async {
        await t.tap(find.byKey(ValueKey('tab$i')));
        await t.pumpAndSettle();
      }

      // Without her permission the clinic cannot book, and Kirana says so.
      await go(2);
      expect(find.textContaining('setelah kamu beri izin'), findsOneWidget);
      await t.ensureVisible(find.text('Atur izin berbagi'));
      await t.pumpAndSettle();
      await tap(t, 'Atur izin berbagi');
      expect(find.text('Izin berbagi'), findsWidgets);

      Json draft(String at) => {
        'digest': 'd1',
        'plan': {
          'id': 'p1',
          'version': 1,
          'provider': 'rules',
          'subject': 'P-02',
          'scenario': 'alone',
          'familyVersion': s.data['familyVersion'],
          'expires': DateTime.now()
              .add(const Duration(minutes: 15))
              .millisecondsSinceEpoch,
          'tasks': [
            {'owner': 'sari', 'action': 'confirm_time'},
          ],
          'schedule': {'at': at},
          'steps': [
            {
              'tool': 'read_appointment',
              'result': {
                'waktu': '2027-01-01T08:15:00+07:00',
                'fasilitas': 'Melati',
                'versiInstruksi': 2,
              },
            },
          ],
        },
      };
      Future<void> put(Json change) async {
        s.state = {...s.state, ...change, 'rev': s.state['rev'] + 1};
        await s.refresh();
        await t.pumpAndSettle();
      }

      await put({
        'consent': true,
        'order': {
          'id': 'ORD-01',
          'version': 2,
          'subject': 'P-02',
          'site': 'Melati',
          'author': 'ratih',
          'text': 'Konfirmasi waktu kunjungan.',
          'visit': '2027-01-01T08:15:00+07:00',
        },
        'pending': draft('2026-12-31T20:00:00+07:00'),
      });
      void clean(String page) {
        for (final wrong in [
          '17 Des',
          '09.00',
          'Sari',
          'kedua',
          'ORD-',
          'P-02',
          ' v1',
          ' v2',
        ]) {
          expect(
            find.textContaining(wrong),
            findsNothing,
            reason: '$tag $page',
          );
        }
        expect(t.takeException(), isNull, reason: '$tag $page');
      }

      await go(0);
      expect(find.byKey(const ValueKey('visit')), findsOneWidget);
      expect(find.text('18 hari lagi'), findsOneWidget);
      expect(find.textContaining('1 Jan'), findsWidgets);
      clean('beranda');
      await shot(t, '$tag-0');
      await go(1);
      expect(find.text('Kontrol kehamilan'), findsOneWidget);
      expect(find.text('08.15'), findsOneWidget);
      clean('kalender');
      await t.ensureVisible(find.text('Kontrol kehamilan'));
      await t.pumpAndSettle();
      await shot(t, '$tag-1');
      await go(2);
      expect(find.text('Rencanamu siap.'), findsOneWidget);
      clean('kirana');
      await shot(t, '$tag-2');
      await t.ensureVisible(find.text('Tinjau & setujui'));
      await t.pumpAndSettle();
      await tap(t, 'Tinjau & setujui');
      clean('tinjau');
      await shot(t, '$tag-3');
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      await put({
        'receipts': [
          {
            'approved': '2026-12-14',
            'plan': draft('2026-12-31T20:00:00+07:00')['plan'],
          },
        ],
        'pending': null,
        'reminder': {'at': '2026-12-31T20:00:00+07:00'},
      });
      await t.ensureVisible(find.text('Laporkan kehadiran'));
      await t.pumpAndSettle();
      await tap(t, 'Laporkan kehadiran');
      expect(find.text('Kontrol · 1 Jan 2027'), findsOneWidget);
      clean('hadir');
      await t.pumpWidget(const SizedBox());
    }
  });

  testWidgets('The access log names her, not Sari', (t) async {
    await open(t, have: due(171));
    await t.tap(find.byKey(const ValueKey('tab4')));
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Riwayat akses'));
    await t.pumpAndSettle();
    await t.tap(find.text('Riwayat akses'));
    await t.pumpAndSettle();
    expect(find.text('Ibu · Masuk'), findsOneWidget);
    expect(find.textContaining('Sari'), findsNothing);
  });

  testWidgets('What Kirana suggests has an answer in the book', (t) async {
    for (final (question, isChild) in [
      ('Perawatan harian?', false),
      ('Trimester II?', false),
      ('Trimester III?', false),
      ('Perkembangan anak?', true),
      ('Imunisasi?', true),
    ]) {
      final s = await open(
        t,
        have: isChild
            ? child('2020-12-01')
            : due(question.length > 13 ? 220 : 171),
      );
      expect(
        lookup(await s.catalog(), question, most: 3),
        isNotEmpty,
        reason: question,
      );
      await t.pumpWidget(const SizedBox());
    }
  });

  testWidgets('"Ibu baru" signs in to the empty account', (t) async {
    final s = await open(t, login: false, calm: false);
    await shot(t, 'pintu-1');
    // One press, no password.
    await t.tap(find.text('Coba data contoh'));
    await t.pumpAndSettle();
    await t.tap(find.text('Ibu baru'));
    var last = 0;
    await t.pump();
    s.timer?.cancel();
    for (final ms in [0, 80, 160, 260, 360, 460]) {
      await t.pump(Duration(milliseconds: ms - last));
      last = ms;
      await shot(t, 'pintu-3-${'$ms'.padLeft(3, '0')}');
      expect(t.takeException(), isNull);
    }
    await t.pumpAndSettle();
    expect(find.text('Siapa yang mau dicatat?'), findsOneWidget);

    // Forward, then on to Home: the bubble lies on its place before it fades.
    await tap(t, 'Aku sedang hamil');
    await t.tap(find.text('Lanjut'));
    last = 0;
    await t.pump();
    for (final ms in [60, 140, 220, 320, 420]) {
      await t.pump(Duration(milliseconds: ms - last));
      last = ms;
      await shot(t, 'pintu-4-${'$ms'.padLeft(3, '0')}');
    }
    await t.pumpAndSettle();
    await date(t, _at('2027-04-02'), 2026);
    await tap(t, 'Lanjut');
    await t.tap(find.text('Masuk ke Beranda'));
    await t.pump();
    await t.pump();
    last = 0;
    for (final ms in [0, 80, 160, 260, 360, 450, 520]) {
      await t.pump(Duration(milliseconds: ms - last));
      last = ms;
      await shot(t, 'pintu-5-${'$ms'.padLeft(3, '0')}');
      expect(t.takeException(), isNull);
      if (ms == 450) {
        final two = find.byWidgetPredicate(
          (e) => e is Bubble && e.radius > 100,
        );
        final a = t.getRect(two.at(0)), b = t.getRect(two.at(1));
        expect((a.center - b.center).distance, lessThan(.5));
        expect(a.width, closeTo(b.width, .5));
        expect(find.byType(TabPanel), findsWidgets);
      }
    }
    await t.pumpAndSettle();
    expect(find.byType(Begin), findsNothing);
  });

  for (final (w, h, scale) in [
    (390.0, 844.0, 1.0),
    (320.0, 640.0, 1.3),
    (320.0, 480.0, 1.3),
    (412.0, 915.0, 2.0),
    (844.0, 390.0, 1.0),
    (1280.0, 800.0, 1.0),
  ]) {
    testWidgets('Every step fits and can be read, $w x $h at $scale', (
      t,
    ) async {
      final handle = t.ensureSemantics();
      await open(t, w: w, h: h, scale: scale, foot: 24);
      Future<void> check(String step) async {
        expect(t.takeException(), isNull, reason: step);
        await expectLater(t, meetsGuideline(androidTapTargetGuideline));
        await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
      }

      Future<void> press(String text) async {
        await t.ensureVisible(find.text(text).last);
        await t.pumpAndSettle();
        await tap(t, text);
      }

      await check('siapa');
      await press('Aku sedang hamil');
      await press('Anakku sudah lahir');
      await press('Lanjut');
      await check('hamil');
      await date(t, _at('2027-04-02'), 2026);
      expect(find.semantics.byLabel('Bulan'), findsOne);
      await press('Lanjut');
      await date(t, _at('2020-12-01'), 2018);
      await t.enterText(find.byType(TextField), 'Aruna');
      await rest(t);
      await check('anak');
      await press('Lanjut');
      await check('cek');
      expect(find.text('Aruna, 6 tahun'), findsOneWidget);
      handle.dispose();
    });
  }

  Json saved(String id, String component, List<(String, String)> lines) => {
    'id': id,
    'component': component,
    'subject': 'P-02',
    'by': 'sari',
    'origin': 'self_report',
    'label': 'Rencana persalinan',
    'at': '2026-12-14T03:00:00.000Z',
    'payload': {'i0': 'yes', 'estimatedDate': '2026-12-20'},
    'lines': [
      for (final (l, v) in lines) {'label': l, 'value': v},
    ],
  };

  testWidgets('An unknown date opens on the date, not on Belum tahu', (
    t,
  ) async {
    await open(
      t,
      have: {
        'pregnancy': {'basis': 'unknown'},
        'children': [],
      },
    );
    await t.ensureVisible(find.text('Isi perkiraan lahir'));
    await tap(t, 'Isi perkiraan lahir');
    expect(says('Putar sampai tanggalnya pas.'), findsOneWidget);
    expect(find.byType(ListWheelScrollView), findsNWidgets(3));
  });

  testWidgets('Trimester III offers the birth plan', (t) async {
    await open(t, have: due(28 * 7 - 1));
    expect(find.text('Siapkan persalinan'), findsNothing);
  });
  for (final days in [28 * 7, 280]) {
    testWidgets('Birth plan at day $days', (t) async {
      final s = await open(t, have: due(days));
      expect(find.text('Siapkan persalinan'), findsOneWidget);
      expect(s.scheduled, isFalse);
    });
  }

  testWidgets('Her journal shows what she wrote about the pregnancy', (
    t,
  ) async {
    final s = await open(t, have: due(280));
    s.data['records'] = [
      saved('r1', 'K24-018-01', [('Fasilitas persalinan disiapkan', 'Ya')]),
    ];
    s.notify();
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Jurnal ibu'));
    await tap(t, 'Jurnal ibu');
    expect(find.text('Kehamilan ini'), findsWidgets);
    expect(find.text('Data ibu'), findsOneWidget);
    await tap(t, 'Data ibu');
    expect(find.text('Belum ada catatan'), findsOneWidget);
  });

  testWidgets('A new passport without records asks for one first', (t) async {
    await open(t, have: due(280));
    await t.ensureVisible(find.text('Care Passport'));
    await tap(t, 'Care Passport');
    expect(find.text('Belum ada catatan'), findsOneWidget);
    expect(says('Maksimal 30'), findsNothing);
    expect(find.text('Pilih catatan dulu'), findsOneWidget);
  });

  testWidgets('A draft passport can be reviewed at once', (t) async {
    final s = await open(t, have: due(170));
    s.visits = [
      for (final day in ['2026-11-30', '2026-11-16'])
        {
          'id': day,
          'date': day,
          'self': false,
          'title': 'Pemeriksaan kehamilan',
          'at': '${day}T03:00:00Z',
          'basis': 'Pemeriksaan',
          'by': 'ratih',
          'site': 'Melati',
          'lines': [],
        },
    ];
    s.state = {...s.state, ...Service(pending: true).state};
    s.current = Json.of(s.state);
    s.notify();
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('tab2')));
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Draf Care Passport'));
    await tap(t, 'Draf Care Passport');
    expect(find.text('Pilih catatan dulu'), findsNothing);
    expect(find.text('Tinjau pilihan · 2'), findsOneWidget);
  });

  for (final (w, h, scale, foot) in [
    (393.0, 851.0, 1.0, 48.0),
    (393.0, 851.0, 1.15, 48.0),
    (393.0, 730.0, 1.0, 48.0),
  ]) {
    testWidgets('The questions stay, $w x $h at $scale', (t) async {
      final s = await open(
        t,
        w: w,
        h: h,
        scale: scale,
        foot: foot,
        have: due(170),
      );
      s.state = {...s.state, ...Service(pending: true).state};
      s.current = Json.of(s.state);
      s.notify();
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('tab2')));
      await t.pumpAndSettle();
      expect(find.text('Tinjau & setujui'), findsOneWidget);
      await shot(t, 'tuntas-kirana-${h.toInt()}-$scale');
      expect(find.text('Tensiku terakhir?').hitTestable(), findsOneWidget);
      // A short screen keeps the main button there, with the field behind it.
      expect(
        h < 800
            ? find.bySemanticsLabel('Tanya atau minta sesuatu')
            : find.byType(TextField).hitTestable(),
        findsOneWidget,
      );
      expect(t.takeException(), isNull);
    });
  }
}
