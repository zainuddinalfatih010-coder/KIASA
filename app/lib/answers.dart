part of 'destinations.dart';

const unchecked = 'Daftar kata ini belum diperiksa tenaga kesehatan.';

/// Never rings anyone. The demo has no code that opens the phone dialer.
void call(BuildContext context) => turn(context, const Dialer());

class Dialer extends StatelessWidget {
  const Dialer({super.key});
  @override
  Widget build(BuildContext context) {
    const ink = Color(0xff1f2a2c), grey = Color(0xfff2f2f2);
    final short = MediaQuery.sizeOf(context).height < 760;
    final row = short ? 52.0 : 74.0;
    return Scaffold(
      backgroundColor: grey,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: ink,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Column(
                          children: [
                            Text(
                              'Simulasi layar telepon HP',
                              textAlign: TextAlign.center,
                              style: K.type(
                                16,
                                color: Colors.white,
                                weight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              'Simulasi demo. Tidak ada yang ditelepon.',
                              textAlign: TextAlign.center,
                              style: K.type(14, color: Colors.white),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(height: short ? 14 : 56),
                      const Big(
                        '119',
                        62,
                        color: ink,
                        align: TextAlign.center,
                        weight: FontWeight.w500,
                      ),
                      Text(
                        'Ambulans',
                        textAlign: TextAlign.center,
                        style: K.type(16, color: ink),
                      ),
                      SizedBox(height: short ? 8 : 24),
                      // A picture of a keypad. Nothing on it can be pressed.
                      ExcludeSemantics(
                        child: Column(
                          children: [
                            for (final keys in ['123', '456', '789', '*0#'])
                              Row(
                                children: [
                                  for (final k in keys.split(''))
                                    Expanded(
                                      child: SizedBox(
                                        height: row,
                                        child: Center(
                                          child: Text(
                                            k,
                                            textScaler: TextScaler.noScaling,
                                            style: K.type(29, color: ink),
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            const SizedBox(height: 10),
                            const CircleAvatar(
                              radius: 33,
                              backgroundColor: Color(0xff1f7a44),
                              child: Icon(
                                Icons.call_outlined,
                                color: Colors.white,
                                size: 28,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Dalam keadaan darurat sungguhan, tutup aplikasi ini dan telepon 119 dari aplikasi telepon di HP.',
                        textAlign: TextAlign.center,
                        style: K.type(14, color: ink),
                      ),
                    ],
                  ),
                ),
                link('Kembali ke Kirana', () => Navigator.pop(context)),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The large button that comes before everything else in an emergency.
Widget emergency(BuildContext context) => Semantics(
  container: true,
  button: true,
  label: 'Telepon ambulans 119',
  excludeSemantics: true,
  onTap: () => call(context),
  child: Column(
    children: [
      Material(
        color: K.help,
        borderRadius: BorderRadius.circular(36),
        child: InkWell(
          onTap: () => call(context),
          borderRadius: BorderRadius.circular(36),
          child: Container(
            constraints: const BoxConstraints(minHeight: 72),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                symbol(Icons.call_outlined, 28, Colors.white),
                const SizedBox(width: 12),
                const Flexible(
                  child: Big('Telepon 119', 22, color: Colors.white),
                ),
              ],
            ),
          ),
        ),
      ),
      const SizedBox(height: 8),
      hint('Ambulans · simulasi demo'),
    ],
  ),
);

/// Always within reach on Kirana's page, whichever profile is open.
Widget help(BuildContext context) => Target(
  'Bantuan darurat 119',
  () => call(context),
  Container(
    width: 62,
    height: 42,
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: .92),
      border: Border.all(color: K.help, width: 1.6),
      borderRadius: BorderRadius.circular(21),
    ),
    padding: const EdgeInsets.symmetric(horizontal: 7),
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        children: [
          symbol(Icons.call_outlined, 16, K.help),
          const SizedBox(width: 4),
          Text(
            '119',
            textScaler: TextScaler.noScaling,
            style: K.type(15.5, color: K.help, weight: FontWeight.w600),
          ),
        ],
      ),
    ),
  ),
);

/// Kirana's answer to one question, built only from her records and Buku KIA.
class Answer extends StatelessWidget {
  const Answer(
    this.s,
    this.reply,
    this.said, {
    required this.book,
    required this.save,
    required this.retry,
    required this.saved,
    this.health,
    super.key,
  });
  final Session s;
  final Reply reply;
  final String said;
  final Future<List<Json>> book;
  final VoidCallback retry;
  final VoidCallback? health;
  final Future<void> Function() save;

  /// null before a press, then whether the service stored it.
  final bool? saved;

  Future<void> _open(BuildContext c, String id) async {
    try {
      final g = (await book).where((g) => g['id'] == id).firstOrNull;
      if (g != null && c.mounted) await turn(c, Sheet(s, g, catalog: book));
    } catch (_) {
      if (c.mounted) {
        await panel(c, 'Buku belum tersedia', hint('Periksa koneksi.'));
      }
    }
  }

  /// A step that really happened, or that found nothing.
  Widget _step(String text, [bool done = true]) => Padding(
    padding: const EdgeInsets.only(left: 7, bottom: 6),
    child: Row(
      children: [
        done
            ? const Tick(9, edge: false)
            : const SizedBox.square(
                dimension: 18,
                child: Icon(
                  Icons.remove_circle_outline_rounded,
                  size: 18,
                  color: K.muted,
                ),
              ),
        const SizedBox(width: 8),
        Expanded(child: hint(text)),
      ],
    ),
  );
  Widget _card(List<Widget> items) => Padding(
    padding: const EdgeInsets.only(top: 6, bottom: 8),
    child: Panel(
      radius: 28,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: items,
      ),
    ),
  );
  static const _split = Padding(
    padding: EdgeInsets.symmetric(vertical: 12),
    child: rule,
  );
  Widget _say(String text) => Text(text, style: K.type(15, color: K.muted));

  List<Widget> _danger(BuildContext c) {
    final pages = {for (final d in reply.signs) d.page};
    return [
      _card([
        const Big('Ini tanda bahaya di Buku KIA.', 25, spacing: -.3),
        const SizedBox(height: 4),
        _say('Jangan tunggu jawaban di sini.'),
        const SizedBox(height: 14),
        emergency(c),
      ]),
      for (final p in pages)
        _card([
          hint('Buku KIA, hlm. ${p.number} · ${p.title}'),
          const SizedBox(height: 6),
          for (final d in reply.signs)
            if (d.page == p)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  '“${d.text}”',
                  style: K.type(18, weight: FontWeight.w600),
                ),
              ),
          Text(p.action, style: K.type(15)),
          _split,
          line(
            Icons.menu_book_outlined,
            'Buka hlm. ${p.number}',
            '',
            () => _open(c, p.id),
          ),
        ]),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 7),
        child: hint(unchecked, 13),
      ),
    ];
  }

  Widget _topics(
    BuildContext c, {
    required bool quiet,
  }) => FutureBuilder<List<Json>>(
    future: book,
    builder: (c, snap) {
      if (snap.hasError) {
        return quiet
            ? const SizedBox.shrink()
            : _card([
                const Big('Buku KIA belum terbuka.', 22),
                const SizedBox(height: 4),
                _say('Periksa koneksi, lalu coba lagi.'),
                const SizedBox(height: 8),
                second('Coba lagi', retry),
              ]);
      }
      if (!snap.hasData) {
        return Padding(
          padding: const EdgeInsets.all(12),
          child: working('Membuka Buku KIA…'),
        );
      }
      final found = lookup(snap.data!, said, most: quiet ? 2 : 3);
      if (found.isEmpty) {
        return quiet
            ? const SizedBox.shrink()
            : Column(
                children: [
                  _step('Mencari di Buku KIA', false),
                  _card([
                    const Big('Belum ketemu di Buku KIA.', 22),
                    const SizedBox(height: 4),
                    _say(
                      'Aku tidak mau menebak. Coba kata lain, atau tanyakan saat $visitWord.',
                    ),
                    const SizedBox(height: 8),
                    second('Buka daftar isi', () => openBook(c, s)),
                  ]),
                ],
              );
      }
      return Column(
        children: [
          if (!quiet) ...[
            _step('Mencari di Buku KIA'),
            _step(
              'Ketemu di ${pageList({for (final g in found) '${g['page']}'})}',
            ),
          ],
          _card([
            Big(quiet ? 'Di Buku KIA' : 'Ada di Buku KIA', quiet ? 18 : 22),
            for (final (i, g) in found.indexed)
              line(
                Icons.menu_book_outlined,
                g['title'],
                '${sentence(pageName(g['page']))} · ${g['stage']}',
                () => turn(c, Sheet(s, g, catalog: book)),
                null,
                i.isOdd,
              ),
          ]),
        ],
      );
    },
  );

  String get visitWord => s.scheduled
      ? 'kontrol ${shortDate(s.appointment.local)}'
      : 'kontrol berikutnya';

  List<Widget> _pressure() {
    final own = s.records
        .where((r) => r.subject == 'P-02' && r.component == 'self-pressure')
        .lastOrNull;
    final last = lastPressure(s);
    return [
      _step('Membuka catatan tekanan darah'),
      _card([
        if (last == null)
          const Big('Belum ada catatan tekanan darah.', 22)
        else ...[
          _say('Tekanan darah terakhirmu'),
          Big(
            '${last.bp['systolic']}/${last.bp['diastolic']}',
            48,
            unit: 'mmHg',
            spacing: -1,
          ),
          hint('${last.date} · ${last.source}', 14.5),
        ],
        if (own != null)
          line(
            Mark.heart,
            '${own.payload['systolic']}/${own.payload['diastolic']} mmHg',
            'Laporan mandiri${own.at == null ? '' : ' · ${stamp(own.at!, s.data['asOf'])}'}',
          ),
        _split,
        hint('Artinya tidak kunilai di sini. Tanyakan saat $visitWord.', 14.5),
        if (health != null) ...[
          const SizedBox(height: 6),
          second('Buka Kesehatan', health),
        ],
      ]),
    ];
  }

  List<Widget> _record() => [
    _step(
      saved == true
          ? 'Menyimpan laporan mandiri'
          : 'Menyiapkan laporan mandiri',
    ),
    _card([
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        children: [
          Big(
            saved == true
                ? 'Laporan tersimpan'
                : saved == false
                ? 'Belum tersimpan'
                : 'Simpan laporan ini?',
            18.5,
          ),
          if (saved == true)
            const Pill('Tersimpan', good: true)
          else
            const Pill('Belum disimpan'),
        ],
      ),
      Big('${reply.upper}/${reply.lower}', 48, unit: 'mmHg', spacing: -1),
      hint('Laporan mandiri · belum diverifikasi', 14.5),
      hint(
        'Dilihat petugas Puskesmas Melati sesuai izin berbagi. Angkanya tidak kunilai.',
        14.5,
      ),
      if (saved == false && s.error != null) notice(s.error!),
      if (saved != true) ...[
        const SizedBox(height: 6),
        primary(
          'Simpan laporan',
          s.busy ? null : save,
          waiting: s.operation == 'record' ? 'Menyimpan…' : null,
        ),
      ],
    ]),
  ];

  List<Widget> _waiting() {
    final (title, note) = switch (s.signal) {
      Signal.obstacle => (
        'Kendala belum ditindaklanjuti.',
        'Kusiapkan rencana pengganti, kamu tinggal cek.',
      ),
      Signal.plan => (
        'Belum ada rencana.',
        'Kontrol tetap ${visitLine(s.appointment)}.',
      ),
      Signal.approval => (
        'Usulan menunggu persetujuanmu.',
        'Belum ada tugas yang dijalankan.',
      ),
      Signal.proof => (
        'Laporan hadir menunggu verifikasi.',
        'Petugas Puskesmas Melati yang memeriksa.',
      ),
      null => ('Tidak ada yang menunggu.', 'Belum ada hal baru untukmu.'),
    };
    return [
      _step('Memeriksa rencana dan laporan'),
      _card([Big(title, 22), const SizedBox(height: 4), _say(note)]),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final items = switch (reply.kind) {
      Ask.danger => _danger(context),
      Ask.ambulance => [
        _card([
          const Big('Butuh bantuan sekarang?', 25, spacing: -.3),
          const SizedBox(height: 14),
          emergency(context),
          _split,
          Text(
            'Kalau tidak bisa menelepon, segera ke Puskesmas atau rumah sakit terdekat.',
            style: K.type(15),
          ),
        ]),
      ],
      Ask.unsure => [
        _card([
          const Big('Aku tidak bisa menilai keluhan.', 25, spacing: -.3),
          const SizedBox(height: 4),
          _say(
            'Itu bukan berarti aman. Hubungi bidan atau Puskesmas. Kalau terasa gawat, telepon 119.',
          ),
          const SizedBox(height: 14),
          emergency(context),
        ]),
        _topics(context, quiet: true),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 7),
          child: hint(unchecked, 13),
        ),
      ],
      Ask.pressure => _pressure(),
      Ask.record || Ask.amount when s.own && !s.pregnant => [
        _card([
          const Big('Belum bisa kucatat.', 22),
          const SizedBox(height: 4),
          _say(
            'Tekanan darah dicatat di kehamilan yang sedang berjalan. Kehamilan bisa ditambahkan dari Profil.',
          ),
        ]),
      ],
      Ask.record => _record(),
      Ask.amount => [
        _card([
          const Big('Berapa angka di alatmu?', 22),
          const SizedBox(height: 4),
          _say(
            'Ketik tekanan darahnya seperti ini: 120/80. Kamu cek lagi sebelum disimpan. Yang lain belum bisa kucatat di sini.',
          ),
        ]),
      ],
      Ask.visit => [
        _step('Membuka jadwal kontrol'),
        _card([
          Big(
            s.scheduled ? 'Kontrol berikutnya' : 'Belum ada jadwal kontrol',
            22,
          ),
          const SizedBox(height: 4),
          if (s.scheduled)
            appointmentTile(context, s)
          else
            hint(s.booking, 14.5),
          hint('Aku tidak bisa mengubah jadwal fasilitas.', 14.5),
        ]),
      ],
      Ask.open => _waiting(),
      Ask.plan || Ask.passport => const <Widget>[],
      Ask.book => [_topics(context, quiet: false)],
    };
    return Semantics(
      liveRegion: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 26),
          Align(
            alignment: Alignment.centerRight,
            child: Container(
              constraints: BoxConstraints(maxWidth: K.column(context) * .78),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
              decoration: const BoxDecoration(
                color: K.active,
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(22),
                  topRight: Radius.circular(22),
                  bottomLeft: Radius.circular(22),
                  bottomRight: Radius.circular(7),
                ),
              ),
              child: Text(said, style: K.type(16, color: Colors.white)),
            ),
          ),
          const SizedBox(height: 14),
          ...items,
        ],
      ),
    );
  }
}
