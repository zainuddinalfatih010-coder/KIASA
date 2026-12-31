import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiasa_slice/destinations.dart'
    show Book, Sheet, officialBook, officialPortal, officialSheet;
import 'package:material_ui/material_ui.dart';

import 'consumer_test.dart' show VisualSession, fixture;
import 'style_test.dart' show loadFonts;
import 'book_index.dart';

const channel = MethodChannel('id.kiasa/passport');

/// The addresses that the phone was asked to open.
List<String> browser(WidgetTester t, {bool works = true}) {
  final opened = <String>[];
  t.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (c) async {
    if (c.method == 'open') opened.add(c.arguments as String);
    return works;
  });
  addTearDown(
    () => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      null,
    ),
  );
  return opened;
}

Future<void> press(WidgetTester t, String label) async {
  final it = find.text(label).last;
  await t.ensureVisible(it);
  await t.pumpAndSettle();
  await t.tap(it);
  await t.pumpAndSettle();
}

void main() {
  setUpAll(loadFonts);
  WidgetController.hitTestWarningShouldBeFatal = true;
  final catalog = (jsonDecode(bookIndex.readAsStringSync()) as List)
      .cast<Map<String, dynamic>>();

  testWidgets('every topic of the book opens with something to use', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final opened = browser(t);
    final s = VisualSession()..current = fixture();
    expect(catalog, hasLength(397));
    for (final g in catalog) {
      await t.pumpWidget(
        MaterialApp(home: Sheet(s, g, key: ValueKey(g['id']))),
      );
      await t.pumpAndSettle();
      final id = g['id'] as String;
      expect(t.takeException(), isNull, reason: id);
      // A picture from the network is what left these pages empty.
      expect(
        find.byWidgetPredicate((w) => w is Image && w.image is NetworkImage),
        findsNothing,
        reason: id,
      );
      expect(find.textContaining('tidak tersedia.'), findsNothing, reason: id);
      expect(find.text('Berikutnya'), findsOneWidget, reason: id);
      opened.clear();
      await press(t, 'Buka PDF Kemenkes');
      expect(opened, [
        '$officialBook#page=${officialSheet(g['page'])}',
      ], reason: id);
      expect(
        find.text('Di halaman ini'),
        catalog.any((o) => o['page'] == g['page'] && o['id'] != id)
            ? findsOneWidget
            : findsNothing,
        reason: id,
      );
    }
  });

  testWidgets('the arrows pass every page once, front to back', (t) async {
    final s = VisualSession()..current = fixture();
    final pages = {for (final g in catalog) g['page'] as String};
    await t.pumpWidget(
      MaterialApp(
        home: Sheet(s, catalog.firstWhere((g) => g['page'] == 'FRONT')),
      ),
    );
    await t.pumpAndSettle();
    String now() => pages.singleWhere(
      (p) => find
          .text(switch (p) {
            'FRONT' => 'Buku KIA, halaman depan',
            'KDT' => 'Buku KIA, halaman penerbit',
            'BACK' => 'Buku KIA, halaman belakang',
            _ => 'Buku KIA, hlm. $p',
          })
          .evaluate()
          .isNotEmpty,
    );
    final seen = [now()];
    for (var i = 1; i < pages.length; i++) {
      await press(t, 'Berikutnya');
      seen.add(now());
    }
    expect(seen.first, 'FRONT');
    expect(seen[1], 'KDT');
    expect(seen.sublist(2, 157), [for (var i = 1; i <= 155; i++) '$i']);
    expect(seen.last, 'BACK');
    await press(t, 'Berikutnya');
    expect(now(), 'BACK');
    await press(t, 'Sebelumnya');
    expect(now(), '155');
  });

  testWidgets('page 9 leads on, also without a browser', (t) async {
    final s = VisualSession()..current = fixture();
    final opened = browser(t, works: false);
    await t.pumpWidget(
      MaterialApp(
        home: Sheet(s, catalog.firstWhere((g) => g['id'] == 'K24-009-01')),
      ),
    );
    await t.pumpAndSettle();
    expect(find.textContaining('lembar 6 dari 80'), findsOneWidget);
    await press(t, 'Buka Ayo Sehat Kemenkes');
    expect(opened, [officialPortal]);
    expect(find.text(officialPortal), findsOneWidget);
    String? copied;
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (c) async {
        if (c.method == 'Clipboard.setData') copied = c.arguments['text'];
        return null;
      },
    );
    await press(t, 'Salin alamat');
    expect(copied, officialPortal);
    expect(find.text('Salin alamat'), findsNothing);
    await press(t, 'Hal yang dilarang selama kehamilan');
    expect(find.bySemanticsLabel('Kembali'), findsOneWidget);
    // Now it is the other topic, so page 9 lists the first one below.
    expect(find.text('Hal yang dilarang selama kehamilan'), findsOneWidget);
    await press(t, 'Perawatan harian ibu hamil');
    expect(find.text('Hal yang dilarang selama kehamilan'), findsOneWidget);
    expect(find.textContaining('lembar 6 dari 80'), findsOneWidget);
  });

  testWidgets('the index says so when it cannot load', (t) async {
    final s = Offline()..current = fixture();
    await t.pumpWidget(MaterialApp(home: Book(s)));
    await t.pumpAndSettle();
    expect(find.text('Buku belum tersedia'), findsOneWidget);
    s.online = true;
    await press(t, 'Muat kembali');
    expect(find.text('Topik pilihan'), findsOneWidget);
  });

  test('a printed page leads to its sheet of the official file', () {
    expect(
      [
        for (final p in ['FRONT', 'KDT', '1', '2', '9', '155', 'BACK'])
          officialSheet(p),
      ],
      [1, 2, 2, 3, 6, 79, 80],
    );
    // The page ledger is not part of a public copy.
    final ledger = File('../evidence/m3/pages.csv');
    if (!ledger.existsSync()) return;
    final rows = ledger.readAsLinesSync().skip(1).where((l) => l.isNotEmpty);
    expect(rows, hasLength(158));
    for (final row in rows) {
      final cells = row.replaceAll('\ufeff', '').split(',');
      expect(officialSheet(cells[0]), int.parse(cells[2]), reason: row);
    }
  });

  test('nothing points at a file that is not shipped', () async {
    final code = {
      for (final dir in ['lib', '../care-monitor'])
        for (final f in Directory(dir).listSync(recursive: true))
          if (f is File && RegExp(r'\.(dart|js|html|css)$').hasMatch(f.path))
            f.path: f.readAsStringSync(),
    };
    for (final MapEntry(:key, :value) in code.entries) {
      expect(value, isNot(contains('/book/')), reason: key);
      expect(value, isNot(contains('Image.network')), reason: key);
    }
    final bundled = (await AssetManifest.loadFromAssetBundle(rootBundle))
        .listAssets()
        .toSet();
    final all = code.values
        .join('\n')
        .replaceAll(r'${K.folder}', 'assets/kelopak/');
    final named = RegExp(
      r"(?<![\w/])assets/[\w/.-]+\.(?:webp|png|txt|ttf|json)",
    ).allMatches(all).map((m) => m[0]!).toSet();
    expect(named, isNotEmpty);
    for (final n in named) {
      final plain = n
          .replaceFirst(RegExp(r'^assets/assets/'), 'assets/')
          .replaceFirst('/3.0x/', '/');
      expect(bundled, contains(plain));
    }
    for (final n in bundled) {
      expect(
        (await rootBundle.load(n)).lengthInBytes,
        greaterThan(0),
        reason: n,
      );
    }
  });
}

class Offline extends VisualSession {
  bool online = false;
  @override
  Future<List<Map<String, dynamic>>> catalog() async =>
      online ? await super.catalog() : throw const SocketException('offline');
}
