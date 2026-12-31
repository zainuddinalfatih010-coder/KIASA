part of 'destinations.dart';

/// "Tumbuh": what changes in each week of pregnancy. The words come from
/// fixtures/tumbuh-data.json and no health worker has checked them yet.
typedef Note = ({String title, String text, String source, String icon});

class Week {
  Week._(this.number, Json w)
    : length = w['panjang'],
      weight = w['berat'],
      alike = w['banding'],
      crown = w['ukur'] == 'bokong',
      days = _notes(w['catatan']),
      changes = _notes(w['berubah']);
  final int number;
  final String length;
  final String? weight, alike;

  /// Measured from head to bottom, before the legs can be measured.
  final bool crown;

  /// One note for each day. Week 40 has one.
  final List<Note> days, changes;

  static List<Note> _notes(Object? list) => [
    for (final n in (list as List).cast<Json>())
      (title: n['judul'], text: n['isi'], source: n['sumber'], icon: n['ikon']),
  ];
  static final Map<int, Week> all = {
    for (final MapEntry(:key, :value)
        in ((jsonDecode(growthNotes) as Json)['minggu'] as Json).entries)
      int.parse(key): Week._(int.parse(key), value),
  };

  /// The week of this day, or null where nothing is written.
  static Week? at(int? days) =>
      days == null || days < 0 || days > 280 ? null : all[days ~/ 7];

  static const lead =
      'Ilustrasi, bukan acuan medis. Belum ditelaah tenaga kesehatan.';
  String get sources {
    final names = {
      'NHS',
      if (weight != null) 'Perinatology.com',
      for (final n in [...changes, ...days])
        for (final s in n.source.split(', '))
          if (s.isNotEmpty) s,
    }.toList();
    final last = names.removeLast();
    return names.isEmpty
        ? last
        : names.length == 1
        ? '${names.first} dan $last'
        : '${names.join(', ')}, dan $last';
  }
}

/// Reads the few path commands these icons use.
Path _drawn(String d) {
  final path = Path();
  final parts = RegExp(r'[A-Za-z]|-?\d*\.?\d+').allMatches(d);
  final t = [for (final m in parts) m[0]!];
  var i = 0, op = '';
  var at = Offset.zero, start = Offset.zero, bend = Offset.zero;
  double next() => double.parse(t[i++]);
  while (i < t.length) {
    if (RegExp('[A-Za-z]').hasMatch(t[i])) op = t[i++];
    final base = op == op.toLowerCase() ? at : Offset.zero;
    Offset point() {
      final x = next();
      return base + Offset(x, next());
    }

    final low = op.toLowerCase();
    var turn = at;
    switch (low) {
      case 'm':
        start = at = point();
        path.moveTo(at.dx, at.dy);
        // More pairs after a move are lines.
        op = op == 'm' ? 'l' : 'L';
      case 'l':
        at = point();
        path.lineTo(at.dx, at.dy);
      case 'h':
        at = Offset(base.dx + next(), at.dy);
        path.lineTo(at.dx, at.dy);
      case 'v':
        at = Offset(at.dx, base.dy + next());
        path.lineTo(at.dx, at.dy);
      case 'q' || 't':
        turn = low == 'q' ? point() : at * 2 - bend;
        at = point();
        path.quadraticBezierTo(turn.dx, turn.dy, at.dx, at.dy);
      case 'z':
        path.close();
        at = start;
      default:
        throw FormatException('Unknown path command $op');
    }
    bend = low == 'q' || low == 't' ? turn : at;
  }
  return path;
}

class _Mark extends CustomPainter {
  const _Mark(this.name, this.color);
  final String name;
  final Color color;
  static final _paths = <String, Path>{};
  @override
  void paint(Canvas c, Size size) => c
    ..scale(size.width / 960)
    ..translate(0, 960)
    ..drawPath(
      _paths[name] ??= _drawn(growthMarks[name]!),
      Paint()..color = color,
    );
  @override
  bool shouldRepaint(_Mark old) => old.name != name || old.color != color;
}

/// The note of one day, on Home. The whole card opens the page of its week.
class GrowthCard extends StatelessWidget {
  const GrowthCard(this.s, this.days, {super.key, this.today = true});
  final Session s;

  /// Days of pregnancy on the chosen day.
  final int days;
  final bool today;
  static bool fits(int? days) => Week.at(days) != null;
  @override
  Widget build(BuildContext context) {
    final week = Week.at(days)!, day = days % 7;
    final note = week.days[math.min(day, week.days.length - 1)];
    final title = today ? 'Tumbuh minggu ini' : 'Tumbuh minggu ${week.number}';
    final left = '${7 - day} hari ke minggu ${week.number + 1}';
    final dotted = week.days.length == 7;
    final small = K.type(14, color: K.muted);
    void open() => turn(context, Growth(s, week.number));
    return Semantics(
      container: true,
      button: true,
      label: [
        title,
        note.title,
        note.text.replaceFirst(RegExp(r'\.$'), ''),
        if (dotted) 'Hari ke-${day + 1} dari 7, $left',
        '',
      ].join('. ').trim(),
      onTap: open,
      excludeSemantics: true,
      child: Panel(
        radius: 28,
        padding: EdgeInsets.zero,
        child: InkWell(
          onTap: open,
          borderRadius: BorderRadius.circular(28),
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              K.pad(context),
              16,
              K.pad(context),
              20,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(title, style: K.type(15, color: K.active)),
                    ),
                    symbol(Icons.chevron_right_rounded),
                  ],
                ),
                Text(
                  note.title,
                  style: K.type(18.5, weight: FontWeight.w600, height: 1.2),
                ),
                const SizedBox(height: 2),
                hint(note.text, 14.5),
                if (dotted) ...[
                  const SizedBox(height: 18),
                  LayoutBuilder(
                    builder: (context, box) {
                      final words = TextPainter(
                        text: TextSpan(text: left, style: small),
                        textDirection: TextDirection.ltr,
                        textScaler: MediaQuery.textScalerOf(context),
                      )..layout();
                      final wide = words.width;
                      words.dispose();
                      final dots = SizedBox(
                        height: 20,
                        width: double.infinity,
                        child: CustomPaint(painter: _Seven(day)),
                      );
                      return wide > box.maxWidth * .45
                          ? Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                dots,
                                const SizedBox(height: 6),
                                Text(left, style: small),
                              ],
                            )
                          : Row(
                              children: [
                                Expanded(child: dots),
                                const SizedBox(width: 18),
                                Text(left, style: small),
                              ],
                            );
                    },
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The seven days of one week. The chosen day is ringed.
class _Seven extends CustomPainter {
  const _Seven(this.day);
  final int day;
  @override
  void paint(Canvas c, Size size) {
    // The ring of the first or last day keeps inside the card.
    const edge = 10.0;
    final y = size.height / 2, step = (size.width - edge * 2) / 6;
    Paint line(Color k) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = k;
    final white = Paint()..color = Colors.white;
    c.drawLine(
      Offset(edge, y),
      Offset(size.width - edge, y),
      Paint()
        ..strokeWidth = 3
        ..color = const Color(0xffffe0cd),
    );
    for (var i = 0; i < 7; i++) {
      final at = Offset(edge + step * i, y);
      if (i < day) {
        c
          ..drawCircle(at, 5, white)
          ..drawCircle(
            at,
            5,
            Paint()
              ..color = K.active.withValues(
                alpha: .45 + .5 * i / math.max(day - 1, 1),
              ),
          );
      } else if (i == day) {
        c
          ..drawCircle(at, 9, white)
          ..drawCircle(at, 9, line(K.active))
          ..drawCircle(at, 4.6, Paint()..color = K.active);
      } else {
        c
          ..drawCircle(at, 5, white)
          ..drawCircle(at, 5, line(const Color(0xffe0a9ab)));
      }
    }
  }

  @override
  bool shouldRepaint(_Seven old) => old.day != day;
}

/// Comes to rest with one week in the middle.
class _Rest extends ScrollPhysics {
  const _Rest(this.pitch, {super.parent});
  final double pitch;
  @override
  _Rest applyTo(ScrollPhysics? ancestor) =>
      _Rest(pitch, parent: buildParent(ancestor));
  @override
  Simulation? createBallisticSimulation(ScrollMetrics p, double velocity) {
    if (p.outOfRange) return super.createBallisticSimulation(p, velocity);
    final free = super.createBallisticSimulation(p, velocity);
    final end = free?.x(double.infinity) ?? p.pixels;
    final goal = ((end.isFinite ? end : p.pixels) / pitch).round() * pitch;
    final to = goal.clamp(p.minScrollExtent, p.maxScrollExtent);
    final near = toleranceFor(p);
    if ((to - p.pixels).abs() < near.distance) return null;
    return ScrollSpringSimulation(
      spring,
      p.pixels,
      to,
      velocity,
      tolerance: near,
    );
  }
}

/// Every week from 4 to 40, one at a time.
class Growth extends StatefulWidget {
  const Growth(this.s, this.week, {super.key});
  final Session s;

  /// The week it opens on.
  final int week;
  static const first = 4, last = 40;
  @override
  State<Growth> createState() => _GrowthState();
}

class _GrowthState extends State<Growth> with SingleTickerProviderStateMixin {
  /// In the bubble, in the card, and in the middle of the row.
  late int week = widget.week, told = week, middle = week;
  double pitch = 0;
  ScrollController? row;
  late final change = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 280),
    value: 1,
  )..addListener(_tell);
  bool get calm => MediaQuery.disableAnimationsOf(context);
  double _at(int w) => (w - Growth.first) * pitch;

  void _tell() {
    if (told != week && change.value * 280 >= 110) setState(() => told = week);
  }

  void _pass() {
    final w = (row!.offset / pitch).round() + Growth.first;
    final now = w.clamp(Growth.first, Growth.last);
    if (now != middle) setState(() => middle = now);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final wide = K.column(context) / 5;
    if (wide == pitch) return;
    pitch = wide;
    row?.dispose();
    row = ScrollController(initialScrollOffset: _at(week))..addListener(_pass);
  }

  @override
  void dispose() {
    row?.dispose();
    change.dispose();
    super.dispose();
  }

  /// Only the week it rests on is loaded large.
  void show(int w) {
    if (w == week) return;
    nearby(context, w);
    setState(() => week = w);
    if (calm) {
      setState(() => told = w);
    } else {
      change.forward(from: 0);
    }
  }

  void press(int w) {
    show(w);
    calm
        ? row!.jumpTo(_at(w))
        : row!.animateTo(
            _at(w),
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOut,
          );
  }

  @override
  Widget build(BuildContext context) {
    final small = K.narrow(context), wide = K.column(context);
    final radius = small ? 82.0 : 122.0, y = small ? 166.0 : 206.0;
    final line = y + (small ? 121 : 169), under = small ? 44.0 : 47.0;
    return Scaffold(
      body: Ground(
        centre: Offset(wide / 2, y),
        radius: radius,
        room: 24,
        parts: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: line + under + 20,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    left: small ? 10 : 18,
                    right: small ? 10 : 18,
                    top: small ? 0 : 8,
                    child: Moves(
                      0,
                      bar('Tumbuh', () => Navigator.maybePop(context)),
                    ),
                  ),
                  Positioned(
                    left: wide / 2 - radius,
                    top: y - radius,
                    child: Semantics(
                      image: true,
                      label:
                          'Ilustrasi bayi di minggu $week. Bukan acuan medis.',
                      child: Carried('P-02', Living(lookAt(week * 7), radius)),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    top: line - _Stop.half,
                    height: _Stop.half + under + 20,
                    child: Moves(1, _weeks(small, under)),
                  ),
                ],
              ),
            ),
            SizedBox(height: small ? 2 : 6),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: K.edge(context)),
              child: AnimatedBuilder(
                animation: change,
                builder: (context, child) {
                  final ms = change.value * 280;
                  return Opacity(
                    opacity: change.value == 1
                        ? 1
                        : ms < 110
                        ? 1 - ms / 110
                        : (ms - 110) / 170,
                    child: child,
                  );
                },
                child: _Told(Week.all[told]!, widget.s.age),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _weeks(bool small, double under) =>
      NotificationListener<ScrollEndNotification>(
        onNotification: (_) {
          show(middle);
          return false;
        },
        child: ScrollConfiguration(
          behavior: ScrollConfiguration.of(context).copyWith(
            scrollbars: false,
            dragDevices: PointerDeviceKind.values.toSet(),
          ),
          child: ListView.builder(
            key: const ValueKey('minggu'),
            controller: row,
            scrollDirection: Axis.horizontal,
            physics: _Rest(pitch),
            itemExtent: pitch,
            padding: EdgeInsets.symmetric(horizontal: pitch * 2),
            itemCount: Growth.last - Growth.first + 1,
            itemBuilder: (_, i) {
              final w = i + Growth.first;
              return _Stop(
                w,
                small ? 21 : 27,
                under,
                on: w == middle,
                tap: () => press(w),
              );
            },
          ),
        ),
      );
}

/// One week in the row.
class _Stop extends StatelessWidget {
  const _Stop(
    this.week,
    this.radius,
    this.under, {
    required this.on,
    required this.tap,
  });

  /// From the top of the row to the middle of its bubbles.
  static const half = 42.0;
  final int week;
  final double radius, under;
  final bool on;
  final VoidCallback tap;
  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    selected: on,
    label: 'Minggu $week',
    onTap: tap,
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: tap,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: on ? 1 : 0),
        duration: K.motion(context, 180),
        curve: Curves.easeOut,
        builder: (context, t, _) {
          final r = radius + 4 * t;
          return Stack(
            alignment: Alignment.topCenter,
            clipBehavior: Clip.none,
            children: [
              Positioned(
                top: half - r,
                child: Picture(Art.week(week)!, r, light: true),
              ),
              if (t > 0)
                Positioned(
                  top: half - radius - 8.7,
                  child: Container(
                    width: (radius + 8.7) * 2,
                    height: (radius + 8.7) * 2,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        width: 2.4,
                        color: K.active.withValues(alpha: t),
                      ),
                    ),
                  ),
                ),
              Positioned(
                top: half + under - 11,
                height: 22,
                child: Text(
                  '$week',
                  textScaler: TextScaler.noScaling,
                  style: K.type(
                    Big.fit(context, 16),
                    color: on ? K.active : K.muted,
                    weight: on ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    ),
  );
}

/// The words of one week.
class _Told extends StatelessWidget {
  const _Told(this.week, this.age);
  final Week week;

  /// Today, in days of pregnancy.
  final int? age;
  @override
  Widget build(BuildContext context) {
    final gap = age == null ? 0 : week.number - age! ~/ 7;
    final when = gap == 0
        ? 'Minggu ini'
        : gap > 0
        ? '$gap minggu lagi'
        : '${-gap} minggu lalu';
    final alike = week.alike;
    // "Sebesar stroberi" stands in the second box while there is no weight.
    final thing = alike?.substring(alike.indexOf(' ') + 1);
    final pad = K.pad(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Moves(
          2,
          Panel(
            padding: EdgeInsets.fromLTRB(pad, 20, pad, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Semantics(
                      header: true,
                      child: Big('Minggu ${week.number}', 27, spacing: -.4),
                    ),
                    Text(
                      when,
                      style: K.type(14, color: gap == 0 ? K.active : K.muted),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _box(
                        context,
                        week.length,
                        week.crown ? 'kepala ke bokong' : 'kepala ke tumit',
                        K.fill,
                      ),
                      const SizedBox(width: 10),
                      week.weight != null
                          ? _box(
                              context,
                              week.weight!,
                              'perkiraan berat',
                              K.soft,
                            )
                          : _box(context, thing!, 'kira-kira sebesar', K.soft),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                hint(
                  week.weight == null || alike == null
                      ? 'Angkanya perkiraan. Tiap bayi berbeda.'
                      : 'Kira-kira ${alike[0].toLowerCase()}${alike.substring(1)}. Tiap bayi berbeda.',
                  14.5,
                ),
                const SizedBox(height: 8),
                for (final (i, n) in week.changes.indexed)
                  MergeSemantics(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      child: Row(
                        children: [
                          medal(n.icon, pink: i.isOdd),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  n.title,
                                  style: K.type(
                                    16.5,
                                    weight: FontWeight.w600,
                                    height: 1.2,
                                  ),
                                ),
                                hint(n.text),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(pad, 18, pad, 0),
          child: Moves(3, hint('${Week.lead} Sumber: ${week.sources}.', 13)),
        ),
      ],
    );
  }

  Widget _box(BuildContext context, String value, String note, Color color) =>
      Expanded(
        child: MergeSemantics(
          child: Container(
            constraints: const BoxConstraints(minHeight: 92),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Big(value, 30, color: K.active, spacing: -.5),
                ),
                Text(
                  note,
                  textAlign: TextAlign.center,
                  style: K.type(14, color: K.muted, height: 1.2),
                ),
              ],
            ),
          ),
        ),
      );
}
