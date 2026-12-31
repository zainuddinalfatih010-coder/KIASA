import 'dart:async';
import 'dart:convert' show jsonDecode;
import 'dart:math' as math;

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:material_ui/material_ui.dart';

import 'ask.dart' hide Json;
import 'calendar.dart' show months, weekdays;
import 'growth_data.dart';
import 'kelopak.dart';
import 'petal_dock.dart';
import 'session.dart';
import 'timeline.dart' show TabPanel;
import 'turns.dart';
import 'warm.dart';
import 'save_passport.dart'
    if (dart.library.js_interop) 'save_passport_web.dart';
part 'journey.dart';
part 'home.dart';
part 'growth.dart';
part 'surfaces.dart';
part 'plans.dart';
part 'answers.dart';
part 'journal.dart';
part 'clinical_log.dart';
part 'publication.dart';
part 'family_form.dart';
part 'sign_in.dart';
part 'begin.dart';

class Destinations extends StatelessWidget {
  const Destinations(this.s, this.index, this.go, {super.key});
  final Session s;
  final int index;
  final ValueChanged<int> go;
  @override
  Widget build(BuildContext context) => switch (index) {
    2 => Kirana(s, () => go(0), health: () => go(3), profile: () => go(4)),
    3 => Journal(s),
    _ => Profile(s),
  };
}

/// Dimas sees one travel task and nothing about the visit.
class Family extends StatelessWidget {
  const Family(this.s, {super.key});
  final Session s;
  @override
  Widget build(BuildContext context) {
    final t = s.data['task'], sent = s.data['reported'] == true;
    final small = K.narrow(context) || MediaQuery.sizeOf(context).height < 640;
    final radius = small ? 58.0 : 84.0, top = small ? 6.0 : 26.0;
    return Scaffold(
      body: Ground(
        centre: Offset(K.column(context) / 2, 62 + top + radius),
        radius: radius,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: K.edge(context)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 14),
              Row(
                children: [
                  const SizedBox(width: 4),
                  Image.asset(
                    '${K.folder}wordmark.webp',
                    width: 113,
                    height: 33,
                    semanticLabel: 'Kiasa',
                  ),
                  const Spacer(),
                  link('Keluar', s.logout),
                ],
              ),
              // The card covers the lower edge of the bubble.
              SizedBox(
                height: top + radius * 2 - 26,
                child: OverflowBox(
                  alignment: Alignment.topCenter,
                  maxHeight: double.infinity,
                  child: Padding(
                    padding: EdgeInsets.only(top: top),
                    child: Picture(Art.dimas, radius, tone: Tone.rose),
                  ),
                ),
              ),
              Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 6),
                    const Big(
                      'Tugas Dimas',
                      27,
                      spacing: -.3,
                      align: TextAlign.center,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Hanya tugas perjalanan yang disetujui Sari.',
                      textAlign: TextAlign.center,
                      style: K.type(14.5, color: K.muted, height: 1.32),
                    ),
                    const SizedBox(height: 14),
                    Container(height: 1.4, color: const Color(0xfff3e2d8)),
                    const SizedBox(height: 10),
                    if (t == null)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Text(
                          s.visiting
                              ? 'Belum ada tugas. Sari menyetujui rencananya dulu, lalu tugas Dimas tampil di sini.'
                              : 'Tidak ada tugas yang dibagikan.',
                          textAlign: TextAlign.center,
                          style: K.type(16),
                        ),
                      )
                    else ...[
                      line(
                        Disc.person('Dimas', done: sent, word: 'Dilaporkan'),
                        actionNames[t['action']]!,
                        'Koordinasi perjalanan',
                      ),
                      const SizedBox(height: 10),
                      _Report(sent, s),
                    ],
                    if (s.error != null) notice(s.error!),
                    const SizedBox(height: 8),
                    if (t == null && !s.visiting)
                      line(
                        Icons.notifications_none_rounded,
                        'Tugas muncul sendiri',
                        'Biarkan halaman ini terbuka, tidak perlu masuk lagi.',
                      ),
                    line(
                      Icons.lock_outline_rounded,
                      'Catatan kesehatan tetap pribadi',
                      'Yang dibagikan ke sini hanya tugas perjalananmu.',
                    ),
                    if (s.visiting) ...[
                      const SizedBox(height: 6),
                      t == null
                          ? primary('Buka sebagai Sari', () => s.swap('contoh'))
                          : link('Buka sebagai Sari', () => s.swap('contoh')),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}

/// The button becomes a green tick once the server has the report.
class _Report extends StatelessWidget {
  const _Report(this.sent, this.s);
  final bool sent;
  final Session s;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    duration: K.motion(context, 560),
    tween: Tween(end: sent ? 560 : 0),
    builder: (context, at, _) => !sent
        ? primary(
            'Sudah saya cek',
            s.busy ? null : () => s.change('helperReport'),
            waiting: s.busy ? 'Mengirim…' : null,
          )
        : Column(
            children: [
              _Approved(at, 'Pemeriksaan kendaraan dilaporkan.'),
              ExcludeSemantics(
                child: Text(
                  'Pemeriksaan kendaraan dilaporkan.',
                  textAlign: TextAlign.center,
                  style: K.type(15, color: K.green, weight: FontWeight.w600),
                ),
              ),
            ],
          ),
  );
}

Future<void> restart(BuildContext context, Session s) async {
  final ok = await panel<bool>(
    context,
    s.own ? 'Kosongkan akun contoh?' : 'Mulai ulang demo?',
    Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        hint(
          s.own
              ? 'Isian dan catatan di akun Ibu baru dihapus, lalu kamu mulai dari pertanyaan pertama. Data Sari tidak berubah.'
              : s.code != null
              ? 'Rencana, catatan dan izin di salinanmu kembali ke awal. Kode kliniknya tetap sama, dan petugas perlu masuk kembali.'
              : 'Rencana, catatan, dan izin contoh kembali ke awal untuk semua pengguna demo. Petugas dan Dimas perlu masuk kembali.',
        ),
        gap,
        primary(
          s.own ? 'Kosongkan' : 'Mulai ulang',
          () => Navigator.pop(context, true),
        ),
        link('Batal', () => Navigator.pop(context, false)),
      ],
    ),
  );
  if (ok == true && context.mounted) await s.change('reset');
}

class Profile extends StatelessWidget {
  const Profile(this.s, {super.key});
  final Session s;
  @override
  Widget build(BuildContext context) {
    final d = s.data;
    final child = s.onChild, past = s.subject == 'P-01';
    void guide() => openBook(context, s);
    void permissions() => panel(
      context,
      'Izin berbagi',
      ListenableBuilder(
        listenable: s,
        builder: (c, _) {
          if (s.current == null) return const SizedBox.shrink();
          final now = s.data;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              hint(
                'Data contoh. Izin dapat dicabut kapan saja. Perubahan membatalkan usulan yang belum disetujui.',
              ),
              line(
                Icons.history_rounded,
                'Riwayat akses dan izin',
                'Siapa yang membuka data dan apa yang berubah',
                () => turn(context, _History(s, s.subject, privacy: true)),
              ),
              hint(
                'Melati · dr. Ratih dan Bidan Mira. Dimas hanya menerima tugas yang disetujui.',
              ),
              for (final k in [
                'consent',
                if (now['consent'] == true) 'ancScope',
                'family',
              ])
                MergeSemantics(
                  child: Row(
                    children: [
                      Expanded(
                        child: line(
                          k == 'family'
                              ? Disc.person('Dimas', radius: 23)
                              : k == 'ancScope'
                              ? Icons.assignment_outlined
                              : Icons.local_hospital_outlined,
                          k == 'family'
                              ? 'Dimas'
                              : k == 'ancScope'
                              ? 'Rincian pemeriksaan'
                              : 'Puskesmas Melati',
                          k == 'family'
                              ? 'Tugas perjalanan yang disetujui'
                              : k == 'ancScope'
                              ? 'Pengukuran, janin, layanan, Hb dan protein urin. Petugas perlu masuk kembali.'
                              : 'Kunjungan, tekanan darah & koordinasi',
                        ),
                      ),
                      Switch.adaptive(
                        value: now[k] == true,
                        activeThumbColor: Colors.white,
                        activeTrackColor: K.green,
                        onChanged: s.busy
                            ? null
                            : (v) => s.change('consent', {
                                'key': k,
                                'enabled': v,
                              }, now['rev']),
                      ),
                    ],
                  ),
                ),
              if (now['consent'] == true && now['registerAreas'] != null) ...[
                gap,
                heading('Buku KIA · Melati', 19),
                hint(
                  'Izin terpisah untuk mencatat dan memeriksa data. Petugas harus masuk kembali setelah perubahan.',
                ),
                if ((now['registerAssigned'] as List?)?.isEmpty == true)
                  hint('Belum ada penugasan untuk catatan tambahan.'),
                for (final item in (now['registerAreas'] as Json).entries)
                  if (now['registerAssigned']?.contains(item.key) == true ||
                      now['permissions'][item.key] == true)
                    MergeSemantics(
                      child: Row(
                        children: [
                          Expanded(
                            child: line(
                              Icons.lock_outline,
                              item.value[1],
                              "${item.value[0]} · ${item.value[2]}",
                            ),
                          ),
                          Switch.adaptive(
                            value: now['permissions'][item.key] == true,
                            activeThumbColor: Colors.white,
                            activeTrackColor: K.green,
                            onChanged: s.busy
                                ? null
                                : (v) => s.change('permission', {
                                    'key': item.key,
                                    'enabled': v,
                                  }, now['rev']),
                          ),
                        ],
                      ),
                    ),
              ],
              if (s.busy) working('Memperbarui izin…'),
              if (s.error != null) notice(s.error!),
            ],
          );
        },
      ),
    );
    final facility = d['consent'] == true, family = d['family'] == true;
    final areas = (d['permissions'] as Map? ?? {}).values
        .where((v) => v == true)
        .length;
    final subjects = [
      if (s.own)
        for (final p in s.subjects)
          if (p['kind'] != 'mother')
            (p['id'] as String, s.name(p['id']), ageOf(s, p['id'])),
      if (!s.own) ...[
        ('P-02', 'Kehamilan kedua', weeksOf(s.age)),
        ('C-01', s.name('C-01'), ageOf(s, 'C-01')),
        ('P-01', 'Kehamilan pertama', 'Riwayat'),
      ],
    ];
    void add(String part) => turn(context, Begin(s, edit: part));
    final shown = subjects.firstWhere((e) => e.$1 == s.subject);
    final small = K.narrow(context);
    final inside = EdgeInsets.fromLTRB(
      K.pad(context),
      8,
      K.pad(context) - 4,
      10,
    );
    return garden(context, Scene.person, [
      const SizedBox(height: 10),
      Row(
        children: [
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                heading(d['name'], 29),
                hint(
                  d['age'] == null
                      ? 'Akun contoh, datanya karangan'
                      : 'Ibu · ${d['age']} tahun',
                  15,
                ),
              ],
            ),
          ),
          const Picture(Art.ibu, 25),
        ],
      ),
      const SizedBox(height: 14),
      Panel(
        padding: EdgeInsets.fromLTRB(K.pad(context), 18, K.pad(context), 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            swap(
              context,
              shown.$1,
              Row(
                children: [
                  Carried(shown.$1, portrait(s, shown.$1, small ? 76 : 104)),
                  SizedBox(width: small ? 12 : 18),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Sedang dilihat',
                                style: K.type(14, color: K.active),
                              ),
                            ),
                            // Only what she filled in herself can be changed.
                            if (s.own)
                              Target(
                                'Ubah ${shown.$2}',
                                () => add(shown.$1),
                                Text(
                                  'Ubah',
                                  style: K.type(
                                    14.5,
                                    color: K.active,
                                    weight: FontWeight.w600,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        Big(shown.$2, 24, under: 15, spacing: -.2),
                        hint(shown.$3, 15),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            for (final (id, name, note) in subjects)
              if (id != s.subject) ...[
                rule,
                Target(
                  'Lihat $name, $note',
                  () => s.selectSubject(id),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    child: Row(
                      children: [
                        Carried(id, portrait(s, id, 48)),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                name,
                                style: K.type(17.5, weight: FontWeight.w600),
                              ),
                              hint(note),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          constraints: const BoxConstraints(minHeight: 36),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: K.peach,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Center(
                            widthFactor: 1,
                            heightFactor: 1,
                            child: Text(
                              'Lihat',
                              style: K.type(
                                14.5,
                                color: K.active,
                                weight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            if (s.own) ...[
              rule,
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 18,
                children: [
                  if (s.children.length < 6)
                    link('Tambah anak', () => add('anak')),
                  if (!s.pregnant) link('Tambah kehamilan', () => add('hamil')),
                ],
              ),
            ],
            rule,
            const SizedBox(height: 10),
            Text(
              child ? 'Ilustrasi, bukan foto' : 'Ilustrasi, bukan acuan medis',
              textAlign: TextAlign.center,
              style: K.type(13, color: K.muted),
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
            cardTitle('Izin berbagi', 'Atur', permissions),
            line(
              Icons.local_hospital_outlined,
              'Puskesmas Melati',
              facility
                  ? 'Kunjungan dan tekanan darah${areas > 0 ? ' · $areas izin Buku KIA' : ''}'
                  : 'Tidak dapat membuka data',
              permissions,
              facility ? 'Aktif' : 'Ditutup',
            ),
            line(
              Disc.person('Dimas', radius: 23),
              'Dimas',
              family ? 'Hanya tugas yang kamu setujui' : 'Tidak menerima tugas',
              permissions,
              family ? 'Aktif' : 'Ditutup',
            ),
            if (s.code case final code?)
              line(
                Icons.key_outlined,
                'Kode klinik $code',
                'Petugas memasukkannya di Care Monitor untuk membuka ${s.own ? 'akun' : 'salinan'} ini. Sandi petugas tetap diperlukan.',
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
            cardTitle('Privasi dan catatan'),
            line(
              Icons.history_rounded,
              'Riwayat akses',
              'Siapa yang membuka data',
              () => turn(context, _History(s, s.subject, privacy: true)),
            ),
            line(
              Icons.edit_outlined,
              'Jurnal ibu',
              'Catatan pribadi',
              () => turn(context, _History(s, 'M-01')),
              null,
              true,
            ),
            line(
              Icons.menu_book_outlined,
              'Panduan Buku KIA',
              child
                  ? 'Tumbuh kembang'
                  : past
                  ? 'Persalinan dan nifas'
                  : 'Kehamilan',
              guide,
            ),
          ],
        ),
      ),
      const SizedBox(height: 6),
      Wrap(
        alignment: WrapAlignment.center,
        spacing: 24,
        children: [
          link('Lisensi', () => licences(context)),
          if (d['demo'] == true)
            link(
              s.own ? 'Mulai dari awal' : 'Mulai ulang demo',
              s.busy ? null : () => restart(context, s),
            ),
          link('Keluar', s.logout),
        ],
      ),
    ]);
  }
}
