import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'kelopak.dart';
import 'warm.dart';

const months = [
  'Januari',
  'Februari',
  'Maret',
  'April',
  'Mei',
  'Juni',
  'Juli',
  'Agustus',
  'September',
  'Oktober',
  'November',
  'Desember',
];
const weekdays = [
  'Senin',
  'Selasa',
  'Rabu',
  'Kamis',
  'Jumat',
  'Sabtu',
  'Minggu',
];
final today = DateTime.utc(2026, 12, 14);
DateTime date(int day) => today.add(Duration(days: day));
String fullDate(int day) {
  final d = date(day);
  return '${weekdays[d.weekday - 1]}, ${d.day} ${months[d.month - 1]} ${d.year}';
}

String shortDay(DateTime d) =>
    '${weekdays[d.weekday - 1].substring(0, 3)}, ${d.day} ${months[d.month - 1].substring(0, 3)}';

/// One week on Home, one whole month on Kalender. Always seven columns.
class Calendar extends StatelessWidget {
  const Calendar({
    super.key,
    required this.day,
    required this.open,
    required this.onDay,
    required this.toggle,
    this.anchor,
    this.marks = const {3: 'Kontrol kehamilan'},
  });
  final int day;
  final DateTime? anchor;

  /// Dated items by day. Neighbouring ones are joined into one range.
  final Map<int, String> marks;
  final bool open;
  final ValueChanged<int> onDay;
  final VoidCallback toggle;

  DateTime get _today => anchor ?? date(0);
  DateTime _at(int n) => _today.add(Duration(days: n));
  void _step(int delta) {
    if (!open) return onDay(day + delta * 7);
    final d = _at(day);
    final last = DateTime.utc(d.year, d.month + delta + 1, 0).day;
    onDay(
      DateTime.utc(
        d.year,
        d.month + delta,
        math.min(last, d.day),
      ).difference(_today).inDays,
    );
  }

  String _name(int n) {
    final v = _at(n);
    return '${fullDate(v.difference(date(0)).inDays)}'
        '${n == 0 ? ', hari ini' : ''}'
        '${marks.containsKey(n) ? ', ${marks[n]}' : ''}';
  }

  Widget _cell(int n, Widget child) => Expanded(
    child: Target(
      _name(n),
      () => onDay(n),
      key: ValueKey('date$n'),
      selected: n == day,
      width: 40,
      child,
    ),
  );

  Widget _week(BuildContext context) {
    final start = day - _at(day).weekday + 1;
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: ((K.column(context) - 336) / 2).clamp(4, 20),
      ),
      child: Row(
        children: [
          for (var n = start; n < start + 7; n++)
            _cell(
              n,
              AnimatedContainer(
                duration: K.motion(context, 180),
                width: 44,
                padding: EdgeInsets.symmetric(
                  vertical: K.narrow(context) ? 5 : 8,
                ),
                decoration: BoxDecoration(
                  color: n == day
                      ? Colors.white
                      : Colors.white.withValues(alpha: 0),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Column(
                  children: [
                    Text(
                      weekdays[_at(n).weekday - 1].substring(0, 3),
                      style: K.type(
                        Big.fit(context, 13),
                        color: n == day ? K.active : K.muted,
                      ),
                      textScaler: TextScaler.noScaling,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${_at(n).day}',
                      textScaler: TextScaler.noScaling,
                      style: K.type(
                        Big.fit(context, 19),
                        color: n == day || n == 0 ? K.active : K.ink,
                        weight: n == day || n == 0
                            ? FontWeight.w600
                            : FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Container(
                      width: 16,
                      height: 3.4,
                      decoration: BoxDecoration(
                        color: marks.containsKey(n) ? K.active : null,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _day(BuildContext context, int n, int month) {
    final on = n == day, mark = marks.containsKey(n);
    final left = mark && marks.containsKey(n - 1);
    final right = mark && marks.containsKey(n + 1);
    const round = Radius.circular(20);
    return SizedBox(
      height: 48,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (left || right)
            Positioned.fill(
              top: 4,
              bottom: 4,
              left: left ? 0 : 2,
              right: right ? 0 : 2,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: const Color(0xffffdcc6),
                  borderRadius: BorderRadius.horizontal(
                    left: left ? Radius.zero : round,
                    right: right ? Radius.zero : round,
                  ),
                ),
              ),
            ),
          AnimatedContainer(
            duration: K.motion(context, 180),
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: on ? K.active : K.active.withValues(alpha: 0),
              border: n == 0 ? Border.all(color: K.active, width: 1.6) : null,
            ),
            child: Text(
              '${_at(n).day}',
              textScaler: TextScaler.noScaling,
              style: K.type(
                Big.fit(context, 19),
                color: on
                    ? Colors.white
                    : mark
                    ? K.active
                    : _at(n).month == month
                    ? K.ink
                    : K.muted,
                weight: on || n == 0 || mark
                    ? FontWeight.w600
                    : FontWeight.w400,
              ),
            ),
          ),
          if (mark && !on && !left && !right)
            Positioned(
              bottom: 5,
              child: Container(
                width: 14,
                height: 3,
                decoration: BoxDecoration(
                  color: K.active,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _month(BuildContext context) {
    final d = _at(day), first = DateTime.utc(d.year, d.month);
    final length = DateTime.utc(d.year, d.month + 1, 0).day;
    final start = first.difference(_today).inDays - first.weekday + 1;
    final rows = ((length + first.weekday - 1) / 7).ceil();
    Widget arrow(IconData icon, String label, int delta) => Target(
      label,
      () => _step(delta),
      Container(
        width: 40,
        height: 40,
        decoration: const BoxDecoration(shape: BoxShape.circle, color: K.fill),
        child: Icon(icon, color: K.active, size: 22),
      ),
    );
    return Panel(
      padding: const EdgeInsets.fromLTRB(4, 14, 4, 6),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 14, right: 6),
            child: Row(
              children: [
                Expanded(
                  child: Target(
                    '${months[d.month - 1]} ${d.year}',
                    toggle,
                    expanded: true,
                    key: const ValueKey('month'),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text.rich(
                          TextSpan(
                            text: months[d.month - 1],
                            style: K.big(Big.fit(context, 24), spacing: -.3),
                            children: [
                              TextSpan(
                                text: ' ${d.year}',
                                style: const TextStyle(
                                  color: K.muted,
                                  fontWeight: FontWeight.w400,
                                ),
                              ),
                            ],
                          ),
                          textScaler: TextScaler.noScaling,
                        ),
                      ),
                    ),
                  ),
                ),
                arrow(Icons.chevron_left_rounded, 'Bulan sebelumnya', -1),
                arrow(Icons.chevron_right_rounded, 'Bulan berikutnya', 1),
              ],
            ),
          ),
          const SizedBox(height: 8),
          ExcludeSemantics(
            child: Row(
              children: [
                for (final w in weekdays)
                  Expanded(
                    child: Text(
                      w.substring(0, 3),
                      textAlign: TextAlign.center,
                      textScaler: TextScaler.noScaling,
                      style: K.type(Big.fit(context, 13), color: K.muted),
                    ),
                  ),
              ],
            ),
          ),
          for (var row = 0; row < rows; row++)
            Row(
              children: [
                for (var i = 0; i < 7; i++)
                  _cell(
                    start + row * 7 + i,
                    _day(context, start + row * 7 + i, d.month),
                  ),
              ],
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                children: [
                  for (final (label, tap) in [
                    ('Hari ini', () => onDay(0)),
                    ('Tutup kalender', toggle),
                  ])
                    Target(
                      label,
                      tap,
                      Text(label, style: K.type(15, color: K.active)),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = _at(day);
    return GestureDetector(
      onHorizontalDragEnd: (e) {
        if (e.primaryVelocity!.abs() > 120) {
          _step(e.primaryVelocity! < 0 ? 1 : -1);
        }
      },
      child: open
          ? _month(context)
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Target(
                        'Pekan sebelumnya',
                        () => _step(-1),
                        const Icon(Icons.chevron_left_rounded, color: K.ink),
                      ),
                      Flexible(
                        child: Target(
                          '${months[d.month - 1]} ${d.year}',
                          toggle,
                          expanded: false,
                          key: const ValueKey('month'),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: Text(
                                  '${months[d.month - 1]} ${d.year}',
                                  style: K.type(16),
                                ),
                              ),
                              const Icon(
                                Icons.keyboard_arrow_down_rounded,
                                size: 20,
                                color: K.ink,
                              ),
                            ],
                          ),
                        ),
                      ),
                      Target(
                        'Pekan berikutnya',
                        () => _step(1),
                        const Icon(Icons.chevron_right_rounded, color: K.ink),
                      ),
                    ],
                  ),
                ),
                _week(context),
              ],
            ),
    );
  }
}
