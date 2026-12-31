import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'kelopak.dart';
import 'turns.dart';

/// Warm colour behind the leading picture, fading to cream below it.
/// [centre] and [radius] belong to that picture, measured in the page column.
class Warm extends CustomPainter {
  Warm(this.centre, this.radius, [this.motion]) : super(repaint: motion?.tick);

  /// While pages change, the ground comes in with its page.
  final Motion? motion;
  final Offset centre;
  final double radius;
  static const _glows = [
    (.05, 84.0, .85, Color(0xffffb98f), .80),
    (1.02, 118.0, .85, Color(0xfff79a93), .72),
    (.5, 338.0, .95, Color(0xffffcfa6), .75),
    (.9, 17.0, .45, Color(0xffffe2ad), .90),
  ];
  @override
  void paint(Canvas canvas, Size size) {
    final shown = motion?.ground ?? 1;
    if (shown <= 0) return;
    if (shown < 1) {
      canvas.saveLayer(
        Offset.zero & size,
        Paint()..color = Colors.black.withValues(alpha: shown),
      );
    }
    _draw(canvas, size);
    if (shown < 1) canvas.restore();
  }

  void _draw(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = K.paper);
    final w = math.min(size.width, 480.0), left = (size.width - w) / 2;
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..translate(left, 0);
    void glow(double x, double y, double r, Color c, double a) {
      final o = Offset(x, y);
      canvas.drawCircle(
        o,
        r,
        Paint()
          ..shader = RadialGradient(
            colors: [
              c.withValues(alpha: a),
              c.withValues(alpha: a * .55),
              c.withValues(alpha: 0),
            ],
            stops: const [0, .5, 1],
          ).createShader(Rect.fromCircle(center: o, radius: r)),
      );
    }

    for (final (x, y, r, c, a) in _glows) {
      glow(w * x, y, w * r, c, a);
    }
    for (final (i, f) in const [(0, 2.05), (1, 1.68), (2, 1.36)]) {
      canvas.drawCircle(
        centre + Offset(-radius * .05 * i, radius * .04 * i),
        radius * f,
        Paint()..color = Colors.white.withValues(alpha: .10 + .05 * i),
      );
    }
    glow(
      w * .5,
      centre.dy + radius * 1.5,
      w * .95,
      const Color(0xffffd9bd),
      .55,
    );
    final top = centre.dy + radius * .9, end = top + radius * 2.6;
    final fade = Rect.fromLTRB(-left, top, w + left, end);
    canvas
      ..drawRect(
        fade,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [K.paper.withValues(alpha: 0), K.paper],
          ).createShader(fade),
      )
      ..drawRect(
        Rect.fromLTRB(-left, end - 1, w + left, math.max(size.height, end)),
        Paint()..color = K.paper,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(Warm old) =>
      old.centre != centre || old.radius != radius || old.motion != motion;
}

/// A page that scrolls together with its warm ground.
class Ground extends StatelessWidget {
  const Ground({
    super.key,
    required this.child,
    this.centre,
    this.radius = 84,
    this.controller,
    this.room = 0,
    this.parts = false,
  });
  final Widget child;

  /// The child brings its own [Moves], else it moves as one.
  final bool parts;

  /// Centre of the leading picture, below the status bar.
  final Offset? centre;
  final double radius;
  final ScrollController? controller;

  /// Space kept free under the content for anything that floats over it.
  final double room;
  @override
  Widget build(BuildContext context) {
    final safe = MediaQuery.paddingOf(context);
    final c = centre ?? Offset(K.column(context) / 2, 148);
    return LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        controller: controller,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minWidth: double.infinity,
            minHeight: box.maxHeight,
          ),
          child: CustomPaint(
            painter: Warm(c + Offset(0, safe.top), radius, Motion.of(context)),
            child: Padding(
              padding: EdgeInsets.only(
                top: safe.top,
                bottom: safe.bottom + room,
              ),
              child: Align(
                alignment: Alignment.topCenter,
                heightFactor: 1,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: Body(parts ? child : Moves(0, child, whole: true)),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

const lift = [
  BoxShadow(color: Color(0x1a8a3a2a), offset: Offset(0, 8), blurRadius: 28),
];

/// A white card that floats on the ground.
class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.child,
    this.soft = false,
    this.radius = 30,
    this.padding,
    this.bare = false,
  });

  /// Only the content, while something else paints the box.
  final bool bare;
  final Widget child;
  final bool soft;
  final double radius;
  final EdgeInsets? padding;
  @override
  Widget build(BuildContext context) => MetaData(
    metaData: CardMark(radius, soft ? K.soft : K.card),
    child: _box(context),
  );
  Widget _box(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: bare
          ? null
          : soft
          ? K.soft
          : K.card,
      borderRadius: BorderRadius.circular(radius),
      boxShadow: bare ? null : lift,
    ),
    child: Material(
      type: MaterialType.transparency,
      child: Padding(
        padding: padding ?? EdgeInsets.all(K.pad(context)),
        child: child,
      ),
    ),
  );
}

enum Tone {
  warm([Color(0xfffffdf8), Color(0xffffeee1), Color(0xfff7bfae)]),
  bright([Color(0xfffffaf0), Color(0xffffeed0), Color(0xfffbcf9a)]),
  past([Color(0xfffcf6f8), Color(0xffefdfe7), Color(0xffcdb0c0)]),
  rose([Color(0xfffffaf8), Color(0xfffde6e4), Color(0xfff2b7b8)]);

  const Tone(this.colors);
  final List<Color> colors;
}

/// The round frame of a leading picture or number.
class Bubble extends StatelessWidget {
  const Bubble(
    this.radius, {
    super.key,
    this.tone = Tone.warm,
    this.colors,
    this.child,
    this.clip = true,
  });
  final double radius;
  final Tone tone;

  /// Between two tones, while one picture follows another.
  final List<Color>? colors;
  final Widget? child;
  final bool clip;
  @override
  Widget build(BuildContext context) => Container(
    width: radius * 2,
    height: radius * 2,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: RadialGradient(
        center: const Alignment(-.28, -.44),
        radius: .8,
        colors: colors ?? tone.colors,
        stops: const [0, .55, 1],
      ),
      boxShadow: [
        BoxShadow(
          color: const Color(0x38d9735c),
          offset: Offset(0, radius * .1),
          blurRadius: radius * .22,
        ),
      ],
    ),
    foregroundDecoration: BoxDecoration(
      shape: BoxShape.circle,
      border: Border.all(
        color: Colors.white,
        width: (radius * .018).clamp(1.6, 2.4),
      ),
    ),
    child: child == null
        ? null
        : clip
        ? ClipOval(child: child)
        : child,
  );
}

/// One of the pictures made for this style, placed inside its bubble.
enum Art {
  // One rule for every week, so these stay first and in order.
  minggu04(2, 1, 0, 0, file: 'minggu_04'),
  minggu05(2, 1, 0, 0, file: 'minggu_05'),
  minggu06(2, 1, 0, 0, file: 'minggu_06'),
  minggu07(2, 1, 0, 0, file: 'minggu_07'),
  minggu08(2, 1, 0, 0, file: 'minggu_08'),
  minggu09(2, 1, 0, 0, file: 'minggu_09'),
  minggu10(2, 1, 0, 0, file: 'minggu_10'),
  minggu11(2, 1, 0, 0, file: 'minggu_11'),
  minggu12(2, 1, 0, 0, file: 'minggu_12'),
  minggu13(2, 1, 0, 0, file: 'minggu_13'),
  minggu14(2, 1, 0, 0, file: 'minggu_14'),
  minggu15(2, 1, 0, 0, file: 'minggu_15'),
  minggu16(2, 1, 0, 0, file: 'minggu_16'),
  minggu17(2, 1, 0, 0, file: 'minggu_17'),
  minggu18(2, 1, 0, 0, file: 'minggu_18'),
  minggu19(2, 1, 0, 0, file: 'minggu_19'),
  minggu20(2, 1, 0, 0, file: 'minggu_20'),
  minggu21(2, 1, 0, 0, file: 'minggu_21'),
  minggu22(2, 1, 0, 0, file: 'minggu_22'),
  minggu23(2, 1, 0, 0, file: 'minggu_23'),
  minggu24(2, 1, 0, 0, file: 'minggu_24'),
  minggu25(2, 1, 0, 0, file: 'minggu_25'),
  minggu26(2, 1, 0, 0, file: 'minggu_26'),
  minggu27(2, 1, 0, 0, file: 'minggu_27'),
  minggu28(2, 1, 0, 0, file: 'minggu_28'),
  minggu29(2, 1, 0, 0, file: 'minggu_29'),
  minggu30(2, 1, 0, 0, file: 'minggu_30'),
  minggu31(2, 1, 0, 0, file: 'minggu_31'),
  minggu32(2, 1, 0, 0, file: 'minggu_32'),
  minggu33(2, 1, 0, 0, file: 'minggu_33'),
  minggu34(2, 1, 0, 0, file: 'minggu_34'),
  minggu35(2, 1, 0, 0, file: 'minggu_35'),
  minggu36(2, 1, 0, 0, file: 'minggu_36'),
  minggu37(2, 1, 0, 0, file: 'minggu_37'),
  minggu38(2, 1, 0, 0, file: 'minggu_38'),
  minggu39(2, 1, 0, 0, file: 'minggu_39'),
  minggu40(2, 1, 0, 0, file: 'minggu_40'),
  arunaLahir(2.12, null, 0, .10, file: 'aruna_lahir'),
  aruna4Bulan(2.12, null, 0, .10, file: 'aruna_4bln'),
  aruna6Bulan(2.12, null, 0, .10, file: 'aruna_6bln'),
  aruna9Bulan(2.12, null, 0, .10, file: 'aruna_9bln'),
  aruna12Bulan(2.12, null, 0, .10, file: 'aruna_12bln'),
  aruna2Tahun(2.12, null, 0, .10, file: 'aruna_2thn'),
  aruna3Tahun(2.12, null, 0, .10, file: 'aruna_3thn'),
  aruna4Tahun(2.12, null, 0, .10, file: 'aruna_4thn'),
  // Only on the way in: the sign-in page.
  bayi(1.86, 241.8 / 259.9, .045, -.0),
  aruna(2.12, null, 0, .10),
  kehamilanPertama(1.12, 1.12 / 1.94, 0, .34, file: 'kehamilan_pertama'),
  buku(1.62, null, 0, .03),
  kirana(1.89, 1, 0, 0),
  // Before week 4 there is no embryo to show, only cells.
  minggu00(1.72, 1, 0, 0, file: 'minggu_00'),
  minggu02(1.72, 1, 0, 0, file: 'minggu_02'),
  minggu03(1.72, 1, 0, 0, file: 'minggu_03'),
  anak7Tahun(2.12, 1, 0, .10, file: 'anak_7thn'),
  anak10Tahun(2.12, 1, 0, .10, file: 'anak_10thn'),
  ibu(2.12, 1, 0, .10),
  dimas(2.12, 1, 0, .10),
  kuncup(1.8, 1, 0, .12),
  kalender(1.52, 1, 0, 0);

  const Art(this.wide, this.ratio, this.left, this.down, {this.file});

  /// Width, then the shift from the centre, in radii. [left] is in widths.
  final double wide, left, down;
  final double? ratio;
  final String? file;
  String get asset => 'assets/hangat/${file ?? name}.webp';

  /// The last picture stays after the date. A child keeps the picture of the
  /// last drawn age until the next one.
  static Art? week(int w) => switch (w) {
    < 0 => null,
    < 2 => minggu00,
    2 => minggu02,
    3 => minggu03,
    _ => values[math.min(w, 40) - 4],
  };
  bool get unborn =>
      index <= minggu40.index ||
      const {bayi, minggu00, minggu02, minggu03}.contains(this);
  static Art? month(int m) => switch (m) {
    < 0 => null,
    < 4 => arunaLahir,
    < 6 => aruna4Bulan,
    < 9 => aruna6Bulan,
    < 12 => aruna9Bulan,
    < 24 => aruna12Bulan,
    < 36 => aruna2Tahun,
    < 48 => aruna3Tahun,
    < 72 => aruna4Tahun,
    < 84 => aruna,
    < 120 => anak7Tahun,
    _ => anak10Tahun,
  };
}

/// What one bubble shows. Without a picture of its own it is a closed bud.
typedef Look = ({Art? art});
const Look unknown = (art: null);

/// Pregnancy, in days. Null while the date is not known.
Look lookAt(int? days) =>
    days == null || days < 0 ? unknown : (art: Art.week(days ~/ 7));

/// Loads the picture of this week and its neighbours, never all of them.
void nearby(BuildContext context, int week) {
  for (var w = week - 1; w <= week + 1; w++) {
    final art = w > 40 ? null : Art.week(w);
    if (art != null) precacheImage(AssetImage(art.asset), context);
  }
}

/// A child, in whole months.
Look lookOf(int? months) => months == null ? unknown : (art: Art.month(months));

class Face extends StatelessWidget {
  const Face(this.look, this.radius, {super.key, this.past = false});
  final Look look;
  final double radius;
  final bool past;

  /// The picture itself, without its bubble.
  static Widget inside(Look look, double radius) =>
      Picture.inside(look.art ?? Art.kuncup, radius);

  Tone get tone => past
      ? Tone.past
      : look.art == null || look.art!.unborn
      ? Tone.warm
      : Tone.bright;
  @override
  Widget build(BuildContext context) =>
      Bubble(radius, tone: tone, child: inside(look, radius));
}

/// Changes its picture in two steps. The old one has gone completely before
/// the next one comes, so no body ever turns into another.
class Living extends StatefulWidget {
  const Living(
    this.look,
    this.radius, {
    super.key,
    this.past = false,
    this.wait = 0,
  });
  final Look look;
  final double radius;
  final bool past;

  /// Milliseconds before the old picture starts to go.
  final int wait;
  @override
  State<Living> createState() => _LivingState();
}

class _LivingState extends State<Living> with SingleTickerProviderStateMixin {
  late Look shown = widget.look;
  late List<Color> from = _tone(widget.look, widget.past).colors;
  static Tone _tone(Look look, bool past) => Face(look, 1, past: past).tone;
  late bool past = widget.past;
  late final turn = AnimationController(vsync: this, value: 1)
    ..addListener(() => setState(_swap));
  double get _length => widget.wait + 110 + 340;
  double get _at => turn.value * _length;
  void _swap() {
    if (_at >= widget.wait + 110) {
      shown = widget.look;
      past = widget.past;
    }
  }

  @override
  void didUpdateWidget(Living old) {
    super.didUpdateWidget(old);
    if (widget.look == shown && widget.past == past) {
      if (!turn.isAnimating) turn.value = 1;
      return;
    }
    if (MediaQuery.disableAnimationsOf(context)) {
      shown = widget.look;
      past = widget.past;
      turn.value = 1;
    } else if (widget.look != old.look ||
        widget.past != old.past ||
        !turn.isAnimating) {
      from = _colours;
      turn
        ..duration = Duration(milliseconds: _length.round())
        ..forward(from: 0);
    }
  }

  /// The bubble warms or cools evenly while the pictures change.
  List<Color> get _colours {
    final to = _tone(widget.look, widget.past).colors;
    if (turn.value == 1) return to;
    final t = ((_at - widget.wait) / 300).clamp(0.0, 1.0);
    return [for (var i = 0; i < 3; i++) Color.lerp(from[i], to[i], t)!];
  }

  @override
  void dispose() {
    turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final out = widget.wait.toDouble(), at = _at;
    final (o, s) = turn.value == 1
        ? (1.0, 1.0)
        : at < out + 110
        ? (1 - ((at - out) / 110).clamp(0.0, 1.0), 1.0)
        : (
            ((at - out - 110) / 220).clamp(0.0, 1.0),
            .95 + .05 * K.ease.transform(((at - out - 110) / 340).clamp(0, 1)),
          );
    return Bubble(
      widget.radius,
      colors: _colours,
      child: Opacity(
        opacity: o,
        child: Transform.scale(
          scale: s,
          child: Face.inside(shown, widget.radius),
        ),
      ),
    );
  }
}

class Picture extends StatelessWidget {
  const Picture(
    this.art,
    this.radius, {
    super.key,
    this.tone = Tone.warm,
    this.light = false,
  });
  final Art art;
  final double radius;
  final Tone tone;

  /// Takes the smallest file, for a row of many small ones.
  final bool light;
  @override
  Widget build(BuildContext context) =>
      Bubble(radius, tone: tone, child: inside(art, radius, light));
  static Widget inside(Art art, double radius, [bool light = false]) {
    // A small disc shows only the face of a grown-up.
    final near = radius < 30 && (art == Art.ibu || art == Art.dimas);
    final w = art.wide * radius * (near ? 1.32 : 1);
    return OverflowBox(
      maxWidth: double.infinity,
      maxHeight: double.infinity,
      child: Transform.translate(
        offset: Offset(-art.left * w, (near ? .30 : art.down) * radius),
        child: Image(
          image: light
              ? ExactAssetImage(art.asset)
              : AssetImage(art.asset) as ImageProvider,
          width: w,
          height: art.ratio == null ? null : w / art.ratio!,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.medium,
          gaplessPlayback: true,
          excludeFromSemantics: true,
        ),
      ),
    );
  }
}

/// One day on a page of the calendar, standing free. [month] and [weekday] are
/// left out where the page is too small to read them.
class DayPage extends StatelessWidget {
  const DayPage(this.day, this.radius, {super.key, this.month, this.weekday});
  final int day;
  final double radius;
  final String? month, weekday;
  @override
  Widget build(BuildContext context) {
    final r = radius, w = 2.6 * r;
    Widget text(String t, double at, double high, double wide, Color color) =>
        Positioned(
          left: r - wide * r / 2,
          top: r + (at - high / 2) * r,
          width: wide * r,
          height: high * r,
          child: FittedBox(
            child: Text(
              t,
              textScaler: TextScaler.noScaling,
              style: K.big(40, color: color, height: 1.1),
            ),
          ),
        );
    return SizedBox.square(
      dimension: r * 2,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: r * .14,
            right: r * .14,
            top: r * .3,
            bottom: r * .06,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(r * .16),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0x4d8a3a2a),
                    offset: Offset(0, r * .1),
                    blurRadius: r * .26,
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            left: r - w / 2,
            top: r - w / 2,
            width: w,
            height: w,
            child: Image.asset(
              Art.kalender.asset,
              filterQuality: FilterQuality.medium,
              gaplessPlayback: true,
              excludeFromSemantics: true,
            ),
          ),
          if (month != null) text(month!, -.64, .27, .56, Colors.white),
          text('$day', weekday == null ? .22 : .09, .92, 1.3, K.active),
          if (weekday != null) text(weekday!, .72, .27, 1.2, K.muted),
        ],
      ),
    );
  }
}

/// The book on a card that opens and on the page it opens.
class Travels extends StatelessWidget {
  const Travels(this.radius, {super.key});
  final double radius;
  @override
  Widget build(BuildContext context) {
    final book = Picture(Art.buku, radius, tone: Tone.rose);
    return Along('buku', book);
  }
}

/// Kirana's flower. Petals 0 and 1 are Sari's, 2 and 3 the companion's,
/// 4 and 5 the reminder's. A closed pair means that part is not planned.
class Flower extends StatelessWidget {
  const Flower(
    this.radius, {
    super.key,
    this.open = 6,
    this.shut = const {},
    this.bloom = 1,
  });
  final double radius;

  /// 0 is a bud. The petals follow one another.
  final double bloom;

  /// How many petals are open, counted from the first.
  final int open;
  final Set<int> shut;
  static const _order = [1, 3, 5, 0, 2, 4];
  static const _petals = [
    Rect.fromLTWH(-.1639, -.4306, .3181, .4042),
    Rect.fromLTWH(.0111, -.2708, .3917, .3264),
    Rect.fromLTWH(.0111, -.0486, .3917, .3375),
    Rect.fromLTWH(-.1639, .0278, .3181, .4264),
    Rect.fromLTWH(-.3931, -.0458, .3819, .3486),
    Rect.fromLTWH(-.3944, -.2833, .3833, .3361),
  ];
  static const _core = Rect.fromLTWH(-.0861, -.0778, .1722, .1708);
  Widget _part(String name, Rect at, double s, double scale, double turn) =>
      Positioned.fill(
        child: Transform.rotate(
          angle: turn,
          child: Transform.scale(
            scale: scale,
            child: Stack(
              children: [
                Positioned(
                  left: radius + at.left * s,
                  top: radius + at.top * s,
                  width: at.width * s,
                  height: at.height * s,
                  child: Image.asset(
                    'assets/hangat/kelopak_$name.webp',
                    fit: BoxFit.fill,
                    filterQuality: FilterQuality.medium,
                    excludeFromSemantics: true,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
  @override
  Widget build(BuildContext context) {
    final s = 2.36 * .8 * radius;
    final count = [for (var i = 0; i < 6; i++) i < open && !shut.contains(i)];
    return Bubble(
      radius,
      child: Stack(
        children: [
          for (final i in _order)
            TweenAnimationBuilder<double>(
              key: ValueKey(i),
              tween: Tween(end: count[i] ? 1 : 0),
              duration: K.motion(context, count[i] ? 360 : 280),
              curve: K.ease,
              builder: (_, on, _) {
                final t =
                    on * K.ease.transform((bloom * 1.5 - i * .1).clamp(0, 1));
                return SizedBox.square(
                  dimension: radius * 2,
                  child: Stack(
                    children: [
                      _part(
                        '$i',
                        _petals[i],
                        s,
                        .56 + .44 * t,
                        -34 * math.pi / 180 * (1 - t),
                      ),
                    ],
                  ),
                );
              },
            ),
          TweenAnimationBuilder<double>(
            tween: Tween(end: count.where((c) => c).length / 6),
            duration: K.motion(context, 360),
            curve: K.ease,
            builder: (_, t, _) => SizedBox.square(
              dimension: radius * 2,
              child: Stack(
                children: [_part('tengah', _core, s, .72 + .28 * t, 0)],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Joins rows or people that follow one another.
class Dots extends CustomPainter {
  const Dots({this.down = false, this.join = 0});
  final bool down;

  /// Half a run: -1 meets its neighbour at the start, 1 at the end.
  final int join;
  @override
  void paint(Canvas c, Size size) {
    final length = down ? size.height : size.width;
    final n = ((length - (join == 0 ? 3.8 : 6.4)) / 9).floor() + 1;
    if (n < 1) return;
    final start = switch (join) {
      0 => (length - (n - 1) * 9) / 2,
      -1 => 4.5,
      _ => length - 4.5 - (n - 1) * 9,
    };
    final paint = Paint()..color = K.active.withValues(alpha: .4);
    for (var i = 0; i < n; i++) {
      final d = start + i * 9;
      c.drawCircle(
        down ? Offset(size.width / 2, d) : Offset(d, size.height / 2),
        1.9,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(Dots old) => old.down != down || old.join != join;
}

/// A round mark in front of a row, a person or a time.
class Disc extends StatelessWidget {
  const Disc(
    this.child, {
    super.key,
    this.radius = 23,
    this.color = K.peach,
    this.done = false,
    this.word = 'Disetujui',
  });

  /// What the tick means, for a screen reader.
  final String word;
  final Widget child;
  final double radius;
  final Color color;
  final bool done;
  factory Disc.person(
    String name, {
    double radius = 25,
    bool done = false,
    String word = 'Disetujui',
  }) => Disc(
    ClipOval(
      child: SizedBox.square(
        dimension: radius * 2,
        child: Picture.inside(name == 'Dimas' ? Art.dimas : Art.ibu, radius),
      ),
    ),
    radius: radius,
    // Sari is always peach, Dimas always pink.
    color: name == 'Dimas' ? K.pink : K.peach,
    done: done,
    word: word,
  );
  factory Disc.bell({double radius = 25, bool done = false}) => Disc(
    Icon(Icons.notifications_outlined, color: Colors.white, size: radius),
    radius: radius,
    color: K.active,
    done: done,
  );
  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: radius * 2,
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            child: Center(child: child),
          ),
        ),
        if (done)
          Positioned(
            right: -5,
            bottom: -5,
            child: Tick(radius * .42, word: word),
          ),
      ],
    ),
  );
}

/// A green tick: approved, saved or really read.
class Tick extends StatelessWidget {
  const Tick(this.radius, {super.key, this.edge = true, this.word});
  final String? word;
  final double radius;
  final bool edge;
  @override
  Widget build(BuildContext context) => Container(
    width: radius * 2,
    height: radius * 2,
    decoration: BoxDecoration(
      color: K.green,
      shape: BoxShape.circle,
      border: edge ? Border.all(color: K.card, width: 2) : null,
    ),
    child: Icon(
      Icons.check_rounded,
      size: radius * 1.25,
      color: Colors.white,
      semanticLabel: word,
    ),
  );
}

/// A short word in a coloured pill.
class Pill extends StatelessWidget {
  const Pill(this.text, {super.key, this.good = false});
  final String text;
  final bool good;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
    decoration: BoxDecoration(
      color: good ? K.mint : K.peach,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Text(
      text,
      style: K.type(
        13.5,
        color: good ? K.green : K.active,
        weight: FontWeight.w600,
      ),
    ),
  );
}

/// The white round button at the top of a page.
class Round extends StatelessWidget {
  const Round(this.icon, this.label, this.onTap, {super.key});
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Target(
    label,
    onTap,
    Container(
      width: 42,
      height: 42,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white.withValues(alpha: .92),
      ),
      child: Icon(icon, size: 22, color: K.ink),
    ),
  );
}
