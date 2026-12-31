part of 'destinations.dart';

/// A calendar date that is being turned on a wheel.
class _When {
  _When(DateTime at) : y = at.year, m = at.month, d = at.day;
  int y, m, d;

  /// Nothing counts before she has turned it.
  bool set = false;
  int get last => DateTime.utc(y, m + 1, 0).day;
  DateTime get date => DateTime.utc(y, m, math.min(d, last));
}

class _Due {
  _Due(DateTime now) : on = _When(now);

  /// 0 by the expected date, 1 by the age on a check-up, 2 not known.
  int seg = 0, weeks = 12, days = 0, ago = 0;
  bool aged = false;
  final _When on;
}

class _Kid {
  _Kid(DateTime now, {this.id, this.name = ''}) : on = _When(now);
  final String? id;
  String name;
  final _When on;
}

/// Everything she entered, before it is saved. Nothing of it is a record.
class Draft {
  Draft(this.now);
  factory Draft.of(Session s) {
    final d = Draft(s.asOf!);
    final p = s.episode('P-02');
    if (p != null) {
      d.hamil = true;
      final on = Session.utcDay(p['on'] ?? p['datedAt']);
      final ago = on == null ? 0 : d.now.difference(on).inDays;
      if (p['basis'] == 'age' && ago <= 28) {
        d.due
          ..seg = 1
          ..aged = true
          ..weeks = (p['datedDays'] as int) ~/ 7
          ..days = (p['datedDays'] as int) % 7
          ..ago = ago;
      } else if (s.age != null) {
        final at = d.now.add(Duration(days: 280 - s.age!));
        d.due.on
          ..y = at.year
          ..m = at.month
          ..d = at.day
          ..set = true;
      } else {
        d.due.seg = 2;
      }
    }
    for (final c in s.children) {
      final kid = _Kid(d.now, id: c['id'], name: c['name'] ?? '');
      final born = Session.utcDay(c['born']);
      if (born != null) {
        kid.on
          ..y = born.year
          ..m = born.month
          ..d = born.day
          ..set = true;
      }
      d.kids.add(kid);
      d.anak = true;
    }
    return d;
  }
  final DateTime now;
  bool hamil = false, anak = false;
  late final due = _Due(now);
  final kids = <_Kid>[];

  static String _iso(DateTime d) => d.toIso8601String().substring(0, 10);
  Json get payload => {
    'pregnancy': !hamil
        ? null
        : switch (due.seg) {
            0 => {'basis': 'due', 'due': _iso(due.on.date)},
            1 => {
              'basis': 'age',
              'weeks': due.weeks,
              'days': due.days,
              'on': _iso(now.subtract(Duration(days: due.ago))),
            },
            _ => {'basis': 'unknown'},
          },
    'children': [
      if (anak)
        for (final k in kids)
          {
            if (k.id != null) 'id': k.id,
            'name': k.name,
            'born': _iso(k.on.date),
          },
    ],
  };
}

/// What an entry means: whether it can be used, its picture and its words.
class _Said {
  const _Said(
    this.say, {
    this.ok = false,
    this.bad = false,
    this.born = false,
    this.look = unknown,
    this.tab = '',
    this.due,
  });
  final String say, tab;
  final bool ok, bad;

  /// The date has passed, so the child may already be here.
  final bool born;
  final Look look;
  final DateTime? due;
}

String _long(DateTime d) => '${d.day} ${months[d.month - 1]} ${d.year}';

_Said _readDue(_Due p, DateTime now) {
  if (p.seg == 2) {
    return const _Said(
      'Tanyakan waktu kontrol, lalu isi dari Profil.',
      ok: true,
      tab: 'Umur belum diisi',
    );
  }
  if (p.seg == 1) {
    if (!p.aged) return const _Said('Putar sampai umur waktu diperiksa.');
    final g = p.weeks * 7 + p.days + p.ago;
    if (g > 280) {
      return const _Said('Lebih dari 40 minggu. Cek umurnya.', bad: true);
    }
    final due = now.add(Duration(days: 280 - g));
    return _Said(
      'Perkiraan lahir ${_long(due)}.',
      ok: true,
      look: lookAt(g),
      tab: weeksOf(g),
      due: due,
    );
  }
  if (!p.on.set) return const _Said('Putar sampai tanggalnya pas.');
  final due = p.on.date, left = due.difference(now).inDays, g = 280 - left;
  if (left < -28) {
    return const _Said('Tanggalnya sudah lama lewat.', bad: true, born: true);
  }
  if (g < 0) {
    return const _Said('Lebih dari 40 minggu lagi. Cek tanggalnya.', bad: true);
  }
  final look = lookAt(g);
  return _Said(
    left < 0
        ? 'Perkiraannya sudah lewat.'
        : look.art == null
        ? 'Ini perkiraan, bukan penilaian medis.'
        : 'Ini perkiraan. Ilustrasinya bukan acuan medis.',
    ok: true,
    bad: left < 0,
    born: left < 0,
    look: look,
    tab: weeksOf(g),
    due: due,
  );
}

final _called = RegExp(r"^\p{L}[\p{L}\p{M} .'-]{0,19}$", unicode: true);
_Said _readKid(_Kid k, DateTime now) {
  if (!k.on.set) return const _Said('Putar sampai tanggal lahirnya pas.');
  final born = k.on.date;
  if (born.isAfter(now)) {
    return const _Said('Tanggalnya belum sampai. Cek lagi ya.', bad: true);
  }
  final m = Session.monthsFrom(born, now), look = lookOf(m);
  final named = _called.hasMatch(k.name);
  return _Said(
    k.name.isEmpty
        ? 'Tinggal nama panggilannya.'
        : !named
        ? 'Nama panggilannya pakai huruf saja.'
        : (m ?? 0) >= 84
        ? 'Buku KIA sampai 6 tahun. Tetap bisa dicatat.'
        : '${k.name} lahir ${_long(born)}.',
    ok: named,
    bad: k.name.isNotEmpty && !named,
    look: look,
    tab: childAge(born, now),
  );
}

enum _Step { siapa, hamil, anak, cek }

/// Where the card, its tab, the bubble and the hills stand.
typedef _Frame = ({
  double top,
  double tab,
  double end,
  double half,
  double cy,
  double r,
  double hy,
});
_Frame _between(_Frame a, _Frame b, double t) {
  double mix(double x, double y) => x + (y - x) * t;
  return (
    top: mix(a.top, b.top),
    tab: mix(a.tab, b.tab),
    end: mix(a.end, b.end),
    half: mix(a.half, b.half),
    cy: mix(a.cy, b.cy),
    r: mix(a.r, b.r),
    hy: mix(a.hy, b.hy),
  );
}

/// One bubble: centre, radius, and how much of it shows.
typedef _Seat = ({double x, double y, double r, double o});

/// Every size on one step, counted from the bottom of the screen, so the
/// button always stays in reach.
class _Room {
  _Room(
    Size screen, {
    required EdgeInsets safe,
    required this.k,
    required double keys,
    required _Step step,
    required int rows,
    required bool more,
    required String sub,
    required String say,
  }) {
    final h = screen.height;
    column = math.min(screen.width, 480);
    left = (screen.width - column) / 2;
    small = column < 356;
    mid = math.min(k, 1.15);
    edge = small ? 12 : 16;
    pad = small ? 14 : 18;
    inner = column - 2 * (edge + pad);
    kb = (keys / 180).clamp(0.0, 1.0);
    double fade(double open, double typing) => open + (typing - open) * kb;
    final rest = h - math.max(small ? 10.0 : 18.0, safe.bottom + 8);
    final end = keys == 0 ? rest : math.min(rest, h - keys - 8);
    button = small ? 54 : 56;
    foot = fade(13 * k * 1.28 + (small ? 18 : 24), 12);
    head = small ? 14 : 20;
    size = (small ? 23 : 25) * mid;
    heading = size * 1.2;
    under = small || sub.isEmpty
        ? 0
        : (_Place._measure(sub, words(k), inner - 4).height + 3) * (1 - kb);
    gap = small ? 12 : 16;
    low = fade(small ? 9 : 14, 12);
    row = step == _Step.siapa
        ? math.max(small ? 74 : 80, 17.5 * mid * 1.2 + 26)
        : math.max(
            small ? (rows > 2 ? 64 : 72) : (rows > 2 ? 70 : 74),
            17 * mid * 1.2 + 13.5 * math.min(k, 1.2) * 1.28 + 22,
          );
    field = small ? 50 : 54;
    wheel = small ? 102 : 138;
    space = small ? 7 : 11;
    info = [
      2 * 14.5 * k * 1.3 + (small ? 14 : 18),
      _Place._measure(say, words(k), inner - (small ? 50 : 62)).height + 14,
      48.0,
    ].reduce(math.max);
    final body = switch (step) {
      _Step.siapa => 2 * row + 10,
      _Step.cek => math.min(rows, 3) * (row + 8) - 8 + (more ? 48 : 0),
      _Step.hamil => 48 + space + wheel + space + info,
      _Step.anak => field + (space + wheel + space + info) * (1 - kb),
    };
    final dated = step == _Step.hamil || step == _Step.anak;
    final tab = dated ? 1 - kb : 0.0;
    tall = small ? 40 : 49;
    bar = small ? 30 : 44;
    bar += math.max(0, safe.top + 6 - (bar - 21));
    final all = head + heading + under + gap + body + low + button + foot;
    final least = bar + (small ? 24 : 28) + tall * tab;
    final wanted = end - all;
    free = wanted < least || rows > 3 && step == _Step.cek;
    final top = math.min(math.max(wanted, least), end - foot - button - 40);
    final above = bar + (small ? 22 : 34), edgeOf = top - tall * tab;
    var r = math.min(
      small ? 84.0 : 120.0,
      (edgeOf - above + (tab > .5 ? 14 : 26)) / 2,
    );
    if (r < 24) r = 0;
    final cy = math.max(
      above + r - (small ? 2 : 6),
      edgeOf + (tab > .5 ? 12 : 20) - r,
    );
    frame = (
      top: top,
      tab: tab,
      end: end,
      half: small ? 100 : 112,
      cy: cy,
      r: r,
      hy: r == 0 ? edgeOf - 20 : cy + r * .62,
    );
  }
  final double k;
  late final double column, left, mid, edge, pad, inner, kb, button, foot;
  late final double head, size, heading, under, gap, low, row, field, wheel;
  late final double space, info, tall;
  late double bar;
  late final bool small, free;
  late final _Frame frame;
  static TextStyle words(double k) => K.type(14.5 * k, height: 1.3);
}

/// Her first data: who is recorded, the date, and one look before it is saved.
/// From Profile the same page changes a single date.
class Begin extends StatefulWidget {
  const Begin(
    this.s, {
    super.key,
    this.edit,
    this.out = const AlwaysStoppedAnimation(0),
    this.leaving = false,
    this.arrive = false,
    this.goal,
    this.card,
  });
  final Session s;

  /// A person to change, or 'anak' and 'hamil' for a new one.
  final String? edit;
  final Animation<double> out;
  final bool leaving;

  /// Comes straight out of the sign-in card.
  final bool arrive;

  /// The leading bubble and the card of Home, on the screen.
  final Rect? Function()? goal;
  final (Rect, double)? Function()? card;
  @override
  State<Begin> createState() => _BeginState();
}

class _BeginState extends State<Begin> with TickerProviderStateMixin {
  Session get s => widget.s;
  bool get edit => widget.edit != null;
  late final Draft d;
  _Step step = _Step.siapa;
  int kid = 0;

  /// Goes back to the check after one correction.
  bool ret = false;

  /// In Profile: this pregnancy is being turned into a child.
  bool turned = false;
  final focus = FocusNode();
  final fields = <_Kid, TextEditingController>{};

  late final move = AnimationController(vsync: this, value: 1);
  late final open = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1000),
  );
  late final keys = AnimationController.unbounded(vsync: this);
  late final turning = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );
  bool? still;
  double inset = 0;

  // The step that is leaving, and everything as it stood when it left.
  (_Step, int)? old;
  int side = 1;
  _Frame? was, now;
  List<_Seat> sat = [], sit = [];

  /// The picture waits a moment after the wheel stops, a warning longer.
  Timer? picture, warning;
  Look? held;
  bool quiet = false, arriving = false;

  @override
  void initState() {
    super.initState();
    if (edit) {
      d = Draft.of(s);
      switch (widget.edit) {
        case 'anak':
          d.anak = true;
          kid = d.kids.length;
          d.kids.add(_Kid(d.now));
          step = _Step.anak;
        case 'hamil' || 'P-02':
          d.hamil = true;
          // She came to fill it in, so the date itself is open.
          if (d.due.seg == 2) d.due.seg = 0;
          step = _Step.hamil;
        default:
          kid = math.max(0, d.kids.indexWhere((k) => k.id == widget.edit));
          step = _Step.anak;
      }
    } else {
      d = s.draft as Draft? ?? Draft(s.asOf!);
      s.draft = d;
      if (widget.arrive) {
        arriving = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) setState(() => arriving = false);
        });
      }
    }
    s.addListener(follow);
    focus.addListener(() => setState(() {}));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final calm = MediaQuery.disableAnimationsOf(context);
    if (calm != still) {
      final first = still == null;
      still = calm;
      if (calm || edit || widget.arrive) {
        open.value = 1;
      } else if (first) {
        open.forward();
      }
    }
    final at = MediaQuery.viewInsetsOf(context).bottom;
    if (at != inset) {
      if (calm || (at - inset).abs() < 80 && !keys.isAnimating) {
        keys.value = at;
      } else {
        keys.animateTo(
          at,
          duration: Duration(milliseconds: at > inset ? 300 : 260),
          curve: at > inset ? K.ease : K.move,
        );
      }
      inset = at;
    }
  }

  void follow() {
    if (!mounted) return;
    if (s.busy && still == false) {
      if (!turning.isAnimating) turning.repeat();
    } else {
      turning.stop();
    }
    setState(() {});
  }

  @override
  void dispose() {
    s.removeListener(follow);
    picture?.cancel();
    warning?.cancel();
    for (final c in [move, open, keys, turning]) {
      c.dispose();
    }
    for (final c in fields.values) {
      c.dispose();
    }
    focus.dispose();
    super.dispose();
  }

  /// Bubbles in order: the pregnancy, then the children.
  int get index => step == _Step.anak ? (d.hamil ? 1 : 0) + kid : 0;
  List<_Said> get people => [
    if (d.hamil) _readDue(d.due, d.now),
    if (d.anak)
      for (final k in d.kids) _readKid(k, d.now),
  ];
  _Said get said => step == _Step.hamil
      ? _readDue(d.due, d.now)
      : _readKid(d.kids[kid], d.now);
  bool get dated => step == _Step.hamil || step == _Step.anak;
  bool get typing => step == _Step.anak && keys.value > 90;
  bool get can => switch (step) {
    _Step.siapa => d.hamil || d.anak,
    _Step.cek => true,
    _ => typing ? d.kids[kid].name.isNotEmpty : said.ok,
  };
  List<_Step> get steps => [
    _Step.siapa,
    if (d.hamil) _Step.hamil,
    if (d.anak) _Step.anak,
    _Step.cek,
  ];

  /// Something on the page was changed by hand.
  void turnTo(VoidCallback change) {
    final before = dated ? said.look : unknown;
    if (s.error != null) s.error = null;
    setState(() {
      held ??= before;
      quiet = true;
      change();
    });
    final art = dated ? said.look.art : null;
    if (art != null) precacheImage(AssetImage(art.asset), context);
    picture?.cancel();
    picture = Timer(const Duration(milliseconds: 140), () {
      setState(() => held = null);
    });
    warning?.cancel();
    warning = Timer(const Duration(milliseconds: 900), () {
      setState(() => quiet = false);
    });
  }

  void goto(_Step to, [int k = 0, int dir = 1]) {
    focus.unfocus();
    picture?.cancel();
    warning?.cancel();
    if (s.error != null) s.error = null;
    setState(() {
      held = null;
      quiet = false;
      old = (step, kid);
      side = dir;
      was = now;
      sat = sit;
      if (to == _Step.anak && k >= d.kids.length) {
        k = d.kids.length;
        d.kids.add(_Kid(d.now));
      }
      step = to;
      kid = k;
    });
    if (still!) {
      old = null;
      move.value = 1;
    } else {
      move
        ..duration = const Duration(milliseconds: 420)
        ..forward(from: 0).whenComplete(() => old = null);
    }
  }

  void next() {
    if (!can || s.busy || widget.leaving) return;
    if (typing) return focus.unfocus();
    if (edit || step == _Step.cek) {
      save();
    } else if (ret) {
      ret = false;
      goto(_Step.cek);
    } else {
      goto(steps[steps.indexOf(step) + 1]);
    }
  }

  void back() {
    if (s.busy || widget.leaving) return;
    if (typing) return focus.unfocus();
    if (edit) {
      if (!turned) return Navigator.pop(context);
      turned = false;
      d
        ..hamil = true
        ..kids.removeLast();
      if (d.kids.isEmpty) d.anak = false;
      return goto(_Step.hamil, 0, -1);
    }
    if (ret) {
      ret = false;
      if (step == _Step.anak && d.kids.length > 1 && !said.ok) {
        d.kids.removeAt(kid);
        kid = 0;
      }
      return goto(_Step.cek, 0, -1);
    }
    final i = steps.indexOf(step);
    if (i == 0) return s.logout();
    final to = steps[i - 1];
    goto(to, to == _Step.anak ? math.max(0, d.kids.length - 1) : 0, -1);
  }

  /// The date has passed: the pregnancy becomes a child with its own date.
  void born() {
    turned = edit;
    ret = false;
    d
      ..hamil = false
      ..anak = true;
    final blank = d.kids.indexWhere((k) => !k.on.set && k.name.isEmpty);
    goto(_Step.anak, blank < 0 ? d.kids.length : blank);
  }

  Future<void> save() async {
    final ok = await s.change('household', d.payload);
    if (!mounted || !ok) return;
    if (edit) {
      Navigator.pop(context);
    } else {
      s.draft = null;
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: edit && !turned && !s.busy,
    onPopInvokedWithResult: (done, _) {
      if (!done) back();
    },
    child: Scaffold(
      backgroundColor: edit ? K.paper : Colors.transparent,
      resizeToAvoidBottomInset: false,
      body: LayoutBuilder(
        builder: (context, box) => AnimatedBuilder(
          animation: Listenable.merge([widget.out, move, open, keys]),
          builder: (context, _) => _scene(context, box.biggest),
        ),
      ),
    ),
  );

  String _title(_Step at) => at == _Step.anak && keys.value > 90
      ? 'Siapa nama panggilannya?'
      : switch (at) {
          _Step.siapa => 'Siapa yang mau dicatat?',
          _Step.hamil when d.due.seg == 1 => 'Berapa umur hamilnya?',
          _Step.hamil when edit => 'Ubah perkiraan lahir',
          _Step.hamil => 'Kapan perkiraan lahirnya?',
          _Step.anak => 'Kapan anakmu lahir?',
          _Step.cek => 'Sudah benar?',
        };
  String _sub(_Step at) => switch (at) {
    _Step.siapa => 'Boleh pilih dua-duanya.',
    _Step.hamil when d.due.seg == 1 => 'Yang tertulis waktu diperiksa.',
    _Step.hamil => 'Lihat catatan dari bidan atau dokter.',
    _Step.anak => 'Umurnya nanti naik sendiri.',
    _Step.cek => 'Bisa diubah kapan saja dari Profil.',
  };

  _Room _room(BuildContext context, Size size) => _Room(
    size,
    safe: MediaQuery.viewPaddingOf(context),
    k: MediaQuery.textScalerOf(context).scale(16) / 16,
    keys: math.max(0, keys.value),
    step: step,
    rows: people.length,
    more: !edit && d.anak && d.kids.length < 6,
    sub: _sub(step),
    say: !dated
        ? ''
        : said.born
        ? '${said.say}\nAnakku sudah lahir'
        : said.say,
  );

  /// Where every bubble belongs on this step.
  List<_Seat> _seats(_Room g, double width) {
    final f = g.frame, x = width / 2, n = people.length;
    final count = math.max(1, n);
    return [
      for (var i = 0; i < count; i++)
        if (step == _Step.cek && n > 1)
          () {
            final full = math.min(f.r * .74, (g.column - 32) / (2 * n * .98));
            final r = full * (i == 0 ? 1 : .93);
            return (
              x: x + (i - (n - 1) / 2) * full * 1.97,
              y: f.top + 8 - r - (i.isEven ? full * .12 : 0) + full * .07,
              r: r,
              o: f.r == 0 ? 0.0 : 1.0,
            );
          }()
        else if (i == index)
          (x: x, y: f.cy, r: f.r, o: f.r == 0 ? 0.0 : 1.0)
        else
          (
            x: i < index ? -70.0 : width + 70,
            y: f.hy + 10,
            r: f.r * .42,
            o: 0.0,
          ),
    ];
  }

  Widget _scene(BuildContext context, Size size) {
    final g = _room(context, size), w = size.width;
    if (was == null && widget.arrive && !still!) {
      // The first frame lies exactly on the sign-in page.
      final p = _Place(
        size,
        safe: MediaQuery.viewPaddingOf(context),
        k: g.k,
        keys: inset,
        note: '',
        said: 0,
      );
      was = (
        top: p.top,
        tab: 0,
        end: p.end,
        half: g.frame.half,
        cy: p.cy,
        r: p.r,
        hy: p.hy,
      );
      sat = [(x: p.px, y: p.cy, r: p.r, o: 1)];
      move
        ..duration = const Duration(milliseconds: 460)
        ..value = 0;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) move.forward(from: 0);
      });
    }
    final length = move.duration?.inMilliseconds ?? 420;
    final ms = move.value == 1 ? 9999.0 : move.value * length;
    final t = move.value == 1 ? 1.0 : K.move.transform(move.value);
    var f = was == null || t == 1 ? g.frame : _between(was!, g.frame, t);
    final seats = _seats(g, w);
    var shown = [
      for (final (i, to) in seats.indexed)
        if (t == 1 || sat.isEmpty)
          to
        else
          () {
            // A bubble that is new here starts small, near its place.
            final from =
                sat.elementAtOrNull(i) ??
                (x: to.x + 70 * side, y: to.y + 40, r: to.r * .7, o: 0.0);
            double mix(double a, double b) => a + (b - a) * t;
            return (
              x: mix(from.x, to.x),
              y: mix(from.y, to.y),
              r: mix(from.r, to.r),
              o:
                  from.o +
                  (to.o - from.o) * _part(ms, 0, to.o > from.o ? 160 : 220),
            );
          }(),
    ];
    now = f;
    sit = shown;

    // On the way to Home the card becomes the panel there.
    final gone = widget.out.value * _GateState.length;
    final talk = widget.leaving ? 1 - _part(gone, 0, 110) : 1.0;
    final goal = widget.leaving ? widget.goal?.call() : null;
    final card = widget.leaving ? widget.card?.call() : null;
    final go = _part(gone, 0, 420, K.move);
    final after = widget.leaving ? 1 - _part(gone, 420, 140) : 1.0;
    var reach = Rect.fromLTRB(
      g.left + g.edge,
      f.top - g.tall * f.tab,
      g.left + g.column - g.edge,
      f.end,
    );
    var brow = g.tall * f.tab, half = f.half;
    if (card != null) {
      reach = Rect.lerp(reach, card.$1, go)!;
      brow += (49 - brow) * go;
      half += (card.$2 - half) * go;
    }
    if (widget.leaving) {
      final lead = d.hamil
          ? 0
          : d.kids.indexed
                .reduce((a, b) => b.$2.on.date.isAfter(a.$2.on.date) ? b : a)
                .$1;
      final fly = _part(gone, 0, 440, K.move);
      shown = [
        for (final (i, e) in shown.indexed)
          i == lead && goal != null
              ? (
                  x: e.x + (goal.center.dx - e.x) * fly,
                  y: e.y + (goal.center.dy - e.y) * fly,
                  r: e.r + (goal.width / 2 - e.r) * fly,
                  o: e.o * after,
                )
              // The others shrink into the name in the corner.
              : (
                  x: e.x + (g.left + g.column - 80 - e.x) * fly,
                  y: e.y + (g.bar - e.y) * fly,
                  r: e.r * (1 - .88 * fly),
                  o: e.o * (1 - _part(gone, 290 + 30.0 * i, 120)),
                ),
      ];
    }
    final rise = open.value * 1000;
    final up = 150 * (1 - _part(rise, 40, 900, K.ease));
    final entering = _part(rise, 0, 300, K.ease);
    return ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: [
          ExcludeSemantics(
            child: Stack(
              fit: StackFit.expand,
              children: [
                CustomPaint(
                  painter: _Sky(
                    Offset(w / 2, f.cy),
                    f.r,
                    1 - _part(gone, 40, 280),
                  ),
                ),
                for (final (i, e) in shown.indexed)
                  if (e.o > .01 && e.r > 8)
                    Positioned(
                      key: ValueKey('gelembung$i'),
                      left: e.x - e.r,
                      top: e.y - e.r + up,
                      child: Opacity(
                        opacity: e.o.clamp(0, 1),
                        child: RepaintBoundary(
                          child: Living(_shown(i), e.r, wait: 60),
                        ),
                      ),
                    ),
                for (var j = 0; j < 3; j++)
                  _hillside(
                    j,
                    w: w,
                    r: math.max(f.r, 60),
                    y:
                        f.hy +
                        [70.0, 120.0, 170.0][j] *
                            (1 - _part(rise, 0, 620, K.ease)) +
                        (430 + 60 * j) * go,
                    grow: (i) => _part(rise, 430 + 110.0 * i, 420, K.pop),
                    shown: 1 - _part(gone, 190, 230),
                  ),
              ],
            ),
          ),
          Positioned.fromRect(
            rect: reach.translate(0, 60 * (1 - entering)),
            child: Opacity(
              opacity: entering * after,
              child: CustomPaint(painter: Rising(brow, half)),
            ),
          ),
          if (f.tab > .02)
            Positioned(
              left: w / 2 - half + 12,
              width: half * 2 - 24,
              top: f.top - g.tall * f.tab + 60 * (1 - entering),
              height: g.tall,
              child: Opacity(
                opacity: talk * f.tab * _part(ms, 70, 170),
                child: _age(g),
              ),
            ),
          Positioned(
            key: const ValueKey('kartu'),
            left: g.left + g.edge,
            width: g.column - g.edge * 2,
            top: f.top + 60 * (1 - entering),
            height: math.max(0, f.end - f.top),
            child: Opacity(
              opacity: talk * entering,
              child: _card(context, g, ms),
            ),
          ),
          Positioned(
            left: g.left + (g.small ? 10 : 18),
            right: g.left + (g.small ? 10 : 18),
            top: g.bar - 24,
            height: 48,
            child: Opacity(opacity: talk, child: _top(g)),
          ),
        ],
      ),
    );
  }

  Look _shown(int i) {
    if (arriving) return (art: Art.bayi);
    if (step == _Step.siapa) return unknown;
    if (i == index && held != null) return held!;
    return people.elementAtOrNull(i)?.look ?? unknown;
  }

  Widget _top(_Room g) {
    final at = steps.indexOf(step), n = steps.length;
    return Stack(
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: Round(
            Icons.chevron_left_rounded,
            step == _Step.siapa ? 'Kembali ke halaman masuk' : 'Kembali',
            back,
          ),
        ),
        if (!edit)
          Center(
            child: Semantics(
              label: 'Langkah ${at + 1} dari $n',
              child: ExcludeSemantics(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var j = 0; j < n; j++)
                      TweenAnimationBuilder<double>(
                        key: ValueKey(j),
                        tween: Tween(end: j <= at ? 1 : 0),
                        duration: K.motion(context, 320),
                        curve: K.ease,
                        builder: (_, u, _) => SizedBox(
                          width: g.small ? 24 : 28,
                          child: Center(
                            child: Opacity(
                              opacity: .45 + .55 * u,
                              child: Glyph(
                                Mark.flower,
                                size: (g.small ? 19 : 22) * (.62 + .38 * u),
                                color: Color.lerp(
                                  const Color(0xffc0677c),
                                  K.active,
                                  u,
                                )!,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _age(_Room g) {
    final r = dated ? said : null;
    final text = r == null || r.tab.isEmpty
        ? (step == _Step.anak ? 'Umur anak' : 'Umur hamil')
        : r.tab;
    return Center(
      child: Padding(
        padding: const EdgeInsets.only(top: 5),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Semantics(
            liveRegion: true,
            child: bigAge(text, g.small ? 26 : 33, g.small ? 14 : 16.5),
          ),
        ),
      ),
    );
  }

  Widget _card(BuildContext context, _Room g, double ms) {
    final last = old;
    final grows = was != null && was!.top - g.frame.top > 40;
    Widget part((_Step, int) at, double dx, double o, bool live) =>
        Positioned.fill(
          key: ValueKey(at),
          child: IgnorePointer(
            ignoring: !live,
            child: ExcludeSemantics(
              excluding: !live,
              child: Opacity(
                opacity: o,
                child: Transform.translate(
                  offset: Offset(dx, 0),
                  child: _content(context, g, at.$1, at.$2),
                ),
              ),
            ),
          ),
        );
    return ClipRect(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: g.pad),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  if (last != null && last != (step, kid) && ms < 180)
                    part(
                      last,
                      -46 * side * _part(ms, 0, 180, K.move),
                      1 - _part(ms, 0, 100),
                      false,
                    ),
                  part(
                    (step, kid),
                    46 * side * (1 - _part(ms, 70, 340, K.ease)),
                    _part(ms, grows ? 185 : 70, 170),
                    true,
                  ),
                ],
              ),
            ),
            SizedBox(
              height: g.button,
              child: _Enter(
                s.busy ? 'Menyimpan…' : null,
                can && !s.busy ? next : null,
                turning,
                g.mid,
                label: typing
                    ? 'Simpan nama'
                    : edit
                    ? 'Simpan'
                    : step == _Step.cek
                    ? 'Masuk ke Beranda'
                    : 'Lanjut',
                arrow: false,
              ),
            ),
            SizedBox(
              height: g.foot,
              child: g.kb > .5
                  ? null
                  : Padding(
                      padding: EdgeInsets.only(top: g.small ? 5 : 8),
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: Semantics(
                          liveRegion: s.error != null,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              s.error ?? 'Contoh dengan data karangan',
                              textScaler: TextScaler.noScaling,
                              style: K.type(
                                13 * g.k,
                                color: s.error == null ? K.muted : K.active,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  /// One step. Its order never changes, so an open keyboard stays open.
  Widget _content(BuildContext context, _Room g, _Step at, int k) =>
      SingleChildScrollView(
        physics: g.free ? null : const NeverScrollableScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(height: g.head),
            SizedBox(
              height: g.heading,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Semantics(
                  header: true,
                  child: Text(
                    _title(at),
                    textScaler: TextScaler.noScaling,
                    style: K.big(g.size),
                  ),
                ),
              ),
            ),
            SizedBox(
              height: g.under,
              child: g.under == 0
                  ? null
                  : Opacity(
                      opacity: 1 - g.kb,
                      child: Padding(
                        padding: const EdgeInsets.only(left: 2, top: 3),
                        child: Text(
                          _sub(at),
                          textScaler: TextScaler.noScaling,
                          overflow: TextOverflow.clip,
                          style: _Room.words(g.k).copyWith(color: K.muted),
                        ),
                      ),
                    ),
            ),
            SizedBox(height: g.gap),
            ...switch (at) {
              _Step.siapa => _who(g),
              _Step.hamil => _dates(g),
              _Step.anak => _child(g, k),
              _Step.cek => _check(g),
            },
            SizedBox(height: g.low),
          ],
        ),
      );

  List<Widget> _who(_Room g) => [
    _Option(
      'Aku sedang hamil',
      Icons.pregnant_woman_rounded,
      K.peach,
      d.hamil,
      g,
      () => turnTo(() => d.hamil = !d.hamil),
    ),
    const SizedBox(height: 10),
    _Option(
      'Anakku sudah lahir',
      Icons.child_care_rounded,
      K.pink,
      d.anak,
      g,
      () => turnTo(() => d.anak = !d.anak),
    ),
  ];

  List<Widget> _dates(_Room g) {
    final p = d.due, r = _readDue(p, d.now);
    final z = 20 * g.mid, first = d.now.subtract(const Duration(days: 40));
    final lastYear = d.now.add(const Duration(days: 300)).year;
    return [
      _Segments(
        g.small
            ? const ['Tanggal', 'Umur', 'Belum tahu']
            : const ['Perkiraan lahir', 'Umur hamil', 'Belum tahu'],
        p.seg,
        g,
        (i) => turnTo(() => p.seg = i),
      ),
      SizedBox(height: g.space),
      SizedBox(
        height: g.wheel,
        child: TweenAnimationBuilder<double>(
          key: ValueKey(p.seg),
          tween: Tween(begin: 0, end: 1),
          duration: K.motion(context, 160),
          builder: (_, o, child) => Opacity(opacity: o, child: child),
          child: switch (p.seg) {
            0 => _date(g, p.on, first.year, lastYear),
            1 => _Drum(g.wheel, [
              (
                36,
                _Wheel(
                  'Minggu',
                  41,
                  p.weeks,
                  (i) => '$i',
                  (i) => turnTo(() {
                    p
                      ..weeks = i
                      ..aged = true;
                  }),
                  size: z,
                  at: .29,
                  unit: 'minggu',
                ),
              ),
              (
                30,
                _Wheel(
                  'Hari',
                  7,
                  p.days,
                  (i) => '$i',
                  (i) => turnTo(() {
                    p
                      ..days = i
                      ..aged = true;
                  }),
                  size: z,
                  at: .3,
                  unit: 'hari',
                ),
              ),
              (
                34,
                _Wheel(
                  'Tanggal diperiksa',
                  29,
                  p.ago,
                  (i) => i == 0
                      ? 'Hari ini'
                      : shortDate(d.now.subtract(Duration(days: i))),
                  (i) => turnTo(() {
                    p
                      ..ago = i
                      ..aged = true;
                  }),
                  size: z * .78,
                  above: 'diperiksa',
                ),
              ),
            ]),
            _ => Container(
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 22),
              decoration: BoxDecoration(
                color: K.fill,
                borderRadius: BorderRadius.circular(26),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: g.inner - 44),
                  child: Text(
                    'KIASA tetap bisa dipakai. Umurnya bisa menyusul.',
                    textAlign: TextAlign.center,
                    textScaler: TextScaler.noScaling,
                    style: K.type(15 * g.k, height: 1.35),
                  ),
                ),
              ),
            ),
          },
        ),
      ),
      SizedBox(height: g.space),
      _info(g, r, 'Putar sampai tanggalnya pas.'),
    ];
  }

  Widget _date(_Room g, _When v, int from, int to) {
    final z = 20 * g.mid;
    return _Drum(g.wheel, [
      (
        30,
        _Wheel(
          'Tanggal',
          v.last,
          math.min(v.d, v.last) - 1,
          (i) => '${i + 1}',
          (i) => turnTo(() {
            v
              ..d = i + 1
              ..set = true;
          }),
          size: z,
        ),
      ),
      (
        36,
        _Wheel(
          'Bulan',
          12,
          v.m - 1,
          (i) => g.small ? months[i].substring(0, 3) : months[i],
          (i) => turnTo(() {
            v
              ..m = i + 1
              ..d = math.min(v.d, v.last)
              ..set = true;
          }),
          size: z,
          say: (i) => months[i],
        ),
      ),
      (
        34,
        _Wheel(
          'Tahun',
          to - from + 1,
          v.y - from,
          (i) => '${from + i}',
          (i) => turnTo(() {
            v
              ..y = from + i
              ..d = math.min(v.d, v.last)
              ..set = true;
          }),
          size: z,
        ),
      ),
    ]);
  }

  List<Widget> _child(_Room g, int n) {
    if (n >= d.kids.length) return const [];
    final k = d.kids[n], r = _readKid(k, d.now);
    final text = fields.putIfAbsent(
      k,
      () => TextEditingController(text: k.name),
    );
    OutlineInputBorder edge(Color? c) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(g.field / 2),
      borderSide: c == null
          ? BorderSide.none
          : BorderSide(color: c, width: 1.8),
    );
    final first = math.min(k.on.y, d.now.year - 8);
    return [
      SizedBox(
        key: const ValueKey('nama'),
        height: g.field,
        child: MediaQuery.withNoTextScaling(
          child: TextField(
            controller: text,
            focusNode: focus,
            enabled: !s.busy && !widget.leaving,
            maxLength: 20,
            autocorrect: false,
            enableSuggestions: false,
            autofillHints: null,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.done,
            onChanged: (v) =>
                turnTo(() => k.name = v.trim().replaceAll('’', "'")),
            onSubmitted: (_) => focus.unfocus(),
            style: K.type(16.5 * g.mid),
            decoration: InputDecoration(
              counterText: '',
              hintText: 'Nama panggilan',
              hintStyle: K.type(16.5 * g.mid, color: K.muted),
              filled: true,
              fillColor: K.fill,
              contentPadding: const EdgeInsets.symmetric(horizontal: 22),
              constraints: BoxConstraints.tightFor(height: g.field),
              border: edge(null),
              enabledBorder: edge(null),
              disabledBorder: edge(null),
              focusedBorder: edge(K.active),
            ),
          ),
        ),
      ),
      SizedBox(
        height: (g.space * 2 + g.wheel + g.info) * (1 - g.kb),
        child: ClipRect(
          child: OverflowBox(
            alignment: Alignment.topCenter,
            minHeight: 0,
            maxHeight: double.infinity,
            child: IgnorePointer(
              ignoring: g.kb > .5,
              child: ExcludeSemantics(
                excluding: g.kb > .5,
                child: Opacity(
                  opacity: 1 - (g.kb * 1.6).clamp(0.0, 1.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(height: g.space),
                      SizedBox(
                        height: g.wheel,
                        child: _date(g, k.on, first, d.now.year),
                      ),
                      SizedBox(height: g.space),
                      _info(g, r, 'Putar sampai tanggal lahirnya pas.'),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ];
  }

  Widget _info(_Room g, _Said r, String hint) {
    final bad = r.bad && !quiet;
    // A pregnancy with records of its own cannot turn into a child here.
    final act =
        bad &&
        r.born &&
        !(edit && s.records.any((e) => e.subject == 'P-02')) &&
        d.kids.length < 6;
    final style = _Room.words(g.k);
    final text = Text.rich(
      TextSpan(
        text: r.bad && quiet ? hint : r.say,
        style: style.copyWith(color: bad ? K.ink : K.muted),
        children: [
          if (act)
            TextSpan(
              text: '\nAnakku sudah lahir',
              style: style.copyWith(
                color: K.active,
                fontWeight: FontWeight.w600,
              ),
            ),
        ],
      ),
      textScaler: TextScaler.noScaling,
      textAlign: bad ? TextAlign.start : TextAlign.center,
    );
    final box = Container(
      height: g.info,
      alignment: Alignment.center,
      padding: EdgeInsets.symmetric(
        horizontal: !bad
            ? 3
            : g.small
            ? 10
            : 14,
      ),
      decoration: BoxDecoration(
        color: bad ? K.soft : null,
        borderRadius: BorderRadius.circular(math.min(22, g.info / 2)),
      ),
      child: bad
          ? Row(
              children: [
                Icon(
                  Icons.info_outline,
                  size: g.small ? 20 : 22,
                  color: K.active,
                ),
                SizedBox(width: g.small ? 7 : 9),
                Expanded(child: text),
              ],
            )
          : text,
    );
    return Semantics(
      liveRegion: true,
      button: act,
      child: act
          ? GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: born,
              child: box,
            )
          : box,
    );
  }

  List<Widget> _check(_Room g) {
    final rows = <(String, String, _Step, int)>[];
    if (d.hamil) {
      final r = _readDue(d.due, d.now);
      rows.add((
        r.due == null
            ? 'Hamil, umur belum diisi'
            : r.tab.startsWith('Lewat')
            ? 'Hamil, ${r.tab.toLowerCase()}'
            : 'Hamil ${r.tab}',
        r.due == null
            ? 'Bisa diisi nanti dari Profil'
            : 'Perkiraan lahir ${_long(r.due!)}',
        _Step.hamil,
        0,
      ));
    }
    if (d.anak) {
      for (final (i, k) in d.kids.indexed) {
        rows.add((
          '${k.name}, ${_readKid(k, d.now).tab}',
          'Lahir ${_long(k.on.date)}',
          _Step.anak,
          i,
        ));
      }
    }
    return [
      for (final (i, (title, note, to, k)) in rows.indexed) ...[
        if (i > 0) const SizedBox(height: 8),
        Semantics(
          button: true,
          label: 'Ubah $title. $note',
          excludeSemantics: true,
          child: Material(
            color: i.isOdd ? const Color(0xfffdebe9) : K.fill,
            borderRadius: BorderRadius.circular(26),
            child: InkWell(
              borderRadius: BorderRadius.circular(26),
              onTap: s.busy
                  ? null
                  : () {
                      ret = true;
                      goto(to, k, -1);
                    },
              child: SizedBox(
                height: g.row,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                title,
                                textScaler: TextScaler.noScaling,
                                style: K.big(17 * g.mid),
                              ),
                              Text(
                                note,
                                textScaler: TextScaler.noScaling,
                                style: K.type(
                                  13.5 * math.min(g.k, 1.2),
                                  color: K.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'Ubah',
                        textScaler: TextScaler.noScaling,
                        style: K.type(
                          14.5 * g.mid,
                          color: K.active,
                          weight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
      if (d.anak && d.kids.length < 6)
        SizedBox(
          height: 48,
          child: Center(
            child: Target(
              'Tambah anak',
              s.busy
                  ? null
                  : () {
                      ret = true;
                      goto(_Step.anak, d.kids.length);
                    },
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.add_rounded, size: 22, color: K.active),
                  const SizedBox(width: 4),
                  Text(
                    'Tambah anak',
                    textScaler: TextScaler.noScaling,
                    style: K.type(
                      16 * g.mid,
                      color: K.active,
                      weight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
    ];
  }
}

/// The card with an age or the logo in a tab of any height, also none.
class Rising extends CustomPainter {
  const Rising(this.tab, this.half);
  final double tab, half;
  @override
  void paint(Canvas c, Size size) {
    final w = size.width, h = size.height, cx = w / 2;
    if (h <= 0) return;
    final low = math.min(30.0, h / 2);
    final path = Path();
    if (tab < 3) {
      path.addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(low)),
      );
    } else {
      final top = math.min(27.0, tab * .55), flare = math.max(.1, tab - top);
      final b = flare * .56;
      final r = math.max(4.0, math.min(30.0, cx - half - flare));
      path
        ..moveTo(0, tab + r)
        ..arcToPoint(Offset(r, tab), radius: Radius.circular(r))
        ..lineTo(cx - half - flare, tab)
        ..cubicTo(
          cx - half - flare + b,
          tab,
          cx - half,
          tab - flare + b,
          cx - half,
          top,
        )
        ..arcToPoint(Offset(cx - half + top, 0), radius: Radius.circular(top))
        ..lineTo(cx + half - top, 0)
        ..arcToPoint(Offset(cx + half, top), radius: Radius.circular(top))
        ..cubicTo(
          cx + half,
          tab - flare + b,
          cx + half + flare - b,
          tab,
          cx + half + flare,
          tab,
        )
        ..lineTo(w - r, tab)
        ..arcToPoint(Offset(w, tab + r), radius: Radius.circular(r))
        ..lineTo(w, h - low)
        ..arcToPoint(Offset(w - low, h), radius: Radius.circular(low))
        ..lineTo(low, h)
        ..arcToPoint(Offset(0, h - low), radius: Radius.circular(low))
        ..close();
    }
    c
      ..drawPath(
        path.shift(const Offset(0, 9)),
        Paint()
          ..color = const Color(0x298a3a2a)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 15),
      )
      ..drawPath(path, Paint()..color = K.card);
  }

  @override
  bool shouldRepaint(Rising old) => old.tab != tab || old.half != half;
}

/// One of the two answers to the first question. Both may be chosen.
class _Option extends StatelessWidget {
  const _Option(this.text, this.icon, this.tint, this.on, this.g, this.onTap);
  final String text;
  final IconData icon;
  final Color tint;
  final bool on;
  final _Room g;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    checked: on,
    label: text,
    onTap: onTap,
    excludeSemantics: true,
    child: TweenAnimationBuilder<double>(
      tween: Tween(end: on ? 1 : 0),
      duration: K.motion(context, 180),
      curve: K.ease,
      builder: (_, v, _) => Material(
        color: Color.lerp(K.fill, const Color(0xffffe8d8), v),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(26),
          side: v < .02
              ? BorderSide.none
              : BorderSide(
                  color: K.active.withValues(alpha: v),
                  width: 2 * v,
                ),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(26),
          child: SizedBox(
            height: g.row,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: g.small ? 10 : 13),
              child: Row(
                children: [
                  Disc(
                    Icon(icon, size: g.small ? 24 : 27, color: K.active),
                    radius: g.small ? 22 : 25,
                    color: tint,
                  ),
                  const SizedBox(width: 13),
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        text,
                        textScaler: TextScaler.noScaling,
                        style: K.big(17.5 * g.mid),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Container(
                    width: 25,
                    height: 25,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Color.lerp(K.card, K.active, v),
                      border: Border.all(
                        color: Color.lerp(
                          const Color(0xffcfa9a5),
                          K.active,
                          v,
                        )!,
                        width: 2,
                      ),
                    ),
                    child: Opacity(
                      opacity: v,
                      child: const Icon(
                        Icons.check_rounded,
                        size: 17,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Three ways to answer, each as wide as its words.
class _Segments extends StatelessWidget {
  const _Segments(this.names, this.index, this.g, this.pick);
  final List<String> names;
  final int index;
  final _Room g;
  final ValueChanged<int> pick;
  @override
  Widget build(BuildContext context) {
    TextStyle style(double z) => K.type(z, weight: FontWeight.w600);
    var z = 14.5 * g.k;
    double sum() =>
        names.fold(0, (a, t) => a + _Place._measure(t, style(z)).width);
    while (sum() > g.inner - 54 && z > 9) {
      z -= .4;
    }
    final pad = (g.inner - sum()) / (names.length * 2);
    var x = 0.0;
    final spots = [
      for (final t in names)
        () {
          final w = _Place._measure(t, style(z)).width + pad * 2;
          x += w;
          return (x - w, w);
        }(),
    ];
    return SizedBox(
      height: 48,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: K.fill,
          borderRadius: BorderRadius.circular(24),
        ),
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: index.toDouble()),
          duration: K.motion(context, 280),
          curve: K.ease,
          builder: (_, at, _) {
            final a = spots[at.floor()], b = spots[at.ceil()];
            final t = at - at.floor();
            return Stack(
              children: [
                Positioned(
                  left: a.$1 + (b.$1 - a.$1) * t + 3,
                  width: a.$2 + (b.$2 - a.$2) * t - 6,
                  top: 3,
                  bottom: 3,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: const Color(0xffffdcc6),
                      borderRadius: BorderRadius.circular(21),
                    ),
                  ),
                ),
                for (final (i, name) in names.indexed)
                  Positioned(
                    left: spots[i].$1,
                    width: spots[i].$2,
                    top: 0,
                    bottom: 0,
                    child: Semantics(
                      container: true,
                      button: true,
                      selected: i == index,
                      inMutuallyExclusiveGroup: true,
                      label: name,
                      onTap: () => pick(i),
                      excludeSemantics: true,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: i == index ? null : () => pick(i),
                        child: Center(
                          child: Text(
                            name,
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.visible,
                            textScaler: TextScaler.noScaling,
                            style: K.type(
                              z,
                              color: i == at.round() ? K.active : K.muted,
                              weight: i == at.round()
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                            ),
                          ),
                        ),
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
}

/// The wheels of one date, with the chosen line behind them.
class _Drum extends StatelessWidget {
  const _Drum(this.height, this.columns);
  final double height;
  final List<(int, Widget)> columns;
  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Center(
        child: Container(
          height: height / 3.6 + 4,
          decoration: BoxDecoration(
            color: K.fill,
            borderRadius: BorderRadius.circular(height),
          ),
        ),
      ),
      Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (wide, child) in columns)
            Expanded(flex: wide, child: child),
        ],
      ),
    ],
  );
}

/// One column to turn, to press above or below, or to step with a reader.
class _Wheel extends StatefulWidget {
  const _Wheel(
    this.label,
    this.count,
    this.value,
    this.text,
    this.onChanged, {
    required this.size,
    this.at = .5,
    this.unit,
    this.above,
    this.say,
  });
  final String label;
  final int count, value;
  final String Function(int) text;
  final String Function(int)? say;
  final ValueChanged<int> onChanged;
  final double size, at;

  /// A word that stands still beside, or above, the chosen value.
  final String? unit, above;
  @override
  State<_Wheel> createState() => _WheelState();
}

class _WheelState extends State<_Wheel> {
  late final turn = FixedExtentScrollController(initialItem: widget.value);
  @override
  void dispose() {
    turn.dispose();
    super.dispose();
  }

  void step(int by) {
    final to = widget.value + by;
    if (to < 0 || to >= widget.count) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      turn.jumpToItem(to);
    } else {
      turn.animateToItem(
        to,
        duration: const Duration(milliseconds: 170),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final v = widget.value, n = widget.count;
    String say(int i) => (widget.say ?? widget.text)(i);
    return Semantics(
      container: true,
      label: widget.label,
      value: say(v),
      increasedValue: v + 1 < n ? say(v + 1) : null,
      decreasedValue: v > 0 ? say(v - 1) : null,
      onIncrease: v + 1 < n ? () => step(1) : null,
      onDecrease: v > 0 ? () => step(-1) : null,
      excludeSemantics: true,
      child: LayoutBuilder(
        builder: (context, box) {
          final h = box.maxHeight, w = box.maxWidth, line = h / 3.6;
          final still = K.type(widget.size * .68, color: K.muted);
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (e) {
              final far = e.localPosition.dy - h / 2;
              // Pressing the chosen line itself confirms what stands there.
              far.abs() > line / 2
                  ? step(far > 0 ? 1 : -1)
                  : widget.onChanged(v);
            },
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                ScrollConfiguration(
                  behavior: ScrollConfiguration.of(context).copyWith(
                    scrollbars: false,
                    overscroll: false,
                    dragDevices: PointerDeviceKind.values.toSet(),
                  ),
                  child: ListWheelScrollView.useDelegate(
                    controller: turn,
                    itemExtent: line,
                    diameterRatio: 12,
                    perspective: .0001,
                    physics: const FixedExtentScrollPhysics(),
                    onSelectedItemChanged: widget.onChanged,
                    childDelegate: ListWheelChildBuilderDelegate(
                      childCount: n,
                      builder: (context, i) => ListenableBuilder(
                        listenable: turn,
                        builder: (context, _) {
                          final p =
                              turn.hasClients &&
                                  turn.position.hasContentDimensions
                              ? turn.offset / line
                              : v.toDouble();
                          final d = i - p, a = d.abs();
                          final o = a < .5
                              ? 1.0
                              : widget.above != null && d < 0
                              ? 0.0
                              : (1.45 - a * .62).clamp(0.0, 1.0);
                          return Opacity(
                            opacity: o,
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: SizedBox(
                                width: w * math.min(widget.at, .5) * 2,
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    widget.text(i),
                                    maxLines: 1,
                                    textScaler: TextScaler.noScaling,
                                    style: K.type(
                                      widget.size *
                                          (1.12 - .14 * math.min(a, 2)),
                                      color: a < .5 ? K.active : K.muted,
                                      weight: a < .5
                                          ? FontWeight.w600
                                          : FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
                if (widget.unit != null)
                  Positioned(
                    left: w * widget.at + widget.size * .8,
                    top: 0,
                    bottom: 0,
                    child: Center(
                      child: Text(
                        widget.unit!,
                        textScaler: TextScaler.noScaling,
                        style: still,
                      ),
                    ),
                  ),
                if (widget.above != null)
                  Positioned(
                    left: 0,
                    right: 0,
                    top: h / 2 - line * 1.4,
                    height: line,
                    child: Center(
                      child: Text(
                        widget.above!,
                        textScaler: TextScaler.noScaling,
                        style: K.type(widget.size * .85, color: K.muted),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
