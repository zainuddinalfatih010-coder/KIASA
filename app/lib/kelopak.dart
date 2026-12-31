import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'turns.dart';

abstract final class K {
  static const ink = Color(0xff3b1f2b),
      muted = Color(0xff6f4a4e),
      /// Main buttons, leading numbers, links and the open menu item.
      active = Color(
        0xff8a1c43,
      ),
      rose = active,
      paper = Color(0xfffff6ee),
      card = Color(0xfffffdfb),
      /// The second card. At most one on a screen.
      soft = Color(
        0xfffde4e1,
      ),
      fill = Color(0xfffff1e6),
      peach = Color(0xffffe3cf),
      pink = Color(0xfffbd9db),
      chip = Color(0xffffe6d6),
      rule = Color(0xfff5dfd5),
      /// Only for verified, active or saved.
      green = Color(
        0xff2f6b66,
      ),
      mint = Color(0xffdcebe7),
      /// Only for 119.
      help = Color(
        0xffb3261e,
      );
  static const folder = 'assets/kelopak/';
  static const ease = Cubic(.2, .8, .2, 1),
      move = Cubic(.35, 0, .1, 1),
      pop = Cubic(.3, 1.35, .5, 1);
  static Duration motion(BuildContext c, [int ms = 260]) =>
      MediaQuery.disableAnimationsOf(c)
      ? Duration.zero
      : Duration(milliseconds: ms);
  static TextStyle type(
    double size, {
    Color color = ink,
    FontWeight weight = FontWeight.w500,
    double spacing = 0,
    double height = 1.28,
  }) => TextStyle(
    fontFamily: 'Outfit',
    fontSize: size,
    color: color,
    fontWeight: weight,
    letterSpacing: spacing,
    height: height,
  );

  /// Titles and the leading number of a page.
  static TextStyle big(
    double size, {
    Color color = ink,
    double spacing = 0,
    double height = 1.2,
    FontWeight weight = FontWeight.w600,
  }) => TextStyle(
    fontFamily: 'Outfit',
    fontSize: size,
    color: color,
    fontWeight: weight,
    letterSpacing: spacing,
    height: height,
  );

  /// Pages keep one column, also on a wide window.
  static double column(BuildContext c) =>
      math.min(MediaQuery.sizeOf(c).width, 480);
  static bool narrow(BuildContext c) => column(c) < 356;
  static double edge(BuildContext c) => narrow(c) ? 12 : 16;
  static double pad(BuildContext c) => narrow(c) ? 16 : 20;
}

/// Large type grows less than body text, but never ends up smaller than it.
class Big extends StatelessWidget {
  const Big(
    this.text,
    this.size, {
    super.key,
    this.color = K.ink,
    this.spacing = 0,
    this.under = 0,
    this.height = 1.2,
    this.weight = FontWeight.w600,
    this.unit,
    this.align,
  });
  final String text;

  /// A smaller word after the value, such as WIB.
  final String? unit;
  final double size, spacing, height;

  /// Size of the text below, which this one must stay above.
  final double under;
  final Color color;
  final TextAlign? align;
  final FontWeight weight;
  static double fit(BuildContext c, double size, [double under = 0]) {
    final s = MediaQuery.textScalerOf(c);
    return math.max(
      math.min(s.scale(size), size * (size >= 34 ? 1.1 : 1.15)),
      under == 0 ? 0 : s.scale(under),
    );
  }

  @override
  Widget build(BuildContext context) => Text.rich(
    TextSpan(
      text: text,
      style: K.big(
        fit(context, size, under),
        color: color,
        spacing: spacing,
        height: height,
        weight: weight,
      ),
      children: [
        if (unit != null)
          TextSpan(
            text: ' $unit',
            style: K.type(fit(context, 16), color: color),
          ),
      ],
    ),
    textAlign: align,
    textScaler: TextScaler.noScaling,
  );
}

class Target extends StatelessWidget {
  const Target(
    this.label,
    this.action,
    this.child, {
    super.key,
    this.selected,
    this.expanded,
    this.width = 48,
  });
  final double width;
  final String label;
  final VoidCallback? action;
  final Widget child;
  final bool? selected, expanded;
  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    enabled: action != null,
    selected: selected,
    expanded: expanded,
    label: label,
    onTap: action,
    excludeSemantics: true,
    child: ConstrainedBox(
      constraints: BoxConstraints(minWidth: width, minHeight: 48),
      child: MetaData(
        metaData: const CardMark(18),
        child: InkWell(
          onTap: action,
          borderRadius: BorderRadius.circular(18),
          child: Center(widthFactor: 1, heightFactor: 1, child: child),
        ),
      ),
    ),
  );
}

enum Mark {
  house,
  calendar,
  flower,
  heart,
  profile,
  left,
  right,
  down,
  bell,
  close,
}

class Glyph extends StatelessWidget {
  const Glyph(this.mark, {super.key, this.color = K.muted, this.size = 18});
  final Mark mark;
  final Color color;
  final double size;
  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _GlyphPainter(mark, color));
}

class _GlyphPainter extends CustomPainter {
  _GlyphPainter(this.mark, this.color);
  final Mark mark;
  final Color color;
  @override
  void paint(Canvas c, Size s) {
    c.scale(s.width / 24);
    final p = Paint()
      ..strokeWidth = mark.index < 5 ? 1.85 : 1.7
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke
      ..color = color;
    final path = Path();
    switch (mark) {
      case Mark.house:
        path
          ..moveTo(3, 11)
          ..quadraticBezierTo(3, 9, 5, 7.5)
          ..lineTo(10, 3.6)
          ..quadraticBezierTo(12, 2, 14, 3.6)
          ..lineTo(19, 7.5)
          ..quadraticBezierTo(21, 9, 21, 11)
          ..lineTo(21, 18)
          ..quadraticBezierTo(21, 21, 18, 21)
          ..lineTo(15, 21)
          ..lineTo(15, 16)
          ..arcToPoint(
            const Offset(9, 16),
            radius: const Radius.circular(3),
            clockwise: false,
          )
          ..lineTo(9, 21)
          ..lineTo(6, 21)
          ..quadraticBezierTo(3, 21, 3, 18)
          ..close();
      case Mark.calendar:
        path
          ..addRRect(
            RRect.fromRectAndRadius(
              const Rect.fromLTWH(3, 5, 18, 16),
              const Radius.circular(4),
            ),
          )
          ..moveTo(8, 3)
          ..lineTo(8, 7)
          ..moveTo(16, 3)
          ..lineTo(16, 7)
          ..moveTo(3, 10)
          ..lineTo(21, 10)
          ..moveTo(8, 15)
          ..lineTo(9, 15)
          ..moveTo(13, 15)
          ..lineTo(14, 15);
      case Mark.flower:
        c.translate(12, 12);
        path
          ..moveTo(0, -1.8)
          ..cubicTo(-4.8, -4.6, -4.2, -11.2, 0, -11.2)
          ..cubicTo(4.2, -11.2, 4.8, -4.6, 0, -1.8);
        p.style = PaintingStyle.fill;
        for (var i = 0; i < 6; i++) {
          c.drawPath(path, p);
          c.rotate(math.pi / 3);
        }
        c.drawCircle(Offset.zero, 1.9, p..color = const Color(0xfffff2d4));
        return;
      case Mark.heart:
        path
          ..moveTo(12, 21)
          ..cubicTo(-7, 9, 7, -1, 12, 7)
          ..cubicTo(17, -1, 31, 9, 12, 21)
          ..moveTo(8, 12)
          ..lineTo(16, 12)
          ..moveTo(12, 9)
          ..lineTo(12, 15);
      case Mark.profile:
        path
          ..addOval(Rect.fromCircle(center: const Offset(12, 7), radius: 4))
          ..moveTo(4, 20)
          ..cubicTo(4, 12, 20, 12, 20, 20)
          ..quadraticBezierTo(12, 23, 4, 20);
      case Mark.left:
        path
          ..moveTo(14.5, 6)
          ..lineTo(8.5, 12)
          ..lineTo(14.5, 18);
      case Mark.right:
        path
          ..moveTo(9.5, 6)
          ..lineTo(15.5, 12)
          ..lineTo(9.5, 18);
      case Mark.down:
        path
          ..moveTo(5, 9)
          ..lineTo(12, 16)
          ..lineTo(19, 9);
      case Mark.bell:
        path
          ..moveTo(4, 17)
          ..quadraticBezierTo(6, 14, 6, 10)
          ..arcToPoint(const Offset(18, 10), radius: const Radius.circular(6))
          ..quadraticBezierTo(18, 14, 20, 17)
          ..close()
          ..moveTo(10, 20)
          ..quadraticBezierTo(12, 22, 14, 20)
          ..moveTo(12, 4)
          ..lineTo(12, 2);
      case Mark.close:
        path
          ..moveTo(6, 6)
          ..lineTo(18, 18)
          ..moveTo(6, 18)
          ..lineTo(18, 6);
    }
    c.drawPath(path, p);
  }

  @override
  bool shouldRepaint(_GlyphPainter old) =>
      mark != old.mark || color != old.color;
}
