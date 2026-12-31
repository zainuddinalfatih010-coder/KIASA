part of 'destinations.dart';

/// The last facility blood pressure: the visit record, else the older card.
({Json bp, String date, String source})? lastPressure(Session s) {
  final checked = s.records
      .where((r) => r.subject == 'P-02' && r.component == 'K24-096-02')
      .lastOrNull;
  if (s.own && checked == null) {
    // No facility has measured her yet, so her own last report stands here.
    final mine = s.records
        .where((r) => r.subject == 'P-02' && r.component == 'self-pressure')
        .lastOrNull;
    final at = DateTime.tryParse(mine?.at ?? '');
    return mine == null
        ? null
        : (
            bp: mine.payload,
            date: at == null
                ? ''
                : shortDate(
                    s.asOf != null && at.isAfter(s.asOf!)
                        ? s.asOf!
                        : at.toUtc().add(const Duration(hours: 7)),
                  ),
            source: 'Laporan mandiri',
          );
  }
  if (checked != null) {
    return (
      bp: checked.payload['pressure'] as Json,
      date: shortDate(s.appointment.local),
      source: s.data['verifications'].isEmpty
          ? 'Dicatat dr. Ratih'
          : 'Diverifikasi Bidan Mira',
    );
  }
  final old = (s.data['history'] as List? ?? [])
      .cast<Json>()
      .where((r) => r['pressure'] != null)
      .lastOrNull;
  return old == null
      ? null
      : (
          bp: old['pressure'] as Json,
          date: old['date'] as String,
          source: 'Catatan fasilitas',
        );
}

/// The Buku KIA topic for the present trimester.
({String id, String page, String title}) topicFor(int? age) => age == null
    ? (id: 'K24-009-01', page: '9', title: 'Perawatan harian ibu hamil')
    : age < 13 * 7
    ? (id: 'K24-010-01', page: '10', title: 'Pemeriksaan minggu 4–24')
    : age < 28 * 7
    ? (id: 'K24-016-01', page: '16', title: 'Perubahan pada trimester II')
    : (id: 'K24-019-01', page: '19', title: 'Perubahan pada trimester III');

/// Date, place and companion for the birth, page 18.
const birthPlan = 'K24-018-01';

Future<void> openTopic(BuildContext c, Session s, String id) async {
  final book = s.catalog();
  try {
    final g = (await book).where((g) => g['id'] == id).firstOrNull;
    if (g != null && c.mounted) await turn(c, Sheet(s, g, catalog: book));
  } catch (_) {
    if (c.mounted) {
      await panel(c, 'Buku belum tersedia', hint('Periksa koneksi.'));
    }
  }
}

/// Opens the exact proposal. One older than 15 minutes is prepared again.
Future<void> review(BuildContext context, Session s) async {
  if (s.expired) await s.redraft();
  if (!context.mounted || s.data['pending'] == null) return;
  final receipts = s.data['receipts'] as List;
  final asks =
      (context.getInheritedWidgetOfExactType<DockLink>()?.field.value ?? 0) > 0;
  await turn(
    context,
    Approval(
      s,
      s.data['pending'],
      receipts.isEmpty ? null : receipts.last['plan'],
      s.data['rev'],
      kirana: asks,
    ),
  );
}

/// What the visit card on Home says and does.
({String note, String action, int page, bool quiet}) _next(Session s) {
  final v = s.data;
  if (v['verifications'].isNotEmpty) {
    return (
      note: 'Bukti sudah diperiksa Bidan Mira.',
      action: 'Lihat hasil kontrol',
      page: 3,
      quiet: true,
    );
  }
  if (v['attendance'] != null) {
    return (
      note: 'Laporan hadirmu sudah dikirim.',
      action: 'Lihat statusnya',
      page: 2,
      quiet: true,
    );
  }
  if (v['consent'] == false) {
    return (
      note: 'Izin berbagi sedang ditutup.',
      action: 'Periksa izin berbagi',
      page: 4,
      quiet: false,
    );
  }
  if (v['pending'] != null) {
    return (
      note: v['obstacle']?['pending'] == true
          ? 'Kirana menyiapkan rencana pengganti.'
          : 'Kirana sudah menyiapkan rencananya.',
      action: 'Tinjau usulan Kirana',
      page: -1,
      quiet: s.later,
    );
  }
  if (v['obstacle']?['pending'] == true) {
    return (
      note: 'Kendalamu belum ditindaklanjuti.',
      action: 'Tindak lanjuti kendala',
      page: 2,
      quiet: false,
    );
  }
  return (v['receipts'] as List).isEmpty
      ? (
          note: 'Belum ada rencana untuk kontrol ini.',
          action: 'Siapkan bersama Kirana',
          page: 2,
          quiet: false,
        )
      : (
          note: 'Rencanamu sudah aktif.',
          action: 'Lihat rencana',
          page: 2,
          quiet: true,
        );
}

/// Kontrol berikutnya, and the one thing to do about it.
class VisitCard extends StatelessWidget {
  const VisitCard({
    super.key,
    required this.s,
    required this.days,
    required this.date,
    required this.clock,
    required this.label,
    required this.details,
    required this.go,
  });
  final Session? s;

  /// Days from today until the visit.
  final int days;
  final String date, clock, label;
  final VoidCallback details;
  final ValueChanged<int> go;
  @override
  Widget build(BuildContext context) {
    final narrow =
        K.column(context) < MediaQuery.textScalerOf(context).scale(330);
    final next = s == null ? null : _next(s!);
    final done = s?.data['verifications']?.isNotEmpty == true;
    final headline = done
        ? 'Terverifikasi'
        : s?.data['attendance'] != null
        ? 'Menunggu verifikasi'
        : switch (days) {
            0 => 'Hari ini',
            1 => 'Besok',
            < 0 => 'Sudah lewat',
            _ => '$days hari lagi',
          };
    const soft = Color(0xff5b3238);
    void act() => next!.page < 0 ? review(context, s!) : go(next.page);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Target(
            label,
            details,
            key: const ValueKey('visit'),
            Padding(
              padding: EdgeInsets.fromLTRB(8, 0, 8, narrow ? 4 : 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Kontrol kehamilan',
                          style: K.type(15, color: soft),
                        ),
                        Big(
                          headline,
                          headline.length > 13 ? 27 : 32,
                          spacing: -.5,
                          height: 1.1,
                        ),
                        if (narrow)
                          Text(
                            '$date · $clock',
                            style: K.type(15, color: K.active),
                          )
                        else if (next != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              next.note,
                              style: K.type(14.5, color: soft),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (!narrow)
                    Padding(
                      padding: EdgeInsets.only(bottom: next == null ? 0 : 21),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Big(date, 20, color: K.active),
                          Text(clock, style: K.type(14.5, color: soft)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (next != null)
            Semantics(
              button: true,
              child: Material(
                color: next.quiet ? K.peach : K.active,
                borderRadius: BorderRadius.circular(24),
                child: InkWell(
                  borderRadius: BorderRadius.circular(24),
                  onTap: s!.busy ? null : act,
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 48),
                    padding: const EdgeInsets.fromLTRB(14, 6, 12, 6),
                    child: Row(
                      children: [
                        Glyph(
                          Mark.flower,
                          size: 21,
                          color: next.quiet ? K.active : K.peach,
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Big(
                            next.action,
                            16.5,
                            color: next.quiet ? K.active : Colors.white,
                          ),
                        ),
                        symbol(
                          Icons.arrow_forward_rounded,
                          21,
                          next.quiet ? K.active : Colors.white,
                        ),
                      ],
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

/// "24 minggu 3 hari" with large numbers and small words. Words alone are muted.
Widget bigAge(String text, double number, double unit) {
  final parts = text.split(' ');
  if (!RegExp(r'\d').hasMatch(text)) {
    return Text(
      text,
      textScaler: TextScaler.noScaling,
      style: K.big(unit * 1.08, color: K.muted),
    );
  }
  var seen = 0;
  return Text.rich(
    TextSpan(
      children: [
        for (final (i, p) in parts.indexed)
          RegExp(r'^\d').hasMatch(p)
              ? TextSpan(
                  text: '${i == 0 ? '' : '  '}$p',
                  style: K.big(
                    number,
                    weight: FontWeight.w500,
                    spacing: -.5,
                    color: seen++ == 0 ? K.ink : K.active,
                  ),
                )
              : TextSpan(
                  text: '${i == 0 ? '' : ' '}$p',
                  style: K.type(unit, color: K.muted),
                ),
      ],
    ),
    textScaler: TextScaler.noScaling,
  );
}

/// What Home says to a mother who filled in her own data.
({String title, String note, String action, VoidCallback tap}) _own(
  BuildContext context,
  Session s,
  ValueChanged<int> go,
) {
  final id = s.subject, name = s.name(id);
  if (s.isChild(id)) {
    final last =
        (s.data['entries'] as List? ?? [])
            .cast<Json>()
            .where((e) => e['subject'] == id && e['proof'] != null)
            .toList()
          ..sort((a, b) => a['actual'].compareTo(b['actual']));
    return last.isEmpty
        ? (
            title: 'Belum ada catatan',
            note: 'Catatan $name tampil di sini.',
            action: 'Buka Buku KIA',
            tap: () => openBook(context, s),
          )
        : (
            title: last.last['rows'][0]['title'],
            note:
                '${displayDate(last.last['actual'].substring(0, 10))} · Diverifikasi',
            action: 'Lihat kesehatan $name',
            tap: () => go(3),
          );
  }
  return s.age == null
      ? (
          title: 'Perkiraan lahirnya belum ada',
          note: 'Tanyakan waktu kontrol.',
          action: 'Isi perkiraan lahir',
          tap: () => turn(context, Begin(s, edit: 'P-02')),
        )
      : s.age! >= 28 * 7
      ? (
          title: 'Belum ada jadwal kontrol',
          note: s.booking,
          action: 'Siapkan persalinan',
          tap: () => openTopic(context, s, birthPlan),
        )
      : (
          title: 'Belum ada jadwal kontrol',
          note: s.booking,
          action: 'Catat tekanan darah',
          tap: () => go(3),
        );
}

/// The line under the age: what the picture is, or the date behind the number.
String ageNote(Session s) {
  final id = s.subject, look = seen(s, id);
  if (s.isChild(id)) {
    final born = s.episode(id)?['born'] as String?;
    return look.art != null
        ? 'Ilustrasi, bukan foto'
        : born == null
        ? 'Tanpa ilustrasi'
        : 'Lahir ${displayDate(born)}';
  }
  final days = s.age;
  return look.art != null
      ? 'Ilustrasi, bukan acuan medis'
      : days == null
      ? 'Bisa diisi setelah kontrol'
      : 'Perkiraan lahir ${displayDate(s.asOf!.add(Duration(days: 280 - days)).toIso8601String().substring(0, 10))}';
}

/// The card of [_own], under its tab.
class OwnCard extends StatelessWidget {
  const OwnCard(this.s, this.go, {super.key});
  final Session s;
  final ValueChanged<int> go;
  @override
  Widget build(BuildContext context) {
    final e = _own(context, s, go);
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Big(e.title, 19),
          const SizedBox(height: 2),
          hint(e.note, 14.5),
          const SizedBox(height: 8),
          primary(e.action, s.busy ? null : e.tap),
        ],
      ),
    );
  }
}

/// A white tile on Home that opens one page.
Widget homeTile(
  IconData icon,
  String title,
  String note,
  VoidCallback tap, {
  bool pink = false,
}) => Semantics(
  button: true,
  child: Panel(
    radius: 26,
    padding: EdgeInsets.zero,
    child: InkWell(
      onTap: tap,
      borderRadius: BorderRadius.circular(26),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 84),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Disc(
                  Icon(icon, size: 21, color: K.active),
                  color: pink ? K.pink : K.peach,
                ),
              ),
              const SizedBox(height: 10),
              Text(title, style: K.type(17, weight: FontWeight.w600)),
              hint(note, 13.5),
            ],
          ),
        ),
      ),
    ),
  ),
);

/// Below the card on the Home of a child: the journal, the book, and what to
/// bring along.
class ChildTiles extends StatelessWidget {
  const ChildTiles(this.s, this.go, {super.key});
  final Session s;
  final ValueChanged<int> go;
  @override
  Widget build(BuildContext context) {
    final id = s.subject;
    final n = s.records.where((r) => r.subject == id).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        pairs([
          homeTile(
            Icons.edit_outlined,
            'Jurnal ${s.name(id)}',
            n == 0 ? 'Belum ada catatan' : '$n catatan',
            () => turn(context, _History(s, id)),
          ),
          homeTile(
            Icons.menu_book_outlined,
            'Buku KIA',
            'Bagian anak',
            () => openBook(context, s),
            pink: true,
          ),
        ]),
        const SizedBox(height: 12),
        homeRow(
          Icons.assignment_outlined,
          'Care Passport',
          'Ringkasan pilihan · PDF',
          () => turn(context, _History(s, id, draft: true)),
        ),
        const SizedBox(height: 10),
        homeRow(
          Mark.profile,
          'Profil',
          'Keluarga dan izin berbagi',
          () => go(4),
          pink: true,
        ),
      ],
    );
  }
}

/// A white row on Home that opens one page.
Widget homeRow(
  Object icon,
  String title,
  String note,
  VoidCallback tap, {
  bool pink = false,
}) => Panel(
  radius: 28,
  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
  child: line(icon, title, note, tap, null, pink),
);

/// Below the fold on Home: the last reading, the book, and her own pages.
class HomeRecords extends StatelessWidget {
  const HomeRecords(this.s, this.go, {super.key});
  final Session s;
  final ValueChanged<int> go;
  @override
  Widget build(BuildContext context) {
    final bp = lastPressure(s),
        topic = topicFor(s.own ? s.age : s.age ?? 24 * 7);
    final points = [
      for (final r in (s.data['history'] as List? ?? []).cast<Json>())
        if (r['pressure'] != null)
          (r['pressure']['systolic'] as num).toDouble(),
    ];
    Widget tile(String label, VoidCallback tap, Widget child, bool soft) =>
        Semantics(
          button: true,
          child: Panel(
            soft: soft,
            radius: 28,
            padding: EdgeInsets.zero,
            child: InkWell(
              onTap: tap,
              borderRadius: BorderRadius.circular(28),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 152),
                child: Padding(padding: const EdgeInsets.all(18), child: child),
              ),
            ),
          ),
        );
    final pressure = tile(
      'Tekanan darah',
      () => go(3),
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Tekanan darah', style: K.type(14.5)),
          if (bp == null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Disc(
                    Icon(
                      Icons.favorite_border_rounded,
                      size: 21,
                      color: K.active,
                    ),
                  ),
                  const SizedBox(height: 10),
                  hint('Belum ada catatan. Catat yang pertama.', 13.5),
                ],
              ),
            )
          else ...[
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text.rich(
                TextSpan(
                  text: '${bp.bp['systolic']}/${bp.bp['diastolic']}',
                  style: K.big(
                    32,
                    color: K.active,
                    spacing: -.6,
                    weight: FontWeight.w500,
                  ),
                  children: [
                    TextSpan(
                      text: ' mmHg',
                      style: K.type(13, color: K.muted),
                    ),
                  ],
                ),
                textScaler: TextScaler.noScaling,
              ),
            ),
            hint(bp.source, 13),
            if (points.length > 1) ...[
              const SizedBox(height: 6),
              SizedBox(
                height: 22,
                width: double.infinity,
                child: CustomPaint(painter: _Spark(points)),
              ),
            ],
            Align(alignment: Alignment.centerRight, child: hint(bp.date, 13)),
          ],
        ],
      ),
      false,
    );
    final book = tile(
      'Buku KIA',
      () => openTopic(context, s, topic.id),
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Buku KIA', style: K.type(14.5)),
                    hint('hlm. ${topic.page}', 13),
                  ],
                ),
              ),
              const Travels(29),
            ],
          ),
          const SizedBox(height: 10),
          Text(topic.title, style: K.type(16.5, weight: FontWeight.w600)),
        ],
      ),
      true,
    );
    final stacked =
        K.column(context) < MediaQuery.textScalerOf(context).scale(340);
    Widget row(
      IconData icon,
      String title,
      String note,
      VoidCallback tap,
      bool pink,
    ) => Panel(
      radius: 28,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
      child: line(icon, title, note, tap, null, pink),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (stacked) ...[
          pressure,
          const SizedBox(height: 12),
          book,
        ] else
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: pressure),
                const SizedBox(width: 12),
                Expanded(child: book),
              ],
            ),
          ),
        const SizedBox(height: 12),
        row(
          Icons.edit_outlined,
          'Jurnal ibu',
          'Catatan pribadi',
          () => turn(context, _History(s, 'M-01')),
          false,
        ),
        const SizedBox(height: 10),
        row(
          Icons.assignment_outlined,
          'Care Passport',
          'Ringkasan pilihan · PDF',
          () => turn(context, _History(s, 'P-02', draft: true)),
          true,
        ),
      ],
    );
  }
}

class _Spark extends CustomPainter {
  const _Spark(this.points);
  final List<double> points;
  @override
  void paint(Canvas c, Size size) {
    final low = points.reduce(math.min), high = points.reduce(math.max);
    final span = math.max(high - low, 1);
    Offset at(int i) => Offset(
      (size.width - 5) * i / (points.length - 1),
      5 + (size.height - 10) * (1 - (points[i] - low) / span),
    );
    final path = Path()..moveTo(at(0).dx, at(0).dy);
    for (var i = 1; i < points.length; i++) {
      path.lineTo(at(i).dx, at(i).dy);
    }
    c
      ..drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..strokeJoin = StrokeJoin.round
          ..color = K.active,
      )
      ..drawCircle(at(points.length - 1), 4.5, Paint()..color = K.active);
  }

  @override
  bool shouldRepaint(_Spark old) => old.points != points;
}

/// The chosen day on Kalender, and every dated item in order.
class DayCard extends StatelessWidget {
  const DayCard({
    super.key,
    required this.title,
    required this.note,
    required this.picture,
    required this.items,
    this.empty = false,
    this.more = const [],
  });
  final String title, note;
  final Widget picture;
  final bool empty;

  /// What she can still do on a day without a visit.
  final List<Widget> more;
  final List<
    ({
      String day,
      String time,
      String title,
      String note,
      bool main,
      VoidCallback tap,
    })
  >
  items;
  @override
  Widget build(BuildContext context) {
    final narrow =
        K.column(context) < MediaQuery.textScalerOf(context).scale(330);
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              picture,
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Big(title, 21.5, under: 14),
                    hint(note),
                    if (empty) hint('Tidak ada jadwal di tanggal ini.'),
                  ],
                ),
              ),
            ],
          ),
          if (more.isNotEmpty) ...[const SizedBox(height: 14), rule, ...more],
          if (items.isNotEmpty) ...[
            const SizedBox(height: 16),
            rule,
            for (final e in items)
              Semantics(
                button: true,
                child: InkWell(
                  onTap: e.tap,
                  borderRadius: BorderRadius.circular(16),
                  child: Padding(
                    padding: const EdgeInsets.only(top: 14, bottom: 6),
                    child: IntrinsicHeight(
                      child: Row(
                        children: [
                          SizedBox(
                            width: narrow ? 92 : 82,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  e.day,
                                  textScaler: TextScaler.noScaling,
                                  style: K.type(
                                    Big.fit(context, 14),
                                    color: K.active,
                                  ),
                                ),
                                Big(e.time, 21),
                              ],
                            ),
                          ),
                          Container(
                            width: 4,
                            decoration: BoxDecoration(
                              color: e.main
                                  ? K.active
                                  : const Color(0xfff2a77f),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  e.title,
                                  style: K.type(17, weight: FontWeight.w600),
                                ),
                                hint(e.note),
                              ],
                            ),
                          ),
                          symbol(Icons.chevron_right_rounded),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
