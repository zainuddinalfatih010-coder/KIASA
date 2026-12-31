import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'style_test.dart' show loadFonts;

import 'package:kiasa_slice/main.dart';
import 'package:kiasa_slice/petal_dock.dart';
import 'package:kiasa_slice/kelopak.dart';

const capture = bool.fromEnvironment('CAPTURE');
const boundary = ValueKey('screen');
Finder by(String name) => find.byKey(ValueKey(name));

Future<void> boot(
  WidgetTester t,
  double width,
  double height, {
  double scale = 1,
  double top = 0,
  double bottom = 0,
  bool reduce = false,
}) async {
  final initialShadows = debugDisableShadows;
  debugDisableShadows = false;
  addTearDown(() => debugDisableShadows = initialShadows);
  t.view.devicePixelRatio = 2;
  t.view.physicalSize = Size(width * 2, height * 2);
  t.view.padding = FakeViewPadding(top: top * 2, bottom: bottom * 2);
  addTearDown(t.view.reset);
  t.platformDispatcher.textScaleFactorTestValue = scale;
  t.platformDispatcher.accessibilityFeaturesTestValue =
      FakeAccessibilityFeatures(disableAnimations: reduce);
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
  await t.pumpWidget(const RepaintBoundary(key: boundary, child: KiasaSlice()));
  final context = t.element(find.byType(KelopakHome));
  await t.runAsync(() async {
    for (final name in ['wordmark']) {
      await precacheImage(AssetImage('assets/kelopak/$name.webp'), context);
    }
  });
  await t.pumpAndSettle();
}

Future<void> shot(WidgetTester t, String name) async {
  if (!capture) return;
  final box = t.renderObject<RenderRepaintBoundary>(find.byKey(boundary));
  await t.runAsync(() async {
    final image = await box.toImage(pixelRatio: 2);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    await File('../evidence/m1/$name.png')
        .writeAsBytes(png!.buffer.asUint8List());
    image.dispose();
  });
}

void main() {
  setUpAll(loadFonts);
  for (final (w, h, scale) in [
    (390, 844, 1.0),
    (320, 640, 1.0),
    (360, 780, 1.0),
    (412, 915, 1.0),
    (412, 915, 1.3),
    (320, 640, 1.3),
  ]) {
    testWidgets('layout $w at $scale', (t) async {
      final big = scale > 1;
      await boot(
        t,
        w.toDouble(),
        h.toDouble(),
        scale: scale,
        top: big ? 30 : 0,
        bottom: big ? 34 : 0,
      );
      // The menu paints its names: each one must fit under its own icon.
      void names() {
        final dock = t.widget<CustomPaint>(
          find.byWidgetPredicate(
            (e) => e is CustomPaint && e.painter is DockPainter,
          ),
        );
        final at = (dock.painter! as DockPainter).at;
        for (var i = 0; i < 5; i++) {
          final name = DockPainter.name(at, i, true);
          expect(
            name.width,
            lessThan(at.step - 2),
            reason: 'tab $i at $w, $scale',
          );
          name.dispose();
        }
      }

      await shot(t, '$w${big ? 'large' : ''}');
      expect(t.takeException(), isNull);
      names();
      for (final target in find.byType(Target).evaluate()) {
        final box = target.renderObject! as RenderBox;
        // Seven days in one row leave a day less than 48 on a small phone.
        final day = '${target.widget.key}'.contains('date');
        expect(box.size.width, greaterThanOrEqualTo(day ? 44 : 47.99));
        expect(box.size.height, greaterThanOrEqualTo(47.99));
        final x = box.localToGlobal(Offset.zero).dx;
        expect(x, greaterThanOrEqualTo(-.01));
        expect(x + box.size.width, lessThanOrEqualTo(w + .01));
      }
      expect(
        t.getBottomLeft(by('tab4')).dy,
        lessThanOrEqualTo(h - (big ? 34 : 12) + .01),
      );
      await t.tap(by('month'));
      await t.pumpAndSettle();
      await t.tap(by('date3'));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      names();
      if (w == 390) await shot(t, 'month');
    });
  }
  testWidgets('dates, appointment, month rollover, accessibility and arc', (
    t,
  ) async {
    await boot(t, 390, 844);
    await expectLater(t, meetsGuideline(androidTapTargetGuideline));
    await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
    final slider = find.bySemanticsLabel('Usia kehamilan');
    expect(t.getSemantics(slider).value, '24 minggu 3 hari');
    await t.tap(by('date3'));
    await t.pumpAndSettle();
    expect(t.getSemantics(slider).value, '24 minggu 6 hari');
    await shot(t, '390visit');
    await t.tap(by('visit'));
    await t.pumpAndSettle();
    expect(find.text('Kamis, 17 Desember 2026 · 09.00 WIB'), findsOneWidget);
    await t.tap(find.bySemanticsLabel('Tutup'));
    await t.pumpAndSettle();
    await t.tap(by('tab1'));
    await t.pumpAndSettle();
    await t.tap(find.bySemanticsLabel('Bulan berikutnya'));
    await t.pumpAndSettle();
    expect(find.text('Januari 2027'), findsOneWidget);
    await t.tap(by('tab0'));
    await t.pumpAndSettle();
    final area = t.getRect(by('arc'));
    final g = await t.startGesture(area.bottomCenter - const Offset(0, 22));
    await g.moveBy(const Offset(40, -8));
    await t.pump();
    await g.moveBy(const Offset(66, -30));
    await g.up();
    await t.pumpAndSettle();
    expect(t.getSemantics(slider).value, isNot('24 minggu 3 hari'));
    final node = t.getSemantics(slider);
    final expected = node.increasedValue;
    t.binding.performSemanticsAction(
      ui.SemanticsActionEvent(
        viewId: t.view.viewId,
        nodeId: node.id,
        type: ui.SemanticsAction.increase,
      ),
    );
    await t.pumpAndSettle();
    expect(t.getSemantics(slider).value, expected);
  });
  testWidgets('320 calendar reaches weekend and all dates', (t) async {
    await boot(t, 320, 640);
    // The whole week is there without paging.
    await t.tap(by('date6'));
    await t.pumpAndSettle();
    expect(
      t.getSemantics(find.bySemanticsLabel('Usia kehamilan')).value,
      '25 minggu 2 hari',
    );
    await t.tap(by('month'));
    await t.pumpAndSettle();
    for (int d = -13; d <= 17; d++) {
      final r = t.getRect(by('date$d'));
      expect(r.width, greaterThanOrEqualTo(40));
      expect(r.height, greaterThanOrEqualTo(48));
      expect(r.left, greaterThanOrEqualTo(0));
      expect(r.right, lessThanOrEqualTo(320));
    }
    await t.ensureVisible(by('date17'));
    await t.pumpAndSettle();
    await t.tap(by('date17'));
    await t.pumpAndSettle();
    expect(t.widget<Target>(by('date17')).selected, isTrue);
  });
  testWidgets('dock travels, redirects and settles', (t) async {
    await boot(t, 390, 844);
    await t.tap(by('tab4'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    await shot(t, 'moving');
    await t.tap(by('tab2'));
    await t.pump();
    await shot(t, 'redirect');
    await t.pumpAndSettle();
    await shot(t, 'kirana');
    for (final i in [3, 4, 0, 1]) {
      await t.tap(by('tab$i'));
      await t.pumpAndSettle();
      expect(t.widget<Target>(by('tab$i')).selected, isTrue);
    }
  });
  testWidgets('reduced motion moves the dock immediately', (t) async {
    await boot(t, 360, 780, reduce: true);
    await t.tap(by('tab4'));
    await t.pump();
    expect(t.widget<Target>(by('tab4')).selected, isTrue);
    await shot(t, 'reduced');
    await t.pumpAndSettle();
    await shot(t, 'settled');
    if (capture) {
      expect(
        File('../evidence/m1/reduced.png').readAsBytesSync(),
        orderedEquals(File('../evidence/m1/settled.png').readAsBytesSync()),
      );
    }
  });
  if (const bool.fromEnvironment('DOCK_FRAMES')) {
    testWidgets('sample Petal Dock on the Flutter test clock', (t) async {
      await boot(t, 390, 844);
      final directory = Directory('../.local/review/native-frames')
        ..createSync(recursive: true);
      const taps = {12: 1, 35: 2, 57: 3, 80: 4, 103: 0, 106: 2, 127: 0};
      for (int frame = 0; frame < 150; frame++) {
        final index = taps[frame];
        if (index != null) {
          await t.tap(by('tab$index'));
          await t.pump();
        }
        await t.pump(const Duration(microseconds: 33333));
        final box = t.renderObject<RenderRepaintBoundary>(find.byKey(boundary));
        final layer = box.debugLayer! as OffsetLayer;
        await t.runAsync(() async {
          final image = await layer.toImage(
            const Rect.fromLTWH(0, 754, 390, 90),
            pixelRatio: 2,
          );
          final png = await image.toByteData(format: ui.ImageByteFormat.png);
          await File('${directory.path}/$frame.png')
              .writeAsBytes(png!.buffer.asUint8List());
          image.dispose();
        });
      }
    });
  }
}
