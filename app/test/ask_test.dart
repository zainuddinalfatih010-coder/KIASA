import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kiasa_slice/ask.dart';

import 'book_index.dart';

String flat(String s) => s
    .replaceAll(RegExp(r'\s+'), ' ')
    .replaceAll(RegExp(r'[.]'), '')
    .trim()
    .toLowerCase();

void main() {
  test(
    'Every quoted sentence is printed on its page',
    () {
      final catalog = (jsonDecode(bookIndex.readAsStringSync()) as List)
          .cast<Json>();
      for (final s in signs) {
        final page = flat(
          (jsonDecode(
            File('../.local/integrated/${s.page.number}.json')
                .readAsStringSync(),
          ) as List).join(' '),
        ).replaceAll('- ', '-');
        for (final text in [s.text, s.page.title, s.page.action]) {
          expect(
            page,
            contains(flat(text).replaceAll('- ', '-')),
            reason: text,
          );
        }
        final g = catalog.singleWhere((g) => g['id'] == s.page.id);
        expect(g['page'], s.page.number);
        expect(g['kind'], 'Alert');
      }
    },
    // A public copy leaves the book out, so there is no page to compare with.
    skip: File('../sources/Buku_KIA_2024.pdf').existsSync()
        ? false
        : 'Needs sources/Buku_KIA_2024.pdf',
  );

  test('Every trigger word opens its own sign', () {
    for (final s in signs) {
      for (final w in s.words) {
        final text = w.replaceAll('+', ' ');
        expect(signs.where((x) => x == s && x.words.contains(w)), isNotEmpty);
        final who = s.page.child ? 'anakku' : 'aku hamil';
        expect(ask('$who $text').kind, Ask.danger, reason: '$who $text');
      }
    }
  });

  test('Danger comes first, whatever else is asked', () {
    const mother = {
      'Aku pusing dan pandangan kabur': [
        'Pusing/sakit kepala berat',
        'Pandangan kabur',
      ],
      'kepalaku sakit bgt': ['Pusing/sakit kepala berat'],
      'aku muntah darah': ['Muntah darah'],
      'saya keluar darah': ['Perdarahan'],
      'perutku nyeri': ['Nyeri perut hebat'],
      'saya demam': ['Demam Tinggi'],
      'aku sesak nafas': ['Napas pendek dan jantung berdebar kencang'],
      'ketubanku pecah': ['Ketuban pecah namun tidak ada kontraksi'],
      'bayi di perutku ga gerak': [
        'Gerakan bayi tidak ada/kurang dari 10 kali dalam 12 jam',
      ],
      'catat tensi 120/80, aku pusing': ['Pusing/sakit kepala berat'],
      'kapan kontrol? aku pendarahan': ['Perdarahan'],
    };
    mother.forEach((q, want) {
      final r = ask(q);
      expect(r.kind, Ask.danger, reason: q);
      expect(r.signs.map((s) => s.text), containsAll(want), reason: q);
      expect(r.signs.every((s) => !s.page.child), true, reason: q);
      expect(r.signs.length, lessThanOrEqualTo(3));
    });
    const young = {
      'Aruna demam dan kejang': ['Kejang', 'Demam/panas tinggi'],
      'anakku sesak': ['Sesak napas'],
      'BAB anakku ada darah': ['Pendarahan di hidung/kulit/BAB'],
      'bayiku ga mau nyusu': ['Tidak mau menyusu'],
      'bayi kuning': ['Kulit dan mata kuning'],
    };
    young.forEach((q, want) {
      final r = ask(q);
      expect(r.kind, Ask.danger, reason: q);
      expect(r.signs.map((s) => s.text), containsAll(want), reason: q);
      expect(r.signs.every((s) => s.page.child), true, reason: q);
    });
    // Nobody named: both the mother and the child are shown.
    for (final q in ['kejang', 'sesak', 'pendarahan']) {
      final r = ask(q);
      expect(r.kind, Ask.danger, reason: q);
      expect(r.signs.map((s) => s.page.child).toSet(), {true, false});
    }
    expect(ask('kejang', child: true).signs.first.page.child, true);
  });

  test('Help is one word away and is never quoted without a page', () {
    for (final q in [
      'ambulans',
      '119',
      'telepon 119',
      'tolong',
      'darurat!!',
      'tanda bahaya', //
      'suamiku pingsan', 'anakku tersedak', 'aku ingin mati',
    ]) {
      expect(ask(q).kind, Ask.ambulance, reason: q);
      expect(ask(q).signs, isEmpty);
    }
  });

  test('An unknown complaint is never called safe', () {
    for (final q in [
      'aku batuk', 'mual', 'badanku lemas', 'gigi sakit', 'kakiku kram', //
      'aku jatuh', 'ga enak badan', 'susah tidur', 'aku cemas',
    ]) {
      expect(ask(q).kind, Ask.unsure, reason: q);
    }
  });

  test('Her own records, the visit and the plan', () {
    const all = {
      'Berapa tekanan darah terakhirku?': Ask.pressure,
      'Tensiku terakhir?': Ask.pressure,
      'td brp': Ask.pressure,
      'Kapan kontrol berikutnya?': Ask.visit,
      'jadwal bidan': Ask.visit,
      'kapan aku harus ke puskesmas': Ask.visit,
      'Apa yang belum selesai?': Ask.open,
      'Catat tensi': Ask.amount,
      'siapkan kontrol': Ask.plan,
      'susun rencana': Ask.plan,
      'care passport': Ask.passport,
      'pdf': Ask.passport,
      'Trimester II?': Ask.book,
      'porsi makan trimester 2': Ask.book,
      'jadwal imunisasi': Ask.book,
      'rencana persalinan': Ask.book,
      'harga emas': Ask.book,
    };
    all.forEach((q, kind) => expect(ask(q).kind, kind, reason: q));
  });

  test('Numbers are read as typed and never judged', () {
    const all = {
      'Catat tekanan darah 120/78': (120, 78),
      'tensi 118 per 76': (118, 76),
      '200/140': (200, 140),
      'catat 80/120': (80, 120),
      'tensiku 119/79': (119, 79),
      '119 per 80': (119, 80),
    };
    all.forEach((q, want) {
      final r = ask(q);
      expect(r.kind, Ask.record, reason: q);
      expect((r.upper, r.lower), want);
    });
    expect(ask('17/12').kind, isNot(Ask.record));
    expect(ask('120 78', amount: true).kind, Ask.record);
    expect(ask('tensi 2026').kind, Ask.pressure);
  });

  test('Buku KIA answers with a page or with nothing', () {
    final catalog = (jsonDecode(bookIndex.readAsStringSync()) as List)
        .cast<Json>();
    String? top(String q) => lookup(catalog, q).firstOrNull?['page'];
    expect(top('Apa yang kualami di trimester II?'), '16');
    expect(top('porsi makan trimester 2'), '16');
    expect(lookup(catalog, 'trimester 2').length, 3);
    expect(lookup(catalog, 'imunisasi'), isNotEmpty);
    expect(lookup(catalog, 'MPASI'), isNotEmpty);
    for (final q in ['harga emas', 'resep rendang', 'apa', '???', '']) {
      expect(lookup(catalog, q), isEmpty, reason: q);
    }
  });
}
