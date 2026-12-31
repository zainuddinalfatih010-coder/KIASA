import 'package:flutter_test/flutter_test.dart';
import 'package:kiasa_slice/destinations.dart';
import 'package:kiasa_slice/main.dart';
import 'package:kiasa_slice/petal_dock.dart';
import 'package:kiasa_slice/turns.dart';
import 'package:kiasa_slice/warm.dart';
import 'package:material_ui/material_ui.dart';

import 'consumer_test.dart' show boundary, shot;
import 'kirana_test.dart' show Service;
import 'style_test.dart' show loadFonts;

void main() {
  setUpAll(loadFonts);
  Finder tab(int i) => find.byKey(ValueKey('tab$i'));

  Future<Service> open(
    WidgetTester t, {
    double w = 390,
    double h = 844,
    double scale = 1,
    bool calm = false,
  }) async {
    t.view
      ..physicalSize = Size(w, h)
      ..devicePixelRatio = 1;
    t.platformDispatcher
      ..textScaleFactorTestValue = scale
      ..accessibilityFeaturesTestValue = FakeAccessibilityFeatures(
        disableAnimations: calm,
      );
    final s = Service(receipts: 0, pending: true);
    await s.login('sari', '');
    s.timer?.cancel();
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
    final c = t.element(find.byType(KelopakHome));
    await t.runAsync(() async {
      for (final a in [Art.bayi, Art.buku, Art.aruna]) {
        await precacheImage(AssetImage(a.asset), c);
      }
      for (final p in ['0', '1', '2', '3', '4', '5', 'tengah']) {
        await precacheImage(AssetImage('assets/hangat/kelopak_$p.webp'), c);
      }
    });
    await t.pumpAndSettle();
    return s;
  }

  /// Shows the change at each of these times.
  Future<void> film(
    WidgetTester t,
    String name,
    List<int> times, [
    void Function(int)? check,
  ]) async {
    await t.pump();
    var last = 0;
    for (final ms in times) {
      await t.pump(Duration(milliseconds: ms - last));
      last = ms;
      await shot(t, 'pindah-$name-${'$ms'.padLeft(3, '0')}');
      expect(t.takeException(), isNull, reason: '$name $ms');
      check?.call(ms);
    }
    await t.pumpAndSettle();
    expect(t.takeException(), isNull, reason: name);
  }

  Rect flight(WidgetTester t, Object tag) => t.getRect(
    find
        .descendant(
          of: find.byKey(const ValueKey('terbang')),
          matching: find.byKey(ValueKey(tag)),
        )
        .first,
  );

  testWidgets('The menu moves pages its own way and carries the picture', (
    t,
  ) async {
    await open(t);
    Rect baby() => t.getRect(
      find.byWidgetPredicate((e) => e is Carried && e.tag == 'P-02').first,
    );
    final big = baby();
    await t.tap(tab(1));
    double? x;
    await film(t, '1-kalender', [16, 80, 160, 260, 400, 480], (ms) {
      if (ms == 16) {
        // The copy starts exactly where the picture was.
        expect((flight(t, 'P-02').center - big.center).distance, lessThan(4));
        expect(flight(t, 'P-02').width, closeTo(big.width, 4));
      }
      if (ms == 80) {
        x = t.getTopLeft(find.textContaining('Kehamilan kedua')).dx;
      }
      if (ms == 160) {
        // Going right in the menu, the new page comes from the right.
        expect(
          t.getTopLeft(find.textContaining('Kehamilan kedua')).dx,
          lessThan(x!),
        );
      }
      if (ms == 480) {
        expect(
          (flight(t, 'P-02').center - baby().center).distance,
          lessThan(1),
        );
      }
    });
    expect(find.byKey(const ValueKey('terbang')), findsNothing);
    expect(baby().width, closeTo(72, .5));
    await t.tap(tab(0));
    await film(t, '2-beranda', [80, 160, 260, 400]);
    expect((baby().center - big.center).distance, lessThan(.5));
  });

  testWidgets('Kirana rises from the menu and opens, then goes back', (
    t,
  ) async {
    await open(t);
    await t.tap(tab(2));
    await film(t, '3-kirana', [40, 120, 200, 300, 400, 500], (ms) {
      if (ms == 40) expect(flight(t, flowerTag).center.dy, greaterThan(740));
      if (ms == 500) {
        final own = t.getRect(find.byType(Flower).first);
        expect(
          (flight(t, flowerTag).center - own.center).distance,
          lessThan(1),
        );
      }
    });
    expect(find.byType(Flower), findsOneWidget);
    await t.tap(tab(4));
    await film(t, '4-profil', [60, 140, 240, 400]);
    expect(find.byType(Flower), findsNothing);
  });

  testWidgets('A card grows into its page and takes it back', (t) async {
    final s = await open(t);
    await t.drag(find.byType(Ground), const Offset(0, -440));
    await t.pumpAndSettle();
    final card = find.ancestor(
      of: find.text('Care Passport'),
      matching: find.byType(Panel),
    );
    final from = t.getRect(card.first);
    await t.tap(find.text('Care Passport'));
    final clip = find.byWidgetPredicate(
      (e) => e is ClipRRect && e.clipper != null,
    );
    Rect window() =>
        t.widget<ClipRRect>(clip).clipper!.getClip(Size.zero).outerRect;
    await film(t, '5-buka', [16, 60, 120, 200, 300, 430], (ms) {
      if (ms == 16) {
        expect((window().center - from.center).distance, lessThan(4));
      }
      if (ms == 430) expect(window(), const Rect.fromLTWH(0, 0, 390, 844));
    });
    expect(find.byType(PetalDock), findsNothing);
    await t.tap(find.bySemanticsLabel('Kembali'));
    await film(t, '6-tutup', [60, 120, 200, 260, 329], (ms) {
      if (ms == 329) {
        expect((window().center - from.center).distance, lessThan(3));
      }
    });
    expect((t.getRect(card.first).center - from.center).distance, lessThan(.5));
    expect(find.byType(PetalDock).hitTestable(), findsOneWidget);
    expect(s.sent, isEmpty);
  });

  testWidgets('Turning back halfway goes the same way back', (t) async {
    await open(t);
    await t.drag(find.byType(Ground), const Offset(0, -440));
    await t.pumpAndSettle();
    await t.tap(find.text('Jurnal ibu'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 150));
    final clip = find.byWidgetPredicate(
      (e) => e is ClipRRect && e.clipper != null,
    );
    Rect window() =>
        t.widget<ClipRRect>(clip).clipper!.getClip(Size.zero).outerRect;
    final wide = window().width;
    Navigator.pop(t.element(clip));
    await t.pump();
    await t.pump(const Duration(milliseconds: 16));
    expect(window().width, closeTo(wide, 45));
    await t.pumpAndSettle();
    expect(find.text('Jurnal ibu'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('The measurement view grows inside Health, its row slides', (
    t,
  ) async {
    await open(t);
    await t.tap(tab(3));
    await film(t, '7-kesehatan', [80, 160, 260]);
    await t.tap(find.text('Berat badan'));
    await film(t, '8-berat', [60, 120, 200, 300, 430], (ms) {
      expect(find.byType(PetalDock).hitTestable(), findsOneWidget);
    });
    expect(find.text('Pengukuran'), findsOneWidget);
    await t.tap(find.text('Tekanan darah').hitTestable());
    await film(t, '9-tensi', [60, 160]);
    await t.tap(find.bySemanticsLabel('Kembali'));
    await film(t, '10-kembali', [80, 200, 300]);
    expect(find.text('Pengukuran'), findsNothing);
    expect(find.text('Linimasa').hitTestable(), findsAny);
  });

  testWidgets('The book flies from its card to its page', (t) async {
    await open(t);
    await t.drag(find.byType(Ground), const Offset(0, -260));
    await t.pumpAndSettle();
    await t.tap(find.text('Buku KIA'));
    await t.pump();
    await film(t, '11-buku', [60, 160, 300, 460]);
    expect(find.textContaining('Buku KIA, hlm.'), findsOneWidget);
    await t.tap(find.bySemanticsLabel('Kembali'));
    await film(t, '12-buku-tutup', [80, 200, 300]);
    expect(find.text('Buku KIA'), findsOneWidget);
  });

  testWidgets('Quick presses end on the last page, once', (t) async {
    await open(t);
    for (final i in [1, 0, 3, 2, 4, 2, 0, 1, 2, 3]) {
      await t.tap(tab(i));
      await t.pump();
      await t.pump(const Duration(milliseconds: 45));
      expect(t.takeException(), isNull);
    }
    await t.pumpAndSettle();
    expect(find.text('Kesehatan').hitTestable(), findsAny);
    expect(find.byType(Journal), findsOneWidget);
    expect(find.byType(Kirana), findsNothing);
    expect(find.byKey(const ValueKey('terbang')), findsNothing);
    for (final c in t.widgetList<Opacity>(
      find.descendant(of: find.byType(Carried), matching: find.byType(Opacity)),
    )) {
      expect(c.opacity, 1);
    }
  });

  testWidgets('Leaving Kirana closes the keyboard and its field', (t) async {
    await open(t);
    await t.tap(tab(2));
    await t.pumpAndSettle();
    await t.tap(find.byType(TextField));
    await t.pump();
    expect(t.testTextInput.isVisible, isTrue);
    await t.enterText(find.byType(TextField), 'halo');
    await t.tap(tab(0));
    await t.pump();
    await t.pump(const Duration(milliseconds: 60));
    expect(t.testTextInput.isVisible, isFalse);
    expect(find.byType(TextField).hitTestable(), findsNothing);
    await t.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
    expect(t.takeException(), isNull);
  });

  for (final (w, h, scale) in [(390.0, 844.0, 1.0), (320.0, 640.0, 1.3)]) {
    testWidgets('The keyboard stays open while its room is made $w', (t) async {
      await open(t, w: w, h: h, scale: scale);
      addTearDown(t.view.resetViewInsets);
      addTearDown(t.view.resetPadding);
      t.view
        ..viewPadding = const FakeViewPadding(bottom: 48)
        ..padding = const FakeViewPadding(bottom: 48);
      await t.pumpAndSettle();
      await t.tap(tab(2));
      await t.pumpAndSettle();
      if (w < 390) {
        await t.tap(find.bySemanticsLabel('Tanya atau minta sesuatu'));
        await t.pump();
      } else {
        await t.tap(find.byType(TextField));
      }
      await t.pump();
      for (final up in [20.0, 60.0, 140.0, 240.0, 290.0]) {
        t.view
          ..viewInsets = FakeViewPadding(bottom: up)
          ..padding = FakeViewPadding(bottom: up > 48 ? 0 : 48 - up);
        await t.pump(const Duration(milliseconds: 32));
        expect(t.testTextInput.isVisible, isTrue, reason: '$up');
      }
      await t.pumpAndSettle();
      expect(t.testTextInput.isVisible, isTrue);
      await t.enterText(find.byType(TextField), 'halo');
      await t.pump();
      expect(find.text('halo'), findsOneWidget);
    });
  }

  testWidgets('119 only fades, and a page without a card slides in', (t) async {
    await open(t);
    await t.tap(tab(2));
    await t.pumpAndSettle();
    await t.tap(find.text('119'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 145));
    expect(
      find.byWidgetPredicate((e) => e is ClipRRect && e.clipper != null),
      findsNothing,
    );
    expect(
      ModalRoute.of(t.element(find.byType(Dialer)))!.animation!.isCompleted,
      isTrue,
    );
    Navigator.pop(t.element(find.byType(Dialer)));
    await t.pumpAndSettle();
    // As with a screen reader: no finger, so no card to grow from.
    await t.tap(tab(4));
    await t.pumpAndSettle();
    await t.pump(const Duration(seconds: 1));
    Spot.take();
    licences(t.element(find.byType(Profile)));
    await film(t, '13-geser', [60, 150]);
    expect(find.byType(LicensePage), findsOneWidget);
    Navigator.pop(t.element(find.byType(LicensePage)));
    await film(t, '14-geser-balik', [60, 140]);
    expect(tab(4).hitTestable(), findsOneWidget);
  });

  testWidgets('Changing tab with a measurement open', (t) async {
    await open(t);
    await t.tap(tab(3));
    await t.pumpAndSettle();
    await t.tap(find.text('Berat badan'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 180));
    await t.tap(tab(0));
    await film(t, '15-pindah-tab', [80, 200]);
    expect(find.byType(Journal), findsNothing);
    await t.tap(tab(3));
    await t.pumpAndSettle();
    expect(find.text('Pengukuran'), findsNothing);
  });

  testWidgets('A picture travels into the page of its card', (t) async {
    await open(t);
    await t.tap(tab(3));
    await t.pumpAndSettle();
    await t.tap(find.text('Semua').first);
    await film(t, '16-jurnal', [60, 160, 300, 430], (ms) {
      final air = find.byKey(const ValueKey('terbang-gambar-P-02'));
      if (ms == 160) {
        // Between the name at the top right and the title at the left.
        expect(t.getCenter(air).dx, inExclusiveRange(56, 240));
      }
      if (ms == 430) expect(t.getSize(air).width, closeTo(72, 1));
    });
    await t.tap(find.bySemanticsLabel('Kembali'));
    await film(t, '17-jurnal-balik', [100, 200, 320]);
  });

  testWidgets('Reduced motion shows every page at once', (t) async {
    await open(t, w: 320, h: 640, scale: 1.3, calm: true);
    for (final i in [1, 2, 3, 4, 0]) {
      await t.tap(tab(i));
      await t.pump();
      expect(find.byKey(const ValueKey('terbang')), findsNothing);
      expect(find.byType(Ground).evaluate().length, 1);
      await t.pumpAndSettle();
    }
    await t.ensureVisible(find.text('Care Passport'));
    await t.pumpAndSettle();
    await t.tap(find.text('Care Passport'));
    await t.pump();
    await t.pump();
    expect(find.bySemanticsLabel('Kembali').hitTestable(), findsOneWidget);
    await t.pumpAndSettle();
    await t.tap(find.bySemanticsLabel('Kembali'));
    await t.pump();
    await t.pump();
    // The middle of the menu's own area can be empty with large text.
    expect(tab(0).hitTestable(), findsOneWidget);
    await t.pumpAndSettle();
  });

  for (final (w, h, scale) in [(320.0, 640.0, 1.3), (1280.0, 800.0, 1.0)]) {
    testWidgets('Every change fits $w x $h', (t) async {
      await open(t, w: w, h: h, scale: scale);
      for (final i in [1, 0, 2, 4, 3]) {
        await t.tap(tab(i));
        await film(t, 'lebar-${w.round()}-$i', [120, 260]);
      }
      await t.ensureVisible(find.text('Care Passport'));
      await t.pumpAndSettle();
      await t.tap(find.text('Care Passport'));
      await film(t, 'lebar-${w.round()}-buka', [120, 260]);
      await t.tap(find.bySemanticsLabel('Kembali'));
      await film(t, 'lebar-${w.round()}-tutup', [120, 260]);
    });
  }
}
