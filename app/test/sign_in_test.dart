import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kiasa_slice/destinations.dart';
import 'package:kiasa_slice/kelopak.dart';
import 'package:kiasa_slice/main.dart';
import 'package:kiasa_slice/petal_dock.dart';
import 'package:kiasa_slice/session.dart' show Json;
import 'package:kiasa_slice/warm.dart';
import 'package:material_ui/material_ui.dart';

import 'consumer_test.dart' show boundary, shot;
import 'kirana_test.dart' show Service;
import 'style_test.dart' show loadFonts;

/// The real sign-in code, with a server that answers when the test says so.
class Door extends Service {
  Door() : super(receipts: 0, pending: true);
  int tries = 0;
  String? asked;
  Completer<int>? answer;
  @override
  Future<Json> post(
    String path,
    Json body, {
    Duration limit = Duration.zero,
  }) async {
    if (path == 'login') {
      tries++;
      asked = [body['actor'], body['password'], ?body['as']].join(' ');
      final status = await (answer = Completer<int>()).future;
      if (status != 200) throw status;
    }
    return super.post(path, body, limit: limit);
  }

  Future<void> say(WidgetTester t, int status) async {
    answer!.complete(status);
    await t.pump();
    timer?.cancel();
  }
}

void main() {
  setUpAll(loadFonts);
  const wrong = 'Akun atau kata sandi belum sesuai.';
  Rect rect(WidgetTester t, String label) =>
      t.getRect(find.bySemanticsLabel(label).first);
  final button = find.text('Masuk');
  final account = find.byKey(const ValueKey('akun'));
  final secret = find.byKey(const ValueKey('sandi'));
  Future<void> fill(WidgetTester t, String who) async {
    await t.enterText(account, who);
    await t.enterText(secret, 'contoh-sandi');
    await t.pump();
  }

  Future<Door> open(
    WidgetTester t,
    double w,
    double h, {
    double scale = 1,
    bool calm = false,
    double foot = 0,
  }) async {
    final s = Door();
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
    await t.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: KiasaSlice(session: s),
      ),
    );
    final c = t.element(find.byType(SignIn));
    await t.runAsync(() async {
      await precacheImage(AssetImage(Art.bayi.asset), c);
      await precacheImage(const AssetImage('${K.folder}wordmark.webp'), c);
    });
    return s;
  }

  for (final (w, h, scale) in [
    (390.0, 844.0, 1.0),
    (320.0, 640.0, 1.3),
    (412.0, 915.0, 2.0),
    (320.0, 480.0, 1.3),
    (844.0, 390.0, 1.0),
    (1280.0, 800.0, 1.0),
  ]) {
    testWidgets('Every sign-in state keeps its button, $w x $h at $scale', (
      t,
    ) async {
      final s = await open(t, w, h, scale: scale, calm: true, foot: 24);
      await t.pumpAndSettle();
      Future<void> check(double keyboard, String state) async {
        t.view.viewInsets = FakeViewPadding(bottom: keyboard);
        await t.pumpAndSettle();
        expect(t.takeException(), isNull, reason: state);
        final b = t.getRect(
          find
              .ancestor(
                of: find.textContaining(
                  RegExp('^(Masuk|Menghubungkan…|Menyiapkan layanan…)\$'),
                ),
                matching: find.byType(InkWell),
              )
              .first,
        );
        expect(b.height, greaterThanOrEqualTo(53.9), reason: state);
        expect(b.bottom, lessThanOrEqualTo(h - keyboard), reason: state);
        expect(b.top, greaterThan(0), reason: state);
        // The name stands in the middle of the tab and touches nothing. Where
        // a low screen has no room for it, the fields keep theirs.
        final logo = find.bySemanticsLabel('Kiasa');
        if (logo.evaluate().isEmpty) {
          expect(h, lessThan(700), reason: state);
          return;
        }
        final mark = t.getRect(logo.first);
        expect(mark.center.dx, closeTo(w / 2, .6), reason: state);
        expect(mark.top, greaterThan(0), reason: state);
        expect(mark.bottom, lessThan(t.getRect(account).top), reason: state);
        // The picture leaves when there is no room at all.
        final baby = find.byType(Living);
        if (baby.evaluate().isNotEmpty) {
          expect(mark.overlaps(t.getRect(baby)), isFalse, reason: state);
        }
      }

      for (final keyboard in [0.0, h < 500 ? 180.0 : 290.0]) {
        s
          ..error = null
          ..notify();
        await check(keyboard, 'open $keyboard');
        await shot(t, 'ukuran-${w.toInt()}x${h.toInt()}-${keyboard.toInt()}');
        for (final m in [
          wrong,
          'Terlalu banyak percobaan. Coba lagi nanti.',
          'Koneksi terputus. Masuk kembali untuk memeriksa status.',
        ]) {
          s
            ..error = m
            ..notify();
          await check(keyboard, '$m $keyboard');
          await shot(
            t,
            'ukuran-${w.toInt()}x${h.toInt()}-${keyboard.toInt()}-pesan',
          );
          expect(find.text(m), findsOneWidget);
        }
        s
          ..error = null
          ..busy = s.waking = true
          ..notify();
        await check(keyboard, 'waking $keyboard');
        expect(find.text('Menyiapkan layanan…'), findsOneWidget);
        s
          ..busy = s.waking = false
          ..notify();
      }
      t.view.viewInsets = FakeViewPadding.zero;
      await t.pumpAndSettle();
      await expectLater(t, meetsGuideline(androidTapTargetGuideline));
      await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
    });
  }

  testWidgets('The sign-in page follows the drawn positions', (t) async {
    await open(t, 390, 844, calm: true);
    await t.pumpAndSettle();
    final baby = t.getRect(find.byType(Living));
    expect(baby.center.dx, closeTo(195, .5));
    expect(baby.center.dy, closeTo(269.9, 1.5));
    expect(baby.width, closeTo(244, .5));
    expect(t.getRect(account).top, closeTo(515, 1.5));
    expect(t.getRect(secret).top, closeTo(576, 1.5));
    // The words she types start right under their title.
    for (final (field, title) in [
      (account, 'Nama akun'),
      (secret, 'Kata sandi'),
    ]) {
      final typed = t.getRect(
        find.descendant(of: field, matching: find.byType(EditableText)),
      );
      expect(t.getRect(find.text(title).last).left, closeTo(typed.left, .6));
    }
    t.view.viewInsets = const FakeViewPadding(bottom: 290);
    await t.pumpAndSettle();
    final small = t.getRect(find.byType(Living));
    expect(small.center.dx, closeTo(195, .5));
    expect(small.center.dy, closeTo(118, 1.5));
    expect(small.width, closeTo(176, .5));
    expect(t.getRect(secret).top, closeTo(402, 1.5));
    expect(rect(t, 'Kiasa').overlaps(small), isFalse);
  });

  testWidgets('Sign-in opens, refuses once and turns into Home', (t) async {
    final s = await open(t, 390, 844);
    for (final ms in [150, 150, 200, 200, 300]) {
      await t.pump(Duration(milliseconds: ms));
      await shot(t, 'masuk-1-buka-${t.binding.clock.now().millisecond}');
    }
    await t.pumpAndSettle();

    // Typing with a real field, then two quick presses send one request.
    await t.tap(account);
    await t.enterText(account, ' Sari ');
    await t.testTextInput.receiveAction(TextInputAction.next);
    await t.pump();
    expect(t.widget<TextField>(secret).focusNode!.hasFocus, isTrue);
    await t.enterText(secret, 'contoh-sandi');
    t.view.viewInsets = const FakeViewPadding(bottom: 290);
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    await shot(t, 'masuk-2-ketik-100');
    await t.pumpAndSettle();
    await shot(t, 'masuk-2-ketik');
    await t.tap(button);
    await t.tap(button, warnIfMissed: false);
    await t.pump();
    expect((s.tries, s.asked), (1, 'sari contoh-sandi'));
    expect(t.widget<TextField>(secret).enabled, isFalse);
    t.view.viewInsets = FakeViewPadding.zero;
    await t.pump(const Duration(milliseconds: 200));
    await t.pump(const Duration(milliseconds: 200));
    await shot(t, 'masuk-3-tunggu');
    await s.say(t, 401);
    await t.pumpAndSettle();
    await shot(t, 'masuk-4-ditolak');
    expect(find.text(wrong), findsOneWidget);
    expect(t.widget<TextField>(secret).controller!.text, isEmpty);

    // Typing again takes the message away, and her account name stays.
    expect(t.widget<TextField>(account).controller!.text, ' Sari ');
    await t.enterText(secret, 'contoh-sandi');
    await t.pump();
    await t.pump(const Duration(milliseconds: 90));
    await t.pumpAndSettle();
    expect((s.error, find.text(wrong).evaluate().length), (null, 0));

    // Home appears and the picture travels to its place there.
    await t.tap(button);
    await t.pump();
    await s.say(t, 200);
    await t.pump();
    var last = 0;
    for (final ms in [0, 80, 140, 200, 300, 380, 450, 520]) {
      await t.pump(Duration(milliseconds: ms - last));
      last = ms;
      await shot(t, 'masuk-6-beranda-${'$ms'.padLeft(3, '0')}');
      expect(t.takeException(), isNull);
      expect(find.byType(SignIn), findsOneWidget);
      if (ms == 450) {
        // Both pictures lie on the same spot before the upper one fades.
        final two = find.byWidgetPredicate(
          (e) => e is Bubble && e.radius > 100,
        );
        final a = t.getRect(two.at(0)), b = t.getRect(two.at(1));
        expect((a.center - b.center).distance, lessThan(.5));
        expect(a.width, closeTo(b.width, .5));
      }
    }
    await t.pumpAndSettle();
    expect(find.byType(SignIn), findsNothing);
    expect(find.byType(PetalDock), findsOneWidget);
    await shot(t, 'masuk-6-beranda-akhir');

    // Out and in again.
    s.logout();
    await t.pumpAndSettle();
    expect(find.byType(SignIn), findsOneWidget);
    await fill(t, 'sari');
    await t.tap(button);
    await t.pump();
    await s.say(t, 200);
    await t.pumpAndSettle();
    expect(find.byType(PetalDock), findsOneWidget);

    // An ended session says so at once, without the opening.
    s.clear('Masuk kembali.');
    await t.pump();
    await t.pump(const Duration(milliseconds: 310));
    expect(find.text('Masuk kembali.'), findsOneWidget);
    expect(t.getRect(find.byType(Living)).center.dy, lessThan(341));
    await t.pumpAndSettle();
  });

  testWidgets('The keyboard stays open while the page makes room', (t) async {
    for (final (w, h, scale) in [
      (390.0, 844.0, 1.0),
      (320.0, 640.0, 1.3),
      (320.0, 480.0, 1.3),
    ]) {
      final s = await open(t, w, h, scale: scale);
      await t.pumpAndSettle();
      final field = find.descendant(
        of: secret,
        matching: find.byType(EditableText),
      );
      final before = t.state(field);
      await t.tap(secret);
      await t.pump();
      expect(t.testTextInput.isVisible, isTrue);
      t.view.viewInsets = const FakeViewPadding(bottom: 200);
      for (var i = 0; i < 30; i++) {
        await t.pump(const Duration(milliseconds: 20));
        expect(t.state(field), same(before), reason: '$w frame $i');
        expect(t.testTextInput.isVisible, isTrue, reason: '$w frame $i');
      }
      // Letters arrive through the open keyboard, not a new connection.
      t.testTextInput.enterText('contoh');
      await t.pump();
      expect(t.widget<EditableText>(field).controller.text, 'contoh');
      s
        ..error = wrong
        ..notify();
      await t.pumpAndSettle();
      expect(t.state(field), same(before));
      t.view.viewInsets = FakeViewPadding.zero;
      await t.pumpAndSettle();
      expect(t.state(field), same(before));
      await t.pumpWidget(const SizedBox());
    }
  });

  testWidgets('Dimas gets his own page and the picture fades', (t) async {
    final s = await open(t, 390, 844);
    s.state = {
      'actor': 'dimas',
      'rev': 1,
      'task': {'action': 'check_ride'},
    };
    await t.pumpAndSettle();
    await fill(t, 'dimas');
    await t.tap(button);
    await t.pump();
    expect(s.asked, 'dimas contoh-sandi');
    await s.say(t, 200);
    await t.pump();
    await t.pump(const Duration(milliseconds: 260));
    expect(find.byType(Living), findsNothing);
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    expect(find.byType(SignIn), findsNothing);
    expect(find.byType(Family), findsOneWidget);
    expect(find.text('Buka sebagai Sari'), findsNothing);
  });

  testWidgets('The page names nobody and asks for both fields', (t) async {
    final s = await open(t, 390, 844, calm: true);
    await t.pumpAndSettle();
    await shot(t, 'umum-390');
    for (final name in ['Sari', 'Dimas', 'Ibu baru']) {
      expect(find.textContaining(name), findsNothing);
    }
    expect(find.text('Coba data contoh'), findsOneWidget);
    await t.tap(button);
    await t.pumpAndSettle();
    expect(find.text('Isi nama akun dan kata sandi dulu.'), findsOneWidget);
    expect(t.widget<TextField>(account).focusNode!.hasFocus, isTrue);
    await t.enterText(account, 'contoh');
    await t.tap(button);
    await t.pumpAndSettle();
    expect(
      (s.tries, t.widget<TextField>(secret).focusNode!.hasFocus),
      (0, true),
    );

    // The name of an example is an ordinary account here, never a way in.
    await t.enterText(secret, 'contoh-sandi');
    await t.tap(button);
    await t.pump();
    expect(s.asked, 'contoh contoh-sandi');
    await s.say(t, 401);
    await t.pumpAndSettle();
    expect(find.text(wrong), findsOneWidget);
  });

  for (final w in [390.0, 320.0]) {
    testWidgets('Dimas without a password leads back to Sari, $w', (t) async {
      final s = await open(t, w, w == 390 ? 844 : 640, calm: true);
      final mother = s.state;
      s.state = {'actor': 'dimas', 'rev': 1, 'task': null, 'reported': false};
      await t.pumpAndSettle();
      await t.tap(find.text('Coba data contoh'));
      await t.pumpAndSettle();
      await shot(t, 'umum-pilih-${w.toInt()}');
      await t.ensureVisible(find.text('Dimas, keluarga'));
      await t.pumpAndSettle();
      await t.tap(find.text('Dimas, keluarga'));
      await t.pumpAndSettle();
      expect(s.asked, 'contoh null dimas');
      await s.say(t, 200);
      await t.pumpAndSettle();
      expect(find.textContaining('Belum ada tugas.'), findsOneWidget);
      expect(t.takeException(), isNull);
      await shot(t, 'umum-dimas-${w.toInt()}');
      s.state = mother;
      await t.ensureVisible(find.text('Buka sebagai Sari'));
      await t.pumpAndSettle();
      await t.tap(find.text('Buka sebagai Sari'));
      await t.pump();
      expect((s.tries, s.asked), (2, 'contoh null'));
      await s.say(t, 200);
      await t.pumpAndSettle();
      expect(find.byType(PetalDock), findsOneWidget);
    });
  }

  for (final (w, h, scale) in [
    (390.0, 844.0, 1.0),
    (320.0, 640.0, 1.3),
    (412.0, 915.0, 2.0),
    (844.0, 390.0, 1.0),
  ]) {
    testWidgets('A copy of Sari opens without a password, $w at $scale', (
      t,
    ) async {
      final s = await open(t, w, h, scale: scale, calm: true);
      s.state['code'] = '7K3M9QXT';
      s.state['demo'] = true;
      await t.pumpAndSettle();
      await t.tap(find.text('Coba data contoh'));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      await expectLater(t, meetsGuideline(androidTapTargetGuideline));
      await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
      await shot(t, 'contoh-pilih-${w.toInt()}');

      // Closing the choice sends nothing.
      await t.tapAt(const Offset(10, 10));
      await t.pumpAndSettle();
      expect(s.tries, 0);

      await t.tap(find.text('Coba data contoh'));
      await t.pumpAndSettle();
      await t.ensureVisible(find.text('Sari, ibu'));
      await t.pumpAndSettle();
      await t.tap(find.text('Sari, ibu'));
      await t.pumpAndSettle();
      expect((s.tries, s.asked), (1, 'contoh null'));
      await s.say(t, 200);
      await t.pumpAndSettle();
      expect(find.byType(PetalDock), findsOneWidget);
      expect(s.code, '7K3M-9QXT');

      // Her profile names the code, and starting again concerns this copy only.
      await t.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: MaterialApp(
            theme: ThemeData(fontFamily: 'Outfit'),
            home: Scaffold(body: Profile(s)),
          ),
        ),
      );
      await t.pumpAndSettle();
      final code = find.text('Kode klinik 7K3M-9QXT');
      await t.scrollUntilVisible(
        code,
        120,
        scrollable: find.byType(Scrollable).first,
      );
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      await shot(t, 'contoh-kode-${w.toInt()}');
      await t.scrollUntilVisible(
        find.text('Mulai ulang demo'),
        120,
        scrollable: find.byType(Scrollable).first,
      );
      await t.pumpAndSettle();
      await t.tap(find.text('Mulai ulang demo'));
      await t.pumpAndSettle();
      expect(find.textContaining('di salinanmu'), findsOneWidget);
      expect(find.textContaining('semua pengguna'), findsNothing);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('Reduced motion goes straight to Home', (t) async {
    final s = await open(t, 320, 640, scale: 1.3, calm: true);
    await t.pump();
    expect(t.binding.hasScheduledFrame, isFalse);
    await fill(t, 'sari');
    await t.tap(button);
    await t.pump();
    await s.say(t, 200);
    await t.pump();
    expect(find.byType(SignIn), findsNothing);
    expect(find.byType(PetalDock), findsOneWidget);
    await t.pumpAndSettle();
  });
}
