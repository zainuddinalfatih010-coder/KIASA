part of 'destinations.dart';

String phase(Session s) {
  final age = s.monthsAt(s.subject, s.asOf);
  if (age == null) return 'Tanggal lahir belum tersedia';
  if (age == 0) return ageOf(s, s.subject);
  if (age >= 24 && age % 12 == 0) return '${age ~/ 12} tahun';
  return age < 24 ? '$age bulan' : '${age ~/ 12} tahun ${age % 12} bulan';
}

String displayDate(String value) {
  final d = DateTime.parse(value);
  return '${d.day} ${const ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'][d.month - 1]} ${d.year}';
}

/// When something was written. The sample calendar stands still on [today], so
/// what she writes now belongs to that day. The stored time stays as it is.
String stamp(String t, [String? today]) {
  if (t.length < 16) return t;
  final at = DateTime.parse(t).toUtc().add(const Duration(hours: 7));
  final day = at.toIso8601String().substring(0, 10);
  final late = today != null && day.compareTo(today) > 0;
  return '${displayDate(late ? today : day)}, ${clock(at)} WIB';
}

Future<void> phases(BuildContext context, Session s) => panel(
  context,
  'Perjalanan keluarga',
  Column(
    children: [
      for (final p in (s.data['subjects'] as List).cast<Json>().reversed.where(
        (p) => p['kind'] != 'mother',
      ))
        line(
          s.subject == p['id']
              ? Icons.check_rounded
              : p['kind'] == 'child'
              ? Mark.heart
              : Mark.calendar,
          s.name(p['id']),
          p['kind'] == 'child'
              ? 'Lahir ${p['born'] ?? '—'}'
              : p['state'] == 'open'
              ? weeksOf(s.age)
              : 'Kelahiran dilaporkan',
          () {
            Navigator.pop(context);
            s.selectSubject(p['id']);
          },
        ),
    ],
  ),
);

/// The age as a picture, or a closed bud while it is not known.
Widget ageBubble(
  double radius, {
  int? months,
  int? weeks,
  bool past = false,
  bool born = false,
}) => born
    ? Picture(Art.kehamilanPertama, radius, tone: Tone.past)
    : Face(
        weeks != null ? (art: Art.week(weeks)) : lookOf(months),
        radius,
        past: past,
      );

/// A face or stage with its name beside it, always as one unit.
Widget lead(
  Widget picture,
  String above,
  String title, [
  Widget? below,
  double size = 29,
]) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 10),
  child: Row(
    children: [
      picture,
      const SizedBox(width: 16),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(above, style: K.type(15, color: K.active)),
            heading(title, size),
            ?below,
          ],
        ),
      ),
    ],
  ),
);

String _dayOf(Json e) => (e['actual'] as String).substring(0, 10);

/// Verified services of the selected profile, the newest first.
List<Json> _services(Session s) =>
    (s.data['entries'] as List? ?? [])
        .cast<Json>()
        .where(
          (e) =>
              e['subject'] == s.subject &&
              e['proof'] != null &&
              e['origin'] != 'cell_review',
        )
        .toList()
      ..sort((a, b) => b['actual'].compareTo(a['actual']));

/// The same, on one day, or up to today when no day is given.
List<Json> _servicesOn(Session s, DateTime? on) {
  final cutoff = s.data['asOf'] as String?;
  final day = on?.toIso8601String().substring(0, 10);
  return _services(s)
      .where(
        (e) => day == null
            ? cutoff == null || _dayOf(e).compareTo(cutoff) <= 0
            : _dayOf(e) == day,
      )
      .toList();
}

/// The first pregnancy of a child, or the child of the first pregnancy.
Json? _linked(Session s) {
  final p = s.episode(s.subject);
  if (p == null) return null;
  return p['kind'] == 'child'
      ? s.episode(p['parent'])
      : (s.data['subjects'] as List)
            .cast<Json>()
            .where(
              (c) =>
                  c['parent'] == p['id'] &&
                  c['birth'] != null &&
                  c['birth'] == p['birth'],
            )
            .firstOrNull;
}

/// "Berat badan 11,4 kg" where a value was measured, else the service itself.
String _whatIn(Json e) {
  final row = (e['rows'] as List).first as Json;
  final src = row['source'];
  final measure = src is Map ? src['measure'] ?? src['weight'] : null;
  return measure is Map
      ? "${src['metric'] ?? 'Berat badan'} ${measure['value']} ${measure['unit']}"
            .replaceFirst('.', ',')
      : row['title'] as String;
}

/// Aruna or the first pregnancy in the calendar: dated age and services.
class PhaseCards extends StatelessWidget {
  const PhaseCards(this.s, this.health, {super.key, this.on});
  final Session s;
  final VoidCallback health;

  /// A selected day other than today. Null while today is selected.
  final DateTime? on;
  @override
  Widget build(BuildContext context) {
    final p = s.episode(s.subject)!;
    final child = p['kind'] == 'child';
    final months = s.monthsAt(s.subject, s.asOf);
    final then = on == null ? months : s.monthsAt(s.subject, on);
    final chosen = on?.toIso8601String().substring(0, 10);
    final shown = _servicesOn(s, on).take(1);
    final age = !child
        ? '${p['weeks'] ?? '—'} minggu saat lahir'
        : then == null
        ? (months == null ? 'Usia belum tersedia' : 'Belum lahir')
        : then >= 24
        ? '${then ~/ 12} tahun${then % 12 == 0 ? '' : ' ${then % 12} bulan'}'
        : '$then bulan';
    final gap = on?.difference(s.asOf!).inDays;
    final when = gap == null
        ? (child ? displayDate(s.data['asOf']) : 'Riwayat')
        : '${displayDate(chosen!)} · ${gap < 0 ? '${-gap} hari lalu' : '$gap hari lagi'}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        lead(
          Carried(
            s.subject,
            ageBubble(
              36,
              months: child ? then : null,
              past: gap != null && gap < 0,
              born: !child,
            ),
          ),
          when,
          child ? p['name'] : 'Kehamilan pertama',
          Text(age, style: K.type(15, color: K.ink)),
        ),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              heading(
                chosen == null
                    ? 'Catatan terbaru'
                    : 'Catatan ${displayDate(chosen)}',
                19,
              ),
              const SizedBox(height: 4),
              if (shown.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: hint(
                    chosen == null
                        ? 'Belum ada catatan layanan terverifikasi.'
                        : 'Tidak ada catatan layanan terverifikasi pada tanggal ini.',
                    15,
                  ),
                )
              else
                for (final e in shown) _service(context, s, e),
              const SizedBox(height: 8),
              primary(
                child ? 'Lihat kesehatan ${p['name']}' : 'Lihat riwayat',
                health,
              ),
            ],
          ),
        ),
        if (child) ...[
          const SizedBox(height: 8),
          Text(
            then == null || Art.month(then) == null
                ? 'Tanpa ilustrasi'
                : 'Ilustrasi, bukan foto',
            textAlign: TextAlign.center,
            style: K.type(13, color: K.muted),
          ),
        ],
      ],
    );
  }
}

Widget _service(BuildContext context, Session s, Json e, [bool pink = false]) =>
    line(
      e['area'] == 'vaccines'
          ? Icons.vaccines_outlined
          : Icons.assignment_outlined,
      e['rows'][0]['title'],
      '${displayDate(_dayOf(e))} · Diverifikasi',
      () => turn(context, _History(s, s.subject)),
      null,
      pink,
    );

/// The same profile on Home, under its tab: the last record and one way on.
class PhaseCard extends StatelessWidget {
  const PhaseCard(this.s, this.health, {super.key, this.on});
  final Session s;
  final VoidCallback health;
  final DateTime? on;
  @override
  Widget build(BuildContext context) {
    final p = s.episode(s.subject)!;
    final child = p['kind'] == 'child';
    final born = child ? null : _linked(s)?['born'] as String?;
    final found = _servicesOn(s, on), last = found.firstOrNull;
    final (title, note) = on != null
        ? (
            'Catatan ${displayDate(on!.toIso8601String().substring(0, 10))}',
            last == null
                ? 'Tidak ada catatan layanan terverifikasi pada tanggal ini.'
                : null,
          )
        : child && last != null
        ? (
            'Catatan terakhir, ${displayDate(_dayOf(last))}',
            '${_whatIn(last)} · Diverifikasi',
          )
        : (
            child
                ? 'Catatan terbaru'
                : 'Kehamilan pertama${born == null ? '' : ', lahir ${displayDate(born)}'}',
            last == null
                ? 'Belum ada catatan layanan terverifikasi.'
                : '${_whatIn(last)}, ${displayDate(_dayOf(last))} · Diverifikasi',
          );
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Big(title, 19),
          ),
          const SizedBox(height: 2),
          if (note != null)
            hint(note, 14.5)
          else
            for (final (i, e) in found.take(3).indexed)
              _service(context, s, e, i.isOdd),
          const SizedBox(height: 8),
          primary(
            child ? 'Lihat kesehatan ${p['name']}' : 'Lihat riwayat',
            health,
          ),
        ],
      ),
    );
  }
}

/// Below that card: the child's own pages, the stages so far, the other half.
class PhaseMore extends StatelessWidget {
  const PhaseMore(this.s, {super.key});
  final Session s;
  @override
  Widget build(BuildContext context) {
    final p = s.episode(s.subject)!, linked = _linked(s);
    final months = s.monthsAt(s.subject, s.asOf);
    final child = p['kind'] == 'child';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (child)
          pairs([
            homeTile(
              Icons.edit_outlined,
              'Jurnal ${p['name']}',
              'Semua catatan',
              () => turn(context, _History(s, s.subject)),
            ),
            homeTile(
              Icons.menu_book_outlined,
              'Buku KIA',
              'Bagian anak',
              () => openBook(context, s),
              pink: true,
            ),
          ]),
        if (child && p['born'] != null && months != null) ...[
          const SizedBox(height: 12),
          Panel(
            padding: EdgeInsets.fromLTRB(
              K.pad(context) - 6,
              16,
              K.pad(context) - 6,
              16,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: heading('Tumbuh bersama', 21),
                ),
                const SizedBox(height: 10),
                _Milestones(s, _services(s), months),
              ],
            ),
          ),
        ],
        if (linked != null) ...[
          if (child) const SizedBox(height: 12),
          Panel(
            padding: EdgeInsets.fromLTRB(
              K.pad(context),
              6,
              K.pad(context) - 4,
              6,
            ),
            child: line(
              Carried(linked['id'], portrait(s, linked['id'], 48), deep: false),
              child ? 'Kehamilan pertama' : 'Profil ${linked['name']}',
              child
                  ? 'Riwayat'
                  : s.monthsAt(linked['id'], s.asOf) == null
                  ? 'Usia belum tersedia'
                  : ageOf(s, linked['id']),
              () => s.selectSubject(linked['id']),
            ),
          ),
        ],
      ],
    );
  }
}

class _Milestones extends StatelessWidget {
  const _Milestones(this.s, this.services, this.months);
  final Session s;
  final List<Json> services;
  final int months;

  /// The records of one stage, on their own sheet.
  void _show(BuildContext context, String label, String day) {
    final p = s.episode(s.subject)!;
    final matches = services.where((e) => e['actual'].startsWith(day));
    panel(
      context,
      displayDate(day),
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (label == 'Lahir' && p['parent'] != null)
            link('Lihat kehamilan pertama  ›', () {
              Navigator.pop(context);
              s.selectSubject(p['parent']);
            }),
          if (label == 'Lahir') heading('Kelahiran ${p['name']}', 20),
          if (label == 'Kini') heading(phase(s)),
          for (final e in matches)
            for (final row in e['rows'])
              line(
                Icons.verified_outlined,
                row['title'],
                '${e['site']} · Terverifikasi',
              ),
          if (matches.isEmpty)
            hint('Belum ada layanan terverifikasi pada tanggal ini.'),
          link('Buka jurnal  ›', () {
            Navigator.pop(context);
            turn(context, _History(s, s.subject));
          }),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final born = s.episode(s.subject)!['born'] as String;
    final first = services
        .where((e) => _dayOf(e).compareTo(s.data['asOf']) < 0)
        .where((e) => _dayOf(e) != born)
        .firstOrNull;
    final date = first == null ? null : _dayOf(first);
    final age = s.monthsAt(s.subject, Session.utcDay(date));
    final points = <(String, String, int)>[
      ('Lahir', born, 0),
      if (date != null && age != null && age <= months)
        (age == 0 ? 'Bulan 1' : '$age bulan', date, age),
      if (months != 0 || born != s.data['asOf'])
        ('Kini', s.data['asOf'], months),
    ];
    final r = K.narrow(context) ? 29.0 : 36.0;
    return LayoutBuilder(
      builder: (context, box) {
        final step = box.maxWidth / points.length;
        return Stack(
          children: [
            for (var i = 1; i < points.length; i++)
              Positioned(
                left: step * (i - .5) + r + 5,
                width: math.max(0, step - 2 * r - 10),
                top: r + 3.6,
                height: 4,
                child: const CustomPaint(painter: Dots()),
              ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (label, day, age) in points)
                  Expanded(
                    child: Target(
                      '$label · ${displayDate(day)}',
                      () => _show(context, label, day),
                      Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(5.6),
                            foregroundDecoration: label == 'Kini'
                                ? BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: K.active,
                                      width: 2.2,
                                    ),
                                  )
                                : null,
                            child: Face(lookOf(age), r),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            label,
                            textAlign: TextAlign.center,
                            style: K.type(
                              16,
                              weight: FontWeight.w600,
                              color: label == 'Kini' ? K.active : K.ink,
                            ),
                          ),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: hint(displayDate(day), 13),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _History extends StatefulWidget {
  const _History(
    this.s,
    this.subject, {
    this.privacy = false,
    this.draft = false,
  });
  final Session s;
  final String subject;
  final bool privacy;

  /// Opens as a Care Passport with the facility visits already ticked.
  final bool draft;
  @override
  State<_History> createState() => _HistoryState();
}

class _HistoryState extends State<_History> {
  Session get s => widget.s;
  late String subject = opening;

  /// Her journal holds the pregnancy and what is only about her.
  bool get both =>
      widget.subject == 'M-01' &&
      s.pregnant &&
      !widget.privacy &&
      !widget.draft;
  String get opening => both && !s.records.any((r) => r.subject == 'M-01')
      ? 'P-02'
      : widget.subject;
  late int rev;
  late Future<Json> load;
  final ids = <String>{};
  int filter = 0;
  bool early = false;
  bool select = false, preview = false, exporting = false;
  String? message;
  bool good = false;
  @override
  void initState() {
    super.initState();
    reload();
  }

  void reload() {
    rev = s.data['rev'];
    ids.clear();
    message = null;
    preview = false;
    select = false;
    load = s.snapshot(
      widget.privacy ? 'privacy' : 'journal',
      widget.privacy ? {} : {'subject': subject},
      rev,
    );
    if (widget.draft) {
      select = true;
      load = load.then((r) {
        for (final e in (r['events'] as List).cast<Json>()) {
          if (e['self'] != true &&
              e['prior'] != true &&
              e['archived'] != true &&
              ids.length < 30) {
            ids.add(e['id']);
          }
        }
        // The button at the foot counts them too.
        if (mounted) setState(() {});
        return r;
      });
    }
  }

  Future<void> export() async {
    setState(() {
      exporting = true;
      message = null;
      good = false;
    });
    try {
      final data = await s.snapshot('passport', {
        'subject': subject,
        'ids': ids.toList(),
      }, rev);
      if (!mounted || !preview) return;
      good = await savePassport(data['pdf']);
      message = good
          ? 'Ekspor diproses perangkat. Tidak dibagikan otomatis.'
          : 'Ekspor dibatalkan.';
    } catch (_) {
      message = 'Ekspor gagal. Periksa koneksi, lalu coba lagi.';
    } finally {
      if (mounted) setState(() => exporting = false);
    }
  }

  Future<void> change(String action, Json data) async {
    final ok = await s.change(action, data, rev);
    if (mounted && s.current != null) {
      setState(() {
        reload();
        good = ok;
        message = ok ? 'Perubahan tersimpan.' : s.error;
      });
    }
  }

  Future<void> correct(Record r) async {
    final payload = Json.from(r.payload);
    if (r.component == 'self-pressure') {
      final key = GlobalKey<FormState>();
      final ok = await panel<bool>(
        context,
        'Koreksi tekanan darah',
        Form(
          key: key,
          child: Column(
            children: [
              hint('Catatan sebelumnya tetap tersimpan. Satuan mmHg.'),
              for (final k in ['systolic', 'diastolic'])
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: TextFormField(
                    initialValue: payload[k].toString(),
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: k == 'systolic' ? 'Sistolik' : 'Diastolik',
                    ),
                    validator: (v) => (int.tryParse(v ?? '') ?? 0) > 0
                        ? null
                        : 'Periksa nilai',
                    onSaved: (v) => payload[k] = int.parse(v!),
                  ),
                ),
              gap,
              primary('Simpan koreksi', () {
                if (key.currentState!.validate()) {
                  key.currentState!.save();
                  Navigator.pop(context, true);
                }
              }),
            ],
          ),
        ),
      );
      if (ok != true) return;
    } else if (payload.containsKey('answer') && payload.containsKey('item')) {
      final a = await panel<String>(
        context,
        'Koreksi jawaban',
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            hint(r.label ?? r.component),
            for (final choice in {
              'yes': 'Ya',
              'no': 'Tidak',
              'unknown': 'Belum tahu',
            }.entries)
              line(
                choice.key == payload['answer']
                    ? Icons.check_circle_outline
                    : Icons.circle_outlined,
                choice.value,
                '',
                choice.key == payload['answer']
                    ? null
                    : () => Navigator.pop(context, choice.key),
              ),
          ],
        ),
      );
      if (a == null || !mounted) return;
      final ok = await panel<bool>(
        context,
        'Simpan koreksi?',
        Column(
          children: [
            hint(
              '${r.label} · ${const {'yes': 'Ya', 'no': 'Tidak', 'unknown': 'Belum tahu'}[a]}',
            ),
            gap,
            primary('Simpan koreksi', () => Navigator.pop(context, true)),
          ],
        ),
      );
      if (ok != true) return;
      payload['answer'] = a;
    } else {
      try {
        final group = (await s.catalog()).firstWhere(
          (g) => g['id'] == r.component,
        );
        if (!mounted) return;
        await panel(
          context,
          'Koreksi laporan',
          _FamilyForm(s, group, original: r, rev: rev),
        );
        if (mounted && s.current != null) setState(reload);
      } catch (_) {
        if (mounted) {
          setState(() {
            good = false;
            message = 'Formulir belum tersedia.';
          });
        }
      }
      return;
    }
    if (mounted) await change('correct', {'id': r.id, 'payload': payload});
  }

  String author(String id) =>
      {
        'mira': 'Bidan Mira',
        'ratih': 'dr. Ratih',
        'sari': s.own ? 'Ibu' : 'Sari',
        'dimas': 'Dimas',
      }[id] ??
      'Petugas';
  String status(Json e) => e['proof'] != null
      ? 'Diverifikasi · ${author(e['proof'])}'
      : 'Belum diverifikasi';
  String source(Json e) => e['self']
      ? (e['version'] as int? ?? 1) > 1
            ? 'Laporan mandiri, sudah dikoreksi'
            : 'Laporan mandiri'
      : '${e['site'] ?? 'Fasilitas'} · ${author(e['by'])}';
  String phaseAt(Json e) {
    if (!s.isChild(subject)) return s.name(subject);
    if (e['basis'] != 'Layanan') {
      return e['basis'] == 'Telaah' ? 'Telaah petugas' : 'Tanggal pencatatan';
    }
    final m = s.monthsAt(subject, Session.utcDay(e['date']));
    if (m == null) return 'Anak';
    if (e['date'] == s.episode(subject)?['born']) return 'Kelahiran';
    if (m == 0) return 'Bulan pertama';
    return m <= 24
        ? 'Usia $m bulan'
        : 'Usia ${m ~/ 12} tahun${m % 12 == 0 ? '' : ' ${m % 12} bulan'}';
  }

  /// The recorded values. Two short ones stand side by side.
  Widget values(Json e) {
    final rows = [
      for (final l in (e['lines'] as List).cast<Json>())
        if (!l['label'].toString().startsWith('K24-')) l,
    ];
    final titles = [
      for (final l in (e['lines'] as List).cast<Json>())
        if (l['label'].toString().startsWith('K24-') &&
            l['value'] != e['title'])
          l['value'] as String,
    ];
    final pair =
        titles.isEmpty &&
        rows.length == 2 &&
        rows.every((l) => '${l['value']}'.length < 14);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (pair)
          Padding(
            padding: const EdgeInsets.only(top: 14, bottom: 12),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, l) in rows.indexed) ...[
                    if (i > 0) const SizedBox(width: 10),
                    Expanded(
                      flex: 4 + '${l['value']}'.length,
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
                        decoration: BoxDecoration(
                          color: i == 0
                              ? const Color(0xfffff1e6)
                              : const Color(0xfffde9e6),
                          borderRadius: BorderRadius.circular(22),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            hint(l['label']),
                            const SizedBox(height: 6),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Big(
                                '${l['value']}',
                                '${l['value']}'.length < 4 ? 44 : 27,
                                color: K.active,
                                spacing: -.4,
                                height: 1.1,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          )
        else ...[
          const SizedBox(height: 8),
          for (final t in titles)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: heading(t, 17),
            ),
          for (final l in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 3, child: hint(l['label'])),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: Text(
                      '${l['value']}',
                      textAlign: TextAlign.end,
                      style: K.type(16, weight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 8),
        ],
        Text(source(e), style: K.type(15, weight: FontWeight.w600)),
        hint('Dicatat ${stamp(e['at'], s.data['asOf'])}'),
        const SizedBox(height: 3),
        proof(e['proof'] == null ? Proof.waiting : Proof.verified, status(e)),
        if (e['supersedes'] != null) hint('Koreksi laporan sebelumnya'),
      ],
    );
  }

  String kind(Json e) =>
      e['basis'] == 'Telaah' ? 'Telaah satu jawaban' : e['basis'] as String;
  Widget details(Json e) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        '${kind(e)} · ${displayDate(e['date'])}',
        style: K.type(14, color: K.active),
      ),
      values(e),
    ],
  );
  Widget document(List<Json> events) => Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Image.asset('${K.folder}wordmark.webp', width: 95),
            const Spacer(),
            symbol(Icons.lock_outline_rounded, 18, K.muted),
            const SizedBox(width: 5),
            hint('Pribadi'),
          ],
        ),
        const SizedBox(height: 14),
        for (final e in events) ...[
          rule,
          const SizedBox(height: 18),
          Big(parts(e['title']).title, 25, under: 15),
          if (parts(e['title']).rest.isNotEmpty)
            Text(parts(e['title']).rest, style: K.type(15, height: 1.38)),
          const SizedBox(height: 3),
          details(e),
          if (e != events.last) const SizedBox(height: 20),
        ],
      ],
    ),
  );

  /// One card per date. The date itself is its tab.
  Widget rail(List<Json> events) {
    final days = <List<Json>>[];
    for (final e in events) {
      final last = days.lastOrNull?.last;
      if (last == null ||
          last['date'] != e['date'] ||
          phaseAt(last) != phaseAt(e)) {
        days.add([]);
      }
      days.last.add(e);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final day in days)
          Builder(
            builder: (context) {
              final date = displayDate(day.first['date']).split(' ');
              final month = date.skip(1).join(' ');
              final scale = MediaQuery.textScalerOf(context);
              double wide(String t, TextStyle style, TextScaler by) {
                final p = TextPainter(
                  text: TextSpan(text: t, style: style),
                  textDirection: TextDirection.ltr,
                  textScaler: by,
                )..layout();
                final w = p.width;
                p.dispose();
                return w;
              }

              final number = K.big(
                Big.fit(context, 46),
                color: K.active,
                spacing: -1,
                height: 1,
              );
              final width =
                  19 +
                  wide(date.first, number, TextScaler.noScaling) +
                  12 +
                  math.max(
                    wide(month, K.type(17, weight: FontWeight.w600), scale),
                    wide(phaseAt(day.first), K.type(14), scale),
                  ) +
                  22;
              final half =
                  math.min(
                    width,
                    K.column(context) - K.edge(context) * 2 - 54,
                  ) /
                  2;
              return Padding(
                padding: const EdgeInsets.only(top: 12),
                child: TabPanel(
                  left: true,
                  half: half,
                  tab: Padding(
                    padding: const EdgeInsets.only(left: 19, top: 8),
                    child: Row(
                      children: [
                        Text(
                          date.first,
                          textScaler: TextScaler.noScaling,
                          style: number,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  month,
                                  style: K.type(17, weight: FontWeight.w600),
                                ),
                                hint(phaseAt(day.first)),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      K.pad(context),
                      4,
                      K.pad(context) - 4,
                      12,
                    ),
                    child: entries(
                      [for (final e in day) _event(e)],
                      ticked: select
                          ? {
                              for (final (i, e) in day.indexed)
                                if (ids.contains(e['id'])) i,
                            }
                          : null,
                    ),
                  ),
                ),
              );
            },
          ),
      ],
    );
  }

  Entry _event(Json e) {
    final (:title, :rest, single: _) = parts(e['title']);
    final checked = e['proof'] != null, one = e['basis'] == 'Telaah';
    final lines = e['lines'] as List;
    return (
      icon: e['self']
          ? Icons.edit_outlined
          : one
          ? Icons.fact_check_outlined
          : Icons.assignment_outlined,
      title: title,
      note: [
        if (e['prior'] == true)
          'Catatan lama'
        else if (e['archived'] == true)
          'Diarsipkan',
        if (rest.isNotEmpty) rest,
        if (lines.length == 1 && lines[0]['label'] != null)
          '${lines[0]['value']}',
        if (!one) source(e),
      ].join('\n'),
      state: checked ? Proof.verified : Proof.waiting,
      status: one
          ? 'Telaah satu jawaban · ${checked ? source(e) : 'Belum diverifikasi'}'
          : status(e),
      open: select
          ? () => setState(() {
              if (!ids.remove(e['id']) && ids.length < 30) ids.add(e['id']);
            })
          : () => detail(e),
    );
  }

  Future<void> detail(Json e) async {
    final r = s.records.where((r) => r.id == e['id']).firstOrNull;
    final archived = e['archived'] == true,
        restricted = e['restricted'] == true;
    final scope = e['scope'];
    final allowed =
        s.data['consent'] == true &&
        (scope == 'consent' || s.data['permissions']?[scope] == true);
    final action = await panel<String>(
      context,
      e['title'],
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          details(e),
          gap,
          if (e['self'] && e['prior'] != true) ...[
            hint(
              archived
                  ? 'Diarsipkan · tidak masuk ekspor atau akses baru'
                  : restricted || !allowed
                  ? 'Pribadi · akses fasilitas ditutup'
                  : 'Akses fasilitas mengikuti izin kategori',
            ),
            if (e['linked'] == true)
              hint(
                'Terikat bukti telaah. Perubahan akses tidak menghapus bukti.',
              ),
            if (!archived && scope != null)
              line(
                Icons.lock_outline,
                restricted ? 'Ikuti izin kategori' : 'Batasi untuk saya',
                restricted
                    ? 'Akses mengikuti pilihan di Profil'
                    : 'Hentikan akses baru ke laporan ini',
                () => Navigator.pop(context, 'visibility'),
              ),
            if (!archived && e['linked'] != true && r != null)
              line(
                Icons.edit_outlined,
                'Koreksi laporan',
                'Catatan sebelumnya tetap tersimpan',
                () => Navigator.pop(context, 'correct'),
              ),
            line(
              Icons.inventory_2_outlined,
              archived ? 'Pulihkan' : 'Arsipkan',
              archived
                  ? 'Mengikuti izin yang berlaku'
                  : 'Riwayat tetap tersedia',
              () => Navigator.pop(context, 'archive'),
            ),
          ] else
            hint(
              e['prior'] == true
                  ? 'Catatan lama, hanya bisa dibaca'
                  : 'Catatan fasilitas · koreksi melalui petugas.',
            ),
        ],
      ),
    );
    if (!mounted || action == null) return;
    if (action == 'correct') return correct(r!);
    final enabled = action == 'archive' ? !archived : !restricted;
    if (!enabled) {
      final ok = await panel<bool>(
        context,
        'Pulihkan akses?',
        Column(
          children: [
            hint(
              'Izin kategori yang aktif dapat membuka kembali catatan ini untuk fasilitas.',
            ),
            gap,
            primary('Terapkan', () => Navigator.pop(context, true)),
          ],
        ),
      );
      if (!mounted || ok != true) return;
    }
    await change(action, {'id': e['id'], 'enabled': enabled});
  }

  Widget privacy(Json result) {
    final changes = (s.data['events'] as List).cast<Json>().reversed.where(
      (e) => [
        'permission',
        'consent',
        'archive',
        'visibility',
        'correct',
      ].contains(e['kind']),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        heading('Jejak akses', 29),
        const SizedBox(height: 4),
        hint(
          '50 akses terakhir ke datamu. Membuka data belum tentu berarti membacanya.',
        ),
        gap,
        SelectionBar(
          ['Akses', 'Perubahan'],
          filter,
          (i) => setState(() => filter = i),
        ),
        const SizedBox(height: 14),
        Panel(
          padding: EdgeInsets.symmetric(
            horizontal: K.pad(context),
            vertical: 8,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (filter == 0)
                for (final (i, e) in (result['access'] as List).indexed)
                  line(
                    Icons.lock_outline_rounded,
                    '${author(e['actor'])} · ${const {'login': 'Masuk', 'state': 'Memuat data', 'privacy': 'Privasi', 'change': 'Pembaruan', 'journal': 'Jurnal', 'passport': 'Ekspor PDF'}[e['route']] ?? 'Akses'}',
                    stamp(e['at'], s.data['asOf']),
                    () => panel(
                      context,
                      'Cakupan akses',
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          hint(
                            e['subject'] == null
                                ? 'Sesuai peran'
                                : s.name(e['subject']),
                          ),
                          if (['state', 'login', 'change'].contains(e['route']))
                            hint(
                              "${e['records']} catatan · ${e['entries']} layanan",
                            ),
                          for (final k in e['areas'])
                            hint(s.data['registerAreas']?[k]?[1] ?? k),
                        ],
                      ),
                    ),
                    null,
                    i.isOdd,
                  )
              else if (changes.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: hint('Belum ada perubahan.'),
                )
              else
                for (final (i, e) in changes.indexed)
                  line(
                    Icons.tune_rounded,
                    s.data['registerAreas']?[e['area']]?[1] ??
                        const {
                          'family': 'Keluarga',
                          'consent': 'Fasilitas',
                          'ancScope': 'Pemeriksaan',
                          'correct': 'Koreksi laporan',
                          'archive': 'Arsip',
                          'visibility': 'Pembatasan',
                        }[e['category'] ?? e['kind']] ??
                        'Izin',
                    '${author(e['by'])} · ${stamp(e['at'], s.data['asOf'])}',
                    null,
                    e['enabled'] == null
                        ? null
                        : e['enabled']
                        ? 'Aktif'
                        : 'Dicabut',
                    i.isOdd,
                  ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => frame(
    ListenableBuilder(
      listenable: s,
      builder: (c, _) {
        if (s.current == null) return const SizedBox.shrink();
        final stale = s.data['rev'] != rev;
        final held = !stale && !widget.privacy && (select || preview);
        final who = s.name(subject);
        final page = garden(c, preview ? Scene.review : Scene.care, [
          bar(
            widget.privacy
                ? 'Privasi'
                : select
                ? 'Care Passport'
                : 'Jurnal',
            () {
              if (preview || select && !widget.draft) {
                setState(() {
                  if (preview) {
                    preview = false;
                  } else {
                    select = false;
                    ids.clear();
                  }
                  message = null;
                });
              } else {
                Navigator.pop(c);
              }
            },
          ),
          if (stale)
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  notice('Ada perubahan. Periksa ulang pilihan.'),
                  primary('Muat ulang', () => setState(reload)),
                ],
              ),
            )
          else ...[
            // Known before the records are, so the picture can travel here.
            if (both && !select && !preview)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: SelectionBar(
                  const ['Kehamilan ini', 'Data ibu'],
                  subject == 'M-01' ? 1 : 0,
                  (i) => setState(() {
                    subject = i == 1 ? 'M-01' : 'P-02';
                    early = false;
                    filter = 0;
                    reload();
                  }),
                ),
              ),
            if (!widget.privacy)
              lead(
                Carried(subject, portrait(s, subject, K.narrow(c) ? 60 : 72)),
                preview
                    ? '$who · ${ids.length} catatan'
                    : s.isChild(subject)
                    ? '$who · ${phase(s)}'
                    : who,
                preview
                    ? 'Ringkasan medis'
                    : select
                    ? 'Pilih catatan'
                    : 'Jejak kesehatan',
              ),
            FutureBuilder<Json>(
              future: load,
              builder: (c, snap) {
                if (snap.hasError) {
                  return Panel(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        hint('Data belum tersedia.'),
                        const SizedBox(height: 8),
                        primary('Coba lagi', () => setState(reload)),
                      ],
                    ),
                  );
                }
                if (!snap.hasData) {
                  return const Padding(
                    padding: EdgeInsets.only(top: 60),
                    child: Center(
                      child: CircularProgressIndicator(color: K.active),
                    ),
                  );
                }
                if (widget.privacy) return privacy(snap.data!);
                final events = (snap.data!['events'] as List).cast<Json>();
                final filtered = events.where((e) {
                  if (preview) return ids.contains(e['id']);
                  if (e['prior'] == true || e['archived'] == true) {
                    return filter == 3 && !select;
                  }
                  if (early) {
                    final months = s.monthsAt(
                      subject,
                      Session.utcDay(e['date']),
                    );
                    if (months == null ||
                        months > 24 ||
                        e['basis'] != 'Layanan') {
                      return false;
                    }
                  }
                  return filter == 0 ||
                      (filter == 1 && e['self']) ||
                      (filter == 2 && e['proof'] != null);
                }).toList();
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (message != null) notice(message!, good: good),
                    if (preview) ...[
                      const SizedBox(height: 8),
                      document(filtered),
                    ] else ...[
                      if (!select)
                        Padding(
                          padding: const EdgeInsets.only(top: 8, bottom: 8),
                          child: Panel(
                            radius: 28,
                            padding: const EdgeInsets.fromLTRB(20, 9, 16, 9),
                            child: line(
                              const Picture(Art.buku, 26, tone: Tone.rose),
                              'Care Passport',
                              'Pilih catatan untuk PDF',
                              () => setState(() {
                                select = true;
                                filter = 0;
                                message = null;
                              }),
                            ),
                          ),
                        )
                      else if (events.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6, left: 4),
                          child: hint(
                            'Maksimal 30 catatan. Pilihan tetap ada saat menyaring.',
                          ),
                        ),
                      if (events.isNotEmpty)
                        tabs(
                          c,
                          [
                            'Semua',
                            'Mandiri',
                            'Terverifikasi',
                            if (!select) 'Arsip',
                          ],
                          filter,
                          (i) => setState(() => filter = i),
                          short: [
                            'Semua',
                            'Mandiri',
                            'Dicek',
                            if (!select) 'Arsip',
                          ],
                        ),
                      if (s.isChild(subject) &&
                          filter != 3 &&
                          s.episode(subject)?['born'] != null)
                        InkWell(
                          onTap: () => setState(() => early = !early),
                          borderRadius: BorderRadius.circular(16),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 48),
                            child: Row(
                              children: [
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    early
                                        ? 'Semua usia'
                                        : 'Layanan usia 0–24 bulan',
                                    style: K.type(14.5, color: K.active),
                                  ),
                                ),
                                symbol(
                                  Icons.chevron_right_rounded,
                                  18,
                                  K.active,
                                ),
                              ],
                            ),
                          ),
                        ),
                      if (filtered.isEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Panel(
                            child: s.records.any((r) => r.subject == subject)
                                ? hint('Belum ada catatan di sini.')
                                : line(
                                    Icons.menu_book_outlined,
                                    'Belum ada catatan',
                                    'Isi dari Buku KIA, lalu pilih di sini',
                                    () => openBook(context, s),
                                  ),
                          ),
                        ),
                      rail(filtered),
                    ],
                  ],
                );
              },
            ),
          ],
        ]);
        if (!held) return page;
        return Column(
          children: [
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: MediaQuery.removePadding(
                      context: c,
                      removeBottom: true,
                      child: page,
                    ),
                  ),
                  fade,
                ],
              ),
            ),
            foot(c, [
              if (preview) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 6, 4, 2),
                  child: Row(
                    children: [
                      symbol(Icons.shield_outlined, 21, K.active),
                      const SizedBox(width: 9),
                      Expanded(
                        child: hint(
                          'PDF tetap tersimpan setelah izin dicabut. Jaga privasinya.',
                        ),
                      ),
                    ],
                  ),
                ),
                primary(
                  'Simpan PDF',
                  exporting ? null : export,
                  waiting: exporting ? 'Menyiapkan PDF…' : null,
                ),
              ] else
                primary(
                  ids.isEmpty
                      ? 'Pilih catatan dulu'
                      : 'Tinjau pilihan · ${ids.length}',
                  ids.isEmpty ? null : () => setState(() => preview = true),
                ),
              if (!K.narrow(c)) const SizedBox(height: 8),
            ]),
          ],
        );
      },
    ),
  );
}
