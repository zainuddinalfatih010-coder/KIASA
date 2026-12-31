import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import 'kelopak.dart';

/// What Kirana's page and the menu below it tell each other. The question
/// field stands in the menu's own shape, but the page keeps its text.
class DockLink extends InheritedWidget {
  const DockLink({
    super.key,
    required this.field,
    required this.keyboard,
    required this.safe,
    required super.child,
  });

  /// How far the question field has grown out of the menu, 0 to 1.
  final ValueListenable<double> field;

  /// Height of the keyboard and of the phone's own gesture area.
  final double keyboard, safe;

  /// Without a menu below, the field simply stands at the bottom.
  static DockLink of(BuildContext c) =>
      c.dependOnInheritedWidgetOfExactType<DockLink>() ??
      DockLink(
        field: const AlwaysStoppedAnimation(1),
        keyboard: MediaQuery.viewInsetsOf(c).bottom,
        safe: MediaQuery.paddingOf(c).bottom,
        child: const SizedBox.shrink(),
      );
  @override
  bool updateShouldNotify(DockLink old) =>
      field != old.field || keyboard != old.keyboard || safe != old.safe;
}

double _mix(double a, double b, double t) => a + (b - a) * t;
double _soft(double a, double b, double x) {
  final t = ((x - a) / (b - a)).clamp(0.0, 1.0);
  return t * t * (3 - 2 * t);
}

/// The sizes of the menu on one screen.
class DockSize {
  DockSize(this.width, double scale)
    : small = width < 356,
      big = scale > 1.15,
      text = math.min(scale, 1.15);
  factory DockSize.of(BuildContext c) =>
      DockSize(K.column(c), MediaQuery.textScalerOf(c).scale(16) / 16);
  final double width, text;
  final bool small, big;
  static const below = 10.0;
  double get height => big ? 62 : 60;
  double get field => big ? 52 : 48;
  double get side => small ? 8 : 14;
  double get step => small ? 57 : 67;
  double get bubble => small ? 21 : 22.5;

  /// From the bottom of the menu to the bottom of the question field.
  double get fieldBottom => below + height + 7;

  /// What the menu covers, without and with the question field.
  double get rise => below + height + bubble + 5.5 - 13;
  double get tall => below + height + field + 14;
  double x(int i) => width / 2 + (i - 2) * step;
}

/// Height of a dome with its centre [d] under the edge, flat over [e] on each
/// side, joined to the edge by two arcs of radius [rf].
double _dome(double x, double rho, double d, double e, double rf) {
  x = math.max(0, x.abs() - e);
  final w = math.sqrt(
    math.max(0, (rho + rf) * (rho + rf) - (rf + d) * (rf + d)),
  );
  if (x >= w || rho <= d) return 0;
  return x <= w * rho / (rho + rf)
      ? math.sqrt(rho * rho - x * x) - d
      : rf - math.sqrt(math.max(0, rf * rf - (w - x) * (w - x)));
}

/// The round field with room for the flower under its lower edge.
class DockNotch extends CustomClipper<Path> {
  const DockNotch(this.size_, {this.short = 0, this.flat = false});
  final DockSize size_;

  /// How much narrower than the whole field this part is.
  final double short;

  /// Without the flower, on the keyboard.
  final bool flat;
  @override
  Path getClip(Size size) => fieldPath(
    Offset.zero & size,
    (size.width + short) / 2,
    flat ? 0 : size_.bubble + 5.5,
    20,
    0,
  );
  @override
  bool shouldReclip(DockNotch old) =>
      old.size_.width != size_.width ||
      old.size_.big != size_.big ||
      old.short != short ||
      old.flat != flat;
}

Path fieldPath(Rect r, double centre, double rho, double d, double e) {
  final c = Radius.circular(math.min(r.height, 52) / 2), k = c.x;
  final path = Path()
    ..moveTo(r.left + k, r.top)
    ..lineTo(r.right - k, r.top)
    ..arcToPoint(Offset(r.right - k, r.bottom), radius: c);
  for (var x = r.right - k; x > r.left + k; x -= 2) {
    path.lineTo(
      x,
      r.bottom - math.min(r.height / 2, _dome(x - centre, rho, d, e, 12)),
    );
  }
  return path
    ..lineTo(r.left + k, r.bottom)
    ..arcToPoint(Offset(r.left + k, r.top), radius: c)
    ..close();
}

/// The five menu pages. It floats over the page, which scrolls beneath it.
class PetalDock extends StatefulWidget {
  const PetalDock({
    super.key,
    required this.index,
    required this.onTap,
    required this.field,
    this.asks = false,
    this.waiting = false,
  });
  final int index;
  final ValueChanged<int> onTap;

  /// Follows the question field, for the page above.
  final ValueNotifier<double> field;

  /// The open page has a question field, and a proposal waits for her.
  final bool asks, waiting;
  static const names = ['Beranda', 'Kalender', 'Kirana', 'Kesehatan', 'Profil'];
  static const short = ['Utama', 'Agenda', 'Kirana', 'Sehat', 'Profil'];

  /// Height the menu covers at the bottom of the screen.
  static double room(BuildContext c, {bool asks = false}) {
    final size = DockSize.of(c);
    return MediaQuery.paddingOf(c).bottom + (asks ? size.tall : size.rise);
  }

  @override
  State<PetalDock> createState() => _PetalDockState();
}

class _PetalDockState extends State<PetalDock> with TickerProviderStateMixin {
  static const _tail = Cubic(.4, 0, .12, 1);
  static const _move = [420, 460, 520, 560, 420];
  AnimationController _at(double v) =>
      AnimationController.unbounded(vsync: this, value: v);
  late final left = _at(widget.index + 0.0), right = _at(widget.index + 0.0);
  late final own = [for (var i = 0; i < 5; i++) _at(i == widget.index ? 1 : 0)];
  late final field = _at(widget.asks ? 1 : 0)..addListener(_tell);
  late final dot = _at(widget.waiting ? 1 : 0), ring = _at(1);
  late final all = Listenable.merge([left, right, ...own, field, dot, ring]);

  /// Reduced motion sets the value while the page is being built.
  void _tell() {
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.field.value = field.value;
      });
    } else {
      widget.field.value = field.value;
    }
  }

  void _go(
    AnimationController c,
    double to,
    int ms, [
    Curve curve = Curves.linear,
    int wait = 0,
  ]) {
    if (MediaQuery.disableAnimationsOf(context)) {
      c.value = to;
      return;
    }
    c.animateTo(
      to,
      duration: Duration(milliseconds: ms + wait),
      curve: wait == 0 ? curve : Interval(wait / (ms + wait), 1, curve: curve),
    );
  }

  @override
  void didUpdateWidget(PetalDock old) {
    super.didUpdateWidget(old);
    final to = widget.index;
    if (old.index != to) {
      final at = (left.value + right.value) / 2;
      final n = (to - at).abs().clamp(1.0, 3.0);
      final front = to > at ? right : left, back = to > at ? left : right;
      _go(front, to + 0.0, (230 + 25 * n).round(), K.ease);
      _go(back, to + 0.0, (330 + 35 * n).round(), _tail);
      own[to].value = 0;
      _go(own[to], 1, _move[to], Curves.linear, (110 + 20 * n).round());
      _go(own[old.index], 0, 180);
    }
    if (old.asks != widget.asks) {
      widget.asks ? _go(field, 1, 340, K.ease, 90) : _go(field, 0, 240, K.move);
    }
    if (old.waiting != widget.waiting) {
      _go(dot, widget.waiting ? 1 : 0, 260, widget.waiting ? K.pop : K.ease);
      if (widget.waiting && !MediaQuery.disableAnimationsOf(context)) {
        ring.value = 0;
        _go(ring, 1, 700, K.ease);
      }
    }
  }

  @override
  void dispose() {
    for (final c in [left, right, ...own, field, dot, ring]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = DockSize.of(context);
    final safe = MediaQuery.paddingOf(context).bottom;
    return SizedBox(
      height: safe + size.tall + 30,
      child: Stack(
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: DockPainter(
                    size,
                    safe,
                    () => (
                      left: left.value,
                      right: right.value,
                      own: [for (final c in own) c.value],
                      field: field.value,
                      dot: dot.value,
                      ring: ring.value,
                      panel: 0,
                    ),
                    hint: !widget.asks,
                    repaint: all,
                  ),
                ),
              ),
            ),
          ),
          // The white shape is solid, nothing behind it can be pressed.
          Positioned(
            left: size.side,
            right: size.side,
            bottom: safe + DockSize.below,
            height: widget.asks ? size.height + size.field + 14 : size.height,
            child: const AbsorbPointer(child: SizedBox.expand()),
          ),
          for (var i = 0; i < 5; i++)
            Positioned(
              left: size.x(i) - size.step / 2,
              bottom: safe + 12,
              width: size.step,
              // Above the bubble the question field takes the press.
              height: widget.asks ? size.height + 2 : 71,
              // The bubble answers the press, so no ink on top of it.
              child: Theme(
                data: Theme.of(context).copyWith(
                  splashFactory: NoSplash.splashFactory,
                  highlightColor: Colors.transparent,
                ),
                child: Material(
                  type: MaterialType.transparency,
                  child: Target(
                    PetalDock.names[i],
                    () => widget.onTap(i),
                    key: ValueKey('tab$i'),
                    selected: widget.index == i,
                    SizedBox(
                      width: size.step,
                      height: widget.asks ? size.height + 2 : 71,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// One moment of the menu. [left] and [right] are the edges of the moving
/// bubble in tabs, [own] each icon's small move, [panel] the way to the
/// approval panel.
typedef DockLook = ({
  double left,
  double right,
  List<double> own,
  double field,
  double dot,
  double ring,
  double panel,
});

class DockPainter extends CustomPainter {
  DockPainter(
    this.at,
    this.safe,
    this.look, {
    this.hint = true,
    this.panel,
    this.button,
    super.repaint,
  });
  final DockSize at;
  final double safe;
  final DockLook Function() look;

  /// Paint the field's own words. The page does it once the field is there.
  final bool hint;

  /// Where the approval panel and its button end up, from the bottom left.
  final Rect? Function()? panel, button;

  static const _coral = Color(0xffc0677c), _signal = Color(0xffe8604f);
  static const _cream = Color(0xffffeadb);

  @override
  void paint(Canvas canvas, Size size) {
    final s = look(), g = s.panel.clamp(0.0, 1.0);
    final f = s.field.clamp(0.0, 1.0);
    final w = size.width, h = size.height - safe;
    final bottom0 = h - DockSize.below, top0 = bottom0 - at.height;
    final fieldTop = top0 - at.field - 14;
    double x(int i) => at.x(i);
    final p = ((s.left + s.right) / 2).clamp(-.05, 4.05);
    final stretch = (s.right - s.left).abs().clamp(0.0, 2.4) / 2.4;
    final sq = 1 - (1 - stretch) * (1 - stretch);
    final gone = (1 - g * 3.2).clamp(0.0, 1.0);
    final flat = (1 - (g * 1.8).clamp(0, 1)) * (1 - (f * 2.2).clamp(0, 1));
    final open = _mix(top0, fieldTop, f);
    Rect? place(Rect? Function()? at) => switch (at?.call()) {
      final r? => Rect.fromLTWH(r.left, size.height - r.top, r.width, r.height),
      _ => null,
    };
    final end = place(panel);
    final top = _mix(open, end?.top ?? open, g);
    final bottom = _mix(bottom0, end?.bottom ?? bottom0, g);
    final x0 = _mix(at.side, end?.left ?? at.side, g), x1 = w - x0;
    final low = _mix(27, 34, g), high = _mix(_mix(27, 31, f), 34, g);
    final dy = _mix(13, 15, sq), e = sq * (at.small ? 16 : 21);
    final cx = at.width / 2 + (p - 2) * at.step;

    // The page fades out behind the menu.
    final from = _mix(top0 - 14, open + (at.big ? -8 : 4), f);
    if (panel == null) {
      canvas.drawRect(
        Rect.fromLTRB(0, from - 16, w, from + 28),
        Paint()
          ..shader = ui.Gradient.linear(
            Offset(0, from - 16),
            Offset(0, from + 28),
            [K.paper.withValues(alpha: 0), K.paper],
          ),
      );
      canvas.drawRect(
        Rect.fromLTRB(0, from + 27.5, w, size.height),
        Paint()..color = K.paper,
      );
    }

    // The white shape, its edge swelling around the bubble and the flower.
    double edge(double x) {
      final a =
          _dome(
            x - cx,
            _mix(at.bubble + 5.5, 24, sq),
            dy,
            e,
            _mix(17, 26, sq),
          ) *
          flat;
      final b = _dome(x - at.x(2), 23, 18, 0, 20) * flat;
      final d = math.min(x - x0, x1 - x);
      final corner = d < high
          ? high - math.sqrt(math.max(0, high * high - (high - d) * (high - d)))
          : 0.0;
      return top - math.max(a, b) - math.max(0, math.min(a, b)) * .12 + corner;
    }

    final shape = Path();
    final n = ((x1 - x0) / 2).round();
    for (var i = 0; i <= n; i++) {
      var at = x0 + (x1 - x0) * i / n;
      if (i < 12) {
        at = x0 + high * (1 - math.cos(i / 12 * math.pi / 2)) * .86;
      } else if (i > n - 12) {
        at = x1 - high * (1 - math.cos((n - i) / 12 * math.pi / 2)) * .86;
      }
      i == 0 ? shape.moveTo(at, edge(at)) : shape.lineTo(at, edge(at));
    }
    shape
      ..lineTo(x1, bottom - low)
      ..arcToPoint(Offset(x1 - low, bottom), radius: Radius.circular(low))
      ..lineTo(x0 + low, bottom)
      ..arcToPoint(Offset(x0, bottom - low), radius: Radius.circular(low))
      ..close();
    canvas.drawPath(
      shape.shift(const Offset(0, 7)),
      Paint()
        ..color = const Color(0x2b8a3a2a)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 11),
    );
    canvas.drawPath(shape, Paint()..color = K.card);

    // The question field, growing out of the menu.
    final fy = open + 7, fb = top0 - 7, tall = fb - fy;
    if (tall > 4 && gone > .01) {
      final full = at.width - 2 * (at.side + 7);
      final wide = _mix(150, full, _soft(.1, .95, f));
      final r = Rect.fromLTWH((w - wide) / 2, fy, wide, tall);
      canvas.drawPath(
        fieldPath(r, cx, _mix(at.bubble + 5.5, 24, sq), top0 + dy - fb, e),
        Paint()..color = _cream.withValues(alpha: gone),
      );
      final o = _soft(.68, 1, f) * gone;
      if (hint && o > .01) {
        final t = _words(
          'Tanya atau minta sesuatu',
          16 * at.text,
          FontWeight.w500,
          K.muted.withValues(alpha: o),
        );
        t.paint(canvas, Offset(r.left + 18, r.center.dy - 1 - t.height / 2));
        t.dispose();
        final c = Offset(r.right - tall / 2, r.center.dy);
        canvas.drawCircle(
          c,
          math.max(0, tall / 2 - 5),
          Paint()..color = Colors.white.withValues(alpha: o),
        );
        arrow(canvas, c, K.active.withValues(alpha: o));
      }
    }

    // The bubble, or the approve button it turns into.
    final by = top0 + dy, t = _soft(0, 1, g);
    final goal = place(button);
    final rx = _mix(at.bubble, 18.5, sq) + e, ry = _mix(at.bubble, 18.5, sq);
    var r = Rect.fromCenter(
      center: Offset(cx, by),
      width: 2 * rx,
      height: 2 * ry,
    );
    if (goal != null) r = Rect.lerp(r, goal, t)!;
    final round = RRect.fromRectAndRadius(r, Radius.circular(r.height / 2));

    void icons(bool lit) {
      for (var i = 0; i < 5; i++) {
        final n = (1 - (p - i).abs() / .6).clamp(0.0, 1.0);
        final k = n * n * (3 - 2 * n);
        if (lit && (x(i) - cx).abs() >= rx + 12) continue;
        final y = _mix(top0 + (i == 2 ? 19 : 21), by, k);
        canvas.save();
        canvas.translate(x(i), y);
        canvas.scale(_mix(i == 2 ? 1.1 : 1, 1.06, k) * (at.small ? .98 : 1));
        _icon(
          canvas,
          i,
          lit ? _soft(.2, .8, n) : 0,
          s.own[i].clamp(0.0, 1.0),
          (lit
                  ? Colors.white
                  : i == 2
                  ? _coral
                  : K.muted)
              .withValues(alpha: gone),
          (lit ? K.active : K.card).withValues(alpha: gone),
          gone,
        );
        canvas.restore();
      }
    }

    if (gone > .01) {
      icons(false);
      for (var i = 0; i < 5; i++) {
        final n = (1 - (p - i).abs() / .6).clamp(0.0, 1.0);
        final k = n * n * (3 - 2 * n), line = Offset(x(i), bottom0 - 13);
        for (final (on, o) in [(false, 1 - k), (true, k)]) {
          if (o < .01) continue;
          final t = name(at, i, on, o * gone);
          t.paint(canvas, line - Offset(t.width / 2, t.height / 2));
          t.dispose();
        }
      }
      // A proposal waits. The dot is not needed on Kirana's own page.
      final on =
          s.dot * (1 - (1.6 * (1 - (p - 2).abs())).clamp(0.0, 1.0)) * gone;
      if (on > .01) {
        final c = Offset(x(2) + 11, top0 + 7);
        if (s.ring > 0 && s.ring < 1) {
          canvas.drawCircle(
            c,
            5 + 15 * s.ring,
            Paint()
              ..color = _signal.withValues(alpha: .85 * (1 - s.ring))
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2.6 * (1 - s.ring) + .4,
          );
        }
        canvas.drawCircle(c, 5.2 * on + 1, Paint()..color = K.card);
        canvas.drawCircle(c, 5.2 * on - 1, Paint()..color = _signal);
      }
    }
    final fill = 1 - _soft(.7, 1, g);
    if (fill > .01) {
      canvas.drawRRect(
        round,
        Paint()
          ..shader = ui.Gradient.linear(r.topCenter, r.bottomCenter, [
            Color.lerp(
              const Color(0xffa5305a),
              K.active,
              (g * 2).clamp(0, 1),
            )!.withValues(alpha: fill),
            Color.lerp(
              const Color(0xff7d1539),
              K.active,
              (g * 2).clamp(0, 1),
            )!.withValues(alpha: fill),
          ]),
      );
    }
    if (gone > .01) {
      canvas
        ..save()
        ..clipRRect(round);
      icons(true);
      canvas.restore();
    }
  }

  static void arrow(Canvas canvas, Offset c, Color color) => canvas.drawPath(
    Path()
      ..moveTo(c.dx, c.dy + 7.5)
      ..lineTo(c.dx, c.dy - 7.5)
      ..moveTo(c.dx - 7, c.dy - .5)
      ..lineTo(c.dx, c.dy - 7.5)
      ..lineTo(c.dx + 7, c.dy - .5),
    _line(color, 2.3),
  );

  static Paint _line(Color c, double w) => Paint()
    ..color = c
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  static TextPainter _words(
    String text,
    double size,
    FontWeight weight,
    Color color,
  ) => TextPainter(
    text: TextSpan(
      text: text,
      style: K.type(size, color: color, weight: weight, height: 1.2),
    ),
    textDirection: TextDirection.ltr,
  )..layout();

  /// The name under icon [i]. A narrow screen or large text gets the short one.
  static TextPainter name(DockSize at, int i, bool on, [double shown = 1]) =>
      _words(
        (at.big || at.small ? PetalDock.short : PetalDock.names)[i],
        12 * at.text,
        on ? FontWeight.w600 : FontWeight.w500,
        (on ? K.active : K.muted).withValues(alpha: shown),
      );

  /// The five icons on a grid of 24 around the origin. [k] fills them in, [u]
  /// is the icon's own small move and [ink] shows through the filled one.
  void _icon(
    Canvas c,
    int i,
    double k,
    double u,
    Color color,
    Color ink,
    double shown,
  ) {
    final line = _line(color, 1.9);
    final body = Paint()..color = color.withValues(alpha: color.a * k);
    void both(Path p) => c
      ..drawPath(p, body)
      ..drawPath(p, line);
    switch (i) {
      case 0:
        c.translate(0, -2.4 * math.sin(math.pi * u));
        both(
          Path()
            ..moveTo(-7, -2.2)
            ..lineTo(0, -8.2)
            ..lineTo(7, -2.2)
            ..lineTo(7, 6.2)
            ..arcToPoint(
              const Offset(5.4, 7.8),
              radius: const Radius.circular(1.6),
            )
            ..lineTo(-5.4, 7.8)
            ..arcToPoint(
              const Offset(-7, 6.2),
              radius: const Radius.circular(1.6),
            )
            ..close(),
        );
        if (k < .98) {
          c.drawPath(
            Path()
              ..moveTo(-2.3, 7.6)
              ..lineTo(-2.3, 2.4)
              ..lineTo(2.3, 2.4)
              ..lineTo(2.3, 7.6),
            _line(color.withValues(alpha: color.a * (1 - k)), 1.8),
          );
        }
        if (k > .02) {
          final door = 5.2 * (.3 + .7 * _soft(.15, .75, u));
          c.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(-2.6, 1.6, door, 6.4),
              const Radius.circular(.9),
            ),
            Paint()..color = ink.withValues(alpha: ink.a * k),
          );
        }
      case 1:
        c
          ..drawLine(const Offset(-3.8, -8.8), const Offset(-3.8, -5), line)
          ..drawLine(const Offset(3.8, -8.8), const Offset(3.8, -5), line);
        both(
          Path()..addRRect(
            RRect.fromRectAndRadius(
              const Rect.fromLTWH(-7.6, -6.6, 15.2, 14.6),
              const Radius.circular(2.8),
            ),
          ),
        );
        final mark = k > .5 ? ink : color;
        c.drawLine(
          const Offset(-7.4, -2.4),
          const Offset(7.4, -2.4),
          _line(mark, 1.5)..strokeCap = StrokeCap.butt,
        );
        c
          ..save()
          ..translate(0, -2.4)
          ..scale(1, math.max(.03, math.cos(math.pi * u).abs()))
          ..translate(0, 2.4);
        final turning = k > .5 && u > .02 && u < .98;
        if (turning) {
          c
            ..drawRect(
              const Rect.fromLTRB(-7.4, -2.4, 7.4, 8.6),
              Paint()..color = Colors.white,
            )
            ..drawLine(
              const Offset(-7.4, 8.6),
              const Offset(7.4, 8.6),
              _line(ink, 1.4),
            );
        }
        if (u >= .5 && k > .5) {
          c.drawRRect(
            RRect.fromRectAndRadius(
              const Rect.fromLTWH(-.4, 1.2, 5.4, 5),
              const Radius.circular(1.5),
            ),
            Paint()..color = ink,
          );
        } else {
          for (final x in const [-4.0, 0.0, 4.0]) {
            for (final y in const [.9, 4.4]) {
              c.drawCircle(Offset(x, y), 1.05, Paint()..color = mark);
            }
          }
        }
        c.restore();
      case 2:
        final petal = Path()
          ..moveTo(0, -2.1)
          ..cubicTo(-4.4, -4.9, -3.2, -9.6, 0, -10.4)
          ..cubicTo(3.2, -9.6, 4.4, -4.9, 0, -2.1)
          ..close();
        for (var j = 0; j < 6; j++) {
          final o = (u * 1.9 - j * .15).clamp(0.0, 1.0), e = o * (2 - o);
          c
            ..save()
            ..rotate((60 * j + _mix(-30, 0, e)) * math.pi / 180)
            ..scale(_mix(.8, 1.14, e))
            ..drawPath(petal, Paint()..color = color)
            ..restore();
        }
        c.drawCircle(
          Offset.zero,
          _mix(1.7, 2.5, k),
          Paint()
            ..color = Color.lerp(
              const Color(0xfff0a48e),
              const Color(0xffffcf8f),
              k,
            )!.withValues(alpha: shown),
        );
      case 3:
        double beat(double from, double long) =>
            math.sin(math.pi * ((u - from) / long).clamp(0.0, 1.0));
        c.scale(
          1 + .24 * beat(0, .42) - .07 * beat(.42, .2) + .13 * beat(.6, .4),
        );
        both(
          Path()
            ..moveTo(0, 7.9)
            ..cubicTo(-5.6, 4, -8.6, 1.1, -8.6, -2.5)
            ..cubicTo(-8.6, -5.2, -6.6, -7.2, -4.2, -7.2)
            ..cubicTo(-2.4, -7.2, -.9, -6.2, 0, -4.7)
            ..cubicTo(.9, -6.2, 2.4, -7.2, 4.2, -7.2)
            ..cubicTo(6.6, -7.2, 8.6, -5.2, 8.6, -2.5)
            ..cubicTo(8.6, 1.1, 5.6, 4, 0, 7.9)
            ..close(),
        );
        final cross = _line(k > .5 ? ink : color, 1.8);
        c
          ..drawLine(const Offset(0, -2.7), const Offset(0, 2.9), cross)
          ..drawLine(const Offset(-2.8, .1), const Offset(2.8, .1), cross);
      default:
        final tilt = math.sin(2 * math.pi * u) * (1 - u);
        both(
          Path()..addOval(
            Rect.fromCircle(
              center: Offset(2.3 * tilt, -4 - 1.7 * math.sin(math.pi * u)),
              radius: 3.7,
            ),
          ),
        );
        both(
          Path()
            ..moveTo(-7.3, 7.6)
            ..cubicTo(-7.3, 3.9, -4.2, 2.2, 0, 2.2)
            ..cubicTo(4.2, 2.2, 7.3, 3.9, 7.3, 7.6)
            ..close(),
        );
    }
  }

  @override
  bool shouldRepaint(DockPainter old) =>
      old.at.width != at.width ||
      old.at.big != at.big ||
      old.safe != safe ||
      old.hint != hint ||
      old.panel != panel ||
      old.button != button;
}
