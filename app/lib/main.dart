import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'session.dart';
import 'destinations.dart';
import 'growth_data.dart';
import 'calendar.dart';
import 'kelopak.dart';
import 'petal_dock.dart';
import 'timeline.dart';
import 'turns.dart';
import 'warm.dart';

void main() {
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks([
      'Outfit',
    ], await rootBundle.loadString('assets/type/outfit_license.txt'));
  });
  LicenseRegistry.addLicense(() async* {
    yield const LicenseEntryWithLineBreaks(['Tumbuh'], growthSources);
  });
  runApp(KiasaSlice(session: Session()));
}

class KiasaSlice extends StatelessWidget {
  const KiasaSlice({super.key, this.session});
  final Session? session;
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'Kiasa · Demo',
    theme: ThemeData(
      fontFamily: 'Outfit',
      scaffoldBackgroundColor: K.paper,
      colorScheme: ColorScheme.fromSeed(seedColor: K.rose),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: K.fill,
        labelStyle: K.type(16, color: K.muted),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 14,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(22),
          borderSide: BorderSide.none,
        ),
        disabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(22),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(22),
          borderSide: const BorderSide(color: K.active, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(22),
          borderSide: const BorderSide(color: K.active),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(22),
          borderSide: const BorderSide(color: K.active, width: 2),
        ),
      ),
    ),
    // The warm ground is light, so the phone's own status text is dark.
    builder: (_, child) => AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: K.paper,
      ),
      child: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: Spot.press,
        child: child!,
      ),
    ),
    navigatorKey: session?.nav,
    home: session == null
        ? const KelopakHome()
        : Gate(
            session!,
            () => session!.data['actor'] == 'dimas'
                ? Family(session!)
                : KelopakHome(session: session),
          ),
  );
}

class KelopakHome extends StatefulWidget {
  const KelopakHome({super.key, this.session});
  final Session? session;
  @override
  State<KelopakHome> createState() => _HomeState();
}

class _HomeState extends State<KelopakHome> {
  // Synthetic demo-home.json and the approved December timeline only.
  int get initialAge => widget.session?.age ?? 24 * 7 + 3;
  DateTime get anchor => widget.session?.asOf ?? today;
  bool get none => widget.session?.scheduled == false;
  bool get own => widget.session?.own == true;
  DateTime get visit => widget.session == null || none
      ? DateTime.utc(2026, 12, 17, 9)
      : widget.session!.appointment.local;
  int offset(DateTime d) =>
      DateTime.utc(d.year, d.month, d.day).difference(anchor).inDays;
  String get clock =>
      '${visit.hour.toString().padLeft(2, '0')}.${visit.minute.toString().padLeft(2, '0')} WIB';
  String get when =>
      '${weekdays[visit.weekday - 1]}, ${visit.day} ${months[visit.month - 1].substring(0, 3)} · $clock';
  int? get reminderDay {
    final d = widget.session?.data;
    if (d?['reminder'] == null ||
        d?['attendance'] != null ||
        d?['obstacle']?['pending'] == true) {
      return null;
    }
    return offset(
      DateTime.parse(d!['reminder']['at'])
          .toUtc()
          .add(const Duration(hours: 7)),
    );
  }

  bool get other => widget.session != null && widget.session!.subject != 'P-02';
  int day = 0, tab = 0;
  bool open = false, read = false;
  // Both pages exist for a moment while one replaces the other.
  final scroll = ScrollController(), month = ScrollController();
  @override
  void dispose() {
    field.dispose();
    scroll.dispose();
    month.dispose();
    super.dispose();
  }

  void select(int n) {
    if (n == day) return;
    setState(() => day = n);
    _near();
  }

  /// The pictures of the chosen week and its neighbours.
  void _near() {
    final s = widget.session, now = s == null ? initialAge : s.age;
    if (now != null && s?.onChild != true) nearby(context, (now + day) ~/ 7);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _near();
    // The first visit to Kirana or the book must not begin with an empty circle.
    for (final name in [
      for (var i = 0; i < 6; i++) 'kelopak_$i',
      'kelopak_tengah',
      'buku',
    ]) {
      precacheImage(AssetImage('assets/hangat/$name.webp'), context);
    }
  }

  /// How far Kirana's question field has grown out of the menu.
  final field = ValueNotifier<double>(0);

  void navigate(int i) {
    setState(() {
      tab = i;
      if (i < 2) open = i == 1;
      if (i == 0) day = 0;
    });
    if (i < 2) _top();
  }

  void toggle() {
    setState(() {
      open = !open;
      tab = open ? 1 : 0;
    });
    _top();
  }

  void _top() {
    final c = open ? month : scroll;
    if (c.hasClients) c.jumpTo(0);
  }

  void details(bool bell) {
    if (bell) setState(() => read = true);
    showDialog<void>(
      context: context,
      animationStyle: MediaQuery.disableAnimationsOf(context)
          ? AnimationStyle.noAnimation
          : null,
      builder: (c) => Dialog(
        backgroundColor: K.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 14, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Big(bell ? 'Pengingat' : 'Kontrol kehamilan', 21.5),
                  ),
                  Target(
                    'Tutup',
                    () => Navigator.pop(c),
                    const Icon(Icons.close_rounded, color: K.ink),
                  ),
                ],
              ),
              Text(
                none
                    ? 'Belum ada jadwal kontrol. ${widget.session!.booking}'
                    : widget.session != null
                    ? when
                    : bell
                    ? 'Kontrol kehamilan · 17 Desember, 09.00 WIB'
                    : '${fullDate(3)} · 09.00 WIB',
                style: K.type(16, color: K.muted),
              ),
              if (widget.session != null && !none)
                link('Lihat rencana Kirana', () {
                  Navigator.pop(c);
                  navigate(2);
                }),
            ],
          ),
        ),
      ),
    );
  }

  /// The ring runs from the last facility visit to the next one.
  (int, int)? get span {
    final to = offset(visit);
    if (widget.session == null) return to > 0 ? (-14, to) : null;
    final last = (widget.session!.data['history'] as List? ?? []).lastOrNull;
    final parts = (last?['date'] as String?)?.split(' ');
    final month = months.indexWhere((m) => m.substring(0, 3) == parts?.last);
    final number = int.tryParse(parts?.first ?? '');
    if (month < 0 || number == null) return null;
    var from = DateTime.utc(anchor.year, month + 1, number);
    if (from.isAfter(anchor)) {
      from = DateTime.utc(anchor.year - 1, month + 1, number);
    }
    final gap = to - offset(from);
    return to < 0 || gap < 3 || gap > 40 ? null : (offset(from), to);
  }

  String get _phaseName => widget.session!.onChild
      ? widget.session!.name(widget.session!.subject)
      : 'Riwayat';
  String get _hello => own ? 'Halo, Ibu' : 'Halo, Sari';
  Widget get header => Padding(
    padding: EdgeInsets.fromLTRB(20, K.narrow(context) ? 2 : 8, 8, 0),
    child: Row(
      children: [
        const Hero(
          tag: 'wordmark',
          child: Image(
            image: AssetImage('${K.folder}wordmark.webp'),
            width: 110,
            height: 32,
            semanticLabel: 'Kiasa',
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Align(
            alignment: Alignment.centerRight,
            child: day != 0 && !open
                ? Target(
                    'Hari ini',
                    () => select(0),
                    Text(
                      'Hari ini',
                      style: K.type(
                        15,
                        color: K.active,
                        weight: FontWeight.w600,
                      ),
                    ),
                  )
                : widget.session != null
                ? Target(
                    'Pilih fase',
                    () => phases(context, widget.session!),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            other ? _phaseName : _hello,
                            style: K.type(16),
                          ),
                        ),
                        const Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 20,
                          color: K.ink,
                        ),
                      ],
                    ),
                  )
                : Text('Halo, Sari', style: K.type(16)),
          ),
        ),
        if (other)
          Target(
            'Jurnal',
            () => navigate(3),
            const Glyph(Mark.heart, color: K.ink, size: 22),
          )
        else
          Target(
            'Lihat pengingat',
            () => details(true),
            Stack(
              clipBehavior: Clip.none,
              children: [
                const Icon(
                  Icons.notifications_outlined,
                  color: K.ink,
                  size: 24,
                ),
                if (!read && !none)
                  const Positioned(
                    right: 1,
                    top: 0,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Color(0xffe8604f),
                        shape: BoxShape.circle,
                      ),
                      child: SizedBox.square(dimension: 9),
                    ),
                  ),
              ],
            ),
          ),
      ],
    ),
  );

  /// Weeks and days of the selected day, in the tab of the visit card.
  Widget _age(int age, double number, double unit, double half) {
    final valid = age >= 0 && age <= 280;
    final weeks = K.big(number, weight: FontWeight.w500, spacing: -.5);
    final word = K.type(unit, color: K.muted);
    return Row(
      children: [
        Target(
          'Sehari sebelumnya',
          () => select(day - 1),
          const Icon(Icons.chevron_left_rounded, color: K.ink, size: 22),
        ),
        Expanded(
          child: ExcludeSemantics(
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text.rich(
                  valid
                      ? TextSpan(
                          text: '${age ~/ 7}',
                          style: weeks,
                          children: [
                            TextSpan(text: ' minggu  ', style: word),
                            TextSpan(
                              text: '${age % 7}',
                              style: weeks.copyWith(color: K.active),
                            ),
                            TextSpan(text: ' hari', style: word),
                          ],
                        )
                      : pictured(age)
                      ? TextSpan(
                          text: 'Lewat ',
                          style: word,
                          children: [
                            TextSpan(text: '${age - 280}', style: weeks),
                            TextSpan(text: ' hari', style: word),
                          ],
                        )
                      : TextSpan(text: 'Di luar masa hamil', style: word),
                  textScaler: TextScaler.noScaling,
                ),
              ),
            ),
          ),
        ),
        Target(
          'Sehari berikutnya',
          () => select(day + 1),
          const Icon(Icons.chevron_right_rounded, color: K.ink, size: 22),
        ),
      ],
    );
  }

  Widget get calendar => Calendar(
    anchor: anchor,
    marks: other || none
        ? {}
        : {
            offset(visit): 'Kontrol kehamilan',
            ?reminderDay: 'Persiapan kontrol',
          },
    day: day,
    open: open,
    onDay: select,
    toggle: toggle,
  );

  Widget _today(BuildContext context, double height) {
    final edge = K.edge(context), wide = K.column(context);
    final age = initialAge + day, now = initialAge;
    final big = MediaQuery.textScalerOf(context).scale(1);
    final radius = math
        .min((wide - 130) / 2, (height - 584 - (big - 1) * 150) / 2)
        .clamp(74.0, 140.0);
    final number = Big.fit(context, radius < 90 ? 26 : 33);
    final unit = Big.fit(context, radius < 90 ? 14 : 16.5);
    final half = math.min(number + unit * 2.4 + 50, (wide - edge * 2) / 2 - 24);
    final s = widget.session, ring = span;
    final d = anchor.add(Duration(days: ring?.$1 ?? 0));
    final chosen = anchor.add(Duration(days: day));
    return Ground(
      controller: scroll,
      centre: Offset(wide / 2, 166 + Timeline.centre(radius)),
      radius: radius,
      room: 16,
      parts: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Moves(0, header),
          Moves(1, calendar),
          Moves(
            2,
            Timeline(
              age: age,
              actual: now,
              radius: radius,
              span: ring,
              fromLabel: '${d.day} ${months[d.month - 1].substring(0, 3)}',
              visitDay: visit.day,
              onChanged: (a) => select(a - now),
            ),
          ),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: edge),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Moves(
                  3,
                  Cover(
                    (size) => tabShape(size, half),
                    TabPanel(
                      half: half,
                      tab: _age(age, number, unit, half),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            pictured(age)
                                ? 'Ilustrasi, bukan acuan medis'
                                : 'Tanpa ilustrasi',
                            textAlign: TextAlign.center,
                            style: K.type(13, color: K.muted),
                          ),
                          // A chosen day never reads as today.
                          if (day != 0)
                            Text(
                              '${chosen.day} ${months[chosen.month - 1].substring(0, 3)}, ${day < 0 ? '${-day} hari lalu' : '$day hari lagi'} · kini ${now ~/ 7} minggu ${now % 7} hari',
                              textAlign: TextAlign.center,
                              style: K.type(13, color: K.active),
                            ),
                          SizedBox(height: radius < 90 ? 4 : 18),
                          VisitCard(
                            s: s,
                            days: offset(visit),
                            date:
                                '${visit.day} ${months[visit.month - 1].substring(0, 3)}',
                            clock: clock,
                            label: s == null
                                ? 'Kontrol kehamilan, Kamis 17 Desember, 09.00 WIB'
                                : 'Kontrol kehamilan, $when',
                            details: () => details(false),
                            go: navigate,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                if (s != null) ...[
                  if (GrowthCard.fits(age)) ...[
                    Moves(4, GrowthCard(s, age, today: day == 0)),
                    const SizedBox(height: 12),
                  ],
                  Moves(5, HomeRecords(s, navigate)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Home without a scheduled visit: a mother who filled in her own data, a
  /// child, or the first pregnancy. The same bubble and panel for all.
  Widget _mine(BuildContext context, double height) {
    final s = widget.session!, id = s.subject, child = s.onChild;
    final edge = K.edge(context), wide = K.column(context);
    final big = MediaQuery.textScalerOf(context).scale(1);
    final radius = math
        .min((wide - 130) / 2, (height - 584 - (big - 1) * 150) / 2)
        .clamp(74.0, 140.0);
    final number = Big.fit(context, radius < 90 ? 26 : 33);
    final unit = Big.fit(context, radius < 90 ? 14 : 16.5);
    final half = math.min(number + unit * 2.4 + 50, (wide - edge * 2) / 2 - 24);
    final on = anchor.add(Duration(days: day));
    final born = Session.utcDay(s.episode(id)?['born']);
    final history = !child && !s.own;
    final days = s.age == null ? null : s.age! + day;
    final early = history
        ? false
        : child
        ? born != null && on.isBefore(born)
        : days != null && days < 0;
    final look = early
        ? unknown
        : history
        ? (art: Art.kehamilanPertama)
        : child
        ? lookOf(Session.monthsFrom(born, on))
        : lookAt(days);
    final text = early
        ? (child ? 'Belum lahir' : 'Belum hamil')
        : history
        ? '${s.episode(id)?['weeks'] ?? '—'} minggu'
        : child && born == null && !s.own
        ? 'Usia belum tersedia'
        : child
        ? childAge(born, on)
        : weeksOf(days);
    return Ground(
      controller: scroll,
      centre: Offset(wide / 2, 166 + Timeline.centre(radius)),
      radius: radius,
      room: 16,
      parts: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Moves(0, header),
          Moves(1, calendar),
          Moves(
            2,
            SizedBox(
              height: Timeline.height(radius),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    left: wide / 2 - radius,
                    top: Timeline.centre(radius) - radius,
                    child: Semantics(
                      key: const ValueKey('arc'),
                      image: true,
                      label: child
                          ? s.name(id)
                          : history
                          ? 'Kehamilan pertama, minggu saat lahir'
                          : 'Usia kehamilan',
                      value: text,
                      child: Carried(
                        id,
                        Living(look, radius, past: day < 0 || history),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: edge),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Moves(
                  3,
                  Cover(
                    (size) => tabShape(size, half),
                    TabPanel(
                      half: half,
                      tab: Center(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(14, 6, 14, 0),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: bigAge(text, number, unit),
                          ),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            day == 0
                                ? (history
                                      ? 'Ilustrasi, bukan acuan medis'
                                      : ageNote(s))
                                : history
                                ? '${on.day} ${months[on.month - 1].substring(0, 3)}, ${day < 0 ? '${-day} hari lalu' : '$day hari lagi'}'
                                : '${on.day} ${months[on.month - 1].substring(0, 3)}, ${day < 0 ? '${-day} hari lalu' : '$day hari lagi'} · kini ${ageOf(s, id)}',
                            textAlign: TextAlign.center,
                            style: K.type(
                              13,
                              color: day == 0 ? K.muted : K.active,
                            ),
                          ),
                          SizedBox(height: radius < 90 ? 6 : 14),
                          s.own && s.scheduled && !child
                              ? VisitCard(
                                  s: s,
                                  days: offset(visit),
                                  date:
                                      '${visit.day} ${months[visit.month - 1].substring(0, 3)}',
                                  clock: clock,
                                  label: 'Kontrol kehamilan, $when',
                                  details: () => details(false),
                                  go: navigate,
                                )
                              : s.own
                              ? OwnCard(s, navigate)
                              : PhaseCard(
                                  s,
                                  () => navigate(3),
                                  on: day == 0 ? null : on,
                                ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                if (!child && !history && GrowthCard.fits(days)) ...[
                  Moves(4, GrowthCard(s, days!, today: day == 0)),
                  const SizedBox(height: 12),
                ],
                Moves(
                  5,
                  s.own
                      ? (child
                            ? ChildTiles(s, navigate)
                            : HomeRecords(s, navigate))
                      : PhaseMore(s, key: ValueKey(id)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Her age, or that of the child, on a day of the calendar.
  String dayAge(Session s, DateTime on) {
    final name = s.name(s.subject);
    if (s.onChild) {
      final born = Session.utcDay(s.episode(s.subject)?['born']);
      return born == null
          ? name
          : on.isBefore(born)
          ? '$name, belum lahir'
          : '$name, ${childAge(born, on)}';
    }
    final days = s.age == null ? null : s.age! + day;
    return days == 280
        ? '$name, perkiraan lahir'
        : days == null || days < 0
        ? name
        : '$name, ${weeksOf(days)}';
  }

  /// The visit and her reminder, as rows under the chosen day.
  List<
    ({
      String day,
      String time,
      String title,
      String note,
      bool main,
      VoidCallback tap,
    })
  >
  _items(Session? s, int? remind) => [
    if (remind != null)
      (
        day: shortDay(anchor.add(Duration(days: remind))),
        time: reminder(s!.data['reminder'])
            .split(' · ')
            .last
            .replaceFirst(' WIB', ''),
        title: 'Persiapan kontrol',
        note: 'WIB · Pengingat pribadi',
        main: false,
        tap: () => navigate(2),
      ),
    (
      day: shortDay(visit),
      time: clock.replaceFirst(' WIB', ''),
      title: 'Kontrol kehamilan',
      note: 'WIB · ${s?.appointment.site ?? 'Melati'}',
      main: true,
      tap: () => details(false),
    ),
  ];

  Widget _calendar(BuildContext context) {
    final d = anchor.add(Duration(days: day)), age = initialAge + day;
    final s = widget.session, remind = reminderDay;
    final valid = age >= 0 && age <= 308;
    final booked = s != null && !none && !other;
    return Ground(
      controller: month,
      room: 16,
      parts: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Moves(0, header),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: K.edge(context)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 14),
                Moves(1, calendar),
                const SizedBox(height: 14),
                if (own)
                  Moves(
                    2,
                    DayCard(
                      title:
                          '${weekdays[d.weekday - 1]}, ${d.day} ${months[d.month - 1]}',
                      note: day == 0
                          ? '${s!.name(s.subject)}, ${ageOf(s, s.subject)}'
                          : dayAge(s!, d),
                      more: [
                        if (s.pregnant && s.subject == 'P-02')
                          line(
                            Icons.favorite_border_rounded,
                            'Catat tekanan darah',
                            'Dari alat di rumah',
                            () => navigate(3),
                          ),
                        line(
                          Icons.menu_book_outlined,
                          'Buku KIA',
                          s.onChild
                              ? 'Bagian anak'
                              : topicFor(s.age == null ? null : s.age! + day)
                                    .title,
                          () => s.onChild
                              ? openBook(context, s)
                              : openTopic(
                                  context,
                                  s,
                                  topicFor(s.age == null ? null : s.age! + day)
                                      .id,
                                ),
                          null,
                          true,
                        ),
                      ],
                      picture: Carried(
                        s.subject,
                        Living(seen(s, s.subject), 36),
                      ),
                      empty: !booked || day != offset(visit) && day != remind,
                      items: booked ? _items(s, remind) : const [],
                    ),
                  )
                else if (other)
                  Moves(
                    2,
                    PhaseCards(s!, () => navigate(3), on: day == 0 ? null : d),
                  )
                else
                  Moves(
                    2,
                    DayCard(
                      title:
                          '${weekdays[d.weekday - 1]}, ${d.day} ${months[d.month - 1]}',
                      note: valid
                          ? 'Kehamilan kedua, ${weeksOf(age)}'
                          : 'Di luar masa hamil',
                      picture: Carried(
                        'P-02',
                        ageBubble(
                          36,
                          weeks: valid ? age ~/ 7 : null,
                          past: day < 0,
                        ),
                      ),
                      empty: day != offset(visit) && day != remind,
                      items: _items(s, remind),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.session, media = MediaQuery.of(context);
    final typing = media.viewInsets.bottom > 0, asks = tab == 2 && s != null;
    // Pages scroll beneath the menu and end above it.
    final page = media.copyWith(
      padding: media.padding.copyWith(
        bottom: typing ? 0 : PetalDock.room(context, asks: asks),
      ),
    );
    return DockLink(
      field: field,
      keyboard: media.viewInsets.bottom,
      safe: media.padding.bottom,
      child: Scaffold(
        body: Stack(
          children: [
            Positioned.fill(
              child: MediaQuery(
                data: page.removeViewInsets(removeBottom: true),
                child: LayoutBuilder(
                  builder: (context, box) => Under(
                    Stage(
                      index: tab,
                      menu: (size) {
                        final dock = DockSize.of(context);
                        return Rect.fromCircle(
                          center: Offset(
                            size.width / 2,
                            size.height -
                                media.padding.bottom -
                                DockSize.below -
                                dock.height +
                                14,
                          ),
                          radius: 13,
                        );
                      },
                      child: tab >= 2 && s != null
                          ? Destinations(s, tab, navigate)
                          : open
                          ? _calendar(context)
                          : own || other
                          ? _mine(
                              context,
                              box.maxHeight - media.padding.vertical,
                            )
                          : _today(
                              context,
                              box.maxHeight - media.padding.vertical,
                            ),
                    ),
                  ),
                ),
              ),
            ),
            // The keyboard needs the room.
            if (!typing)
              Align(
                alignment: Alignment.bottomCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: Sunk(
                    PetalDock(
                      index: tab,
                      onTap: navigate,
                      field: field,
                      asks: asks,
                      waiting: s?.signal == Signal.approval,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
