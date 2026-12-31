part of 'destinations.dart';

/// The day she typed, as the service stores it. 14-12-2026 and 2026-12-14 both work.
String isoDay(String text) {
  final m = RegExp(r'^(\d{1,2})[-/. ](\d{1,2})[-/. ](\d{4})$').firstMatch(text);
  return m == null
      ? text
      : '${m[3]}-${m[2]!.padLeft(2, '0')}-${m[1]!.padLeft(2, '0')}';
}

/// The stored day, as she types it.
String typedDay(String? iso) {
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(iso ?? '');
  return m == null ? iso ?? '' : '${m[3]}-${m[2]}-${m[1]}';
}

class _FamilyForm extends StatefulWidget {
  const _FamilyForm(this.session, this.group, {this.original, this.rev});
  final Record? original;
  final int? rev;
  final Session session;
  final Json group;
  @override
  State<_FamilyForm> createState() => _FamilyFormState();
}

class _FamilyFormState extends State<_FamilyForm> {
  late final Json spec = widget.group['form'];
  late final fields = (spec['fields'] as List).cast<Json>();
  late final subjects = widget.original != null
      ? [widget.original!.subject]
      : widget.session.playing(List<String>.from(spec['subjects']));
  late String subject = subjects.contains(widget.session.subject)
      ? widget.session.subject
      : subjects.firstOrNull ?? '';
  late final values = Json.from(widget.original?.payload ?? {});
  bool saved = false;

  /// She asked for another blank form although one is already recorded.
  bool again = false;
  int generation = 0;
  Map<String, String> choices(Json f) {
    if (f['kind'] != 'event') return Map<String, String>.from(f['options']);
    return {
      for (final e in widget.session.data['eventChoices'] ?? const [])
        if (e['subject'] == subject &&
            e['component'] == widget.group['id'] &&
            e['axis'] == values[f['axis']])
          e['id'] as String: plainDates(e['label'] as String),
    };
  }

  bool visible(Json f) {
    if (f['kind'] == 'event') {
      return (f['axis'] == 'ageMonths' || values['visited'] == 'yes') &&
          choices(f).isNotEmpty;
    }
    return f['when'] == null || values[f['when'][0]] == f['when'][1];
  }

  bool allowed(Json f, String key) {
    if (f['key'] != 'gestation') return true;
    final data = widget.session.data;
    final episode = data['subjects'].firstWhere((r) => r['id'] == subject);
    final most = episode['weeks'] ?? data['week'];
    return most == null || int.parse(key) <= most;
  }

  void set(String key, dynamic value) => setState(() {
    saved = false;
    if (key == 'window' || key == 'ageMonths' || key == 'visited') {
      values.remove('event');
    }
    if (value == null || value == '' || value is List && value.isEmpty) {
      values.remove(key);
    } else {
      values[key] = value;
    }
    for (final f in fields.where((f) => !visible(f))) {
      values.remove(f['key']);
    }
  });
  String? validate(Json f) {
    final value = values[f['key']];
    if (value == null) return null;
    if (f['kind'] == 'date') {
      final parsed = DateTime.tryParse(value);
      if (parsed == null ||
          parsed.toIso8601String().split('T').first != value ||
          parsed.year < 1900 ||
          parsed.year > 2099) {
        return 'Gunakan tanggal yang valid, seperti 14-12-2026';
      }
      if (!const ['estimatedDate', 'validTo'].contains(f['key']) &&
          value.compareTo(widget.session.data['asOf']) > 0) {
        return 'Tanggal ini belum sampai';
      }
    }
    if (f['kind'] == 'text' &&
        !RegExp(r"^[\p{L} .'-]{1,64}$", unicode: true).hasMatch(value)) {
      return 'Gunakan huruf saja, dan jangan nama asli';
    }
    return null;
  }

  void choose(Json f) {
    final key = f['key'], many = f['kind'] == 'many';
    final options = choices(f);
    final selected = many ? List<String>.from(values[key] ?? []) : <String>[];
    panel(
      context,
      f['label'],
      StatefulBuilder(
        builder: (ctx, update) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final e in options.entries.where((e) => allowed(f, e.key)))
              line(
                (many ? selected.contains(e.key) : values[key] == e.key)
                    ? Icons.check_circle_outline
                    : Icons.circle_outlined,
                e.value,
                '',
                () {
                  if (many) {
                    update(() {
                      if (!selected.remove(e.key)) selected.add(e.key);
                    });
                  } else {
                    set(key, e.key);
                    Navigator.pop(ctx);
                  }
                },
              ),
            if (many)
              primary('Terapkan pilihan', () {
                set(key, selected);
                Navigator.pop(ctx);
              })
            else if (f['optional'] == true)
              link('Kosongkan', () {
                set(key, null);
                Navigator.pop(ctx);
              }),
          ],
        ),
      ),
    );
  }

  Widget field(Json f, bool busy) {
    final key = f['key'], v = values[key], date = f['kind'] == 'date';
    if (date || f['kind'] == 'text') {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: TextFormField(
          key: ValueKey('$subject-$key-$generation'),
          initialValue: date ? typedDay(v) : v,
          keyboardType: date ? TextInputType.datetime : null,
          enabled: !busy,
          onChanged: (text) =>
              set(key, date ? isoDay(text.trim()) : text.trim()),
          style: K.type(18),
          decoration: InputDecoration(
            labelText: f['label'],
            hintText: date
                ? 'Contoh: 14-12-2026'
                : 'Nama contoh, bukan nama asli',
            errorText: validate(f),
            prefixIcon: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: symbol(date ? Mark.calendar : Icons.place_outlined),
            ),
          ),
        ),
      );
    }
    final opts = choices(f);
    final text = v == null
        ? (f['optional'] == true && opts['unknown'] == null ? 'Opsional' : '')
        : v is List
        ? v.map((e) => opts[e]).join(' · ')
        : opts[v] ?? 'Pilih kembali';
    final binary = opts['unknown'] != null;
    return line(
      v == null
          ? binary
                ? Icons.circle_outlined
                : Icons.more_horiz_rounded
          : Icons.check_rounded,
      f['label'],
      text,
      busy ? null : () => choose(f),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.session;
    if (subjects.isEmpty) {
      return hint('Belum ada profil untuk catatan ini. Tambahkan dari Profil.');
    }
    final ready =
        values.isNotEmpty &&
        fields
            .where(visible)
            .every(
              (f) =>
                  (f['optional'] == true || values.containsKey(f['key'])) &&
                  validate(f) == null,
            );
    final rows = s.records
        .where((r) => r.component == widget.group['id'] && r.subject == subject)
        .toList()
        .reversed
        .toList();
    // A daily or monthly log keeps its form open for the next entry.
    final repeats = fields.any(
      (f) => const {
        'monthIndex',
        'session',
        'slot',
        'ageMonths',
        'window',
        'day',
        'row',
      }.contains(f['key']),
    );
    final stored =
        widget.original == null && rows.isNotEmpty && !again && !repeats;
    void change(Record r) => panel(
      context,
      'Ubah catatan',
      _FamilyForm(s, widget.group, original: r, rev: s.data['rev']),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        heading(spec['title'], 21),
        if ((widget.group['gates'] ?? '').contains('PRIVATE'))
          hint(
            'Data contoh saja · Tidak mengubah identitas resmi atau menghubungi siapa pun.',
          ),
        if (widget.group['kind'] == 'Stool')
          notice(
            'Salin nomor dari kartu cetak asli. Warna layar tidak digunakan untuk menilai atau mencocokkan warna.',
          ),
        const SizedBox(height: 7),
        hint('Privat · Laporan mandiri tanpa pengesahan atau penilaian.'),
        if (subjects.length > 1 && values.isEmpty) ...[
          gap,
          SelectionBar(
            s.own
                ? [for (final id in subjects) s.name(id)]
                : ['Kedua', 'Pertama'],
            subjects.indexOf(subject),
            (i) {
              if (!s.busy && values.isEmpty) {
                setState(() {
                  subject = subjects[i];
                  saved = false;
                });
              }
            },
          ),
        ] else
          hint(s.name(subject)),
        if (subjects.length > 1 && values.isNotEmpty)
          link(
            'Kosongkan isian',
            s.busy
                ? null
                : () => setState(() {
                    values.clear();
                    generation++;
                  }),
          ),
        gap,
        if (saved) notice('Tersimpan untuk ${s.name(subject)}.', good: true),
        if (stored) ...[
          hint('Dicatat ${stamp(rows.first.at!, s.data['asOf'])}'),
          const SizedBox(height: 8),
          _recordLines(rows.first),
          primary('Ubah catatan ini', s.busy ? null : () => change(rows.first)),
          const SizedBox(height: 8),
          second(
            'Isi catatan baru',
            s.busy
                ? null
                : () => setState(() {
                    again = true;
                    saved = false;
                  }),
          ),
        ] else if (fields.every((f) => f['optional'] == true))
          hint('Pilih yang ingin dicatat. Butir kosong tetap belum dijawab.'),
        if (!stored)
          for (final f in fields.where(visible)) ...[
            field(f, s.busy),
            if (f['options'] != null) rule,
          ],
        if (!stored) gap,
        if (!stored)
          primary(
            widget.original == null ? 'Simpan laporan' : 'Simpan perubahan',
            !ready || s.busy
                ? null
                : () async {
                    if (await s.change(
                          widget.original == null ? 'record' : 'correct',
                          widget.original != null
                              ? {
                                  'id': widget.original!.id,
                                  'payload': Map.of(values),
                                }
                              : {
                                  'subject': subject,
                                  'component': widget.group['id'],
                                  'payload': Map.of(values),
                                },
                          widget.rev,
                        ) &&
                        mounted) {
                      if (widget.original != null) {
                        if (context.mounted) Navigator.pop(context);
                        return;
                      }
                      setState(() {
                        saved = true;
                        again = false;
                        generation++;
                        values.clear();
                      });
                    }
                  },
            waiting: s.busy ? 'Menyimpan…' : null,
          ),
        if (s.error != null) notice(s.error!),
        if (rows.length > (stored ? 1 : 0)) ...[gap, heading('Riwayat', 19)],
        for (final r in rows.skip(stored ? 1 : 0))
          line(
            Icons.edit_outlined,
            r.brief,
            stamp(r.at!, s.data['asOf']),
            () => panel(
              context,
              spec['title'],
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _recordLines(r),
                  if (widget.original == null)
                    second('Ubah catatan ini', () {
                      Navigator.pop(context);
                      change(r);
                    }),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

Widget _recordLines(Record r) => Column(
  crossAxisAlignment: CrossAxisAlignment.stretch,
  children: [
    for (final item in r.lines) ...[
      hint(item['label']),
      heading(item['value'], 17),
      gap,
    ],
  ],
);
