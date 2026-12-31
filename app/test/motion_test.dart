import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:kiasa_slice/main.dart';
import 'package:kiasa_slice/petal_dock.dart';
import 'package:kiasa_slice/warm.dart';

import 'consumer_test.dart' show boundary, shot;
import 'kirana_test.dart' show Service;
import 'style_test.dart' show loadFonts;

const read = [
  {
    'tool': 'read_appointment',
    'result': {
      'waktu': '2026-12-17T09:00:00+07:00',
      'fasilitas': 'Melati',
      'versiInstruksi': 2,
    },
  },
  {
    'tool': 'read_permissions',
    'result': {'izinPendamping': true},
  },
  {
    'tool': 'read_preparation',
    'result': {'kendala': null},
  },
];

void main() {
  setUpAll(loadFonts);
  for (final still in [false, true]) {
    testWidgets('Reading and approval, ${still ? 'reduced' : 'full'} motion', (
      t,
    ) async {
      t.view
        ..physicalSize = const Size(390, 844)
        ..devicePixelRatio = 1;
      addTearDown(t.view.reset);
      if (still) {
        t.platformDispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures(disableAnimations: true);
        addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
      }
      final s = Service(receipts: 0);
      s.state['pending'] = s.make('together');
      s.state['pending']['plan']['steps'] = read;
      await s.login('sari', '');
      s.timer?.cancel();
      addTearDown(s.dispose);
      await t.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: KiasaSlice(session: s),
        ),
      );
      await t.pumpAndSettle();
      Future<void> frame(int ms, String name) async {
        await t.pump(Duration(milliseconds: ms));
        if (!still) await shot(t, 'gerak-$name');
      }

      // Kirana's rows open one by one, and the button already works.
      await t.tap(find.byKey(const ValueKey('tab2')));
      await t.pump();
      await t.pump();
      expect(
        find.text('Jadwal kontrol'),
        still ? findsNothing : findsOneWidget,
      );
      await frame(420, '1-baca');
      final ticks = t.widgetList(find.byType(Tick)).length;
      if (!still) expect(ticks, inInclusiveRange(1, 2));
      expect(find.text('Tinjau & setujui').hitTestable(), findsOneWidget);
      await t.pumpAndSettle();
      expect(find.text('Jadwal kontrol'), findsNothing);
      expect(s.sent, isEmpty);

      // Leaving and returning does not play it again.
      await t.tap(find.byKey(const ValueKey('tab0')));
      await t.pumpAndSettle();
      await t.tap(find.text('Tinjau usulan Kirana'));
      await t.pump();
      await frame(150, '2-tinjau-a');
      await frame(110, '2-tinjau-b');
      await t.pumpAndSettle();
      await t.tap(find.text('Saya sudah meninjau perubahan ini.'));
      await t.pumpAndSettle();
      await t.tap(find.textContaining('Setujui 2 tugas'));
      await t.pump();
      await t.pump();
      expect(s.actions, ['approve']);
      if (still) {
        await t.pump();
        await t.pump();
      } else {
        expect(
          find.bySemanticsLabel('Disetujui dan tersimpan'),
          findsOneWidget,
        );
        await frame(180, '3-setuju-a');
        await frame(320, '3-setuju-b');
        await frame(200, '3-setuju-c');
      }
      await t.pumpAndSettle();
      expect(find.text('Tinjau rencana'), findsNothing);
      expect(s.actions, ['approve']);
    });
  }

  testWidgets('The menu moves, turns back and carries the question field', (
    t,
  ) async {
    t.view
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final s = Service(receipts: 0, pending: true);
    await s.login('sari', '');
    s.timer?.cancel();
    addTearDown(s.dispose);
    await t.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: KiasaSlice(session: s),
      ),
    );
    await t.pumpAndSettle();
    Finder tab(int i) => find.byKey(ValueKey('tab$i'));
    DockLook look() =>
        (t
                    .widgetList<CustomPaint>(
                      find.byWidgetPredicate(
                        (e) => e is CustomPaint && e.painter is DockPainter,
                      ),
                    )
                    .last
                    .painter!
                as DockPainter)
            .look();

    // A second press turns the bubble back from where it is.
    await t.tap(tab(3));
    await t.pump();
    await t.pump(const Duration(milliseconds: 120));
    await shot(t, 'menu-1-jalan');
    final on = look();
    expect(on.right, greaterThan(on.left));
    expect(on.right, inExclusiveRange(0, 3));
    await t.tap(tab(0));
    await t.pump();
    expect(look().left, lessThanOrEqualTo(on.left));
    await t.pumpAndSettle();
    expect((look().left, look().right), (0, 0));

    // The dot waits on the other pages, the field grows only for Kirana.
    expect((look().dot, look().field), (1, 0));
    await t.tap(tab(2));
    await t.pump();
    for (final ms in [130, 60, 90]) {
      await t.pump(Duration(milliseconds: ms));
      await shot(t, 'menu-2-kirana-$ms');
    }
    await t.pumpAndSettle();
    expect(look().field, 1);

    // The keyboard takes the menu away and carries the field.
    await t.tap(find.byType(TextField));
    await t.enterText(find.byType(TextField), 'Berapa tekanan');
    t.view.viewInsets = const FakeViewPadding(bottom: 290);
    await t.pumpAndSettle();
    await shot(t, 'menu-3-ketik');
    expect(tab(0), findsNothing);
    final field = t.getRect(find.byType(TextField));
    expect(field.bottom, lessThanOrEqualTo(844 - 290 - 8));
    expect(field.bottom, greaterThan(844 - 290 - 40));
    expect(find.bySemanticsLabel('Bantuan darurat 119'), findsOneWidget);
    expect(find.text('Berapa tekanan'), findsOneWidget);
    t.view.viewInsets = FakeViewPadding.zero;
    await t.pumpAndSettle();
    expect(find.text('Berapa tekanan'), findsOneWidget);
    await t.tap(tab(4));
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    await shot(t, 'menu-4-keluar');
    await t.pumpAndSettle();
    expect(look().field, 0);
    expect(t.takeException(), isNull);
  });
}
