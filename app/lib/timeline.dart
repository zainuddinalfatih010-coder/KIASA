import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'kelopak.dart';
import 'turns.dart';
import 'warm.dart';

/// Days that have a picture: week 4 until four weeks after the due date.
bool pictured(int age) => age >= 0 && age <= 308;

/// The dated pregnancy: one picture, circled by the days between two visits.
class Timeline extends StatelessWidget {
  const Timeline({
    super.key,
    required this.age,
    required this.radius,
    required this.onChanged,
    this.actual,
    this.span,
    this.fromLabel = '',
    this.visitDay = 0,
  });

  /// Days of pregnancy on the selected day, and today.
  final int age;
  final int? actual;
  final double radius;
  final ValueChanged<int> onChanged;

  /// First and last day of the ring, counted from today.
  final (int, int)? span;
  final String fromLabel;
  final int visitDay;

  double get _ring => radius + (radius < 90 ? 15 : 20);

  /// Where the picture sits in this widget, and how much room it takes.
  static double centre(double radius) => radius + (radius < 90 ? 19 : 28);
  static double height(double radius) => centre(radius) + radius - 17;

  static Offset spot(int i, int last, Offset centre, double ring) {
    const a0 = math.pi * .835, a1 = math.pi * 2.165;
    final a = a0 + (a1 - a0) * i / last;
    return centre + Offset(ring * math.cos(a), ring * math.sin(a));
  }

  @override
  Widget build(BuildContext context) {
    final now = actual ?? age, day = age - now;
    final up = age >= 280 ? null : () => onChanged(age + 1);
    final down = age <= 0 ? null : () => onChanged(age - 1);
    String text(int a) => '${a ~/ 7} minggu ${a % 7} hari';
    return LayoutBuilder(
      builder: (context, box) {
        final c = Offset(box.maxWidth / 2, centre(radius));
        final last = span == null ? 0 : span!.$2 - span!.$1;
        final end = radius < 90 ? 16.0 : 19.0;
        final first = spot(0, math.max(last, 1), c, _ring);
        final goal = spot(1, 1, c, _ring);
        return SizedBox(
          height: height(radius),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              if (span != null)
                Positioned.fill(
                  child: CustomPaint(
                    painter: _Days(c, _ring, last, -span!.$1, day - span!.$1),
                  ),
                ),
              Positioned(
                left: c.dx - radius,
                top: c.dy - radius,
                child: Semantics(
                  label: 'Usia kehamilan',
                  value: text(age),
                  slider: true,
                  onIncrease: up,
                  onDecrease: down,
                  increasedValue: up == null ? null : text(age + 1),
                  decreasedValue: down == null ? null : text(age - 1),
                  child: GestureDetector(
                    key: const ValueKey('arc'),
                    excludeFromSemantics: true,
                    behavior: HitTestBehavior.opaque,
                    onHorizontalDragUpdate: (e) => onChanged(
                      (age + e.primaryDelta! * 100 / radius).round().clamp(
                        0,
                        280,
                      ),
                    ),
                    child: Carried(
                      'P-02',
                      Living(
                        pictured(age) ? lookAt(age) : unknown,
                        radius,
                        // An earlier day never looks like today.
                        past: day < 0,
                      ),
                    ),
                  ),
                ),
              ),
              if (span != null) ...[
                Positioned(
                  right: box.maxWidth - first.dx + 11,
                  top: first.dy - 11,
                  child: ExcludeSemantics(
                    child: Text(
                      fromLabel,
                      style: K.type(Big.fit(context, 13), color: K.muted),
                      textScaler: TextScaler.noScaling,
                    ),
                  ),
                ),
                Positioned(
                  left: goal.dx - end,
                  top: goal.dy - end,
                  child: Hero(
                    tag: 'visit-day',
                    child: Container(
                      width: end * 2,
                      height: end * 2,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(
                        color: K.active,
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        '$visitDay',
                        textScaler: TextScaler.noScaling,
                        style: K
                            .type(
                              end * .89,
                              color: Colors.white,
                              weight: FontWeight.w600,
                            )
                            .copyWith(decoration: TextDecoration.none),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// Days that passed are filled, days ahead are open. The chosen day is ringed.
class _Days extends CustomPainter {
  const _Days(this.centre, this.ring, this.last, this.today, this.chosen);
  final Offset centre;
  final double ring;
  final int last, today, chosen;
  @override
  void paint(Canvas c, Size size) {
    final small = ring < 100;
    for (var i = 0; i < last; i++) {
      final at = Timeline.spot(i, last, centre, ring);
      if (i == chosen) {
        c.drawCircle(at, small ? 8.6 : 11, Paint()..color = Colors.white);
        c.drawCircle(at, small ? 4.8 : 6.2, Paint()..color = K.active);
      } else if (i <= today) {
        c.drawCircle(
          at,
          small ? 3.4 : 4.6,
          Paint()
            ..color = K.active.withValues(
              alpha: .35 + .56 * i / math.max(today, 1),
            ),
        );
      } else {
        c
          ..drawCircle(at, small ? 4 : 5, Paint()..color = Colors.white)
          ..drawCircle(
            at,
            small ? 4 : 5,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.6
              ..color = K.active,
          );
      }
    }
  }

  @override
  bool shouldRepaint(_Days old) =>
      old.centre != centre ||
      old.ring != ring ||
      old.last != last ||
      old.today != today ||
      old.chosen != chosen;
}

/// A card with a tab that grows out of its top edge.
class TabPanel extends StatelessWidget {
  const TabPanel({
    super.key,
    required this.half,
    this.left = false,
    required this.tab,
    required this.child,
  });

  /// Half the width of the tab, taken from its text.
  final double half;

  /// Journal: the date is the tab and stands at the left edge.
  final bool left;
  final Widget tab, child;
  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _TabShape(half, left),
    child: Material(
      type: MaterialType.transparency,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: left ? Alignment.centerLeft : Alignment.center,
            child: SizedBox(
              width: half * 2,
              height: left ? _TabShape.tall : 48,
              child: tab,
            ),
          ),
          child,
        ],
      ),
    ),
  );
}

Path tabShape(Size size, double half) => _TabShape(half, false).path(size);

class _TabShape extends CustomPainter {
  const _TabShape(this.half, this.left);
  static const tall = 61.0;
  final double half;
  final bool left;
  Path path(Size size) {
    const top = 27.0, corner = 30.0, flare = 22.0, b = flare * .56;
    final shoulder = left ? tall : 49.0;
    final w = size.width, h = size.height, cx = left ? half : w / 2;
    final r1 = math.min(corner, math.max(0.0, w - cx - half - flare));
    Radius r(double v) => Radius.circular(v);
    final path = Path();
    if (left) {
      path
        ..moveTo(0, corner)
        ..arcToPoint(const Offset(corner, 0), radius: r(corner));
    } else {
      path
        ..moveTo(0, shoulder + r1)
        ..arcToPoint(Offset(r1, shoulder), radius: r(r1))
        ..lineTo(cx - half - flare, shoulder)
        ..cubicTo(
          cx - half - flare + b,
          shoulder,
          cx - half,
          shoulder - flare + b,
          cx - half,
          top,
        )
        ..arcToPoint(Offset(cx - half + top, 0), radius: r(top));
    }
    path
      ..lineTo(cx + half - top, 0)
      ..arcToPoint(Offset(cx + half, top), radius: r(top))
      ..lineTo(cx + half, shoulder - flare)
      ..cubicTo(
        cx + half,
        shoulder - flare + b,
        cx + half + flare - b,
        shoulder,
        cx + half + flare,
        shoulder,
      )
      ..lineTo(w - r1, shoulder)
      ..arcToPoint(Offset(w, shoulder + r1), radius: r(r1))
      ..lineTo(w, h - corner)
      ..arcToPoint(Offset(w - corner, h), radius: r(corner))
      ..lineTo(corner, h)
      ..arcToPoint(Offset(0, h - corner), radius: r(corner))
      ..close();
    return path;
  }

  @override
  void paint(Canvas c, Size size) {
    final path = this.path(size);
    c
      ..drawPath(
        path.shift(const Offset(0, 8)),
        Paint()
          ..color = const Color(0x1a8a3a2a)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 13),
      )
      ..drawPath(path, Paint()..color = K.card);
  }

  @override
  bool shouldRepaint(_TabShape old) => old.half != half || old.left != left;
}
