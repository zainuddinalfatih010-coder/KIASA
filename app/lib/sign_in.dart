part of 'destinations.dart';

const _refused = 'Akun atau kata sandi belum sesuai.';

/// Progress of a movement that starts at [from] and takes [ms].
double _part(
  double at,
  double from,
  double ms, [
  Curve curve = Curves.linear,
]) => curve.transform(((at - from) / ms).clamp(0.0, 1.0));

enum _Front { masuk, awal }

/// Shows the sign-in page, her first questions, or the app. What stood in front
/// stays on top for a moment while its picture moves to its place in Home.
class Gate extends StatefulWidget {
  const Gate(this.s, this.page, {super.key});
  final Session s;
  final Widget Function() page;
  @override
  State<Gate> createState() => _GateState();
}

class _GateState extends State<Gate> with SingleTickerProviderStateMixin {
  static const length = 560;
  late final out =
      AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: length),
      )..addStatusListener((v) {
        if (v == AnimationStatus.completed) setState(() => leaving = false);
      });
  final page = GlobalKey();
  late _Front? front = _wanted;
  _Front? last;
  bool leaving = false, arrive = false;
  RenderBox? baby, card;
  double half = 0;

  /// The picture that belongs to whoever signed in.
  Look? look;
  Size area = Size.zero;
  Warm? warm;

  @override
  void initState() {
    super.initState();
    widget.s.addListener(change);
  }

  @override
  void didUpdateWidget(Gate old) {
    super.didUpdateWidget(old);
    if (old.s == widget.s) return;
    old.s.removeListener(change);
    widget.s.addListener(change);
    change();
  }

  @override
  void dispose() {
    widget.s.removeListener(change);
    out.dispose();
    super.dispose();
  }

  _Front? get _wanted => widget.s.current == null
      ? _Front.masuk
      : widget.s.starting
      ? _Front.awal
      : null;
  void change() {
    final now = _wanted;
    if (now != front) {
      last = front;
      front = now;
      out.value = 0;
      baby = card = null;
      warm = null;
      look = null;
      final calm = MediaQuery.disableAnimationsOf(context);
      arrive = last == _Front.masuk && now == _Front.awal && !calm;
      leaving = now == null && !calm;
      final s = widget.s;
      if (now == null && s.data['subjects'] != null) {
        look = seen(s, s.subject);
        final art = look!.art;
        if (art != null) precacheImage(AssetImage(art.asset), context);
      }
      if (leaving) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || !leaving) return;
          _look();
          setState(() {});
          out.forward(from: 0);
        });
      }
    }
    setState(() {});
  }

  /// Finds the picture and the background of the page below.
  void _look() {
    void visit(Element e, bool arc) {
      final w = e.widget;
      if (w is CustomPaint && w.painter is Warm && warm == null) {
        warm = w.painter! as Warm;
        area = Size.copy((e.renderObject! as RenderBox).size);
      }
      if (arc && w is Bubble && baby == null) {
        baby = e.renderObject as RenderBox?;
      }
      if (w is TabPanel && card == null) {
        card = e.renderObject as RenderBox?;
        half = w.half;
      }
      e.visitChildren((c) => visit(c, arc || w.key == const ValueKey('arc')));
    }

    page.currentContext?.visitChildElements((e) => visit(e, false));
  }

  static Rect? _at(RenderBox? b) =>
      b == null || !b.attached ? null : b.localToGlobal(Offset.zero) & b.size;
  Rect? goal() => _at(baby);
  (Rect, double)? panel() {
    final at = _at(card);
    return at == null ? null : (at, half);
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      if (leaving)
        ColoredBox(
          color: K.paper,
          child: warm == null
              ? null
              : OverflowBox(
                  alignment: Alignment.topCenter,
                  minHeight: 0,
                  maxHeight: double.infinity,
                  child: CustomPaint(painter: warm, size: area),
                ),
        ),
      if (front == null)
        AnimatedBuilder(
          key: const ValueKey('halaman'),
          animation: out,
          builder: (context, child) => Opacity(
            opacity: leaving ? _part(out.value * length, 270, 230) : 1,
            child: child,
          ),
          child: KeyedSubtree(key: page, child: widget.page()),
        ),
      if (front ?? (leaving ? last : null) case final top?)
        IgnorePointer(
          key: ValueKey(top),
          ignoring: leaving,
          child: ExcludeSemantics(
            excluding: leaving,
            child: top == _Front.masuk
                ? SignIn(
                    widget.s,
                    out: out,
                    leaving: leaving,
                    goal: goal,
                    look: baby == null ? null : look,
                  )
                : Begin(
                    widget.s,
                    out: out,
                    leaving: leaving,
                    arrive: arrive,
                    goal: goal,
                    card: panel,
                  ),
          ),
        ),
    ],
  );
}

/// A sunrise: the picture comes up from behind three hills, with one card.
class SignIn extends StatefulWidget {
  const SignIn(
    this.s, {
    super.key,
    this.out = const AlwaysStoppedAnimation(0),
    this.leaving = false,
    this.goal,
    this.look,
  });
  final Session s;
  final Animation<double> out;
  final bool leaving;

  /// Where the picture belongs in Home, on the screen.
  final Rect? Function()? goal;

  /// What the picture becomes on its way there.
  final Look? look;
  @override
  State<SignIn> createState() => _SignInState();
}

class _SignInState extends State<SignIn> with TickerProviderStateMixin {
  static const opening = 1200.0;

  /// Letters in the password that was just sent. The text itself is gone.
  int sent = 0;
  bool obscure = true, empty = true;
  String note = '';
  bool? still;
  double inset = 0;
  final name = TextEditingController(), pass = TextEditingController();
  final nameFocus = FocusNode(), focus = FocusNode();
  late final intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );
  // Six breaths, then the page rests.
  late final breath = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 4200 * 6),
  );
  late final keys = AnimationController.unbounded(vsync: this);
  late final said = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 300),
    reverseDuration: const Duration(milliseconds: 180),
  );
  late final turning = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  Session get s => widget.s;
  bool get waiting => s.busy && !widget.leaving;
  String? get message => widget.leaving
      ? null
      : s.waking
      ? 'Layanan demo sedang disiapkan. Bisa sekitar satu menit.'
      : s.error;

  @override
  void initState() {
    super.initState();
    s.addListener(follow);
    for (final f in [nameFocus, focus]) {
      f.addListener(() => setState(() {}));
    }
    pass.addListener(() {
      if (pass.text.isEmpty != empty) setState(() => empty = !empty);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final calm = MediaQuery.disableAnimationsOf(context);
    if (calm != still) {
      final first = still == null;
      still = calm;
      // A message is never kept waiting behind the opening.
      if (calm || first && s.error != null) {
        intro.value = 1;
      } else if (first) {
        intro.forward();
      }
      calm ? breath.value = 1 : breath.forward(from: 0);
    }
    final now = MediaQuery.viewInsetsOf(context).bottom;
    if (now != inset) {
      // Newer phones move the keyboard frame by frame, others in one step.
      if (calm || (now - inset).abs() < 80 && !keys.isAnimating) {
        keys.value = now;
      } else {
        keys.animateTo(
          now,
          duration: Duration(milliseconds: now > inset ? 300 : 260),
          curve: now > inset ? K.ease : K.move,
        );
      }
      inset = now;
    }
    follow();
  }

  @override
  void didUpdateWidget(SignIn old) {
    super.didUpdateWidget(old);
    follow();
  }

  /// Keeps the message and the turning flower in step with the session.
  void follow() {
    final m = message, calm = still ?? true;
    if (m != null) {
      note = m;
      calm ? said.value = 1 : said.forward();
    } else {
      calm ? said.value = 0 : said.reverse();
    }
    if (waiting && !calm) {
      if (!turning.isAnimating) turning.repeat();
    } else {
      turning.stop();
    }
    if (!s.busy) sent = 0;
  }

  @override
  void dispose() {
    s.removeListener(follow);
    for (final c in [intro, breath, keys, said, turning]) {
      c.dispose();
    }
    name.dispose();
    pass.dispose();
    nameFocus.dispose();
    focus.dispose();
    super.dispose();
  }

  void login() {
    if (s.busy || widget.leaving) return;
    final who = name.text.trim().toLowerCase();
    if (who.isEmpty || pass.text.isEmpty) {
      s
        ..error = 'Isi nama akun dan kata sandi dulu.'
        ..notify();
      (who.isEmpty ? nameFocus : focus).requestFocus();
      return;
    }
    sent = pass.text.length;
    s.login(who, pass.text);
    pass.clear();
  }

  /// The examples that anyone may open. They are made for this visitor alone.
  Future<void> visit() async {
    if (s.busy || widget.leaving) return;
    nameFocus.unfocus();
    focus.unfocus();
    final example = await panel<String>(
      context,
      'Pilih data contoh',
      Builder(
        builder: (c) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            hint(
              'Tanpa kata sandi. Semua datanya karangan, dan salinannya hanya untukmu.',
            ),
            const SizedBox(height: 6),
            line(
              Disc.person('Sari'),
              'Sari, ibu',
              'Hamil 24 minggu. Kirana langsung menyiapkan kontrolnya.',
              () => Navigator.pop(c, 'contoh'),
            ),
            line(
              Disc.person('Dimas'),
              'Dimas, keluarga',
              'Melihat tugas perjalanan yang disetujui Sari.',
              () => Navigator.pop(c, 'dimas'),
            ),
            line(
              const Picture(Art.kuncup, 25),
              'Ibu baru',
              'Mulai dari kosong dan isi sendiri.',
              () => Navigator.pop(c, 'baru'),
            ),
          ],
        ),
      ),
    );
    if (example == null || !mounted || s.busy || widget.leaving) return;
    sent = 0;
    pass.clear();
    await s.visit(example);
  }

  /// A message about the last try goes once she types again.
  void typing(String _) {
    if (s.busy || s.error == null) return;
    s
      ..error = null
      ..notify();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.transparent,
    resizeToAvoidBottomInset: false,
    body: LayoutBuilder(
      builder: (context, box) => AnimatedBuilder(
        animation: Listenable.merge([widget.out, intro, breath, keys, said, s]),
        builder: (context, _) => _scene(context, box.biggest),
      ),
    ),
  );

  Widget _scene(BuildContext context, Size size) {
    final w = size.width;
    final g = _Place(
      size,
      safe: MediaQuery.viewPaddingOf(context),
      k: MediaQuery.textScalerOf(context).scale(16) / 16,
      keys: math.max(0, keys.value),
      note: note,
      said: K.ease.transform(said.value),
    );
    final at = intro.value * opening;
    final gone = widget.out.value * _GateState.length;
    final typed = 1 - (g.kb * 2).clamp(0.0, 1.0);
    final words = 1 - _part(gone, 0, 120);

    // The picture, on its way up or on its way to Home.
    final breathe = math.sin(breath.value * 6 * math.pi);
    var radius = g.r * (1 + .011 * breathe * breathe);
    var centre = Offset(g.px, g.cy + 150 * (1 - _part(at, 40, 900, K.ease)));
    var seen = ((g.r - 20) / 14).clamp(0.0, 1.0);
    if (widget.leaving) {
      final goal = widget.goal?.call();
      if (goal == null) {
        seen *= 1 - _part(gone, 0, 250);
      } else {
        final t = _part(gone, 0, 420, K.move);
        centre = Offset.lerp(centre, goal.center, t)!;
        radius += (goal.width / 2 - radius) * t;
        seen = 1 - _part(gone, 420, 140);
      }
    }
    Widget hill(int j) => _hillside(
      j,
      w: w,
      r: g.r,
      y:
          g.hy +
          [70.0, 120.0, 170.0][j] * (1 - _part(at, 0, 620, K.ease)) +
          (430 + 60 * j) * _part(gone, 0, 420, K.move),
      grow: (i) => _part(at, 430 + 110.0 * i, 420, K.pop),
      shown: 1 - _part(gone, 190, 230),
    );

    final rise = _part(at, 0, 300, Curves.easeOutCubic);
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
                    Offset(g.px, g.cy),
                    g.r,
                    1 - _part(gone, 40, 320),
                  ),
                ),
                if (seen > 0)
                  Positioned(
                    left: centre.dx - radius,
                    top: centre.dy - radius,
                    child: Opacity(
                      opacity: seen,
                      child: RepaintBoundary(
                        child: Living(
                          widget.leaving && widget.look != null
                              ? widget.look!
                              : const (art: Art.bayi),
                          radius,
                          wait: 70,
                        ),
                      ),
                    ),
                  ),
                for (var j = 0; j < 3; j++) hill(j),
              ],
            ),
          ),
          if (g.fits && typed > 0)
            Positioned(
              key: const ValueKey('judul'),
              left: g.left + (g.small ? 18 : 24),
              top: g.title,
              width: g.column - (g.small ? 36 : 48),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Opacity(
                    opacity: words * typed * _part(at, 40, 230),
                    child: Transform.translate(
                      offset: Offset(0, 12 * (1 - _part(at, 40, 230, K.ease))),
                      child: SizedBox(
                        height: g.heading,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.topLeft,
                          child: Text(
                            'Selamat datang',
                            textScaler: TextScaler.noScaling,
                            style: K.big(g.size),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Opacity(
                    opacity: words * typed * _part(at, 90, 230),
                    child: Text(
                      'Untuk Ibu dan keluarga.',
                      textScaler: TextScaler.noScaling,
                      style: K.type(16 * g.k, color: const Color(0xff5b3238)),
                    ),
                  ),
                ],
              ),
            ),
          // The key keeps the field, and so the keyboard, when the title goes.
          Positioned(
            key: const ValueKey('kartu'),
            left: g.left + g.edge,
            width: g.column - g.edge * 2,
            top:
                g.top -
                g.tab +
                90 * (1 - rise) +
                (size.height - g.top + g.tab + 40) *
                    _part(gone, 0, 365, K.move),
            height: math.max(0, g.end - g.top + g.tab),
            child: Opacity(
              opacity: (_part(at, 0, 150) * 1.0).clamp(0.0, 1.0),
              child: _card(context, g, at),
            ),
          ),
        ],
      ),
    );
  }

  /// The parts of the card follow each other, all readable after 400 ms.
  Widget _next(int j, double at, Widget child) {
    final u = _part(at, 40 + 60.0 * j, 240);
    return Opacity(
      opacity: u,
      child: Transform.translate(
        offset: Offset(0, 14 * (1 - u) * (1 - u)),
        child: child,
      ),
    );
  }

  Widget _card(BuildContext context, _Place g, double at) {
    final wait = message != null && s.waking, foot = 1 - (g.kb * 2).clamp(0, 1);
    return CustomPaint(
      painter: Rising(g.tab, g.half),
      child: Material(
        type: MaterialType.transparency,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: g.pad),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // The name stands in the tab, above both fields.
              SizedBox(
                height: g.tab,
                child: g.tab < g.brow * .75
                    ? null
                    : Opacity(
                        opacity: ((g.tab / g.brow - .75) * 4).clamp(0, 1),
                        child: Align(
                          alignment: const Alignment(0, .55),
                          child: Image.asset(
                            '${K.folder}wordmark.webp',
                            height: g.mark,
                            semanticLabel: 'Kiasa',
                          ),
                        ),
                      ),
              ),
              // On a very low screen only this part scrolls.
              Expanded(
                child: SingleChildScrollView(
                  physics: g.tight
                      ? null
                      : const NeverScrollableScrollPhysics(),
                  padding: EdgeInsets.only(top: g.head),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _next(0, at, _both(g)),
                      SizedBox(
                        height: g.room,
                        child: said.value == 0
                            ? null
                            : ClipRect(
                                child: OverflowBox(
                                  alignment: Alignment.topCenter,
                                  minHeight: 0,
                                  maxHeight: double.infinity,
                                  child: Opacity(
                                    opacity: _part(said.value, .35, .65),
                                    child: _message(g, wait),
                                  ),
                                ),
                              ),
                      ),
                      const SizedBox(height: 12),
                    ],
                  ),
                ),
              ),
              _next(
                2,
                at,
                SizedBox(
                  height: g.button,
                  child: _Enter(
                    waiting
                        ? s.waking
                              ? 'Menyiapkan layanan…'
                              : 'Menghubungkan…'
                        : null,
                    waiting ? null : login,
                    turning,
                    g.mid,
                  ),
                ),
              ),
              SizedBox(
                height: g.foot,
                child: foot == 0
                    ? null
                    : ClipRect(
                        child: OverflowBox(
                          alignment: Alignment.topCenter,
                          minHeight: 0,
                          maxHeight: double.infinity,
                          child: Opacity(
                            opacity: foot.toDouble(),
                            child: Column(
                              children: [
                                Padding(
                                  padding: const EdgeInsets.only(top: 12),
                                  child: _next(3, at, _sample(g)),
                                ),
                                Flex(
                                  direction: g.stacked
                                      ? Axis.vertical
                                      : Axis.horizontal,
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    _small(
                                      g,
                                      'Bantuan darurat 119',
                                      () => call(context),
                                      g.brief ? 'Darurat 119' : null,
                                    ),
                                    if (!g.stacked) SizedBox(width: g.apart),
                                    _small(
                                      g,
                                      'Lisensi',
                                      () => licences(context),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _small(_Place g, String label, VoidCallback tap, [String? short]) {
    final urgent = label != 'Lisensi';
    return Target(
      label,
      tap,
      Padding(
        padding: EdgeInsets.symmetric(horizontal: g.brief ? 4 : 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (urgent) ...[
              const Icon(Icons.call_outlined, size: 16, color: K.active),
              const SizedBox(width: 5),
            ],
            Text(
              short ?? label,
              textScaler: TextScaler.noScaling,
              style: K.type(
                14 * g.k,
                color: urgent ? K.active : K.muted,
                weight: urgent ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The one way in without an account. Lighter than the main button, and it
  /// shows whom she will meet.
  Widget _sample(_Place g) => Semantics(
    button: true,
    enabled: !waiting,
    child: SizedBox(
      height: g.label - 12,
      width: double.infinity,
      child: Material(
        color: K.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: const BorderSide(color: _line, width: 1.3),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: waiting ? null : visit,
          child: Padding(
            padding: const EdgeInsets.only(left: 10, right: 12),
            child: Row(
              children: [
                ExcludeSemantics(
                  child: SizedBox(
                    width: 62,
                    height: 38,
                    child: Stack(
                      children: [
                        for (final (x, who) in [(24.0, 'Dimas'), (0.0, 'Sari')])
                          Positioned(
                            left: x,
                            child: DecoratedBox(
                              position: DecorationPosition.foreground,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(color: K.card, width: 2),
                              ),
                              child: Disc.person(who, radius: 19),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final (text, style) in [
                        (
                          'Coba data contoh',
                          K.type(16 * g.mid, weight: FontWeight.w600),
                        ),
                        (
                          g.small
                              ? 'Tanpa kata sandi'
                              : 'Langsung masuk, tanpa kata sandi',
                          K.type(13 * g.mid, color: K.muted),
                        ),
                      ])
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            text,
                            textScaler: TextScaler.noScaling,
                            style: style,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 24,
                  color: K.active,
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  /// Both fields share one frame, so they read as one step.
  Widget _both(_Place g) {
    final inside = nameFocus.hasFocus || focus.hasFocus;
    final wrong = s.error == _refused && !inside && !s.busy;
    return AnimatedContainer(
      duration: K.motion(context, 160),
      height: g.fields,
      decoration: BoxDecoration(
        color: K.fill,
        borderRadius: BorderRadius.circular(22),
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: wrong
              ? const Color(0xffc2374f)
              : inside
              ? K.active
              : _line,
          width: 1.5,
        ),
      ),
      child: Column(
        children: [
          _field(g, secret: false),
          const Padding(
            padding: EdgeInsets.only(left: 58, right: 16),
            child: SizedBox(
              height: 1,
              width: double.infinity,
              child: ColoredBox(color: _line),
            ),
          ),
          _field(g, secret: true),
        ],
      ),
    );
  }

  Widget _field(_Place g, {required bool secret}) {
    final own = secret ? focus : nameFocus;
    final hidden = secret && obscure, held = secret && waiting && sent > 0;
    final filled = (secret ? pass : name).text.isNotEmpty || held;
    final up = filled || own.hasFocus;
    final title = secret ? 'Kata sandi' : 'Nama akun';
    final dots = K.type(25, spacing: 2, height: 1);
    return SizedBox(
      height: g.field,
      child: MediaQuery.withNoTextScaling(
        child: Stack(
          children: [
            Positioned.fill(
              child: TextField(
                key: ValueKey(secret ? 'sandi' : 'akun'),
                controller: secret ? pass : name,
                focusNode: own,
                obscureText: hidden,
                keyboardType: secret ? null : TextInputType.text,
                textInputAction: secret
                    ? TextInputAction.done
                    : TextInputAction.next,
                onChanged: typing,
                enabled: !s.busy && !widget.leaving,
                enableSuggestions: false,
                autocorrect: false,
                onSubmitted: (_) => secret ? login() : focus.requestFocus(),
                textAlignVertical: TextAlignVertical.center,
                expands: false,
                cursorHeight: 20,
                style: hidden && !empty ? dots : K.type(16.5 * g.mid),
                decoration: InputDecoration(
                  // Read aloud, while the moving title below is seen.
                  hintText: held ? '•' * sent : title,
                  hintStyle: held
                      ? dots
                      : K.type(16.5 * g.mid, color: Colors.transparent),
                  contentPadding: EdgeInsets.only(top: 21 * g.mid, right: 4),
                  constraints: BoxConstraints.tightFor(height: g.field),
                  // The shared frame shows the focus.
                  filled: false,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  disabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  prefixIconConstraints: BoxConstraints(
                    minWidth: 54,
                    minHeight: g.field,
                  ),
                  prefixIcon: Icon(
                    secret ? Icons.lock_outline : Icons.person_outline_rounded,
                    size: 22,
                    color: own.hasFocus ? K.active : K.muted,
                  ),
                  suffixIcon: !secret
                      ? null
                      : Target(
                          obscure
                              ? 'Tampilkan kata sandi'
                              : 'Sembunyikan kata sandi',
                          () => setState(() => obscure = !obscure),
                          Icon(
                            obscure
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                            size: 22,
                            color: K.muted,
                          ),
                          width: 54,
                        ),
                ),
              ),
            ),
            Positioned.fill(
              left: 58,
              right: secret ? 54 : 16,
              child: IgnorePointer(
                child: ExcludeSemantics(
                  child: AnimatedAlign(
                    duration: K.motion(context, 160),
                    curve: K.ease,
                    alignment: Alignment(-1, up ? -.68 : 0),
                    child: AnimatedDefaultTextStyle(
                      duration: K.motion(context, 160),
                      curve: K.ease,
                      style: K.type(
                        (up ? 12.5 : 16.5) * g.mid,
                        color: own.hasFocus ? K.active : K.muted,
                        weight: up ? FontWeight.w500 : FontWeight.w400,
                        height: 1.2,
                      ),
                      child: Text(title, maxLines: 1),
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

  Widget _message(_Place g, bool wait) => Semantics(
    liveRegion: true,
    child: Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.fromLTRB(15, 9, 8, 9),
      decoration: BoxDecoration(
        color: wait ? K.fill : K.soft,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Icon(Icons.info_outline, size: 22, color: wait ? K.muted : K.active),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              note,
              textScaler: TextScaler.noScaling,
              style: _Place.says(g.k),
            ),
          ),
        ],
      ),
    ),
  );
}

/// The thin line around and between the parts of the card.
const _line = Color(0xfff0d6c6);

void licences(BuildContext context) => turn(
  context,
  const LicensePage(
    applicationName: 'Kiasa',
    applicationLegalese: 'Outfit · SIL Open Font License 1.1\nRoboto dan ikon Material · Apache License 2.0\nSumber catatan Tumbuh: NHS, Mayo Clinic, Cleveland Clinic, MedlinePlus, MSD Manual, UNSW Embryology, Perinatology.com',
  ),
);

/// Every position on the sign-in page, counted from the bottom of the screen,
/// so the button is never pushed out.
class _Place {
  _Place(
    Size screen, {
    required EdgeInsets safe,
    required this.k,
    required double keys,
    required String note,
    required double said,
  }) {
    final h = screen.height;
    column = math.min(screen.width, 480);
    left = (screen.width - column) / 2;
    small = column < 356;
    mid = math.min(k, 1.15);
    edge = small ? 12 : 16;
    pad = small ? 12 : 18;
    head = small ? 12 : 18;
    field = small ? 56 : 60;
    button = 56;
    fields = field * 2 + 1;
    kb = (keys / 180).clamp(0.0, 1.0);

    final inner = column - edge * 2 - pad * 2;
    label = small ? 72 : 74;
    double links(String first) =>
        _measure('${first}Lisensi', _link(k)).width + 21;
    brief = links('Bantuan darurat 119') + 32 + 12 > inner;
    stacked = brief && links('Darurat 119') + 16 + 8 > inner;
    apart = brief ? 4 : math.min(14, inner - links('Bantuan darurat 119') - 32);
    final full = label + (stacked ? 96 : 48);
    foot = full + (14 - full) * kb;
    final lines = note.isEmpty
        ? 0.0
        : _measure(note, says(k), inner - 54).height;
    room = note.isEmpty ? 0 : (math.max(lines, 22) + 18 + 12) * said;

    brow = small ? 50 : 58;
    mark = small ? 31 : 37;
    half = mark * 1572 / 468 / 2 + (small ? 18 : 22);
    final up = math.max(0.0, safe.top + 8 - (small ? 22 : 32));
    size = (small ? 33 : 42) * mid;
    heading = size * 1.2;
    // The line of the title sits .955 of its size below the top of its box.
    title = (small ? 58 : 84) + up - size * .955;
    final under = title + heading + 16 * k * 1.28;

    final rest = h - math.max(small ? 10.0 : 18.0, safe.bottom + 8);
    end = keys == 0 ? rest : math.min(rest, h - keys - 10);
    final body = head + fields + room + 12 + button;
    final wanted = end - foot - body;
    final least = safe.top + 8;
    tight = wanted < least;
    top = math.min(math.max(wanted, least), end - foot - button);
    // A low screen keeps its room for the fields.
    tab = brow * ((top - least) / brow * 2 - 1).clamp(0.0, 1.0);

    // Open, and with the keyboard. The page slides between the two.
    final open = rest - full - body - brow;
    fits = open > under + 6;
    var r0 = small ? 80.0 : 122.0;
    r0 = math.max(0, math.min(r0, (open - under + (small ? 19 : 30)) / 2));
    final c0 = math.max(
      (under + open) / 2 - (small ? 4 : 7),
      under + (small ? 5 : 6) + r0,
    );
    final above = small ? 14.0 : 30.0, free = top - tab - above - up;
    final r1 = math.max(0.0, math.min(small ? 44.0 : 88.0, free * .44));
    final c1 = above + up + r1;
    // A message lifts the card, and the picture gives way to it.
    final upper = safe.top + 8 + (fits ? (under - safe.top - 2) * (1 - kb) : 0);
    final lower = top - tab - 4;
    r = math.max(0, math.min(r0 + (r1 - r0) * kb, (lower - upper) / 2));
    cy = math.min(c0 + (c1 - c0) * kb, lower - r);
    hy = cy + r * .62;
    px = screen.width / 2;
  }
  final double k;
  late final double column, left, mid, edge, pad, head, field, button, fields;

  /// [label] holds the example button above the links.
  late final double kb, label, foot, room, size, heading, title;
  late final double end, top, r, cy, hy, px;
  late final bool small, brief, stacked, tight, fits;

  /// The tab on the card: its height now and when open, half its width, and
  /// the height of the name in it.
  late final double tab, brow, half, mark;

  /// Between the links at the bottom.
  late final double apart;

  static TextStyle _link(double k) => K.type(14 * k, weight: FontWeight.w600);
  static TextStyle says(double k) => K.type(14 * math.min(k, 1.2), height: 1.3);
  static Size _measure(
    String text,
    TextStyle style, [
    double width = double.infinity,
  ]) {
    final p = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: math.max(width, 0));
    final size = p.size;
    p.dispose();
    return size;
  }
}

/// The main button. While it waits, a small flower lights its petals in turn.
class _Enter extends StatefulWidget {
  const _Enter(
    this.waiting,
    this.onTap,
    this.turning,
    this.mid, {
    this.label = 'Masuk',
    this.arrow = true,
  });
  final String label;
  final bool arrow;
  final String? waiting;
  final VoidCallback? onTap;
  final Animation<double> turning;
  final double mid;
  @override
  State<_Enter> createState() => _EnterState();
}

class _EnterState extends State<_Enter> {
  bool pressed = false;
  @override
  Widget build(BuildContext context) {
    final wait = widget.waiting;
    return Semantics(
      button: true,
      enabled: widget.onTap != null,
      liveRegion: wait != null,
      child: AnimatedScale(
        scale: pressed ? .97 : 1,
        duration: K.motion(context, pressed ? 90 : 180),
        curve: K.ease,
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: widget.onTap != null || wait != null ? 1 : 0),
          duration: K.motion(context, 150),
          builder: (context, on, _) => Material(
            color: Color.lerp(const Color(0xffecd3cb), K.active, on),
            borderRadius: BorderRadius.circular(28),
            child: InkWell(
              onTap: widget.onTap,
              onHighlightChanged: (v) => setState(() => pressed = v),
              borderRadius: BorderRadius.circular(28),
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (wait != null) ...[
                          CustomPaint(
                            size: const Size.square(22),
                            painter: _Turning(widget.turning),
                          ),
                          const SizedBox(width: 13),
                        ],
                        Text(
                          wait ?? widget.label,
                          textScaler: TextScaler.noScaling,
                          style: K.big(
                            17.5 * widget.mid,
                            color: Color.lerp(
                              const Color(0xff7a5358),
                              Colors.white,
                              on,
                            )!,
                          ),
                        ),
                        if (wait == null && widget.arrow) ...[
                          const SizedBox(width: 9),
                          const Icon(
                            Icons.arrow_forward_rounded,
                            size: 24,
                            color: Colors.white,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One of the three hills, with its flowers. [grow] opens them one by one.
Widget _hillside(
  int j, {
  required double w,
  required double r,
  required double y,
  required double Function(int) grow,
  required double shown,
}) => Positioned.fill(
  child: Opacity(
    opacity: shown,
    child: Transform.translate(
      offset: Offset(0, y),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (final (i, (x, down, z, on)) in _flowers.indexed)
            if (on == j)
              Positioned(
                left: x * w,
                // The stem goes on behind the hill.
                top: down - z * r / 122 * 1.2,
                child: Transform.scale(
                  alignment: Alignment.topLeft,
                  origin: Offset(0, z * r / 122 * 1.2),
                  scale: grow(i),
                  child: CustomPaint(painter: _Bud(z * r / 122)),
                ),
              ),
          Positioned.fill(
            child: RepaintBoundary(child: CustomPaint(painter: _Hill(j, w))),
          ),
        ],
      ),
    ),
  ),
);

/// One petal of the small flower, 10.4 long, pointing up from the centre.
final _petal = Path()
  ..moveTo(0, -2.1)
  ..cubicTo(-4.4, -4.9, -3.2, -9.6, 0, -10.4)
  ..cubicTo(3.2, -9.6, 4.4, -4.9, 0, -2.1)
  ..close();

class _Turning extends CustomPainter {
  _Turning(this.at) : super(repaint: at);
  final Animation<double> at;
  @override
  void paint(Canvas c, Size size) {
    final r = size.width / 2;
    c.translate(r, r);
    for (var i = 0; i < 6; i++) {
      final d = (((at.value * 6 - i) % 6) / 4).clamp(0.0, 1.0);
      c
        ..save()
        ..rotate(i * math.pi / 3)
        ..scale((1.12 - .26 * d) * r / 10.4)
        ..drawPath(
          _petal,
          Paint()
            ..color = const Color(0xffffd3c4).withValues(alpha: 1 - .72 * d),
        )
        ..restore();
    }
    c.drawCircle(Offset.zero, r * .2, Paint()..color = const Color(0xffffcf8f));
  }

  @override
  bool shouldRepaint(_Turning old) => old.at != at;
}

/// Part of the width, distance below the horizon, size, and the hill in front.
const _flowers = [
  (.10, 14.0, 15.0, 0),
  (.90, 16.0, 19.0, 1),
  (.17, 60.0, 22.0, 1),
  (.30, 82.0, 13.0, 2),
];

class _Bud extends CustomPainter {
  const _Bud(this.size);
  final double size;
  @override
  void paint(Canvas c, Size _) {
    const pink = Color(0xffc0677c);
    final z = size;
    c.drawPath(
      Path()..cubicTo(z * .12, z * .7, -z * .10, z * 1.2, 0, z * 1.9),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = z * .13
        ..strokeCap = StrokeCap.round
        ..color = pink,
    );
    for (var i = 0; i < 6; i++) {
      c
        ..save()
        ..rotate(i * math.pi / 3)
        ..scale(z / 10.4)
        ..drawPath(_petal, Paint()..color = pink)
        ..restore();
    }
    c.drawCircle(Offset.zero, z * .2, Paint()..color = const Color(0xffffd9a0));
  }

  @override
  bool shouldRepaint(_Bud old) => old.size != size;
}

class _Hill extends CustomPainter {
  const _Hill(this.index, this.w);
  final int index;
  final double w;
  static const _colours = [
    [Color(0xffffd3b6), Color(0xffffc3a6)],
    [Color(0xfffbb9a2), Color(0xfff6a793)],
    [Color(0xfff09a8b), Color(0xffe98a80)],
  ];
  @override
  void paint(Canvas c, Size size) {
    final p = Path();
    switch (index) {
      case 0:
        p
          ..moveTo(-20, 26)
          ..cubicTo(w * .10, -8, w * .26, -22, w * .42, 2)
          ..cubicTo(w * .58, 26, w * .74, 44, w * .88, 8)
          ..cubicTo(w * 1.02, -28, w + 10, -14, w + 20, -10);
      case 1:
        p
          ..moveTo(-20, 44)
          ..cubicTo(w * .08, 66, w * .24, 72, w * .42, 46)
          ..cubicTo(w * .60, 20, w * .76, 6, w + 20, 40);
      default:
        p
          ..moveTo(-20, 74)
          ..cubicTo(w * .18, 52, w * .30, 78, w * .52, 92)
          ..cubicTo(w * .74, 106, w * .84, 84, w + 20, 62);
    }
    p
      ..lineTo(w + 20, 1400)
      ..lineTo(-20, 1400)
      ..close();
    final box = Rect.fromLTRB(0, -10, w, index == 2 ? 420 : 240);
    c.drawPath(
      p,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: _colours[index],
        ).createShader(box),
    );
  }

  @override
  bool shouldRepaint(_Hill old) => old.w != w || old.index != index;
}

/// The sky and the light around the picture.
class _Sky extends CustomPainter {
  const _Sky(this.centre, this.radius, this.shown);
  final Offset centre;
  final double radius, shown;
  @override
  void paint(Canvas c, Size size) {
    if (shown <= 0) return;
    final all = Offset.zero & size;
    // The alpha of a paint also applies to its shader.
    Paint faint(Shader s) => Paint()
      ..color = Colors.black.withValues(alpha: shown)
      ..shader = s;
    c.drawRect(
      all,
      faint(
        const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xffffe9c9),
            Color(0xffffd9bb),
            Color(0xffffc7b0),
            Color(0xfff7ae9f),
          ],
          stops: [0, .3, .62, 1],
        ).createShader(all),
      ),
    );
    if (radius < 20) return;
    final light = Rect.fromCircle(center: centre, radius: radius * 2.7);
    c.drawOval(
      light,
      faint(
        const RadialGradient(
          colors: [Color(0xf2fff8ea), Color(0x8cfff1de), Color(0x00fff1de)],
          stops: [0, .45, 1],
        ).createShader(light),
      ),
    );
    for (final (m, o) in const [(1.86, .16), (1.42, .24)]) {
      c.drawCircle(
        centre,
        radius * m,
        Paint()..color = Colors.white.withValues(alpha: o * shown),
      );
    }
  }

  @override
  bool shouldRepaint(_Sky old) =>
      old.centre != centre || old.radius != radius || old.shown != shown;
}
