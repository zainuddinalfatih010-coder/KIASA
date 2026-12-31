/// What Kirana does with a typed question. Fixed rules, matched on the phone.
/// Nothing typed here is sent to a model or to the service.
library;

typedef Json = Map<String, dynamic>;

/// A page of Buku KIA that lists danger signs. Every sentence is copied from it.
class Page {
  const Page(this.id, this.number, this.title, this.action, this.child);
  final String id, number, title, action;
  final bool child;
}

const _hospital =
    'Jika mengalami tanda bahaya pada masa kehamilan, segera bawa ibu hamil periksa ke Puskesmas/Rumah Sakit.';
const _carer =
    'Jika bayi mengalami tanda bahaya, segera periksa ke bidan/dokter/perawat.';
const _second = Page(
  'K24-017-01',
  '17',
  'Tanda Bahaya Pada Trimester 2',
  _hospital,
  false,
);
const _first = Page(
  'K24-008-01',
  '8',
  'Tanda Bahaya Pada Trimester 1',
  _hospital,
  false,
);
const _third = Page(
  'K24-020-01',
  '20',
  'Tanda Bahaya Pada Trimester 3',
  _hospital,
  false,
);
const _birth = Page(
  'K24-023-01',
  '23',
  'Tanda Bahaya Pada Proses Melahirkan',
  'Jika mengalami tanda bahaya pada proses melahirkan, petugas kesehatan segera rujuk ibu ke Rumah Sakit.',
  false,
);
const _after = Page(
  'K24-027-01',
  '27',
  'Tanda Bahaya Pada Ibu Setelah Melahirkan (Nifas)',
  'Jika mengalami tanda bahaya pada masa setelah melahirkan, segera bawa ibu periksa ke Puskesmas/Rumah Sakit.',
  false,
);
const _newborn = Page(
  'K24-041-01',
  '41',
  'Tanda Bahaya Pada Bayi Umur 0 - 28 Hari',
  _carer,
  true,
);
const _toddler = Page(
  'K24-051-01',
  '51',
  'Tanda Bahaya Pada Balita 29 hari – 5 tahun',
  _carer,
  true,
);

/// One printed sign and the words that open it.
///
/// BELUM DIPERIKSA TENAGA KESEHATAN: the trigger words are a proposal by the
/// team. Too many matches is accepted, a missed one is not.
/// "a+b" needs both parts, in any order.
class Sign {
  const Sign(this.page, this.text, this.words);
  final Page page;
  final String text;
  final List<String> words;
}

const _head = ['sakit+kepala', 'nyeri+kepala', 'pusing', 'pening', 'kliyengan'];
const _sight = [
  'kabur',
  'buram',
  'kunang kunang',
  'pandangan+gelap',
  'tidak bisa lihat',
];
const _bleed = [
  'perdarahan',
  'pendarahan',
  'berdarah',
  'keluar darah',
  'darah keluar',
  'keluar+darah',
  'ada darah',
  'darah segar',
  'flek',
  'ngeflek',
  'bercak',
];
const _belly = [
  'nyeri+perut',
  'sakit+perut',
  'perut+kram',
  'perut+keram',
  'perut+melilit',
  'mules',
  'mulas',
];
const _pee = [
  'sakit+kencing',
  'nyeri+kencing',
  'perih+kencing',
  'sakit+pipis',
  'nyeri+pipis',
  'perih+pipis',
  'anyang',
  'keputihan',
  'gatal+kemaluan',
  'gatal+vagina',
  'gatal+miss v',
];
const _breath = [
  'sesak',
  'napas+pendek',
  'napas+susah',
  'napas+sulit',
  'napas+berat',
  'napas+cepat',
  'napas+tidak',
  'ngos ngosan',
  'megap megap',
];
const _heart = ['berdebar', 'dada+sakit', 'dada+nyeri', 'dada+sesak'];
const _fever = [
  'demam',
  'panas+tinggi',
  'panas+badan',
  'panas+anak',
  'panas+bayi',
  'panas+aruna',
  'meriang',
  'menggigil',
];
const _fit = ['kejang', 'step'];
const _diarrhoea = ['diare', 'mencret', 'berak air', 'bab+cair'];

const signs = [
  Sign(_second, 'Pusing/sakit kepala berat', _head),
  Sign(_second, 'Pandangan kabur', _sight),
  Sign(_second, 'Muntah darah', ['muntah+darah']),
  Sign(_second, 'Perdarahan', _bleed),
  Sign(_second, 'Nyeri perut hebat', _belly),
  Sign(_second, 'Napas pendek dan jantung berdebar kencang', [
    ..._breath,
    ..._heart,
  ]),
  Sign(_second, 'Demam Tinggi', _fever),
  Sign(
    _second,
    'Perdarahan atau keluar cairan dari jalan lahir yang sangat banyak atau berbau',
    ['keluar+cairan', 'keluar air', 'rembes', 'merembes'],
  ),
  Sign(
    _second,
    'Sakit saat kencing atau keluar keputihan atau gatal di daerah kemaluan',
    _pee,
  ),
  Sign(_first, 'Mual dan muntah hebat', [
    'mual+muntah',
    'muntah+terus',
    'muntah+hebat',
    'muntah+parah',
    'mual+hebat',
    'mual+parah',
    'muntah muntah',
  ]),
  Sign(_third, 'Ketuban pecah namun tidak ada kontraksi', ['ketuban']),
  Sign(_third, 'Gerakan bayi tidak ada/kurang dari 10 kali dalam 12 jam', [
    'gerak+tidak',
    'gerak+kurang',
    'gerak+jarang',
    'gerak+berhenti',
    'gerak+hilang',
    'gerak+lemah',
    'gerak+sedikit',
  ]),
  Sign(_birth, 'Ibu mengalami kejang', _fit),
  Sign(_birth, 'Tali pusat atau tangan bayi keluar dari jalan lahir', [
    'tali pusat+keluar',
    'tangan bayi+keluar',
    'ari ari+keluar',
  ]),
  Sign(_birth, 'Air ketuban hijau dan berbau', [
    'ketuban+hijau',
    'ketuban+bau',
    'ketuban+berbau',
  ]),
  Sign(_birth, 'Ibu tidak kuat mengejan', ['mengejan', 'ngeden']),
  Sign(
    _after,
    'Nyeri ulu hati, mual muntah, sakit kepala, pandangan kabur, kejang dengan atau tanpa bengkak pada kaki, tangan dan wajah',
    [
      'ulu hati',
      'bengkak+kaki',
      'bengkak+tangan',
      'bengkak+wajah',
      'bengkak+muka',
    ],
  ),
  Sign(_after, 'Payudara bengkak, merah disertai rasa sakit', [
    'payudara+sakit',
    'payudara+nyeri',
    'payudara+bengkak',
    'payudara+merah',
  ]),
  Sign(
    _after,
    'Ibu terlihat sedih, murung dan menangis tanpa sebab (depresi)',
    [
      'depresi',
      'murung',
      'sedih',
      'menangis+terus',
      'menangis+sebab',
      'nangis+terus',
    ],
  ),
  Sign(_toddler, 'Kejang', _fit),
  Sign(_toddler, 'Sesak napas', _breath),
  Sign(_toddler, 'Pendarahan di hidung/kulit/BAB', [
    ..._bleed,
    'bab+darah',
    'tinja+darah',
    'berak+darah',
    'mimisan',
    'muntah+darah',
  ]),
  Sign(_toddler, 'Tampak biru (sianosis)', ['biru']),
  Sign(_toddler, 'Demam/panas tinggi', _fever),
  Sign(_toddler, 'Muntah-muntah', ['muntah']),
  Sign(_toddler, 'Diare', _diarrhoea),
  Sign(_toddler, 'Tidak bisa minum', [
    'tidak bisa minum',
    'tidak mau minum',
    'susah minum',
    'sulit minum',
  ]),
  Sign(_toddler, 'Pembengkakan yang nyeri di belakang telinga', [
    'bengkak+telinga',
  ]),
  Sign(_newborn, 'Kulit dan mata kuning', ['kuning']),
  Sign(_newborn, 'Lemah', ['lemah', 'lemas', 'lemes', 'lunglai']),
  Sign(_newborn, 'Dingin', ['dingin']),
  Sign(_newborn, 'Menangis atau merintih terus menerus', [
    'merintih',
    'menangis+terus',
    'nangis+terus',
    'rewel+terus',
  ]),
  Sign(_newborn, 'Tidak mau menyusu', [
    'tidak mau menyusu',
    'tidak mau nyusu',
    'tidak mau nenen',
    'tidak mau asi',
    'susah menyusu',
    'susah nyusu',
  ]),
  Sign(_newborn, 'Tali pusat kemerahan sampai dinding perut, berbau bernanah', [
    'tali pusat+merah',
    'tali pusat+bau',
    'tali pusat+nanah',
    'pusar+merah',
    'pusar+bau',
    'pusar+nanah',
  ]),
  Sign(_newborn, 'Tinja bayi saat buang air besar berwarna pucat', [
    'tinja+pucat',
    'bab+pucat',
  ]),
];

/// Not on a page the app holds, so the call button is shown without a quote.
const _urgent = [
  'pingsan',
  'tidak sadar',
  'tersedak',
  'tenggelam',
  'kecelakaan',
  'keracunan',
  'biru',
  'bunuh diri',
  'ingin mati',
  'mau mati',
  'menyakiti diri',
  'akhiri hidup',
];
const _call = [
  'ambulan',
  'ambulans',
  'darurat',
  'tanda bahaya',
  'gawat',
  'igd',
  'ugd',
  'tolong',
];

/// Complaints Kirana cannot place. Never answered as safe.
const _complaint = [
  'sakit',
  'nyeri',
  'perih',
  'mual',
  'muntah',
  'batuk',
  'pilek',
  'flu',
  'diare',
  'mencret',
  'sembelit',
  'lemas',
  'lemes',
  'lemah',
  'lelah',
  'capek',
  'gatal',
  'ruam',
  'bengkak',
  'kram',
  'keram',
  'kontraksi',
  'kenceng',
  'panas',
  'dingin',
  'kuning',
  'pucat',
  'jantung',
  'dada',
  'cemas',
  'takut',
  'stres',
  'jatuh',
  'kepleset',
  'terpeleset',
  'terbentur',
  'luka',
  'infeksi',
  'nanah',
  'bau',
  'keluhan',
  'tidak enak badan',
  'tidak enak',
  'tidak nyaman',
  'susah tidur',
  'sulit tidur',
  'tidak bisa tidur',
  'tidak bisa',
  'tidak mau makan',
  'kesemutan',
  'gemetar',
  'keringat dingin',
  'benjolan',
  'alergi',
  'rewel',
];

const _short = {
  'gak': 'tidak', 'ga': 'tidak', 'gk': 'tidak', 'nggak': 'tidak', //
  'ngga': 'tidak', 'enggak': 'tidak', 'engga': 'tidak', 'kagak': 'tidak',
  'tdk': 'tidak', 'tak': 'tidak', 'gabisa': 'tidak bisa',
  'gbs': 'tidak bisa', 'gamau': 'tidak mau', 'nafas': 'napas',
  'bernapas': 'napas', 'bernafas': 'napas', 'napasnya': 'napas',
  'nafasnya': 'napas', 'skt': 'sakit', 'prt': 'perut', 'bb': 'berat badan',
  'td': 'tekanan darah', 'dr': 'dari', 'yg': 'yang', 'brp': 'berapa',
  'kpn': 'kapan', 'pap': 'bab', 'pup': 'bab', 'eek': 'bab', 'nge': '',
  'dadaku': 'dada', 'baby': 'bayi', 'paspor': 'passport',
};
const _numerals = {'1': 'i', '2': 'ii', '3': 'iii'};
const _spelled = {
  'satu': 'i', 'pertama': 'i', 'dua': 'ii', 'kedua': 'ii', //
  'tiga': 'iii', 'ketiga': 'iii',
};

/// Lower case words only, common short forms written out.
String plain(String text) {
  final words = text
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
      .trim()
      .split(' ')
      .map((w) => _short[w] ?? w)
      .where((w) => w.isNotEmpty)
      .join(' ')
      .split(' ');
  for (var i = 1; i < words.length; i++) {
    if (words[i - 1] == 'trimester') {
      words[i] = _numerals[words[i]] ?? _spelled[words[i]] ?? words[i];
    }
  }
  return words.join(' ');
}

const _suffix = r'(?:ku|mu|nya|an|kan|in)*';

/// A phrase matches whole words, with the usual endings.
bool _has(String text, String words) => words
    .split('+')
    .every(
      (w) => RegExp(
        '(?:^| )${w == 'gerak' ? '(?:ber|ge|per)?' : ''}$w$_suffix(?= |\$)',
      ).hasMatch(text),
    );
bool _any(String text, Iterable<String> all) => all.any((w) => _has(text, w));

enum Ask {
  danger,
  ambulance,
  unsure,
  pressure,
  record,
  amount,
  visit,
  open,
  plan,
  passport,
  book,
}

class Reply {
  const Reply(this.kind, {this.signs = const [], this.upper, this.lower});
  final Ask kind;
  final List<Sign> signs;
  final int? upper, lower;
}

const _young = [
  'anak', 'aruna', 'balita', 'bayi', 'adek', 'adik', 'dedek', 'dede', //
  'si kecil', 'newborn',
];
const _inside = ['janin', 'kandungan', 'dalam perut', 'di perut', 'hamil'];
const _self = [
  'aku', 'saya', 'ibu', 'sari', 'bunda', 'gue', 'gw', 'badanku', 'tubuhku', //
  'kepalaku', 'perutku', 'kakiku', 'tanganku', 'dadaku', 'mataku',
  'punggungku', 'payudaraku', 'ketubanku', 'napasku', 'jantungku',
];

/// Every printed sign that these words may be about, most fitting first.
List<Sign> dangers(String text, {bool child = false}) {
  final t = plain(text).replaceAll('tekanan darah', 'tensi');
  final inside = _any(t, _inside) || t.contains('gerak');
  final young = _any(t, _young) && !inside;
  final clear = young || inside || _any(t, _self);
  final about = clear ? young : child;
  final found = [
    for (final s in signs)
      if (_any(t, s.words)) s,
  ];
  final mine = found.where((s) => s.page.child == about).toList();
  // Someone may write about a child while the pregnancy is open, or the reverse.
  if (clear) return mine.take(3).toList();
  final rest = found.where((s) => s.page.child != about && s.page != _newborn);
  return [...mine.take(2), ...rest.take(mine.isEmpty ? 2 : 1)];
}

const _filler = {
  'apa', 'aku', 'saya', 'yang', 'di', 'ke', 'dari', 'dan', 'atau', 'itu', //
  'ini', 'untuk', 'pada', 'dengan', 'adalah', 'bagaimana', 'gimana', 'cara',
  'kapan', 'berapa', 'mana', 'dimana', 'siapa', 'kenapa', 'mengapa', 'ada',
  'boleh', 'bisa', 'harus', 'perlu', 'mau', 'ingin', 'tolong', 'dong', 'ya',
  'sih', 'kah', 'kirana', 'kiasa', 'lagi', 'nanti', 'sekarang', 'saat',
  'selama', 'tentang', 'soal', 'info', 'jelaskan', 'cari', 'buka', 'lihat',
  'kualami', 'alami', 'terjadi', 'aja', 'saja', 'deh', 'buat', 'ku', 'nya',
  'kontrolku', 'jadwalku', 'terakhir', 'terbaru', 'berikutnya', 'selanjutnya',
  'hari', 'jam', 'tanggal', 'tidak', 'sudah', 'belum', 'seharusnya', 'the',
  'sari', 'buku', 'kia', 'halaman',
};
const _visit = {
  'jadwal', 'jadwalku', 'kontrol', 'kontrolku', 'bidan', 'dokter', //
  'periksa', 'kunjungan', 'puskesmas', 'melati', 'kehamilan', 'hamil',
  'ketemu', 'datang', 'ratih', 'mira', 'dr',
};
const _plan = {
  'siap', 'siapkan', 'siapin', 'persiapan', 'rencana', 'rencanaku', //
  'rencanakan', 'susun', 'susunkan', 'perjalanan', 'berangkat', 'dimas',
  ..._visit,
};
List<String> _content(String t) => [
  for (final w in t.split(' '))
    if (w.isNotEmpty && !_filler.contains(w)) w,
];

/// The two numbers of a blood pressure, exactly as typed. They are not judged.
(int, int)? pressureIn(String text) {
  final m = RegExp(r'(?<!\d)(\d{2,3})\s*(?:/|per|,|-|\s)\s*(\d{2,3})(?!\d)')
      .firstMatch(text.toLowerCase());
  return m == null ? null : (int.parse(m[1]!), int.parse(m[2]!));
}

/// [child] is the profile on screen, [amount] follows a question for numbers.
Reply ask(String text, {bool child = false, bool amount = false}) {
  final t = plain(text);
  final found = dangers(text, child: child);
  if (found.isNotEmpty) return Reply(Ask.danger, signs: found);
  final tension = _any(t, ['tensi', 'tekanan']);
  final number = RegExp(r'(?:^| )11[289](?= |$)').hasMatch(t);
  // 119 can also be the upper number of a reading.
  if (_any(t, _urgent) ||
      _any(t, _call) ||
      number && !tension && pressureIn(text) == null) {
    return const Reply(Ask.ambulance);
  }

  final note = _any(t, ['catat', 'catatkan', 'simpan', 'input']);
  final pair = pressureIn(text);
  // A bare "17/12" is more likely a date than a reading.
  if (pair != null && (note || tension || amount || pair.$1 > 31)) {
    return Reply(Ask.record, upper: pair.$1, lower: pair.$2);
  }
  if (_any(t, _complaint)) return const Reply(Ask.unsure);
  if (note) return const Reply(Ask.amount);
  if (tension) return const Reply(Ask.pressure);
  if (_any(t, ['passport', 'pdf'])) return const Reply(Ask.passport);

  final words = _content(t);
  final visit = words.any(_visit.contains);
  if (visit && words.every(_visit.contains)) return const Reply(Ask.visit);
  if (words.any(_plan.contains) && words.every(_plan.contains)) {
    return const Reply(Ask.plan);
  }
  if (_any(t, ['belum', 'menunggu', 'selesai', 'tugas'])) {
    if (words.every(
      const {'menunggu', 'selesai', 'tugas', 'tugasku', 'beres'}.contains,
    )) {
      return const Reply(Ask.open);
    }
  }
  if (words.isEmpty && _has(t, 'kapan')) return const Reply(Ask.visit);
  return const Reply(Ask.book);
}

/// Topics of Buku KIA whose title holds the words, best first.
List<Json> lookup(List<Json> catalog, String text, {int most = 3}) {
  final words = _content(plain(text)).toSet();
  if (words.isEmpty) return [];
  final scored = <(int, int, Json)>[];
  for (var i = 0; i < catalog.length; i++) {
    final g = catalog[i];
    final title = plain('${g['title']}').split(' ');
    final stage = plain('${g['stage']}').split(' ');
    var score = 0, hits = 0;
    for (final w in words) {
      final stem = w.replaceFirst(RegExp(r'(?:ku|mu|nya)$'), '');
      final whole = title.contains(w) || title.contains(stem);
      final part = stem.length > 3 && title.any((x) => x.startsWith(stem));
      final near = stage.contains(w) || stage.contains(stem);
      if (whole || part || near) hits++;
      score += whole
          ? 4
          : part
          ? 3
          : near
          ? 1
          : 0;
    }
    // Most of the question must be in the topic, and its title must say so.
    if (hits * 3 >= words.length * 2 && score >= 3) {
      if (g['reader'] == true) score++;
      scored.add((score, i, g));
    }
  }
  scored.sort((a, b) => a.$1 != b.$1 ? b.$1 - a.$1 : a.$2 - b.$2);
  return [for (final s in scored.take(most)) s.$3];
}
