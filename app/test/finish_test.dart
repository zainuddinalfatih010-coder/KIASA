import 'package:flutter_test/flutter_test.dart';
import 'package:kiasa_slice/destinations.dart';
import 'package:kiasa_slice/session.dart';

void main() {
  test('Dates read as she writes them and are stored one way', () {
    expect(isoDay('14-12-2026'), '2026-12-14');
    expect(isoDay('4/2/2026'), '2026-02-04');
    expect(isoDay('2026-12-14'), '2026-12-14');
    expect(typedDay('2026-12-14'), '14-12-2026');
    expect(typedDay(null), '');
    expect(plainDates('Lahir 2026-02-04, hlm. 9'), 'Lahir 4 Feb 2026, hlm. 9');
    expect(plainDates('2026-13-04'), '2026-13-04');
    const now = '2027-01-08T03:05:00.000Z';
    expect(stamp(now), '8 Jan 2027, 10.05 WIB');
    expect(stamp(now, '2026-12-14'), '14 Des 2026, 10.05 WIB');
    expect(stamp('2026-12-01T03:05:00.000Z', '2026-12-14'), contains('1 Des'));
  });

  test('A short line of a record names its questions', () {
    Record of(List<String> labels) => Record({
      'id': 'r',
      'component': 'K24-018-01',
      'subject': 'P-02',
      'by': 'sari',
      'origin': 'self_report',
      'payload': <String, dynamic>{},
      'lines': [
        for (final l in labels) {'label': l, 'value': 'Ya'},
      ],
    });
    expect(of(['Fasilitas']).brief, 'Fasilitas: Ya');
    expect(
      of(['Fasilitas', 'Kendaraan', 'Donor']).brief,
      'Fasilitas: Ya · Kendaraan: Ya · 1 lainnya',
    );
  });
}
