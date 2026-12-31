part of 'destinations.dart';

const labels = {
  'seizures': 'Kejang',
  'movement': 'Gerakan bayi',
  'visit': 'Kunjungan',
  'class': 'Kelas ibu',
  'fever': 'Demam',
  'headache': 'Sakit kepala',
  'sleepOrAnxiety': 'Tidur / kecemasan',
  'tb': 'TB',
  'abdominalPain': 'Nyeri perut',
  'fluid': 'Cairan',
  'urinaryOrDischarge': 'BAK / keputihan',
  'diarrhea': 'Diare',
  'vitaminA': 'Vitamin A',
  'iron': 'Tablet tambah darah',
  'nutrition': 'Gizi',
  'mentalHealth': 'Kesehatan jiwa',
  'vision': 'Penglihatan',
  'epigastricPain': 'Nyeri ulu hati',
  'palpitations': 'Jantung berdebar',
  'breath': 'Pernapasan',
  'breast': 'Payudara',
  'urinary': 'BAK',
  'genital': 'Kemaluan',
  'lochia': 'Lokia',
  'bleeding': 'Perdarahan',
  'discharge': 'Keputihan',
  'stool': 'BAB',
  'urine': 'BAK',
  'cord': 'Tali pusat',
  'eyes': 'Mata',
  'skin': 'Kulit',
  'immunization': 'Imunisasi',
  'cough': 'Batuk',
  'temperatureOrBleeding': 'Suhu / perdarahan',
  'urineVolume': 'Jumlah urine',
  'skinColor': 'Warna kulit',
  'activity': 'Aktivitas',
  'suckingVomitingOrUrine': 'Menyusu / muntah / BAK',
  'intakeOrWeight': 'Asupan / berat badan',
  'yes': 'Ya',
  'no': 'Tidak',
  'unknown': 'Belum tahu',
  'gestationWeek': 'Minggu kehamilan',
  'birthDayIndex': 'Hari setelah lahir',
  'ageMonth': 'Usia bulan',
  'ageWeek': 'Usia minggu',
};
String description(Json p, String? label) => p.containsKey('unit')
    ? "${p['systolic']}/${p['diastolic']} mmHg"
    : p.containsKey('actual')
    ? "Kontrol · ${p['actual'].substring(11, 16).replaceAll(':', '.')} WIB"
    : "${label ?? labels[p['item']] ?? p['item']} · ${labels[p['answer']]}";

/// The page as a reader finds it. Codes for unnumbered pages stay in the data.
String pageName(Object? page) => switch (page) {
  'FRONT' => 'Halaman depan',
  'KDT' => 'Halaman penerbit',
  'BACK' => 'Halaman belakang',
  _ => 'hlm. $page',
};

/// Several pages in one phrase: "hlm. 5, 7, halaman depan".
String pageList(Iterable<String> pages) {
  final numbers = pages.where((p) => int.tryParse(p) != null);
  return [
    if (numbers.isNotEmpty) 'hlm. ${numbers.join(', ')}',
    for (final p in pages)
      if (int.tryParse(p) == null) pageName(p).toLowerCase(),
  ].join(', ');
}

String sentence(String s) => s[0].toUpperCase() + s.substring(1);

/// The same inside a sentence, after "Buku KIA".
String inBook(Object? page) => 'Buku KIA, ${pageName(page).toLowerCase()}';

/// The ministry's own file of the 2024 edition, which every page number here refers to.
const officialBook =
    'https://kesprimkom.kemkes.go.id/assets/uploads/contents/others/Buku_KIA_2024.pdf';

/// The ministry's portal. Its file may be another edition.
const officialPortal =
    'https://ayosehat.kemkes.go.id/buku-kia-kesehatan-ibu-dan-anak';
const officialSheets = 80;

/// Two printed pages share one sheet of the official file.
int officialSheet(Object? page) => switch (page) {
  'FRONT' => 1,
  'KDT' => 2,
  'BACK' => officialSheets,
  _ => int.parse('$page') ~/ 2 + 2,
};

/// Opens the browser. Without one, the address stays readable and can be copied.
Future<void> visit(BuildContext c, String address) async {
  try {
    if (await openLink(address)) return;
  } catch (_) {
    // No browser answered.
  }
  if (!c.mounted) return;
  await panel(
    c,
    'Buka di browser',
    Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        hint('Browser tidak terbuka. Salin alamat ini.'),
        gap,
        SelectableText(address, style: K.type(16)),
        gap,
        primary('Salin alamat', () async {
          await Clipboard.setData(ClipboardData(text: address));
          if (c.mounted) Navigator.pop(c);
        }),
      ],
    ),
  );
}

void openBook(BuildContext c, Session s) => turn(c, Book(s));

class Book extends StatefulWidget {
  const Book(this.s, {super.key});
  final Session s;
  @override
  State<Book> createState() => _BookState();
}

class _BookState extends State<Book> {
  late int stage = widget.s.onChild
      ? 3
      : widget.s.subject == 'P-01'
      ? 2
      : 0;
  late Future<List<Json>> catalog = widget.s.catalog();
  final search = TextEditingController();
  bool index = false;
  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  void open(Json g) => turn(context, Sheet(widget.s, g, catalog: catalog));

  /// Asks for a word or a page, in the shape of Kirana's question field.
  Widget get _field => Container(
    padding: const EdgeInsets.only(left: 18, right: 5),
    decoration: BoxDecoration(
      color: K.card,
      borderRadius: BorderRadius.circular(29),
      boxShadow: lift,
    ),
    constraints: const BoxConstraints(minHeight: 56),
    child: Row(
      children: [
        Expanded(
          child: TextField(
            controller: search,
            onChanged: (_) => setState(() {}),
            textInputAction: TextInputAction.search,
            style: K.type(16),
            decoration: InputDecoration(
              filled: false,
              isDense: true,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(vertical: 14),
              hintText: 'Cari topik atau halaman',
              hintStyle: K.type(16, color: K.muted),
            ),
          ),
        ),
        if (index || search.text.isNotEmpty)
          Target(
            'Tutup pencarian',
            () => setState(() {
              index = false;
              search.clear();
              FocusScope.of(context).unfocus();
            }),
            medal(Icons.close_rounded),
          )
        else
          ExcludeSemantics(child: medal(Icons.search_rounded)),
      ],
    ),
  );

  /// One topic of the index. Its longer explanation stands on its own page.
  Widget _topic(Json g, bool pink) {
    final writes = g['entry'] != null || g['form'] != null;
    return MetaData(
      metaData: const CardMark(23),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: () => open(g),
          borderRadius: BorderRadius.circular(23),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                Disc(
                  symbol(
                    writes ? Icons.edit_outlined : Icons.menu_book_outlined,
                    22,
                    K.active,
                  ),
                  radius: K.narrow(context) ? 20 : 22,
                  color: pink ? K.pink : K.peach,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        parts(g['title']).title,
                        style: K.type(
                          16.5,
                          weight: FontWeight.w600,
                          height: 1.22,
                        ),
                      ),
                      hint(
                        '${pageName(g['page'])}${writes ? ' · Bisa dicatat' : ''}',
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                symbol(Icons.chevron_right_rounded),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => frame(
    FutureBuilder<List<Json>>(
      future: catalog,
      builder: (c, snapshot) {
        final nav = bar('Buku KIA', () => Navigator.pop(context));
        const cover = Picture(Art.buku, 64, tone: Tone.rose);
        final pad = K.pad(context);
        if (snapshot.hasError || !snapshot.hasData) {
          return garden(c, Scene.reader, [
            nav,
            const SizedBox(height: 24),
            const Center(child: cover),
            const SizedBox(height: 18),
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: snapshot.hasError
                    ? [
                        heading('Buku belum tersedia', 21),
                        const SizedBox(height: 4),
                        hint('Periksa koneksi internet, lalu muat kembali.'),
                        const SizedBox(height: 10),
                        primary(
                          'Muat kembali',
                          () => setState(() {
                            catalog = widget.s.catalog();
                          }),
                        ),
                      ]
                    : [working('Membuka Buku KIA…')],
              ),
            ),
          ]);
        }
        final all = snapshot.data!;
        final titles = ['Kehamilan', 'Persalinan', 'Nifas', 'Anak'];
        if (index || search.text.trim().isNotEmpty) {
          final key = search.text.trim().toLowerCase();
          final matches = all
              .where(
                (g) => "${g['title']} ${g['stage']} ${g['id']} ${g['page']}"
                    .toLowerCase()
                    .contains(key),
              )
              .toList();
          // One card per part of the book, built only as far as it is seen.
          final sections = <List<Json>>[];
          for (final g in matches) {
            if (sections.isEmpty ||
                sections.last.first['stage'] != g['stage']) {
              sections.add([]);
            }
            sections.last.add(g);
          }
          final edge = EdgeInsets.symmetric(horizontal: K.edge(context));
          return CustomPaint(
            painter: Warm(Offset(K.column(context) / 2, 148), 84),
            child: SafeArea(
              bottom: false,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: Column(
                    children: [
                      Padding(padding: edge, child: nav),
                      Padding(
                        key: const ValueKey('cari'),
                        padding: edge,
                        child: _field,
                      ),
                      Expanded(
                        child: CustomScrollView(
                          slivers: [
                            const SliverToBoxAdapter(
                              child: SizedBox(height: 12),
                            ),
                            if (matches.isEmpty)
                              SliverPadding(
                                padding: edge,
                                sliver: SliverToBoxAdapter(
                                  child: Panel(
                                    child: hint('Tidak ada topik yang cocok.'),
                                  ),
                                ),
                              ),
                            for (final part in sections)
                              SliverPadding(
                                padding: edge.copyWith(bottom: 12),
                                sliver: DecoratedSliver(
                                  decoration: BoxDecoration(
                                    color: K.card,
                                    borderRadius: BorderRadius.circular(30),
                                    boxShadow: lift,
                                  ),
                                  sliver: SliverPadding(
                                    padding: EdgeInsets.fromLTRB(
                                      pad,
                                      18,
                                      pad - 4,
                                      12,
                                    ),
                                    sliver: SliverList.builder(
                                      itemCount: part.length + 1,
                                      itemBuilder: (c, n) => n == 0
                                          ? Padding(
                                              padding: const EdgeInsets.only(
                                                bottom: 4,
                                              ),
                                              child: Semantics(
                                                container: true,
                                                header: true,
                                                child: heading(
                                                  part.first['stage'],
                                                  21,
                                                ),
                                              ),
                                            )
                                          : _topic(part[n - 1], n.isEven),
                                    ),
                                  ),
                                ),
                              ),
                            const SliverToBoxAdapter(
                              child: SizedBox(height: 16),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }
        Json group(String id) => all.firstWhere((g) => g['id'] == 'K24-$id');
        final week = widget.s.age == null ? null : widget.s.age! ~/ 7;
        final weekly = week != null && week > 24
            ? ('012-01', 'Catatan minggu 25–42', Icons.checklist_rounded)
            : ('010-01', 'Catatan minggu 4–24', Icons.checklist_rounded);
        final (first, lead, topics) = [
          if (widget.s.own && (week == null || week < 13))
            (
              '009-01',
              'Perawatan harian ibu hamil',
              [
                weekly,
                (
                  '009-02',
                  'Yang perlu dihindari selama hamil',
                  Icons.do_not_disturb_alt_rounded,
                ),
                ('014-01', 'Kesehatan jiwa saat hamil', Icons.spa_outlined),
              ],
            )
          else if (widget.s.own && week! >= 28)
            (
              '019-01',
              'Perubahan pada trimester III',
              [
                weekly,
                ('018-01', 'Persiapan persalinan', Icons.event_note_outlined),
                (
                  '020-01',
                  'Tanda bahaya trimester III',
                  Icons.warning_amber_rounded,
                ),
              ],
            )
          else
            (
              '016-01',
              'Perubahan pada trimester II',
              [
                if (widget.s.own)
                  weekly
                else
                  ('010-01', 'Catatan minggu ke-24', Icons.checklist_rounded),
                ('016-02', 'Porsi makan dan minum', Icons.restaurant_outlined),
                (
                  '017-01',
                  'Tanda bahaya trimester II',
                  Icons.warning_amber_rounded,
                ),
              ],
            ),
          (
            '021-01',
            'Persiapan persalinan',
            [
              ('022-01', 'Tanda awal persalinan', Icons.schedule_rounded),
              ('023-01', 'Tanda bahaya', Icons.warning_amber_rounded),
              ('025-01', 'Inisiasi menyusu dini', Icons.child_care_outlined),
            ],
          ),
          (
            '026-01',
            'Perawatan setelah melahirkan',
            [
              ('026-02', 'Kunjungan ibu', Icons.event_note_outlined),
              ('027-01', 'Tanda bahaya nifas', Icons.warning_amber_rounded),
              ('028-01', 'Catatan harian', Icons.edit_outlined),
            ],
          ),
          (
            '048-01',
            'Bertumbuh bersama',
            [
              (
                '053-04',
                'Perkembangan 29 hari–3 bulan',
                Icons.child_care_outlined,
              ),
              ('071-01', 'Usia 2–6 tahun', Icons.menu_book_outlined),
              ('053-01', 'Perawatan bayi', Icons.favorite_border_rounded),
            ],
          ),
        ][stage];
        final g = group(first);
        final inside = EdgeInsets.fromLTRB(pad, 8, pad - 4, 10);
        return garden(context, Scene.reader, [
          nav,
          KeyedSubtree(key: const ValueKey('cari'), child: _field),
          const SizedBox(height: 10),
          tabs(
            context,
            titles,
            stage,
            (n) => setState(() => stage = n),
            short: const ['Hamil', 'Lahir', 'Nifas', 'Anak'],
          ),
          const SizedBox(height: 10),
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                swap(
                  c,
                  stage,
                  Row(
                    children: [
                      Picture(
                        Art.buku,
                        K.narrow(context) ? 36 : 48,
                        tone: Tone.rose,
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              stage == 0 &&
                                      (widget.s.current ?? const {})['week'] !=
                                          null
                                  ? 'Minggu ke-${widget.s.current!['week']}'
                                  : titles[stage],
                              style: K.type(14, color: K.active),
                            ),
                            Big(lead, 21.5, under: 15),
                            const SizedBox(height: 6),
                            Pill(pageName(g['page'])),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                primary('Buka topik', () => open(g)),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Panel(
            padding: inside,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                cardTitle(
                  'Topik pilihan',
                  'Daftar isi',
                  () => setState(() => index = true),
                ),
                for (final (i, (id, title, icon)) in topics.indexed)
                  line(
                    icon,
                    title,
                    '',
                    () => open(group(id)),
                    'hlm. ${group(id)['page']}',
                    i.isOdd,
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Panel(
            padding: inside,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (stage == 0 || stage == 3)
                  line(
                    Icons.show_chart_rounded,
                    'Grafik Buku KIA',
                    stage == 0
                        ? 'Kehamilan · hlm. 107–108'
                        : 'Anak · hlm. 131–154',
                    () {
                      final graphs = all.where(
                        (r) =>
                            r['kind'] == 'Plot' &&
                            (int.parse(r['page']) > 110) == (stage == 3),
                      );
                      panel(
                        c,
                        'Grafik Buku KIA',
                        Column(
                          children: [
                            for (final (i, chart) in graphs.indexed)
                              line(
                                Icons.show_chart_rounded,
                                chart['title'],
                                '',
                                () {
                                  Navigator.pop(c);
                                  open(chart);
                                },
                                "hlm. ${chart['page']}",
                                i.isOdd,
                              ),
                          ],
                        ),
                      );
                    },
                  ),
                line(
                  Icons.edit_outlined,
                  'Catatan mandiri',
                  'Formulir keluarga',
                  () => panel(
                    c,
                    'Catatan mandiri',
                    Column(
                      children: [
                        for (final (i, group)
                            in all.where((g) => g['form'] != null).indexed)
                          line(
                            Icons.edit_outlined,
                            group['form']['title'],
                            '',
                            () {
                              Navigator.pop(c);
                              open(group);
                            },
                            'hlm. ${group['page']}',
                            i.isOdd,
                          ),
                      ],
                    ),
                  ),
                  null,
                  true,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: hint('Buku KIA 2024 · Belum diperiksa tenaga kesehatan.'),
          ),
        ]);
      },
    ),
  );
}

class _ChartContext extends StatelessWidget {
  const _ChartContext(this.session, this.chart);
  final Session session;
  final Json chart;
  @override
  Widget build(BuildContext context) {
    final points = (session.data['chartReadings'] as List? ?? const [])
        .where((p) => p['chart'] == chart['id'])
        .toList();
    String value(dynamic p) =>
        "${p['y']['value'].toString().replaceAll('.', ',')} ${p['y']['unit']}";
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (points.isEmpty)
          hint('Belum ada pengukuran. Grafik terisi setelah petugas puskesmas mencatat dan memeriksanya.')
        else
          line(
            Icons.show_chart_rounded,
            "${points.first['series']} · ${value(points.first)}",
            "${points.first['x']} · ${points.length} pengukuran terverifikasi",
            () => panel(
              context,
              'Pengukuran',
              Column(
                children: [
                  for (final p in points)
                    line(
                      Mark.calendar,
                      "${p['series']} · ${value(p)}",
                      "${session.name(p['subject'])} · ${plainDates(p['date'])} · ${p['x']}",
                    ),
                ],
              ),
            ),
          ),
        hint('Hanya angka yang tercatat, tanpa penilaian otomatis.'),
      ],
    );
  }
}

class Sheet extends StatefulWidget {
  const Sheet(this.s, this.g, {super.key, this.catalog});
  final Future<List<Json>>? catalog;
  final Session s;
  final Json g;
  @override
  State<Sheet> createState() => _SheetState();
}

class _SheetState extends State<Sheet> {
  late Json g = widget.g;
  late final book = widget.catalog ?? widget.s.catalog();
  late int axis = g['first'] ?? 0;
  String? item, answer, subject;
  bool saved = false;

  /// Another topic in the same place, so that Kembali still leaves the book.
  void show(Json other) => setState(() {
    g = other;
    axis = g['first'] ?? 0;
    item = answer = subject = null;
    saved = false;
  });

  /// What this part of the book is for, when the app itself has nothing to fill in.
  String get _use => switch (g['actor']) {
    'source' => 'Bacaan untuk keluarga',
    'family' || 'family_or_delegate' => 'Diisi keluarga di buku cetak',
    'joint' => 'Diisi keluarga bersama petugas',
    'cadre' => 'Diisi kader',
    _ => 'Diisi petugas saat pelayanan',
  };

  Widget _card(List<Widget> children) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Panel(
      padding: EdgeInsets.fromLTRB(K.pad(context), 10, K.pad(context), 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    ),
  );

  Widget _topic(Json other, bool pink, [String? end]) {
    final writes = other['form'] != null || other['entry'] != null;
    return line(
      writes ? Icons.edit_outlined : Icons.menu_book_outlined,
      parts(other['title']).title,
      writes ? 'Bisa dicatat di sini' : 'Topik Buku KIA',
      () => show(other),
      end,
      pink,
    );
  }

  /// The page itself stays with its publisher. The app says where to read it.
  Widget _official() => _card([
    cardTitle('Baca halaman aslinya'),
    hint(
      '${sentence(pageName(g['page']))} ada di lembar ${officialSheet(g['page'])} dari $officialSheets pada PDF Buku KIA 2024. Halamannya tidak disalin ke Kiasa karena izin pemuatannya belum ada.',
    ),
    const SizedBox(height: 12),
    primary(
      'Buka PDF Kemenkes',
      () => visit(context, '$officialBook#page=${officialSheet(g['page'])}'),
    ),
    const SizedBox(height: 8),
    second('Buka Ayo Sehat Kemenkes', () => visit(context, officialPortal)),
    const SizedBox(height: 8),
    hint(
      'Perlu internet. Jika PDF tidak terbuka, pakai Ayo Sehat. Edisi di sana bisa berbeda.',
    ),
  ]);

  Widget _around() => FutureBuilder<List<Json>>(
    future: book,
    builder: (c, snap) {
      final all = snap.data;
      if (all == null) {
        return snap.hasError
            ? hint('Daftar topik belum termuat. Periksa koneksi internet.')
            : const SizedBox.shrink();
      }
      final here = [
        for (final o in all)
          if (o['page'] == g['page'] && o['id'] != g['id']) o,
      ];
      bool writes(Json o) => o['form'] != null || o['entry'] != null;
      final near =
          [
            for (final o in all)
              if (writes(o) &&
                  o['stage'] == g['stage'] &&
                  o['page'] != g['page'])
                o,
          ]..sort(
            (a, b) =>
                (officialSheet(a['page']) - officialSheet(g['page'])).abs() -
                (officialSheet(b['page']) - officialSheet(g['page'])).abs(),
          );
      final pages = {for (final o in all) o['page'] as String}.toList()
        ..sort((a, b) {
          final by = officialSheet(a) - officialSheet(b);
          return by != 0 ? by : (int.tryParse(a) ?? 0) - (int.tryParse(b) ?? 0);
        });
      final at = pages.indexOf(g['page']);
      Widget step(int by, String name) {
        final to = at + by;
        final open = at >= 0 && to >= 0 && to < pages.length;
        return Expanded(
          child: second(
            name,
            open
                ? () => show(all.firstWhere((o) => o['page'] == pages[to]))
                : null,
          ),
        );
      }

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (here.isNotEmpty)
            _card([
              cardTitle('Di halaman ini'),
              for (final (i, o) in here.indexed) _topic(o, i.isOdd),
            ]),
          if (!writes(g) && near.isNotEmpty)
            _card([
              cardTitle('Bisa dicatat di Kiasa'),
              for (final (i, o) in near.take(3).indexed)
                _topic(o, i.isOdd, pageName(o['page'])),
            ]),
          Row(
            children: [
              step(-1, 'Sebelumnya'),
              const SizedBox(width: 10),
              step(1, 'Berikutnya'),
            ],
          ),
        ],
      );
    },
  );
  Widget picker(
    String label,
    String? value,
    Map<String, String> choices,
    ValueChanged<String> pick,
  ) {
    return line(
      Icons.keyboard_arrow_down_rounded,
      value ?? label,
      value == null ? '' : label,
      () => panel(
        context,
        label,
        Column(
          children: [
            for (final e in choices.entries)
              line(
                e.value == value
                    ? Icons.check_circle_outline
                    : Icons.circle_outlined,
                e.value,
                '',
                () {
                  Navigator.pop(context);
                  setState(() {
                    saved = false;
                    answer = null;
                    pick(e.key);
                  });
                },
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final entry = g['entry'], s = widget.s;
    final quotes = [
      for (final sign in signs)
        if (sign.page.id == g['id']) sign,
    ];
    final fills = g['form'] != null || entry != null;
    final weekly = g['kind'] == 'Week';
    final played = entry == null
        ? const <String>[]
        : s.playing(<String>[
            if (weekly) ...entry['subjects'] else entry['subject'],
          ]);
    if (!played.contains(subject) || !weekly && played.contains(s.subject)) {
      subject = weekly
          ? null
          : played.contains(s.subject)
          ? s.subject
          : played.firstOrNull;
    }
    final selected = subject;
    return frame(
      ListenableBuilder(
        listenable: s,
        builder: (context, _) {
          if (s.current == null) return const SizedBox.shrink();
          final weeks = {
            'P-02': s.data['week'] as int? ?? -1,
            'P-01': s.episode('P-01')?['weeks'] as int? ?? -1,
          };
          final choices = <String, String>{
            if (entry != null)
              for (final i in entry['items'])
                i['id']: g['kind'] == 'Milestone'
                    ? "${i['number']}. ${i['label']}"
                    : i['label'] ?? labels[i['id']] ?? i['id'],
          };
          final periods = <String, String>{
            if (selected != null && g['first'] != null)
              for (
                int n = g['first'];
                n <= g['last'] && (!weekly || n <= weeks[selected]!);
                n++
              )
                '$n': "${labels[g['axis']]} $n",
          };
          final names = <String, String>{
            if (weekly)
              for (final id in played)
                if (g['first'] <= weeks[id]!)
                  id: s.own
                      ? s.name(id)
                      : id == 'P-02'
                      ? 'Kedua · saat ini'
                      : 'Pertama · riwayat',
          };
          final name = parts(g['title'] as String);
          return garden(context, key: ValueKey(g['id']), Scene.reader, [
            bar(
              int.tryParse('${g['page']}') == null
                  ? pageName(g['page'])
                  : 'Halaman ${g['page']}',
              () => Navigator.pop(context),
            ),
            lead(
              const Travels(32),
              inBook(g['page']),
              name.title,
              name.rest.isEmpty ? null : hint(name.rest, 15),
              21,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
              child: hint('Sumber 2024 · Belum diperiksa tenaga kesehatan'),
            ),
            if (g['hold'] != null ||
                g['kind'] == 'Plot' ||
                quotes.isNotEmpty ||
                g['actor'] == 'source' && g['items'] != null ||
                !fills)
              _card([
                if (g['hold'] != null)
                  line(
                    Icons.lock_outline,
                    'Hanya referensi',
                    g['hold']['message'],
                  )
                else if (!fills)
                  line(
                    g['actor'] == 'source'
                        ? Icons.menu_book_outlined
                        : Icons.assignment_ind_outlined,
                    _use,
                    'Bagian ${g['stage']}',
                  ),
                if (g['kind'] == 'Plot') _ChartContext(s, g),
                if (quotes.isNotEmpty) ...[
                  for (final sign in quotes)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Text('• ${sign.text}', style: K.type(17)),
                    ),
                  gap,
                  Text(
                    quotes.first.page.action,
                    style: K.type(17, weight: FontWeight.w600),
                  ),
                  hint(
                    'Kutipan dari ${inBook(g['page'])}. Daftar lengkapnya ada di halaman asli.',
                  ),
                ],
                if (g['actor'] == 'source' && g['items'] != null)
                  line(
                    Icons.format_list_numbered,
                    'Baca per butir',
                    'Urutan sesuai cetakan',
                    () => panel(
                      context,
                      sentence(pageName(g['page'])),
                      Column(
                        children: [
                          for (final i in g['items'])
                            line(
                              Icons.menu_book_outlined,
                              "${i['number']}. ${i['label']}",
                              '',
                            ),
                        ],
                      ),
                    ),
                  ),
              ]),
            if (!fills) _official(),
            if (g['form'] != null) ...[
              Panel(child: _FamilyForm(s, g)),
              const SizedBox(height: 14),
            ],
            if (entry != null) ...[
              Panel(
                padding: EdgeInsets.fromLTRB(
                  K.pad(context),
                  10,
                  K.pad(context),
                  16,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    heading('Catatan mandiri', 21),
                    if (weekly)
                      picker('Pilih kehamilan', names[subject], names, (id) {
                        subject = id;
                        axis = id == 'P-02' && g['last'] >= weeks[id]
                            ? weeks[id]!
                            : g['first'];
                      })
                    else
                      hint(
                        selected == null
                            ? 'Belum ada profil untuk catatan ini.'
                            : s.isChild(selected) || s.own
                            ? s.name(selected)
                            : 'Nifas pertama',
                      ),
                    hint('Hanya terlihat oleh ibu. Tanpa penilaian otomatis.'),
                    if (periods.isNotEmpty)
                      picker(
                        'Periode',
                        periods['$axis'],
                        periods,
                        (v) => axis = int.parse(v),
                      ),
                    picker(
                      'Pilih butir',
                      choices[item],
                      choices,
                      (v) => item = v,
                    ),
                    gap,
                    SelectionBar(
                      [labels['yes']!, labels['no']!, labels['unknown']!],
                      ['yes', 'no', 'unknown'].indexOf(answer ?? ''),
                      (n) => setState(() {
                        answer = ['yes', 'no', 'unknown'][n];
                        saved = false;
                      }),
                    ),
                    gap,
                    primary(
                      'Simpan laporan',
                      s.busy ||
                              selected == null ||
                              answer == null ||
                              item == null
                          ? null
                          : () async {
                              if (await s.change('record', {
                                    'subject': selected,
                                    'component': g['id'],
                                    'payload': {
                                      'axis': axis,
                                      'item': item,
                                      'answer': answer,
                                    },
                                  }) &&
                                  mounted) {
                                setState(() {
                                  answer = null;
                                  saved = true;
                                });
                              }
                            },
                      waiting: s.busy ? 'Menyimpan…' : null,
                    ),
                    if (saved) notice('Laporan tersimpan.', good: true),
                    if (s.error != null) notice(s.error!),
                    for (final r
                        in s.records
                            .where(
                              (r) =>
                                  r.component == g['id'] &&
                                  r.subject == selected,
                            )
                            .toList()
                            .reversed)
                      line(
                        Icons.edit_outlined,
                        description(r.payload, r.label),
                        r.payload['axis'] == 0
                            ? 'Laporan mandiri'
                            : periods["${r.payload['axis']}"] ?? '',
                      ),
                  ],
                ),
              ),
            ],
            if (entry != null) const SizedBox(height: 14),
            if (fills) _official(),
            _around(),
          ]);
        },
      ),
    );
  }
}
