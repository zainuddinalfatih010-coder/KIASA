part of 'destinations.dart';

const _diastolic = Color(0xffc9634f);

class Journal extends StatefulWidget {
  const Journal(this.s, {super.key});
  final Session s;
  @override
  State<Journal> createState() => _JournalState();
}

class _JournalState extends State<Journal> {
  Session get s => widget.s;
  int metric = 0;
  bool overview = true;
  int? index;
  String? selection;
  bool saved = false;
  void profiles() => panel(
    context,
    'Pilih profil',
    Column(
      children: [
        for (final (id, label) in [
          if (s.own)
            for (final p in s.subjects)
              if (p['kind'] != 'mother') (p['id'] as String, s.name(p['id'])),
          if (!s.own) ...[
            ('P-02', 'Kehamilan kedua'),
            ('P-01', 'Kehamilan pertama'),
            ('C-01', 'Aruna'),
          ],
        ])
          line(
            s.subject == id ? Icons.check_rounded : Mark.profile,
            label,
            s.isChild(id)
                ? 'Anak'
                : id == 'P-01'
                ? 'Riwayat'
                : 'Saat ini',
            () {
              s.selectSubject(id);
              Navigator.pop(context);
            },
          ),
      ],
    ),
  );
  Entry recordTile(Record r) {
    final p = r.payload;
    final verified = s.data['verifications'].any(
      (e) =>
          e['id'] == r.id ||
          e['vitals'] == r.id ||
          e['observations']?.contains(r.id) == true,
    );
    final status = r.origin == 'self_report'
        ? 'Laporan mandiri'
        : verified
        ? 'Diverifikasi Bidan Mira'
        : 'Dicatat dr. Ratih';
    final source = r.component == 'self-pressure'
        ? 'Tekanan darah'
        : 'Buku KIA, hlm. ${int.tryParse(r.component.split('-')[1]) ?? 'depan'}';
    final name = r.lines.isNotEmpty
        ? r.label!
        : description(p['pressure'] ?? p, r.label);
    final state = r.origin == 'self_report'
        ? Proof.reported
        : verified
        ? Proof.verified
        : Proof.recorded;
    final (:title, :rest, single: _) = parts(name);
    return (
      icon: r.origin == 'self_report'
          ? Icons.edit_outlined
          : r.component == 'K24-097-05'
          ? Icons.science_outlined
          : p['actual'] != null
          ? Icons.event_note_outlined
          : Icons.fact_check_outlined,
      title: title,
      note: rest.isEmpty ? source : rest,
      state: state,
      status: status,
      open: () => panel(
        context,
        'Rincian catatan',
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            heading(name, 20),
            gap,
            hint('$source · ${s.name(r.subject)}'),
            proof(state, status),
            if (r.lines.isNotEmpty) ...[gap, _recordLines(r)],
            if (p['axis'] != null && p['axis'] != 0)
              hint('Periode ${p['axis']}'),
            if (p['actual'] != null) hint(stamp(p['actual'])),
          ],
        ),
      ),
    );
  }

  void visits(List<Json> all) => panel(
    context,
    'Riwayat pemeriksaan',
    Column(
      children: all.reversed
          .map(
            (r) => line(
              Mark.calendar,
              r['date'],
              [
                if (r['pressure'] != null)
                  "${r['pressure']['systolic']}/${r['pressure']['diastolic']} mmHg",
                if (r['kg'] != null) "${r['kg']} kg",
                r['by'] == 'ratih' ? 'dr. Ratih' : 'Bidan Mira',
              ].join(' · '),
            ),
          )
          .toList(),
    ),
  );
  Future<void> pressure() async {
    final rev = s.data['rev'];
    final values = await panel<Json>(
      context,
      'Tekanan darah',
      _Pressure('mmHg · dicatat ${s.own ? 'Ibu' : 'Sari'}'),
    );
    if (!mounted || values == null) return;
    final result = await s.change('record', {
      'subject': 'P-02',
      'component': 'self-pressure',
      'payload': {'unit': 'mmHg', ...values},
    }, rev);
    if (mounted) setState(() => saved = result);
  }

  @override
  Widget build(BuildContext context) {
    final current = s.subject == 'P-02', child = s.onChild;
    final rows = s.records
        .where((r) => r.subject == s.subject)
        .toList()
        .reversed
        .toList();
    final labs = rows.where((r) => r.component == 'K24-097-05').toList();
    final measured = rows.where((r) => r.component == 'K24-096-02').firstOrNull;
    final anthropometry = rows
        .where((r) => r.component == 'K24-097-02')
        .firstOrNull;
    final weight = anthropometry?.payload['weight']?['value'];
    final history = <Json>[
      ...(s.data['history'] as List).cast<Json>(),
      if (measured != null || weight != null)
        {
          'pressure': measured?.payload['pressure'],
          'kg': weight,
          'date': shortDate(s.appointment.local),
          'by': measured?.author ?? anthropometry!.author,
          'encounter': 'visit',
        },
    ];
    final readings = metric == 1
        ? history.where((r) => r['kg'] != null).toList()
        : history.where((r) => r['pressure'] != null).toList();
    final selected =
        (selection == '${s.subject}$metric' && index != null
                ? index!
                : readings.length - 1)
            .clamp(0, math.max(0, readings.length - 1))
            .toInt();
    void pick(int n) => setState(() {
      index = n;
      selection = '${s.subject}$metric';
    });
    final measures = child && _curvesOf(s).isNotEmpty;
    final age = child ? s.monthsAt(s.subject, s.asOf) : null;
    final caption = child
        ? '${s.name(s.subject)}${age == null ? '' : ' · ${ageOf(s, s.subject)}'}'
        : current
        ? (s.own ? 'Kehamilan ini' : 'Sari · Hamil')
        : 'Sari · Riwayat';
    String basis(Json r) => r['encounter'] != 'visit'
        ? 'Catatan fasilitas'
        : s.data['verifications'].isEmpty
        ? 'Dicatat dr. Ratih'
        : 'Diverifikasi Bidan Mira';
    bool verified(Json r) =>
        r['encounter'] == 'visit' && s.data['verifications'].isNotEmpty;
    final journal = <Entry>[
      for (final r in rows) recordTile(r),
      if (current && history.isNotEmpty)
        (
          icon: Icons.assignment_outlined,
          title: 'Pemeriksaan kehamilan',
          note: verified(history.last)
              ? history.last['date']
              : '${history.last['date']} · ${basis(history.last)}',
          state: Proof.verified,
          status: verified(history.last) ? basis(history.last) : '',
          open: () => visits(history),
        ),
    ];
    void open(int n) => setState(() {
      overview = false;
      metric = n;
      selection = null;
      saved = false;
    });
    Json? last(String key) => history.where((r) => r[key] != null).lastOrNull;
    String amount(Json r) => metric == 1
        ? '${r['kg']}'.replaceAll('.', ',')
        : '${r['pressure']['systolic']}/${r['pressure']['diastolic']}';
    final unit = metric == 1 ? 'kg' : 'mmHg';
    const space = SizedBox(height: 14);
    final record = primary(
      'Catat tekanan darah',
      s.busy ? null : pressure,
      waiting: s.busy ? 'Menyimpan…' : null,
    );
    final timeline = Panel(
      padding: EdgeInsets.fromLTRB(K.pad(context), 8, K.pad(context) - 4, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          cardTitle(
            'Linimasa',
            'Semua',
            () => turn(context, _History(s, s.subject)),
          ),
          if (journal.isNotEmpty)
            entries(journal.take(3).toList())
          else
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: line(
                Icons.edit_outlined,
                'Belum ada catatan',
                current
                    ? 'Tekanan darah yang kamu catat tampil di sini'
                    : 'Isi dari Buku KIA, lalu tampil di sini',
                current
                    ? (s.busy ? null : pressure)
                    : () => openBook(context, s),
              ),
            ),
        ],
      ),
    );
    Widget? opened;
    if (current && !overview) {
      opened = garden(context, Scene.care, key: const ValueKey('ukuran'), [
        bar('Kesehatan', () => setState(() => overview = true)),
        tabs(
          context,
          ['Tekanan darah', 'Berat badan', 'Lab', 'Lainnya'],
          metric,
          (n) {
            if (n == 3) {
              panel(
                context,
                'Lainnya',
                Column(
                  children: [
                    line(
                      Icons.menu_book_outlined,
                      'Buku KIA',
                      'Panduan dan pemantauan',
                      () {
                        Navigator.pop(context);
                        openBook(context, s);
                      },
                    ),
                    line(
                      Icons.assignment_outlined,
                      'Riwayat pemeriksaan',
                      '',
                      () {
                        Navigator.pop(context);
                        visits(history);
                      },
                      null,
                      true,
                    ),
                  ],
                ),
              );
            } else {
              setState(() {
                metric = n;
                selection = null;
                saved = false;
              });
            }
          },
          short: const ['Tensi', 'Berat', 'Lab', 'Lainnya'],
        ),
        const SizedBox(height: 10),
        Sideways(
          metric,
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (metric == 2)
                labs.isEmpty
                    ? Panel(
                        child: Column(
                          children: [
                            const SizedBox(height: 14),
                            const Disc(
                              Icon(
                                Icons.science_outlined,
                                size: 32,
                                color: K.active,
                              ),
                              radius: 32,
                            ),
                            const SizedBox(height: 14),
                            heading(
                              'Belum ada hasil lab',
                              21,
                              TextAlign.center,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Hasil yang tersedia untuk kehamilan ini akan tampil di sini.',
                              textAlign: TextAlign.center,
                              style: K.type(14, color: K.muted, height: 1.32),
                            ),
                            const SizedBox(height: 14),
                          ],
                        ),
                      )
                    : _Labs(s.appointment.local, labs.reversed.toList(), (r) {
                        return s.data['verifications'].any(
                          (e) => e['observations']?.contains(r.id) == true,
                        );
                      })
              else if (readings.isEmpty)
                Panel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      hint('Belum ada pengukuran fasilitas.'),
                      if (metric == 0) ...[const SizedBox(height: 10), record],
                    ],
                  ),
                )
              else ...[
                Panel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      swap(
                        context,
                        '$metric-$selected',
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Big(
                                amount(readings[selected]),
                                58,
                                unit: unit,
                                spacing: -1.4,
                                height: 1.1,
                              ),
                            ),
                            if (verified(readings[selected]))
                              proof(
                                Proof.verified,
                                '${readings[selected]['date']} · ${basis(readings[selected])}',
                              )
                            else
                              hint(
                                '${readings[selected]['date']} · ${basis(readings[selected])}',
                              ),
                          ],
                        ),
                      ),
                      _Chart(readings, metric, selected, pick),
                      if (metric == 0) ...[
                        Wrap(
                          spacing: 20,
                          children: [
                            for (final (label, color) in [
                              ('Sistolik', K.active),
                              ('Diastolik', _diastolic),
                            ])
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 9,
                                    height: 9,
                                    decoration: BoxDecoration(
                                      color: color,
                                      borderRadius: BorderRadius.circular(
                                        color == K.active ? 5 : 2,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  hint(label, 13),
                                ],
                              ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        record,
                        if (saved)
                          notice('Laporan mandiri tersimpan.', good: true),
                      ],
                    ],
                  ),
                ),
                space,
                Panel(
                  padding: EdgeInsets.fromLTRB(
                    K.pad(context),
                    8,
                    K.pad(context),
                    10,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      cardTitle('Pengukuran'),
                      for (final (i, r) in readings.reversed.indexed)
                        line(
                          metric == 1
                              ? Icons.monitor_weight_outlined
                              : Icons.favorite_border_rounded,
                          '${amount(r)} $unit',
                          '${r['date']} · ${basis(r)}',
                          null,
                          null,
                          i.isOdd,
                        ),
                    ],
                  ),
                ),
              ],
              if (metric == 2) ...[space, timeline],
            ],
          ),
        ),
        if (s.error != null) notice(s.error!),
      ]);
    }
    final tension = last('pressure'), mass = last('kg');
    final hb = labs.where((r) => r.payload['test'] == 'hb').firstOrNull;
    final sides = [
      _Side(
        'Berat badan',
        mass == null ? null : '${mass['kg']}'.replaceAll('.', ','),
        'kg',
        mass != null && verified(mass),
        mass == null
            ? 'Belum ada pengukuran'
            : basis(mass) == 'Catatan fasilitas'
            ? '${mass['date']}, fasilitas'
            : '${mass['date']} · ${basis(mass)}',
        () => open(1),
        icon: Icons.monitor_weight_outlined,
      ),
      _Side(
        hb == null ? 'Laboratorium' : 'Hemoglobin',
        hb == null
            ? null
            : '${hb.payload['result']['numeric']}'.replaceAll('.', ','),
        'g/dL',
        hb != null &&
            s.data['verifications'].any(
              (e) => e['observations']?.contains(hb.id) == true,
            ),
        hb == null
            ? 'Belum ada hasil'
            : '${shortDate(s.appointment.local)} · Melati',
        () => open(2),
        soft: true,
      ),
    ];
    final title = heading('Kesehatan', 29);
    final tight =
        K.column(context) < MediaQuery.textScalerOf(context).scale(330);
    final picker = Target(
      'Pilih profil · $caption',
      profiles,
      Container(
        constraints: const BoxConstraints(minHeight: 40),
        padding: const EdgeInsets.fromLTRB(4, 4, 8, 4),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Carried(s.subject, portrait(s, s.subject, 32), deep: current),
            const SizedBox(width: 6),
            Text(caption, style: K.type(14)),
            symbol(Icons.keyboard_arrow_down_rounded, 18, K.ink),
          ],
        ),
      ),
    );
    return Unfold(
      page: opened,
      base: garden(context, Scene.care, [
        const SizedBox(height: 10),
        if (tight) ...[
          Padding(padding: const EdgeInsets.only(left: 6), child: title),
          Align(alignment: Alignment.centerRight, child: picker),
        ] else
          Row(
            children: [
              const SizedBox(width: 6),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: title,
                ),
              ),
              const SizedBox(width: 8),
              picker,
            ],
          ),
        const SizedBox(height: 14),
        if (current) ...[
          Panel(
            padding: EdgeInsets.zero,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Lead(
                  tension,
                  tension == null
                      ? 'Belum ada pengukuran'
                      : '${tension['date']} · ${basis(tension)}',
                  tension != null && verified(tension),
                  history.where((r) => r['pressure'] != null).toList(),
                  () => open(0),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      record,
                      if (saved)
                        notice('Laporan mandiri tersimpan.', good: true),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          pairs(sides),
          space,
        ] else if (!measures) ...[
          InkWell(
            onTap: () => turn(context, _History(s, s.subject)),
            borderRadius: BorderRadius.circular(36),
            child: lead(
              Carried(s.subject, portrait(s, s.subject, 72)),
              child ? phase(s) : 'Persalinan dan nifas',
              child ? 'Catatan ${s.name(s.subject)}' : 'Kehamilan pertama',
            ),
          ),
          const SizedBox(height: 8),
        ],
        _ClinicalLog(s, key: ValueKey(s.subject)),
        if (s.error != null) notice(s.error!),
        timeline,
        space,
        Panel(
          padding: EdgeInsets.fromLTRB(
            K.pad(context),
            8,
            K.pad(context) - 4,
            8,
          ),
          child: Column(
            children: [
              line(
                const Picture(Art.buku, 23, tone: Tone.rose),
                'Care Passport',
                'Ringkasan pilihan · PDF',
                () => turn(context, _History(s, s.subject)),
              ),
              line(
                Icons.menu_book_outlined,
                'Buku KIA',
                current
                    ? 'Panduan dan pemantauan'
                    : child
                    ? 'Perkembangan anak'
                    : 'Kehamilan dan nifas',
                () => openBook(context, s),
                null,
                true,
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        InkWell(
          onTap: () => panel(
            context,
            'Peringatan klinis',
            hint(
              'Belum ada aturan klinis yang disetujui untuk menilai angka ini. Tidak ada nilai yang dinilai otomatis. Ketiadaan peringatan tidak menunjukkan kondisi aman.',
            ),
          ),
          borderRadius: BorderRadius.circular(18),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Row(
              children: [
                const SizedBox(width: 8),
                symbol(Icons.shield_outlined, 19, K.muted),
                const SizedBox(width: 9),
                Expanded(
                  child: hint(
                    'Kiasa tidak menilai hasil. Tanyakan ke tenaga kesehatan.',
                  ),
                ),
              ],
            ),
          ),
        ),
      ]),
    );
  }
}

/// Two numbers side by side, as they stand on the meter. Nothing is judged.
class _Pressure extends StatefulWidget {
  const _Pressure(this.by);
  final String by;
  @override
  State<_Pressure> createState() => _PressureState();
}

class _PressureState extends State<_Pressure> {
  final text = [TextEditingController(), TextEditingController()];
  late final node = [
    for (var i = 0; i < 2; i++)
      FocusNode()..addListener(() {
        if (mounted) setState(() {});
      }),
  ];
  bool wrong = false;
  @override
  void dispose() {
    for (var i = 0; i < 2; i++) {
      text[i].dispose();
      node[i].dispose();
    }
    super.dispose();
  }

  int value(int i) => int.tryParse(text[i].text.trim()) ?? 0;
  void save() {
    if (value(0) > 0 && value(1) > 0) {
      Navigator.pop(context, {'systolic': value(0), 'diastolic': value(1)});
    } else {
      setState(() => wrong = true);
    }
  }

  Widget box(int i) => Expanded(
    child: GestureDetector(
      onTap: node[i].requestFocus,
      child: Container(
        height: K.narrow(context) ? 104 : 118,
        padding: const EdgeInsets.fromLTRB(10, 10, 10, 18),
        decoration: BoxDecoration(
          color: i == 0 ? const Color(0xfffff1e6) : const Color(0xfffde9e6),
          borderRadius: BorderRadius.circular(24),
        ),
        child: Column(
          children: [
            ExcludeSemantics(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: hint(i == 0 ? 'Sistolik' : 'Diastolik', 14.5),
              ),
            ),
            Expanded(
              child: Container(
                width: 82,
                alignment: Alignment.bottomCenter,
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      width: 2.4,
                      color: node[i].hasFocus
                          ? K.active
                          : const Color(0xffdcb3aa),
                    ),
                  ),
                ),
                child: MergeSemantics(
                  child: Semantics(
                    label: i == 0 ? 'Sistolik' : 'Diastolik',
                    child: MediaQuery.withNoTextScaling(
                      child: TextField(
                        key: ValueKey(i == 0 ? 'systolic' : 'diastolic'),
                        controller: text[i],
                        focusNode: node[i],
                        autofocus: i == 0,
                        keyboardType: TextInputType.number,
                        textInputAction: i == 0
                            ? TextInputAction.next
                            : TextInputAction.done,
                        onSubmitted: (_) =>
                            i == 0 ? node[1].requestFocus() : save(),
                        onChanged: (_) {
                          if (wrong) setState(() => wrong = false);
                        },
                        textAlign: TextAlign.center,
                        style: K.big(36, height: 1.1),
                        decoration: const InputDecoration(
                          filled: false,
                          isDense: true,
                          contentPadding: EdgeInsets.zero,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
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
    ),
  );

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      hint('Laporan mandiri. Dibagikan sesuai izin fasilitas.', 14.5),
      const SizedBox(height: 12),
      Row(
        children: [
          box(0),
          SizedBox(
            width: 36,
            child: Text(
              '/',
              textAlign: TextAlign.center,
              textScaler: TextScaler.noScaling,
              style: K.big(
                36,
                weight: FontWeight.w500,
                color: const Color(0xffcf8d98),
              ),
            ),
          ),
          box(1),
        ],
      ),
      const SizedBox(height: 8),
      if (wrong)
        Semantics(
          liveRegion: true,
          child: Text(
            'Masukkan angka positif',
            textAlign: TextAlign.center,
            style: K.type(14, color: K.active, weight: FontWeight.w600),
          ),
        )
      else
        Text(
          widget.by,
          textAlign: TextAlign.center,
          style: K.type(14, color: K.muted),
        ),
      const SizedBox(height: 10),
      primary('Simpan laporan', save),
    ],
  );
}

/// Each result in its own box. The recorded value stays as it was written.
class _Labs extends StatelessWidget {
  const _Labs(this.on, this.rows, this.verified);
  final DateTime on;
  final List<Record> rows;
  final bool Function(Record) verified;
  @override
  Widget build(BuildContext context) {
    Widget tile(int i, Record r) {
      final hb = r.payload['test'] == 'hb';
      final name = hb
          ? 'Hemoglobin'
          : r.payload['test'] == 'protein'
          ? 'Protein urin'
          : r.lines.first['label'] as String;
      final value = hb
          ? '${r.payload['result']['numeric']}'.replaceFirst('.', ',')
          : r.summary;
      return Semantics(
        button: true,
        child: Material(
          color: i.isOdd ? const Color(0xfffde9e6) : const Color(0xfffff1e6),
          borderRadius: BorderRadius.circular(22),
          child: InkWell(
            borderRadius: BorderRadius.circular(22),
            onTap: () => panel(
              context,
              'Hasil tercatat',
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _recordLines(r),
                  hint('Buku KIA · hlm. 97'),
                  hint('Nilai asli tanpa interpretasi otomatis.'),
                ],
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(name, style: K.type(14.5, weight: FontWeight.w600)),
                  if (!hb) hint('hasil tertulis', 13),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Big(
                        value,
                        hb ? 36 : 30,
                        unit: hb ? r.payload['unit'] : null,
                        color: K.active,
                        spacing: -.5,
                      ),
                    ),
                  ),
                  verified(r)
                      ? proof(Proof.verified, 'Diverifikasi Bidan Mira', 13)
                      : hint('Dicatat dr. Ratih', 13),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final tiles = [for (final (i, r) in rows.indexed) tile(i, r)];
    final stacked =
        K.column(context) < MediaQuery.textScalerOf(context).scale(340);
    return Panel(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Disc(
                symbol(Icons.science_outlined, 32, K.active),
                radius: K.narrow(context) ? 23 : 32,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    heading('Hasil laboratorium', 21),
                    hint('${on.day} ${months[on.month - 1]} · Melati'),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (stacked)
            for (final t in tiles)
              Padding(padding: const EdgeInsets.only(bottom: 10), child: t)
          else
            for (var i = 0; i < tiles.length; i += 2)
              Padding(
                padding: EdgeInsets.only(top: i == 0 ? 0 : 10),
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: tiles[i]),
                      const SizedBox(width: 10),
                      Expanded(
                        child: i + 1 < tiles.length
                            ? tiles[i + 1]
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

/// The last reading, above its own measured history.
class _Lead extends StatelessWidget {
  const _Lead(this.value, this.source, this.verified, this.past, this.open);
  final Json? value;
  final String source;
  final bool verified;
  final List<Json> past;
  final VoidCallback open;
  @override
  Widget build(BuildContext context) {
    final bp = value?['pressure'];
    final reading = bp == null ? null : '${bp['systolic']}/${bp['diastolic']}';
    return Semantics(
      container: true,
      button: true,
      label:
          'Tekanan darah, ${reading == null ? '' : '$reading mmHg, '}$source',
      onTap: open,
      excludeSemantics: true,
      child: InkWell(
        onTap: open,
        borderRadius: BorderRadius.circular(30),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            K.pad(context),
            14,
            K.pad(context) - 2,
            6,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Tekanan darah',
                      style: K.type(15, color: K.muted),
                    ),
                  ),
                  symbol(Icons.chevron_right_rounded),
                ],
              ),
              if (reading != null)
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Big(
                    reading,
                    58,
                    unit: 'mmHg',
                    spacing: -1.4,
                    height: 1,
                  ),
                ),
              const SizedBox(height: 4),
              verified ? proof(Proof.verified, source) : hint(source),
              if (past.length > 1) ...[
                const SizedBox(height: 14),
                SizedBox(
                  height: 92,
                  width: double.infinity,
                  child: CustomPaint(painter: _Trace(past)),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    hint(past.first['date'], 13),
                    Expanded(
                      child: Center(
                        child: hint('${past.length} pengukuran', 13),
                      ),
                    ),
                    hint(past.last['date'], 13),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Measured values only: no target band, no judgement.
class _Trace extends CustomPainter {
  const _Trace(this.rows);
  final List<Json> rows;
  @override
  void paint(Canvas c, Size size) {
    final n = rows.length;
    final days = [0, 28, 56, 84, 98, 112, 129];
    double x(int i) =>
        6 +
        (size.width - 14) *
            (n == 6 || n == 7 ? days[i] / days[n - 1] : i / (n - 1));
    final all = [
      for (final r in rows) ...[
        (r['pressure']['systolic'] as num).toDouble(),
        (r['pressure']['diastolic'] as num).toDouble(),
      ],
    ];
    final lo = all.reduce(math.min), hi = all.reduce(math.max);
    List<Offset> points(String key) => [
      for (var i = 0; i < n; i++)
        Offset(
          x(i),
          size.height -
              8 -
              ((rows[i]['pressure'][key] as num) - lo) *
                  (size.height - 16) /
                  math.max(1, hi - lo),
        ),
    ];
    final top = points('systolic'), under = points('diastolic');
    final area = Path()..addPolygon([...top, ...under.reversed], true);
    c.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [const Color(0xffffd9c2), K.card.withValues(alpha: .2)],
        ).createShader(area.getBounds()),
    );
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    c.drawPath(Path()..addPolygon(top, false), pen..color = K.active);
    for (final part in (Path()..addPolygon(under, false)).computeMetrics()) {
      for (var d = 0.0; d < part.length; d += 7) {
        c.drawPath(
          part.extractPath(d, math.min(d + 1.6, part.length)),
          pen..color = _diastolic,
        );
      }
    }
    for (final (p, color) in [(top.last, K.active), (under.last, _diastolic)]) {
      c.drawCircle(p, 8, Paint()..color = Colors.white);
      c.drawCircle(p, 5, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(_Trace old) => old.rows != rows;
}

class _Side extends StatelessWidget {
  const _Side(
    this.name,
    this.value,
    this.unit,
    this.verified,
    this.source,
    this.open, {
    this.soft = false,
    this.icon = Icons.science_outlined,
  });
  final IconData icon;
  final String name, unit, source;
  final String? value;
  final bool verified, soft;
  final VoidCallback open;
  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    label: '$name, ${value == null ? '' : '$value $unit, '}$source',
    onTap: open,
    excludeSemantics: true,
    child: Panel(
      soft: soft,
      radius: 28,
      padding: EdgeInsets.zero,
      child: InkWell(
        onTap: open,
        borderRadius: BorderRadius.circular(28),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 12, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(name, style: K.type(14.5)),
              if (value != null)
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Big(
                    value!,
                    32,
                    unit: unit,
                    color: K.active,
                    spacing: -.6,
                  ),
                )
              else
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Disc(
                    Icon(icon, size: 21, color: K.active),
                    color: soft ? Colors.white : K.peach,
                  ),
                ),
              verified ? proof(Proof.verified, source, 13) : hint(source, 13),
            ],
          ),
        ),
      ),
    ),
  );
}

class _Chart extends StatelessWidget {
  const _Chart(this.data, this.metric, this.selected, this.pick, {this.series});
  final String? series;
  final List<Json> data;
  final int metric, selected;
  final ValueChanged<int> pick;
  @override
  Widget build(BuildContext context) {
    final days = series == null
        ? <int>[0, 28, 56, 84, 98, 112, if (data.length == 7) 129]
        : [for (final r in data) r['offset'] as int];
    final points = [for (final d in days) d / math.max(1, days.last)];
    final values = <List<double>>[
      for (final key in metric == 0 ? ['systolic', 'diastolic'] : ['kg'])
        [
          for (final r in data)
            ((series != null
                        ? r['value']
                        : metric == 0
                        ? r['pressure'][key]
                        : r[key])
                    as num)
                .toDouble(),
        ],
    ];
    final all = values.expand((v) => v);
    final lo = all.reduce(math.min), hi = all.reduce(math.max);
    String reading(int i) =>
        "${data[i]['date']}, ${values.map((v) => v[i]).join('/')}";
    return Semantics(
      label:
          series ?? (metric == 0 ? 'Tekanan darah, mmHg' : 'Berat badan, kg'),
      container: true,
      key: const ValueKey('measurement'),
      value: reading(selected),
      increasedValue: selected < data.length - 1 ? reading(selected + 1) : null,
      decreasedValue: selected > 0 ? reading(selected - 1) : null,
      onIncrease: selected < data.length - 1 ? () => pick(selected + 1) : null,
      onDecrease: selected > 0 ? () => pick(selected - 1) : null,
      child: LayoutBuilder(
        builder: (context, b) {
          final plain = series != null, inset = plain ? 13.0 : 24.0;
          final wide =
              b.maxWidth >= 316 &&
              MediaQuery.textScalerOf(context).scale(13) < 15;
          void hit(Offset local) {
            final x = (local.dx - inset) / (b.maxWidth - 2 * inset);
            int nearest = 0;
            for (int i = 1; i < points.length; i++) {
              if ((points[i] - x).abs() < (points[nearest] - x).abs()) {
                nearest = i;
              }
            }
            if (nearest != selected) pick(nearest);
          }

          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (d) => hit(d.localPosition),
            onHorizontalDragUpdate: (d) => hit(d.localPosition),
            child: Column(
              children: [
                TweenAnimationBuilder<double>(
                  duration: K.motion(context, plain ? 220 : 155),
                  curve: plain ? K.move : K.ease,
                  tween: Tween(end: points[selected]),
                  builder: (context, t, _) => SizedBox(
                    width: b.maxWidth,
                    height: plain
                        ? (b.maxWidth < 300 ? 104 : 124)
                        : b.maxWidth < 300
                        ? 136
                        : 175,
                    child: RepaintBoundary(
                      child: CustomPaint(
                        painter: _Plot(
                          values,
                          points,
                          lo,
                          hi,
                          t,
                          wide,
                          plain: plain,
                        ),
                      ),
                    ),
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    for (final n
                        in series != null
                            ? [0, data.length - 1]
                            : wide
                            ? [0, 1, 2, 3, data.length - 1]
                            : [0, 2, data.length - 1])
                      Flexible(
                        child: Text(
                          data[n]['date'],
                          style: K.type(
                            13,
                            color: n == selected ? K.active : K.muted,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Plot extends CustomPainter {
  const _Plot(
    this.values,
    this.x,
    this.low,
    this.high,
    this.t,
    this.labels, {
    this.plain = false,
  });

  /// A child's own measurements: only the line and the chosen point.
  final bool plain;
  final List<List<double>> values;
  final List<double> x;
  final double low, high, t;
  final bool labels;
  @override
  void paint(Canvas c, Size s) {
    final inset = plain ? 13.0 : 24.0, foot = plain ? 24.0 : 32.0;
    double dx(double n) => inset + (s.width - 2 * inset) * n;
    double dy(double n) =>
        s.height -
        foot -
        (n - low) * (s.height - 2 * foot) / math.max(1, high - low);
    final band = RRect.fromRectAndRadius(
      Rect.fromLTRB(
        dx(t) - (plain ? 13 : 16),
        plain ? 4 : 5,
        dx(t) + (plain ? 13 : 16),
        s.height - (plain ? 2 : 6),
      ),
      Radius.circular(plain ? 13 : 16),
    );
    c.drawRRect(band, Paint()..color = plain ? K.peach : K.soft);
    final pen = Paint()..color = K.rule;
    if (!plain) {
      for (final y in [42.0, s.height / 2, s.height - 42]) {
        for (double i = 9; i < s.width - 8; i += 8) {
          c.drawLine(Offset(i, y), Offset(i + 3, y), pen);
        }
      }
    }
    if (!plain) {
      c.drawLine(
        Offset(dx(t), 15),
        Offset(dx(t), s.height - 16),
        pen..color = const Color(0x888a1c43),
      );
    }
    for (int j = 0; j < values.length; j++) {
      final col = j == 0 ? K.active : _diastolic, row = values[j];
      final points = [
        for (int i = 0; i < x.length; i++) Offset(dx(x[i]), dy(row[i])),
      ];
      final line = Path()..addPolygon(points, false);
      final baseline = math.min(
        s.height - 10,
        points.map((p) => p.dy).reduce(math.max) + 38,
      );
      final shade = Path.from(line)
        ..lineTo(dx(1), baseline)
        ..lineTo(dx(0), baseline)
        ..close();
      c.drawPath(
        shade,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              const Color(0xffffd9c2).withValues(alpha: .75),
              const Color(0x00ffd9c2),
            ],
          ).createShader(shade.getBounds()),
      );
      c.drawPath(
        line,
        Paint()
          ..color = col
          ..strokeWidth = 2.7
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round,
      );
      for (int i = 0; i < x.length; i++) {
        final p = points[i];
        final active = (1 - (t - x[i]).abs() * 13).clamp(0.0, 1.0);
        if (plain) {
          c.drawCircle(p, 8 * active, Paint()..color = Colors.white);
          c.drawCircle(p, 3.6 + 1.4 * active, Paint()..color = col);
        } else if (active > 0) {
          c.drawCircle(
            p,
            10,
            Paint()
              ..style = PaintingStyle.stroke
              ..color = col.withValues(alpha: .45 * active),
          );
        }
        if (!plain) {
          c.drawCircle(p, 4.6 + active * 2.7, Paint()..color = K.card);
          c.drawCircle(p, 2.8 + active * 2.7, Paint()..color = col);
        }
        if (labels && (i == 0 || i == 2)) {
          final tp = TextPainter(
            text: TextSpan(
              text: '${row[i]}'
                  .replaceFirst(RegExp(r'\.0$'), '')
                  .replaceFirst('.', ','),
              style: K.type(13, color: K.muted),
            ),
            textDirection: TextDirection.ltr,
          )..layout();
          tp.paint(c, p + Offset(-tp.width / 2, j == 0 ? -25 : 10));
          tp.dispose();
        }
      }
    }
  }

  @override
  bool shouldRepaint(_Plot old) =>
      old.t != t || old.labels != labels || old.values != values;
}
