part of 'destinations.dart';

/// Verified measurements of the selected profile, one list per kind.
Map<String, List<Json>> _curvesOf(Session s) {
  final rows =
      (s.data['entries'] as List? ?? [])
          .cast<Json>()
          .where(
            (e) =>
                (e['subject'] == s.subject ||
                    e['subject'] == 'M-01' && !s.onChild) &&
                e['area'] == 'growth' &&
                e['proof'] != null,
          )
          .toList()
        ..sort((a, b) => a['actual'].compareTo(b['actual']));
  final curves = <String, List<Json>>{};
  for (final e in rows) {
    for (final r in e['rows']) {
      final src = r['source'];
      final measure = src['measure'] ?? src['weight'];
      if (measure == null) continue;
      final key = "${src['metric'] ?? 'Berat badan'} · ${measure['unit']}";
      final points = curves.putIfAbsent(key, () => []);
      final time = DateTime.parse(e['actual']);
      points.add({
        'value': measure['value'],
        'age': src['ageMonths'] ?? src['ageMonth'],
        'date': displayDate(_dayOf(e)),
        'event': e,
        'offset': points.isEmpty
            ? 0
            : time
                  .difference(DateTime.parse(points.first['event']['actual']))
                  .inMinutes,
      });
    }
  }
  return curves;
}

class _ClinicalLog extends StatefulWidget {
  const _ClinicalLog(this.session, {super.key});
  final Session session;
  @override
  State<_ClinicalLog> createState() => _ClinicalLogState();
}

class _ClinicalLogState extends State<_ClinicalLog> {
  String? metric, activeTime;
  String stamp(Json e) =>
      "${e['actual'].substring(8, 10)}/${e['actual'].substring(5, 7)}/${e['actual'].substring(0, 4)}";
  String status(Json e) =>
      e['proof'] == null ? 'Menunggu verifikasi' : 'Diverifikasi Bidan Mira';
  void inspect(Json e) {
    panel(
      context,
      stamp(e),
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          hint(
            "${e['actual'].substring(11, 16).replaceAll(':', '.')} WIB · ${e['site']} · ${widget.session.name(e['subject'])}",
          ),
          heading('dr. Ratih', 19),
          if (e['origin'] == 'cell_review')
            hint(
              'Telaah satu jawaban keluarga · Bukan pengesahan seluruh halaman.',
            ),
          proof(e['proof'] == null ? Proof.waiting : Proof.verified, status(e)),
          for (final row in e['rows']) ...[
            gap,
            heading(row['title'], 18),
            hint('Buku KIA · ${pageName(row['page'])}'),
            gap,
            for (final field in row['lines']) ...[
              hint(field['label']),
              heading(field['value'], 17),
              const SizedBox(height: 12),
            ],
            const Divider(color: blush),
          ],
          hint('Data contoh. Isinya belum ditelaah tenaga kesehatan.'),
        ],
      ),
    );
  }

  Entry eventTile(Json e) {
    final first = e['rows'].first;
    final vaccine = e['area'] == 'vaccines';
    final (:title, :rest, :single) = parts(
      vaccine ? first['lines'][0]['value'] : first['title'],
    );
    return (
      icon: vaccine
          ? Icons.vaccines_outlined
          : single
          ? Icons.fact_check_outlined
          : Icons.assignment_outlined,
      title: title,
      note: rest.isEmpty ? stamp(e) : '$rest\n${stamp(e)}',
      state: e['proof'] == null ? Proof.waiting : Proof.verified,
      status: single ? 'Telaah satu jawaban · ${status(e)}' : status(e),
      open: () => inspect(e),
    );
  }

  /// What is measured. With more than one kind it opens the choice.
  Widget _title(String text, VoidCallback? change, VoidCallback open) =>
      InkWell(
        onTap: change ?? open,
        borderRadius: BorderRadius.circular(18),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(
            children: [
              Expanded(child: hint(text, 15)),
              if (change != null)
                Text('Ganti', style: K.type(14, color: K.active)),
              symbol(
                change == null
                    ? Icons.chevron_right_rounded
                    : Icons.keyboard_arrow_down_rounded,
              ),
            ],
          ),
        ),
      );

  Widget graph(Map<String, List<Json>> curves) {
    final key = curves.containsKey(metric)
        ? metric!
        : curves.containsKey('Berat badan · kg')
        ? 'Berat badan · kg'
        : curves.keys.first;
    final data = curves[key]!;
    final n = data.indexWhere((r) => r['event']['actual'] == activeTime);
    final selected = n < 0 ? data.length - 1 : n;
    final row = data[selected];
    return Panel(
      padding: EdgeInsets.fromLTRB(K.pad(context), 4, K.pad(context), 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _title(
            '${key.split(' · ').first}${selected == data.length - 1 ? ' terakhir' : ''}',
            curves.length == 1
                ? null
                : () => panel(
                    context,
                    'Pengukuran',
                    Column(
                      children: [
                        for (final k in curves.keys)
                          line(
                            k == key
                                ? Icons.check_rounded
                                : Icons.straighten_rounded,
                            k,
                            '',
                            () {
                              Navigator.pop(context);
                              setState(() {
                                metric = k;
                                activeTime = null;
                              });
                            },
                          ),
                      ],
                    ),
                  ),
            () => inspect(row['event']),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Big(
                "${row['value']}".replaceFirst('.', ','),
                K.narrow(context) ? 46 : 58,
                unit: key.split(' · ').last,
                spacing: -1.4,
                height: 1.1,
              ),
            ),
          ),
          hint("${plainDates('${row['date']}')} · ${row['age']} bulan"),
          const SizedBox(height: 2),
          proof(Proof.verified, 'Hanya pengukuran terverifikasi', 13.5),
          if (data.length > 1)
            _Chart(
              data,
              1,
              selected,
              (i) => setState(() => activeTime = data[i]['event']['actual']),
              series: key,
            ),
          const SizedBox(height: 10),
          second('Lihat pengukuran', () => inspect(row['event'])),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.session;
    final log =
        ((s.data['entries'] ?? []) as List)
            .cast<Json>()
            .where(
              (e) =>
                  e['subject'] == s.subject ||
                  e['subject'] == 'M-01' && !s.onChild,
            )
            .toList()
          ..sort((a, b) => a['actual'].compareTo(b['actual']));
    if (log.isEmpty) return const SizedBox.shrink();
    final curves = _curvesOf(s);
    final areas = log.reversed.map((e) => e['area'] as String).toSet();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (curves.isNotEmpty) ...[
          graph(curves),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 12, 8, 14),
            child: hint(
              'Pengukuran aktual menurut tanggal. Tanpa kurva acuan atau klasifikasi otomatis.',
            ),
          ),
        ],
        Panel(
          padding: EdgeInsets.fromLTRB(
            K.pad(context),
            8,
            K.pad(context) - 4,
            8,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              cardTitle('Catatan fasilitas'),
              for (final (i, key) in areas.indexed)
                line(
                  key == 'vaccines'
                      ? Icons.vaccines_outlined
                      : Icons.menu_book_outlined,
                  s.data['registerAreas'][key][1],
                  '${log.where((e) => e['area'] == key).length} catatan · ${displayDate(_dayOf(log.lastWhere((e) => e['area'] == key)))}',
                  () => panel(
                    context,
                    s.data['registerAreas'][key][1],
                    entries([
                      for (final e in log.reversed.where(
                        (e) => e['area'] == key,
                      ))
                        eventTile(e),
                    ]),
                  ),
                  null,
                  i.isOdd,
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
      ],
    );
  }
}
