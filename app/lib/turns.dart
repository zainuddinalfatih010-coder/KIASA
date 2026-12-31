import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import 'kelopak.dart';

/// How pages change. The menu slides pages sideways, a pressed card grows into
/// its page, and a picture both pages share travels to its new place.

double _part(double at, double from, double ms, [Curve c = Curves.linear]) =>
    c.transform(((at - from) / ms).clamp(0.0, 1.0));

enum _Way { enter, leave, card }

/// Tells the parts of one page how far the change is. Times are in ms.
class Motion extends InheritedWidget {
  const Motion._({
    required this.tick,
    required this.now,
    required this._way,
    required super.child,
    this.outer,
    this.near = 1,
    this.side = 1,
    this.ready = true,
    this.held,
    this.hidden = const {},
  });
  final Listenable tick;
  final (double, bool) Function() now;
  final _Way _way;

  /// A page inside a page also follows the outer one.
  final Motion? outer;

  /// Smaller screens move over a smaller distance.
  final double near;
  static double reach(BuildContext c) =>
      math.min(1, MediaQuery.sizeOf(c).width / 390);

  /// 1 when the menu goes right, -1 when it goes left.
  final double side;

  /// False for the one frame in which everything is measured.
  final bool ready;

  /// Where and how a leaving page was still coming in.
  final (double, double)? held;

  /// Pictures that are travelling, so their places stay empty.
  final Set<Object> hidden;

  static Motion? of(BuildContext c) =>
      c.dependOnInheritedWidgetOfExactType<Motion>();

  double _slide(double ms, int i, bool whole, double side) =>
      side *
      near *
      (whole ? 96 : 84 + 30 * i) *
      (1 - _part(ms, whole ? 40 : 40 + 16.0 * i, 360, K.ease));

  /// What such a page draws above the menu must not react any more.
  bool get leaving => _way == _Way.leave;

  /// Place and opacity of part [i] of the page.
  (Offset, double) part(int index, bool whole) {
    final i = math.min(index, 5);
    final (ms, back) = now();
    switch (_way) {
      case _Way.enter:
        return (Offset(ready ? _slide(ms, i, whole, side) : 0, 0), 1);
      case _Way.leave:
        final h = held;
        return (Offset(h == null ? 0 : _slide(h.$1, i, whole, h.$2), 0), 1);
      case _Way.card:
        return back
            ? (Offset.zero, 1 - _part(ms, 0, 100))
            : (
                Offset(0, 26 * (1 - _part(ms, 90 + 24.0 * i, 320, K.ease))),
                _part(ms, 90 + 24.0 * i, 160),
              );
    }
  }

  /// Shift and opacity of all content together.
  (double, double) get body {
    final (x, o) = outer?.body ?? (0.0, 1.0);
    final (ms, _) = now();
    return switch (_way) {
      _Way.enter => (x, ready ? o * _part(ms, 70, 130) : 0),
      _Way.leave => (
        x - 46 * near * side * _part(ms, 0, 200, K.ease),
        o *
            (1 - _part(ms, 0, 90)) *
            (held == null ? 1 : _part(held!.$1, 70, 130)),
      ),
      _Way.card => (x, o),
    };
  }

  /// Opacity of the coloured ground.
  double get ground {
    final o = outer?.ground ?? 1.0;
    final (ms, back) = now();
    return switch (_way) {
      _Way.enter => ready ? o * _part(ms, 0, 260) : 0,
      _Way.leave => o * (held == null ? 1 : _part(held!.$1, 0, 260)),
      _Way.card => o * (back ? 1 - _part(ms, 50, 130) : _part(ms, 70, 200)),
    };
  }

  bool hides(Object tag) =>
      hidden.contains(tag) || (outer?.hides(tag) ?? false);

  @override
  bool updateShouldNotify(Motion old) =>
      old._way != _way ||
      old.side != side ||
      old.near != near ||
      old.ready != ready ||
      old.held != held ||
      old.hidden != hidden ||
      old.outer != outer ||
      old.tick != tick;
}

/// One part of a page, counted from the top.
class Moves extends StatelessWidget {
  const Moves(this.index, this.child, {super.key, this.whole = false});
  final int index;
  final bool whole;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final m = Motion.of(context);
    if (m == null) return child;
    return AnimatedBuilder(
      animation: m.tick,
      child: RepaintBoundary(child: child),
      builder: (_, child) {
        final (at, o) = m.part(index, whole);
        return Opacity(
          opacity: o,
          child: Transform.translate(offset: at, child: child),
        );
      },
    );
  }
}

/// All content of a page, without its ground.
class Body extends StatelessWidget {
  const Body(this.child, {super.key});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final m = Motion.of(context);
    if (m == null) return child;
    return AnimatedBuilder(
      animation: m.tick,
      child: child,
      builder: (_, child) {
        final (x, o) = m.body;
        return Opacity(
          opacity: o,
          child: Transform.translate(offset: Offset(x, 0), child: child),
        );
      },
    );
  }
}

/// A picture that another page may also show. [grow] draws it half open.
class Carried extends StatelessWidget {
  const Carried(this.tag, this.child, {super.key, this.grow, this.deep = true});
  final Object tag;
  final Widget child;
  final Widget Function(double bloom)? grow;

  /// Also travels into a page that a card opens.
  final bool deep;
  @override
  Widget build(BuildContext context) => Opacity(
    opacity: Motion.of(context)?.hides(tag) == true ? 0 : 1,
    child: deep && grow == null ? Along('gambar-$tag', child) : child,
  );
}

/// A picture that travels between a card and the page it opens.
class Along extends StatelessWidget {
  const Along(this.tag, this.child, {super.key});
  final Object tag;
  final Widget child;
  @override
  Widget build(BuildContext context) => Hero(
    tag: tag,
    curve: const Interval(0, 430 / 540, curve: K.move),
    reverseCurve: K.move.flipped,
    flightShuttleBuilder: (_, _, _, _, to) => FittedBox(
      key: ValueKey('terbang-$tag'),
      child: (to.widget as Hero).child,
    ),
    child: child,
  );
}

/// A card that stays in front of a picture coming out from behind it.
class Cover extends StatelessWidget {
  const Cover(this.shape, this.child, {super.key});
  final Path Function(Size) shape;
  final Widget child;
  @override
  Widget build(BuildContext context) => child;
}

const flowerTag = 'bunga';

class _Flight {
  _Flight(
    this.tag,
    this.from,
    this.to,
    this.what,
    this.ms, {
    this.home = false,
  });
  final Object tag;
  final Rect from, to;
  final Carried what;
  final double ms;

  /// Back into the menu.
  final bool home;
  bool landed = false;
  Rect at(double now) => Rect.lerp(from, to, _part(now, 0, ms, K.move))!;
  double shown(double now) =>
      1 - (home ? _part(now, ms - 50, 50) : _part(now, ms, 100));
}

/// The part of the screen in front of or behind the cards. Read while
/// painting, when the pages below already have their place in this frame.
class _Region extends CustomClipper<Path> {
  _Region(this.stage, this.a, this.b, this.inA, this.inB, Listenable run)
    : super(reclip: run);
  final RenderBox? Function() stage;
  final (Cover, RenderBox)? a, b;
  final bool inA, inB;
  Path? _shape((Cover, RenderBox)? c) {
    final ground = stage();
    if (c == null || ground == null || !c.$2.attached || !c.$2.hasSize) {
      return null;
    }
    return c.$1.shape(c.$2.size).transform(c.$2.getTransformTo(ground).storage);
  }

  @override
  Path getClip(Size size) {
    var path = Path()..addRect(Offset.zero & size);
    for (final (c, inside) in [(a, inA), (b, inB)]) {
      final shape = _shape(c);
      if (shape == null) {
        if (inside) return Path();
        continue;
      }
      path = Path.combine(
        inside ? PathOperation.intersect : PathOperation.difference,
        path,
        shape,
      );
    }
    return path;
  }

  @override
  bool shouldReclip(_Region old) => true;
}

class _Leaf {
  _Leaf(this.child);
  final key = GlobalKey();
  Widget child;
}

/// Holds the page of the chosen tab and changes it in the direction the menu
/// moves. The page that leaves stays for a moment and cannot be pressed.
class Stage extends StatefulWidget {
  const Stage({
    super.key,
    required this.index,
    required this.child,
    required this.menu,
  });
  final int index;
  final Widget child;

  /// Where Kirana's flower stands in the menu.
  final Rect Function(Size) menu;
  @override
  State<Stage> createState() => _StageState();
}

class _StageState extends State<Stage> with SingleTickerProviderStateMixin {
  static const _length = 600.0;
  late final run = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 600),
    value: 1,
  )..addListener(_step);
  late _Leaf page = _Leaf(widget.child);
  _Leaf? old;
  double side = 1;
  (double, double)? held;
  bool ready = true;
  List<_Flight> flights = [];
  Set<Object> hidden = {};
  (Cover, RenderBox)? front, behind;
  double get ms => run.value * _length;

  @override
  void dispose() {
    run.dispose();
    super.dispose();
  }

  void _step() {
    var changed = false;
    for (final f in flights) {
      if (!f.landed && ms >= f.ms) changed = f.landed = true;
    }
    if (old != null && ms >= 260) {
      old = null;
      changed = true;
    }
    if (run.isCompleted && flights.isNotEmpty) {
      flights = [];
      front = behind = null;
      changed = true;
    }
    if (changed) {
      setState(
        () => hidden = {
          for (final f in flights)
            if (!f.landed) f.tag,
        },
      );
    }
  }

  @override
  void didUpdateWidget(Stage was) {
    super.didUpdateWidget(was);
    if (was.index == widget.index) {
      page.child = widget.child;
      return;
    }
    if (MediaQuery.disableAnimationsOf(context)) {
      old = null;
      flights = [];
      hidden = {};
      ready = true;
      page = _Leaf(widget.child);
      run.value = 1;
      return;
    }
    // Pictures already on their way go on from where they are.
    final air = {
      for (final f in flights)
        if (!f.landed && !f.home) f.tag: f.at(ms),
    };
    held = ms < 460 ? (ready ? ms : 0, side) : null;
    side = widget.index > was.index ? 1 : -1;
    old = page;
    page = _Leaf(widget.child);
    final next = page, from = was.index, to = widget.index;
    flights = [];
    ready = false;
    run
      ..stop()
      ..value = 0;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || page != next) return;
      setState(() {
        _depart(air, from, to);
        ready = true;
      });
      run.forward(from: 0);
    });
  }

  (Map<Object, (Carried, Rect)>, (Cover, RenderBox)?) _look(_Leaf leaf) {
    final seen = <Object, (Carried, Rect)>{};
    (Cover, RenderBox)? cover;
    final ground = context.findRenderObject()! as RenderBox;
    void visit(Element e) {
      final w = e.widget;
      if (w is Offstage && w.offstage) return;
      if (w is Cover) cover ??= (w, e.findRenderObject()! as RenderBox);
      if (w is Carried && !seen.containsKey(w.tag)) {
        final box = e.findRenderObject()! as RenderBox;
        final at = box.localToGlobal(Offset.zero, ancestor: ground) & box.size;
        if (at.overlaps(Offset.zero & ground.size)) seen[w.tag] = (w, at);
      }
      e.visitChildren(visit);
    }

    leaf.key.currentContext?.visitChildElements(visit);
    return (seen, cover);
  }

  void _depart(Map<Object, Rect> air, int from, int to) {
    final (a, was) = _look(old!);
    final (b, comes) = _look(page);
    behind = was;
    front = comes;
    final size = (context.findRenderObject()! as RenderBox).size;
    flights = [
      for (final MapEntry(key: tag, value: (what, at)) in b.entries)
        if (tag == flowerTag)
          _Flight(tag, air[tag] ?? widget.menu(size), at, what, 460)
        else if (air[tag] ?? a[tag]?.$2 case final start?)
          _Flight(tag, start, at, what, 400),
      if (a[flowerTag] case (final what, final at)? when from == 2)
        _Flight(
          flowerTag,
          air[flowerTag] ?? at,
          widget.menu(size),
          what,
          300,
          home: true,
        ),
    ];
    hidden = {for (final f in flights) f.tag};
  }

  Widget _leaf(_Leaf leaf, bool leaves) => IgnorePointer(
    key: ValueKey(leaf),
    ignoring: leaves,
    child: ExcludeSemantics(
      excluding: leaves,
      child: HeroMode(
        enabled: !leaves,
        // Leaving also closes the keyboard.
        child: ExcludeFocus(
          excluding: leaves,
          child: Motion._(
            near: Motion.reach(context),
            tick: run,
            now: () => (ms, false),
            way: leaves ? _Way.leave : _Way.enter,
            side: side,
            ready: ready,
            held: leaves ? held : null,
            hidden: hidden,
            child: KeyedSubtree(key: leaf.key, child: leaf.child),
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      if (old case final o?) _leaf(o, true),
      _leaf(page, false),
      if (flights.isNotEmpty)
        IgnorePointer(
          key: const ValueKey('terbang'),
          child: ExcludeSemantics(
            child: AnimatedBuilder(
              animation: run,
              builder: (_, _) {
                // How far each card already covers what is behind it.
                final a = behind == null ? 0.0 : 1 - _part(ms, 0, 90);
                final b = front == null ? 0.0 : _part(ms, 70, 130);
                RenderBox? stage() => context.findRenderObject() as RenderBox?;
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    for (final (inA, inB, o) in [
                      (false, false, 1.0),
                      if (behind != null) (true, false, 1 - a),
                      if (front != null) (false, true, 1 - b),
                      if (behind != null && front != null)
                        (true, true, (1 - a) * (1 - b)),
                    ])
                      if (o > 0)
                        Opacity(
                          key: ValueKey((inA, inB)),
                          opacity: o,
                          child: behind == null && front == null
                              ? _air()
                              : ClipPath(
                                  clipper: _Region(
                                    stage,
                                    behind,
                                    front,
                                    inA,
                                    inB,
                                    run,
                                  ),
                                  child: _air(),
                                ),
                        ),
                  ],
                );
              },
            ),
          ),
        ),
    ],
  );

  /// The pictures on their way.
  Widget _air() => Stack(
    children: [
      for (final f in flights)
        Positioned.fromRect(
          key: ValueKey(f.tag),
          rect: f.at(ms),
          child: Opacity(
            opacity: f.shown(ms),
            child: FittedBox(
              child: SizedBox.fromSize(
                size: f.home ? f.from.size : f.to.size,
                child:
                    f.what.grow?.call(f.home ? 1 : _part(ms, 150, 310)) ??
                    f.what.child,
              ),
            ),
          ),
        ),
    ],
  );
}

/// Content behind the same row of buttons comes in from the side it is on.
class Sideways extends StatefulWidget {
  const Sideways(this.index, this.child, {super.key});
  final int index;
  final Widget child;
  @override
  State<Sideways> createState() => _SidewaysState();
}

class _SidewaysState extends State<Sideways>
    with SingleTickerProviderStateMixin {
  late final AnimationController run =
      AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 400),
        value: 1,
      )..addListener(() {
        if (old != null && run.value >= .5) setState(() => old = null);
      });
  double side = 1;
  late var now = _Leaf(widget.child);
  _Leaf? old;
  @override
  void didUpdateWidget(Sideways was) {
    super.didUpdateWidget(was);
    if (was.index == widget.index) {
      now.child = widget.child;
      return;
    }
    side = widget.index > was.index ? 1 : -1;
    final calm = MediaQuery.disableAnimationsOf(context);
    old = calm ? null : now;
    now = _Leaf(widget.child);
    if (!calm) run.forward(from: 0);
  }

  @override
  void dispose() {
    run.dispose();
    super.dispose();
  }

  Widget _leaf(_Leaf leaf, bool leaves) => AnimatedBuilder(
    animation: run,
    child: KeyedSubtree(key: leaf.key, child: leaf.child),
    builder: (context, child) {
      final ms = run.value * 400, near = Motion.reach(context);
      return Opacity(
        opacity: leaves ? 1 - _part(ms, 0, 80) : _part(ms, 70, 130),
        child: Transform.translate(
          offset: Offset(
            side *
                near *
                (leaves
                    ? -46 * _part(ms, 0, 200, K.ease)
                    : 84 * (1 - _part(ms, 40, 360, K.ease))),
            0,
          ),
          child: child,
        ),
      );
    },
  );

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    children: [
      if (old case final o?)
        Positioned(
          key: ValueKey(o),
          top: 0,
          left: 0,
          right: 0,
          child: IgnorePointer(child: ExcludeSemantics(child: _leaf(o, true))),
        ),
      KeyedSubtree(key: ValueKey(now), child: _leaf(now, false)),
    ],
  );
}

/// Marks a card with its corners, so its page can grow out of it.
class CardMark {
  const CardMark(this.radius, [this.color = K.card]);
  final double radius;
  final Color color;
}

/// The card that was pressed last.
class Spot {
  Spot._(this.box, this.rect, this.mark);
  final RenderBox? box;
  final Rect rect;
  final CardMark mark;
  static Spot? _last;
  static DateTime _when = DateTime(0);

  /// Finds the card under the finger. A very tall card counts as a list, so
  /// only the finger's own place is used.
  static void press(PointerDownEvent e) {
    final hit = HitTestResult(), binding = WidgetsBinding.instance;
    binding.hitTestInView(hit, e.position, e.viewId);
    _when = DateTime.now();
    for (final entry in hit.path) {
      final target = entry.target;
      if (target is RenderMetaData && target.metaData is CardMark) {
        final rect = target.localToGlobal(Offset.zero) & target.size;
        if (rect.height > 420) break;
        _last = Spot._(target, rect, target.metaData as CardMark);
        return;
      }
    }
    _last = Spot._(
      null,
      Rect.fromCenter(center: e.position, width: 52, height: 52),
      const CardMark(26),
    );
  }

  static Spot? take() {
    final s = _last;
    _last = null;
    return DateTime.now().difference(_when).inSeconds < 4 ? s : null;
  }

  /// The card's place now, without the smaller size of the page below. Null
  /// when the card is gone.
  Rect? now(Offset centre) {
    final b = box;
    if (b == null) return rect;
    if (!b.attached || !b.hasSize) return null;
    final a = b.localToGlobal(Offset.zero);
    final z = b.localToGlobal(b.size.bottomRight(Offset.zero));
    Offset undo(Offset o) => centre + (o - centre) / Under.small;
    final at = Rect.fromPoints(undo(a), undo(z));
    return at.overlaps(Offset.zero & Size(centre.dx * 2, centre.dy * 2))
        ? at
        : null;
  }
}

/// Reads an animation as time. Going back has its own, shorter course, unless
/// the way there was not finished.
mixin _Pace<T extends StatefulWidget> on State<T> {
  static const there = 540.0, home = 330.0;
  Animation<double>? _on;
  bool back = false;
  (double, bool) get now {
    final v = _on?.value ?? 0;
    return back ? ((1 - v) * home, true) : (v * there, false);
  }

  void follow(Animation<double>? a) {
    if (a == _on) return;
    _on?.removeStatusListener(_turned);
    _on = a?..addStatusListener(_turned);
  }

  void _turned(AnimationStatus v) {
    if (v == AnimationStatus.reverse) {
      if (_on!.value == 1) {
        back = true;
        returning();
      }
    } else {
      back = false;
    }
  }

  void returning() {}

  @override
  void dispose() {
    _on?.removeStatusListener(_turned);
    super.dispose();
  }
}

/// The page below an opened card: a little smaller and paler.
class Under extends StatefulWidget {
  const Under(this.child, {super.key, this.animation});
  final Animation<double>? animation;
  final Widget child;
  static const small = .95;
  @override
  State<Under> createState() => _UnderState();
}

class _UnderState extends State<Under> with _Pace {
  @override
  Widget build(BuildContext context) {
    final a = widget.animation ?? ModalRoute.of(context)?.secondaryAnimation;
    follow(a);
    if (a == null) return widget.child;
    return AnimatedBuilder(
      animation: a,
      child: widget.child,
      builder: (_, child) {
        final (ms, back) = now;
        final deep = back
            ? 1 - _part(ms, 0, 330, K.move)
            : _part(ms, 0, 430, K.move);
        final pale = back ? 1 - _part(ms, 0, 220) : _part(ms, 60, 300);
        return Transform.scale(
          scale: 1 - (1 - Under.small) * deep,
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              color: K.paper.withValues(alpha: .65 * pale),
            ),
            child: child,
          ),
        );
      },
    );
  }
}

/// The menu goes down while a card's page covers it.
class Sunk extends StatefulWidget {
  const Sunk(this.child, {super.key});
  final Widget child;
  @override
  State<Sunk> createState() => _SunkState();
}

class _SunkState extends State<Sunk> with _Pace {
  @override
  Widget build(BuildContext context) {
    final a = ModalRoute.of(context)?.secondaryAnimation;
    follow(a);
    if (a == null) return widget.child;
    final far = 136 + MediaQuery.viewPaddingOf(context).bottom;
    return AnimatedBuilder(
      animation: a,
      child: widget.child,
      builder: (_, child) {
        final (ms, back) = now;
        final t = back
            ? 1 - _part(ms, 40, 290, K.ease)
            : _part(ms, 0, 260, K.move);
        return Transform.translate(offset: Offset(0, far * t), child: child);
      },
    );
  }
}

class _Frame extends CustomClipper<RRect> {
  const _Frame(this.at);
  final RRect at;
  @override
  RRect getClip(Size size) => at;
  @override
  bool shouldReclip(_Frame old) => old.at != at;
}

/// A page inside the shape of the pressed card, growing to the whole screen.
class _Window extends StatefulWidget {
  const _Window(this.animation, this.spot, this.child);
  final Animation<double> animation;
  final Spot? spot;
  final Widget child;
  @override
  State<_Window> createState() => _WindowState();
}

class _WindowState extends State<_Window> with _Pace {
  late Rect? from = widget.spot?.rect;
  @override
  void returning() =>
      from = widget.spot?.now(MediaQuery.sizeOf(context).center(Offset.zero));

  @override
  Widget build(BuildContext context) {
    follow(widget.animation);
    final outer = Motion.of(context);
    return LayoutBuilder(
      builder: (context, box) {
        final full = Offset.zero & box.biggest;
        // Without a card, as with a screen reader, it slides in.
        final card = from ?? full;
        final slip = from == null;
        final mark = widget.spot?.mark ?? const CardMark(0);
        return Motion._(
          near: Motion.reach(context),
          tick: widget.animation,
          now: () => now,
          way: _Way.card,
          outer: outer,
          child: AnimatedBuilder(
            animation: widget.animation,
            child: widget.child,
            builder: (_, child) {
              final (ms, back) = now;
              final w = back
                  ? 1 - _part(ms, 0, 330, K.move)
                  : _part(ms, 0, 430, K.move);
              final at = Rect.lerp(card, full, w)!;
              final whole = w >= 1 || slip;
              final gone = back ? _part(ms, 0, 200, K.ease) : 0.0;
              final come = back ? 0.0 : 1 - _part(ms, 0, 200, K.ease);
              final shown = switch ((back, slip)) {
                (true, true) => 1 - _part(ms, 0, 150),
                (true, false) => 1 - _part(ms, 160, 130),
                (false, true) => _part(ms, 0, 150),
                (false, false) => _part(ms, 0, 90),
              };
              final paper = back ? 1 - _part(ms, 50, 130) : _part(ms, 70, 200);
              return Opacity(
                opacity: shown,
                child: ClipRRect(
                  clipBehavior: whole ? Clip.none : Clip.antiAlias,
                  clipper: _Frame(
                    RRect.fromRectAndRadius(
                      at,
                      Radius.circular(mark.radius * (1 - w)),
                    ),
                  ),
                  child: ColoredBox(
                    // The card's own colour, then the page's.
                    color: outer != null && w >= 1
                        ? Colors.transparent
                        : Color.lerp(
                            slip ? K.paper : mark.color,
                            K.paper,
                            paper,
                          )!,
                    child: Transform(
                      transform: Matrix4.identity()
                        ..translateByDouble(
                          at.left + (slip ? 46 * (gone + come) : 0),
                          at.top,
                          0,
                          1,
                        )
                        ..scaleByDouble(
                          at.width / full.width,
                          at.width / full.width,
                          1,
                          1,
                        ),
                      child: child,
                    ),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}

/// Opens a page out of the pressed card, and shrinks it back into that card.
class CardRoute extends PageRoute<void> {
  CardRoute(this.page, {required this.calm}) : spot = Spot.take();
  final Widget page;
  final Spot? spot;
  final bool calm;
  static Widget? _stay(
    BuildContext _,
    Animation<double> _,
    Animation<double> _,
    bool _,
    Widget? child,
  ) => child;

  /// The page below moves by itself, see [Under].
  @override
  DelegatedTransitionBuilder? get delegatedTransition => _stay;
  @override
  bool canTransitionTo(TransitionRoute<dynamic> nextRoute) =>
      nextRoute is CardRoute;
  @override
  Color? get barrierColor => null;
  @override
  String? get barrierLabel => null;
  @override
  bool get maintainState => true;
  @override
  Duration get transitionDuration =>
      calm ? Duration.zero : const Duration(milliseconds: 540);
  @override
  Duration get reverseTransitionDuration =>
      calm ? Duration.zero : const Duration(milliseconds: 330);
  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => page;
  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => _Window(animation, spot, Under(child, animation: secondaryAnimation));
}

/// The same movement for a page that opens inside a tab, under the menu.
class Unfold extends StatefulWidget {
  const Unfold({super.key, required this.base, this.page});
  final Widget base;

  /// Null while closed.
  final Widget? page;
  @override
  State<Unfold> createState() => _UnfoldState();
}

class _UnfoldState extends State<Unfold> with SingleTickerProviderStateMixin {
  late final run =
      AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 540),
        reverseDuration: const Duration(milliseconds: 330),
        value: widget.page == null ? 0 : 1,
      )..addStatusListener((v) {
        if (v.isCompleted || v.isDismissed) setState(() {});
      });
  late Widget? page = widget.page;
  Spot? spot;
  @override
  void didUpdateWidget(Unfold old) {
    super.didUpdateWidget(old);
    if (widget.page != null) page = widget.page;
    if ((widget.page == null) == (old.page == null)) return;
    final open = widget.page != null;
    if (open) spot = Spot.take();
    if (MediaQuery.disableAnimationsOf(context)) {
      run.value = open ? 1 : 0;
    } else {
      open ? run.forward() : run.reverse();
    }
  }

  @override
  void dispose() {
    run.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      Offstage(
        offstage: run.isCompleted,
        child: ExcludeSemantics(
          excluding: widget.page != null,
          child: Under(widget.base, animation: run),
        ),
      ),
      if (widget.page != null || !run.isDismissed)
        IgnorePointer(
          ignoring: widget.page == null,
          child: _Window(run, spot, page!),
        ),
    ],
  );
}
