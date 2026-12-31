part of 'destinations.dart';

const gap = SizedBox(height: 16);
const blush = K.fill;
const rule = Divider(height: 1.4, thickness: 1.4, color: K.rule);
const clear = SizedBox.square(dimension: 48);

/// Page 31, card 27, group 22, row 17.5. A narrow screen keeps its title small.
Widget heading(String t, [double size = 26, TextAlign? align]) => Builder(
  builder: (c) => Big(
    t,
    size >= 28
        ? (K.narrow(c) ? 26 : 31)
        : size >= 22
        ? (K.narrow(c) ? 24 : 27)
        : size >= 19
        ? 21.5
        : 17.5,
    under: size < 22 ? 14 : 0,
    spacing: size >= 22 ? -.4 : 0,
    align: align,
  ),
);
Text hint(String t, [double size = 14]) =>
    Text(t, style: K.type(size, color: K.muted, height: 1.32));
Widget symbol(Object k, [double size = 22, Color color = K.rose]) => k is Mark
    ? Glyph(k, size: size, color: color)
    : k is String
    ? CustomPaint(size: Size.square(size), painter: _Mark(k, color))
    : Icon(k as IconData, color: color, size: size);
Widget medal(Object icon, {bool light = false, bool pink = false}) => Disc(
  symbol(icon, light ? 21 : 23, light ? K.ink : K.active),
  radius: light ? 21 : 23,
  color: light
      ? Colors.white.withValues(alpha: .92)
      : pink
      ? K.pink
      : K.peach,
);

/// How far a record or plan has come. One mark and colour per state, everywhere.
enum Proof { none, proposed, waiting, approved, reported, recorded, verified }

const _sage = K.green;

/// Live AI has its own colour, so it never looks like a verified record.
const _live = Color(0xff5a4a8c);
(IconData, Color) _proof(Proof p) => switch (p) {
  Proof.none => (Icons.remove_rounded, K.muted),
  Proof.proposed => (Icons.radio_button_unchecked_rounded, K.rose),
  Proof.waiting => (Icons.schedule_rounded, K.muted),
  Proof.approved => (Icons.check_circle_rounded, K.rose),
  Proof.reported => (Icons.edit_outlined, K.muted),
  Proof.recorded => (Icons.local_hospital_outlined, K.rose),
  Proof.verified => (Icons.verified_rounded, _sage),
};
Widget proof(Proof p, String text, [double size = 14]) => Row(
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [
    Builder(
      builder: (c) {
        final scaled = MediaQuery.textScalerOf(c).scale(size);
        return Padding(
          padding: EdgeInsets.only(top: scaled * .12),
          child: symbol(_proof(p).$1, scaled * 1.1, _proof(p).$2),
        );
      },
    ),
    const SizedBox(width: 6),
    Expanded(
      child: Text(text, style: K.type(size, color: _proof(p).$2, height: 1.35)),
    ),
  ],
);

/// Grows to fit. A zero duration would relayout itself, so reduced motion skips it.
Widget grow(BuildContext c, Widget child) => MediaQuery.disableAnimationsOf(c)
    ? child
    : AnimatedSize(
        duration: const Duration(milliseconds: 300),
        alignment: Alignment.topCenter,
        curve: K.ease,
        child: child,
      );

/// Kirana's flower in its bubble.
Widget bloom(double size) => Picture(Art.kirana, size / 2);

/// What the bubble of one person shows today.
Look seen(Session s, String id) =>
    s.isChild(id) ? lookOf(s.monthsAt(id, s.asOf)) : lookAt(s.age);

/// "24 minggu 3 hari", or null while she does not know.
String weeksOf(int? days) => days == null
    ? 'Umur belum diisi'
    : days > 280
    ? 'Lewat ${days - 280} hari'
    : '${days ~/ 7} minggu ${days % 7} hari';

/// Days in the first month, then months, then years.
String childAge(DateTime? born, DateTime? at) {
  final m = Session.monthsFrom(born, at);
  return m == null
      ? 'Umur belum tersedia'
      : m < 1
      ? '${at!.difference(born!).inDays} hari'
      : m < 24
      ? '$m bulan'
      : '${m ~/ 12} tahun${m % 12 == 0 ? '' : ' ${m % 12} bulan'}';
}

/// The age of one person today, in words.
String ageOf(Session s, String id) => s.isChild(id)
    ? childAge(Session.utcDay(s.episode(id)?['born']), s.asOf)
    : weeksOf(s.age);

/// The small picture of one profile.
Widget portrait(Session s, String id, [double size = 46]) {
  if (id == 'M-01') return Picture(Art.ibu, size / 2);
  final p = s.episode(id);
  final child = p?['kind'] == 'child';
  if (s.own) return Living(seen(s, id), size / 2);
  final age = s.age;
  return ageBubble(
    size / 2,
    months: child ? s.monthsAt(id, s.asOf) : null,
    weeks: id == 'P-02' && age != null ? age ~/ 7 : null,
    born: !child && id != 'P-02',
  );
}

Widget link(String label, VoidCallback? tap) => Target(
  label,
  tap,
  Text(
    label,
    textAlign: TextAlign.center,
    style: K.type(15, color: K.active, weight: FontWeight.w600),
  ),
);
Widget bar(
  String title,
  VoidCallback back, [
  Object? action,
  String? tooltip,
  VoidCallback? tap,
]) => Padding(
  padding: const EdgeInsets.only(top: 8, bottom: 8),
  child: Row(
    children: [
      Round(Icons.chevron_left_rounded, 'Kembali', back),
      Expanded(child: Big(title, 17, align: TextAlign.center)),
      if (action != null)
        Round(action is IconData ? action : Icons.close_rounded, tooltip!, tap)
      else
        clear,
    ],
  ),
);

/// The title of a card, with the way to the rest of it.
Widget cardTitle(String title, [String? more, VoidCallback? tap]) => InkWell(
  onTap: tap,
  borderRadius: BorderRadius.circular(16),
  child: ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 48),
    child: Row(
      children: [
        Expanded(child: heading(title, 21)),
        if (more != null) ...[
          Text(more, style: K.type(14.5, color: K.active)),
          const SizedBox(width: 4),
          symbol(Icons.chevron_right_rounded, 22, K.active),
        ],
      ],
    ),
  ),
);

/// The source marks where a long title may be cut. The rest moves down a line,
/// and a review of one answer says so in its proof, not in its name.
({String title, String rest, bool single}) parts(String text) {
  const mark = 'Telaah satu jawaban · ';
  final single = text.startsWith(mark);
  if (single) text = text.substring(mark.length);
  final cut = text.indexOf(' • ');
  if (cut < 0) return (title: text, rest: '', single: single);
  final rest = text.substring(cut + 3);
  return (
    title: text.substring(0, cut),
    rest: '${rest[0].toUpperCase()}${rest.substring(1)}',
    single: single,
  );
}

typedef Entry = ({
  Object icon,
  String title,
  String note,
  Proof state,
  String status,
  VoidCallback open,
});

/// Records in order: what each one is, where it came from, how far it is
/// proven.
Widget entries(List<Entry> rows, {Set<int>? ticked}) => Column(
  crossAxisAlignment: CrossAxisAlignment.stretch,
  children: [
    for (final (i, e) in rows.indexed)
      Semantics(
        button: true,
        selected: ticked?.contains(i),
        child: InkWell(
          onTap: e.open,
          borderRadius: BorderRadius.circular(23),
          child: joined(
            ticked == null
                ? medal(e.icon, pink: i.isOdd)
                : Disc(
                    symbol(
                      ticked.contains(i)
                          ? Icons.check_rounded
                          : Icons.circle_outlined,
                      23,
                      ticked.contains(i) ? Colors.white : K.active,
                    ),
                    color: ticked.contains(i) ? K.active : K.peach,
                  ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            e.title,
                            style: K.type(
                              17.5,
                              weight: FontWeight.w600,
                              height: 1.2,
                            ),
                          ),
                          if (e.note.isNotEmpty) hint(e.note),
                        ],
                      ),
                    ),
                    if (ticked == null) ...[
                      const SizedBox(width: 6),
                      symbol(Icons.chevron_right_rounded),
                    ],
                  ],
                ),
                if (e.status.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  proof(e.state, e.status, 13.5),
                ],
              ],
            ),
            first: i == 0,
            last: i == rows.length - 1,
            pad: 9,
          ),
        ),
      ),
  ],
);

/// Stays at the bottom, so the main button is always in reach.
Widget foot(
  BuildContext context,
  List<Widget> children, {
  Key? box,
  bool bare = false,
}) {
  final small = K.narrow(context);
  return SafeArea(
    top: false,
    minimum: const EdgeInsets.only(bottom: 16),
    child: Container(
      constraints: const BoxConstraints(maxWidth: 444),
      padding: EdgeInsets.symmetric(horizontal: small ? 10 : 18),
      child: Panel(
        key: box,
        bare: bare,
        radius: 34,
        padding: EdgeInsets.fromLTRB(
          small ? 8 : 16,
          8,
          small ? 8 : 16,
          small ? 6 : 0,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    ),
  );
}

/// One row of a list. The mark is a circle, the row itself has no box.
Widget line(
  Object icon,
  String title,
  String caption, [
  VoidCallback? tap,
  String? end,
  bool pink = false,
]) => Builder(
  builder: (context) {
    // With large text the end note needs its own line.
    final under =
        end != null &&
        K.column(context) < MediaQuery.textScalerOf(context).scale(318);
    final note = end == null
        ? null
        : Text(
            end,
            style: K.type(
              14,
              color: switch (end) {
                'Aktif' => K.green,
                'Ditutup' || 'Dicabut' => K.muted,
                _ => K.active,
              },
            ),
          );
    return InkWell(
      onTap: tap,
      borderRadius: BorderRadius.circular(23),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 62),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              if (icon is Widget) icon else medal(icon, pink: pink),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: K.type(17.5, weight: FontWeight.w600)),
                    if (caption.isNotEmpty) hint(caption),
                    if (under) ?note,
                  ],
                ),
              ),
              if (note != null && !under)
                Padding(padding: const EdgeInsets.only(left: 8), child: note),
              // A choice is ticked in place, so it has no arrow.
              if (tap != null &&
                  icon != Icons.circle_outlined &&
                  icon != Icons.check_circle_outline)
                Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: symbol(
                    end == 'Ganti'
                        ? Icons.keyboard_arrow_down_rounded
                        : Icons.chevron_right_rounded,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  },
);
Widget notice(String text, {bool good = false}) => Semantics(
  liveRegion: true,
  child: Container(
    margin: const EdgeInsets.symmetric(vertical: 6),
    padding: const EdgeInsets.all(13),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(22),
      color: good ? K.mint : K.soft,
    ),
    child: Row(
      children: [
        symbol(
          good ? Icons.check_circle_outline : Icons.info_outline,
          21,
          good ? K.green : K.rose,
        ),
        const SizedBox(width: 10),
        Expanded(child: hint(text)),
      ],
    ),
  ),
);
Widget working(String message) => Semantics(
  liveRegion: true,
  child: Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      const Glyph(Mark.flower, color: K.rose, size: 22),
      const SizedBox(width: 10),
      Flexible(child: hint(message)),
    ],
  ),
);
Widget primary(
  String text,
  VoidCallback? tap, {
  Object? icon,
  String? waiting,
  bool snug = false,
}) => _Button(
  waiting ?? text,
  tap,
  snug ? null : icon,
  waiting != null,
  snug: snug,
);

/// The quieter button: peach, with the text in burgundy.
Widget second(String text, VoidCallback? tap) =>
    _Button(text, tap, null, false, color: K.peach, ink: K.active);

class _Button extends StatefulWidget {
  const _Button(
    this.title,
    this.onTap,
    this.icon,
    this.busy, {
    this.color = K.active,
    this.ink = Colors.white,
    this.snug = false,
  });

  /// Fills the place of the question field, without its own margin.
  final bool snug;
  final Color color, ink;
  final String title;
  final VoidCallback? onTap;
  final Object? icon;
  final bool busy;
  @override
  State<_Button> createState() => _ButtonState();
}

class _ButtonState extends State<_Button> {
  bool pressed = false;
  @override
  Widget build(BuildContext context) {
    final active = widget.onTap != null || widget.busy;
    return Semantics(
      button: true,
      enabled: widget.onTap != null,
      liveRegion: widget.busy,
      child: AnimatedScale(
        scale: pressed ? 0.97 : 1,
        duration: K.motion(context, pressed ? 90 : 180),
        curve: K.ease,
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: widget.snug ? 0 : 6),
          child: MetaData(
            metaData: CardMark(27, widget.color),
            child: Material(
              color: active ? widget.color : K.peach,
              borderRadius: BorderRadius.circular(27),
              child: InkWell(
                onTap: widget.onTap,
                onHighlightChanged: (v) => setState(() => pressed = v),
                borderRadius: BorderRadius.circular(27),
                child: Container(
                  padding: EdgeInsets.fromLTRB(
                    12,
                    widget.snug ? 4 : 10,
                    12,
                    widget.snug ? 9 : 10,
                  ),
                  constraints: BoxConstraints(minHeight: widget.snug ? 0 : 54),
                  alignment: Alignment.center,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (widget.busy ||
                          widget.icon != null &&
                              widget.icon != Icons.arrow_forward_rounded) ...[
                        if (widget.busy &&
                            !MediaQuery.disableAnimationsOf(context))
                          const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2,
                            ),
                          )
                        else
                          symbol(
                            widget.busy ? Mark.flower : widget.icon!,
                            21,
                            active ? widget.ink : K.muted,
                          ),
                        const SizedBox(width: 9),
                      ],
                      Flexible(
                        child: Big(
                          widget.title,
                          17.5,
                          align: TextAlign.center,
                          color: active ? widget.ink : K.muted,
                        ),
                      ),
                      if (!widget.busy &&
                          widget.icon == Icons.arrow_forward_rounded) ...[
                        const SizedBox(width: 10),
                        symbol(widget.icon!, 22, widget.ink),
                      ],
                    ],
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

Widget swap(BuildContext c, Object key, Widget child) => AnimatedSwitcher(
  duration: K.motion(c, 260),
  switchInCurve: const Interval(.32, 1, curve: K.ease),
  switchOutCurve: const Interval(.68, 1),
  transitionBuilder: (child, a) => FadeTransition(
    opacity: a,
    child: ScaleTransition(
      scale: Tween(begin: .965, end: 1.0).animate(a),
      child: child,
    ),
  ),
  child: KeyedSubtree(key: ValueKey(key), child: child),
);

class SelectionBar extends StatelessWidget {
  const SelectionBar(
    this.names,
    this.index,
    this.pick, {
    this.icons,
    super.key,
  });
  final List<String> names;
  final List<Object>? icons;
  final int index;
  final ValueChanged<int> pick;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      color: K.fill,
      borderRadius: BorderRadius.circular(28),
    ),
    child: LayoutBuilder(
      builder: (c, b) {
        final wide =
            b.maxWidth >= 312 && MediaQuery.textScalerOf(c).scale(15) < 17;
        return Stack(
          children: [
            if (index >= 0)
              Positioned.fill(
                child: AnimatedAlign(
                  duration: K.motion(c),
                  curve: K.ease,
                  alignment: Alignment(index * 2 / (names.length - 1) - 1, 0),
                  child: FractionallySizedBox(
                    widthFactor: 1 / names.length,
                    heightFactor: 1,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(24),
                        color: K.peach,
                      ),
                    ),
                  ),
                ),
              ),
            Row(
              children: [
                for (int n = 0; n < names.length; n++)
                  Expanded(
                    child: Target(
                      names[n],
                      () => pick(n),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (wide && icons != null) ...[
                            symbol(
                              icons![n],
                              20,
                              n == index ? K.rose : K.muted,
                            ),
                            const SizedBox(width: 6),
                          ],
                          Flexible(
                            child: Text(
                              names[n],
                              textAlign: TextAlign.center,
                              style: K.type(
                                15,
                                color: n == index ? K.rose : K.muted,
                                weight: n == index
                                    ? FontWeight.w600
                                    : FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                      selected: n == index,
                    ),
                  ),
              ],
            ),
          ],
        );
      },
    ),
  );
}

/// Filters and record groups, as chips that wrap when text is large.
Widget tabs(
  BuildContext c,
  List<String> labels,
  int index,
  ValueChanged<int> pick, {
  required List<String> short,
}) => LayoutBuilder(
  builder: (context, box) {
    double wide(List<String> names, double pad) {
      var sum = 7.0 * (names.length - 1);
      for (final name in names) {
        final p = TextPainter(
          text: TextSpan(
            text: name,
            style: K.type(14.5, weight: FontWeight.w600),
          ),
          textDirection: TextDirection.ltr,
          textScaler: MediaQuery.textScalerOf(context),
        )..layout();
        sum += math.max(48, p.width.ceil() + pad * 2);
        p.dispose();
      }
      return sum;
    }

    // One row when it fits, with as much room around the words as is left.
    double side(List<String> names) {
      for (var p = 16.0; p > 8; p -= .5) {
        if (wide(names, p) <= box.maxWidth) return p;
      }
      return 0;
    }

    final shown = side(labels) == 0 ? short : labels;
    final pad = math.max(8.0, side(shown));
    return Wrap(
      spacing: 7,
      children: [
        for (int n = 0; n < labels.length; n++)
          Target(
            labels[n],
            () => pick(n),
            AnimatedContainer(
              duration: K.motion(c, 180),
              padding: EdgeInsets.symmetric(horizontal: pad, vertical: 9),
              decoration: BoxDecoration(
                color: n == index ? K.active : K.card,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Text(
                shown[n],
                style: K.type(
                  14.5,
                  color: n == index ? Colors.white : K.muted,
                  weight: n == index ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ),
            selected: n == index,
          ),
      ],
    );
  },
);

/// An opened page stands on its card's colour, so it brings none itself.
Widget frame(Widget child) => Builder(
  builder: (context) => Scaffold(
    backgroundColor: Motion.of(context) == null ? null : Colors.transparent,
    body: child,
  ),
);
Future<T?> panel<T>(BuildContext c, String title, Widget child) =>
    showModalBottomSheet<T>(
      context: c,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: K.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
      ),
      sheetAnimationStyle: MediaQuery.disableAnimationsOf(c)
          ? AnimationStyle.noAnimation
          : const AnimationStyle(
              duration: Duration(milliseconds: 340),
              reverseDuration: Duration(milliseconds: 240),
            ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 2),
                    decoration: BoxDecoration(
                      color: const Color(0xffefd3c8),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Row(
                  children: [
                    Expanded(child: heading(title)),
                    Target(
                      'Tutup',
                      () => Navigator.pop(ctx),
                      Container(
                        width: 40,
                        height: 40,
                        alignment: Alignment.center,
                        decoration: const BoxDecoration(
                          color: K.fill,
                          shape: BoxShape.circle,
                        ),
                        child: symbol(Icons.close_rounded, 22, K.ink),
                      ),
                    ),
                  ],
                ),
                gap,
                child,
              ],
            ),
          ),
        ),
      ),
    );

/// Opens a page out of the card that was pressed. The approval page fades,
/// because it moves its own parts. 119 only fades, so it never waits.
Future<void> turn(BuildContext context, Widget child) {
  final call = child is Dialer, ms = call ? 140 : 420;
  if (child is! Approval && !call) {
    return Navigator.of(context).push<void>(
      CardRoute(child, calm: MediaQuery.disableAnimationsOf(context)),
    );
  }
  return Navigator.of(context).push<void>(
    PageRouteBuilder(
      transitionDuration: K.motion(context, ms),
      reverseTransitionDuration: K.motion(context, call ? 140 : 380),
      pageBuilder: (_, _, _) => child,
      transitionsBuilder: (c, a, _, page) => FadeTransition(
        opacity: a.drive(CurveTween(curve: Interval(0, call ? 1 : 90 / ms))),
        child: ColoredBox(color: K.paper, child: page),
      ),
    ),
  );
}

/// Space between parts does not count as a part.
List<Widget> _numbered(List<Widget> items) {
  var n = 0;
  return [
    for (final e in items)
      if (e is SizedBox) e else Moves(n++, e, key: e.key),
  ];
}

enum Scene { companion, care, reader, person, review }

Widget garden(
  BuildContext context,
  Scene scene,
  List<Widget> items, {
  bool center = false,
  Key? key,
}) => Ground(
  key: key ?? PageStorageKey(scene),
  room: 24,
  parts: true,
  child: Padding(
    padding: EdgeInsets.symmetric(horizontal: K.edge(context)),
    child: Column(
      crossAxisAlignment: center
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.stretch,
      children: _numbered(items),
    ),
  ),
);

/// Two boxes next to each other, or one above the other with large text.
Widget pairs(List<Widget> boxes) => Builder(
  builder: (c) => K.column(c) < MediaQuery.textScalerOf(c).scale(340)
      ? Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, b) in boxes.indexed) ...[
              if (i > 0) const SizedBox(height: 12),
              b,
            ],
          ],
        )
      : IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, b) in boxes.indexed) ...[
                if (i > 0) const SizedBox(width: 12),
                Expanded(child: b),
              ],
            ],
          ),
        ),
);
