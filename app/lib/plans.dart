part of 'destinations.dart';

const actionNames = {
  'confirm_time': 'Konfirmasi jam kontrol',
  'confirm_and_ask_transport':
      'Konfirmasi jam dan tanyakan pilihan transportasi',
  'check_ride': 'Cek kendaraan',
  'check_alternative': 'Cari kendaraan pengganti',
};

/// Under a face there is room for a few words only.
const shortNames = {'confirm_and_ask_transport': 'Jam dan transportasi'};
String reminder(Json v) {
  final d = DateTime.parse(v['at']).toUtc().add(const Duration(hours: 7));
  return "${d.day} ${const ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'][d.month - 1]} · ${d.hour.toString().padLeft(2, '0')}.${d.minute.toString().padLeft(2, '0')} WIB";
}

String origin(Json p) => p['provider'] == 'rules'
    ? 'Aturan tetap · tanpa AI'
    : "AI langsung · ${const {'gemini-3.5-flash-lite': 'Gemini 3.5 Flash-Lite', 'gemma-4-26b-a4b-it': 'Gemma 4 26B'}[p['provider']] ?? p['provider']}";

/// Who wrote a plan: fixed rules and a live model never share a mark.
Widget author(Json p, [double size = 14]) {
  final rules = p['provider'] == 'rules';
  return Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      symbol(
        rules ? Icons.rule_rounded : Icons.memory_rounded,
        size + 3,
        rules ? K.muted : _live,
      ),
      const SizedBox(width: 6),
      Flexible(
        child: Text(
          origin(p),
          style: K.type(size, color: rules ? K.muted : _live),
        ),
      ),
    ],
  );
}

String readStep(Json step) {
  final r = step['result'] as Json;
  return switch (step['tool']) {
    'read_appointment' => '${reminder({'at': r['waktu']})} · ${r['fasilitas']}',
    'read_permissions' =>
      r['izinPendamping'] == true
          ? 'Dimas boleh menerima tugas'
          : 'Tanpa pendamping',
    _ => switch (r['kendala']) {
      'kendaraan_batal_tanpa_pengganti' => 'Kendaraan tidak tersedia',
      'pengingat_malam_bentrok' => 'Malam hari tidak bisa',
      _ => 'Belum ada kendala',
    },
  };
}

const readNames = {
  'read_appointment': 'Jadwal kontrol',
  'read_permissions': 'Pendamping dan izin',
  'read_preparation': 'Rencana dan kendala',
};
void source(BuildContext context, Json p) => panel(
  context,
  origin(p),
  Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      hint(
        p['provider'] == 'rules'
            ? p['failure'] == 'unavailable'
                  ? 'AI tidak aktif. Usulan disusun dengan aturan tetap.'
                  : 'AI tidak memberi usulan yang sah. Usulan ini disusun dengan aturan tetap.'
            : 'Draf AI telah diperiksa dengan aturan tetap.',
      ),
      hint('Tidak ada tindakan sebelum disetujui.'),
      if ((p['steps'] as List?)?.isNotEmpty == true) ...[
        gap,
        heading('Yang dibaca Kirana', 18),
        for (final step in (p['steps'] as List).cast<Json>())
          line(
            switch (step['tool']) {
              'read_appointment' => Mark.calendar,
              'read_permissions' => Icons.people_outline,
              _ => Icons.checklist_rounded,
            },
            readNames[step['tool']]!,
            readStep(step),
          ),
      ],
    ],
  ),
);

String owner(Session s, String id) => id != 'sari'
    ? 'Dimas'
    : s.own
    ? 'Ibu'
    : 'Sari';
String clock(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}.${d.minute.toString().padLeft(2, '0')}';
DateTime wib(Json schedule) =>
    DateTime.parse(schedule['at']).toUtc().add(const Duration(hours: 7));
String shortDate(DateTime d) =>
    '${d.day} ${months[d.month - 1].substring(0, 3)}';
String visitLine(Appointment o) =>
    '${weekdays[o.local.weekday - 1]}, ${shortDate(o.local)} · ${clock(o.local)} WIB · ${o.site}';

Widget appointmentTile(BuildContext context, Session s) {
  final o = s.appointment;
  return line(
    DayPage(o.local.day, 25),
    'Kontrol kehamilan',
    visitLine(o),
    () => instructions(context, o),
  );
}

void instructions(BuildContext context, Appointment o) => panel(
  context,
  'Instruksi dr. Ratih',
  Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      hint('Puskesmas ${o.site}${o.version > 1 ? ' · instruksi terbaru' : ''}'),
      gap,
      Text(o.instruction, style: K.type(18, weight: FontWeight.w400)),
      gap,
      hint(
        'Kontrol tetap ${shortDate(o.local)} ${o.local.year} · ${clock(o.local)} WIB',
      ),
    ],
  ),
);

class Kirana extends StatefulWidget {
  const Kirana(this.s, this.home, {super.key, this.health, this.profile});
  final Session s;
  final VoidCallback home;
  final VoidCallback? health, profile;
  @override
  State<Kirana> createState() => _KiranaState();
}

class _KiranaState extends State<Kirana> with SingleTickerProviderStateMixin {
  /// Runs once per new proposal, over the steps the service recorded.
  late final read = AnimationController(vsync: this)
    ..addListener(() => setState(() {}));

  /// 0 with Dimas, 1 alone. Only used before the first plan.
  int choice = 0;
  Session get s => widget.s;
  VoidCallback get home => widget.home;

  final field = TextEditingController();
  final focus = FocusNode();
  final portal = OverlayPortalController();
  @override
  void initState() {
    super.initState();
    focus.addListener(() => setState(() => typing = focus.hasFocus));
    portal.show();
  }

  /// On a small screen the field opens from a round button.
  bool typing = false;
  Reply? reply;
  String said = '';
  bool? saved;
  Future<List<Json>>? _book;
  Future<List<Json>> get book => _book ??= s.catalog()..ignore();
  @override
  void dispose() {
    read.dispose();
    field.dispose();
    focus.dispose();
    super.dispose();
  }

  void ask_([String? text]) {
    final q = (text ?? field.text).trim();
    if (q.isEmpty) return;
    final r = ask(q, child: s.onChild, amount: reply?.kind == Ask.amount);
    field.clear();
    focus.unfocus();
    if (r.kind == Ask.plan) {
      setState(() => reply = null);
      if (s.scheduled && s.subject != 'P-02') s.selectSubject('P-02');
      if (s.signal == Signal.plan || s.signal == Signal.obstacle) prepare();
      return;
    }
    if (r.kind == Ask.passport) {
      setState(() => reply = null);
      turn(context, _History(s, s.first, draft: true));
      return;
    }
    setState(() {
      reply = r;
      said = q;
      saved = null;
    });
  }

  Future<void> save() async {
    final ok = await s.change('record', {
      'subject': 'P-02',
      'component': 'self-pressure',
      'payload': {
        'systolic': reply!.upper,
        'diastolic': reply!.lower,
        'unit': 'mmHg',
      },
    }, s.data['rev']);
    if (mounted) setState(() => saved = ok);
  }

  /// She asked for it, so a cancelled proposal may come back.
  Future<bool> prepare() => s.change(
    'draft',
    s.signal == Signal.obstacle
        ? null
        : {
            'scenario': s.data['family'] != true || choice == 1
                ? 'alone'
                : 'together',
          },
    s.data['rev'],
  );

  /// Only questions that fit the person on the screen.
  List<String> get chips {
    if (s.onChild) return const ['Perkembangan anak?', 'Imunisasi?'];
    final age = s.own ? s.age : 24 * 7;
    return [
      'Tensiku terakhir?',
      age == null || age < 13 * 7
          ? 'Perawatan harian?'
          : age < 28 * 7
          ? 'Trimester II?'
          : 'Trimester III?',
      'Catat tensi',
    ];
  }

  /// What she can do here before a facility has recorded a visit.
  List<Widget> _ways(BuildContext context) {
    final own = s.subject, child = s.onChild, topic = topicFor(s.age);
    return [
      if (s.pregnant && s.data['consent'] != true && widget.profile != null)
        line(
          Icons.verified_user_outlined,
          'Atur izin berbagi',
          'Supaya puskesmas bisa mencatat jadwalmu',
          widget.profile!,
          null,
          true,
        ),
      if (!child)
        line(
          Icons.favorite_border_rounded,
          'Catat tekanan darah',
          'Tulis angkanya, kamu cek sebelum disimpan',
          () => ask_('Catat tensi'),
        ),
      if (!child && (s.age ?? 0) >= 28 * 7)
        line(
          Icons.luggage_outlined,
          'Siapkan persalinan',
          'Tanggal, tempat dan pendamping',
          () => openTopic(context, s, birthPlan),
          null,
          true,
        ),
      line(
        Icons.menu_book_outlined,
        'Baca Buku KIA',
        child ? 'Bagian anak' : '${topic.title}, hlm. ${topic.page}',
        () => child ? openBook(context, s) : openTopic(context, s, topic.id),
        null,
        !child,
      ),
      line(
        Icons.assignment_outlined,
        'Siapkan Care Passport',
        'Pilih catatan untuk dibawa',
        () => turn(context, _History(s, own, draft: true)),
        null,
        child,
      ),
    ];
  }

  Widget get _chips => SizedBox(
    height: 48,
    child: ListView(
      scrollDirection: Axis.horizontal,
      padding: EdgeInsets.symmetric(horizontal: K.edge(context)),
      children: [
        for (final c in chips)
          Padding(
            padding: const EdgeInsets.only(right: 7),
            child: Target(
              c,
              () => ask_(c),
              Container(
                height: 36,
                padding: const EdgeInsets.symmetric(horizontal: 13),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: K.chip,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Text(
                  c,
                  textScaler: TextScaler.noScaling,
                  style: K.type(
                    Big.fit(context, 14),
                    color: K.active,
                    weight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );

  /// The question field, or the main button on a small screen. It stands in
  /// the menu, or on the keyboard while she types.
  Widget _slot(BuildContext context, Widget? action) {
    final link = DockLink.of(context), size = DockSize.of(context);
    final up = link.keyboard > 0;
    final words = K.type(16);
    final Widget inside = action != null
        ? Row(
            children: [
              Expanded(
                child: ClipPath(
                  clipper: DockNotch(size, short: size.field + 8),
                  child: action,
                ),
              ),
              const SizedBox(width: 8),
              Target(
                'Tanya atau minta sesuatu',
                () => setState(() => typing = true),
                Container(
                  width: size.field,
                  height: size.field,
                  decoration: const BoxDecoration(
                    color: K.chip,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.chat_bubble_outline_rounded,
                    color: K.active,
                    size: 22,
                  ),
                ),
              ),
            ],
          )
        : ColoredBox(
            color: K.chip,
            child: Row(
              children: [
                const SizedBox(width: 18),
                Expanded(
                  child: TextField(
                    controller: field,
                    focusNode: focus,
                    autofocus: typing,
                    onSubmitted: (_) => ask_(),
                    onTapOutside: (_) => focus.unfocus(),
                    textInputAction: TextInputAction.send,
                    maxLength: 200,
                    style: words,
                    decoration: InputDecoration(
                      counterText: '',
                      isDense: true,
                      hintText: 'Tanya atau minta sesuatu',
                      hintStyle: words.copyWith(
                        color: K.muted,
                        fontWeight: FontWeight.w500,
                      ),
                      hintMaxLines: 1,
                      contentPadding: const EdgeInsets.symmetric(vertical: 12),
                      filled: false,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                    ),
                  ),
                ),
                Target(
                  'Kirim',
                  ask_,
                  ValueListenableBuilder(
                    valueListenable: field,
                    builder: (_, v, _) {
                      final on = v.text.trim().isNotEmpty;
                      return Container(
                        width: size.field - 10,
                        height: size.field - 10,
                        margin: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          color: on ? K.active : Colors.white,
                          shape: BoxShape.circle,
                        ),
                        child: CustomPaint(
                          painter: _Send(on ? Colors.white : K.active),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          );
    return Positioned(
      left: 0,
      right: 0,
      bottom: up ? link.keyboard + 8 : link.safe + size.fieldBottom - 7,
      child: IgnorePointer(
        ignoring: Motion.of(context)?.leaving ?? false,
        child: Sunk(
          Center(
            child: ValueListenableBuilder(
              valueListenable: link.field,
              builder: (_, t, child) => Opacity(
                opacity: up ? 1 : ((t - .68) / .32).clamp(0, 1),
                child: child,
              ),
              child: Container(
                width: size.width - 2 * size.side,
                padding: const EdgeInsets.all(7),
                // Always a decoration. Without one the field would be built
                // again when the keyboard comes, and that closes it.
                decoration: up
                    ? BoxDecoration(
                        color: K.card,
                        borderRadius: BorderRadius.circular(size.field),
                        boxShadow: lift,
                      )
                    : const BoxDecoration(),
                child: MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.15,
                  child: TextFieldTapRegion(
                    child: ClipPath(
                      clipper: DockNotch(size, flat: up),
                      child: SizedBox(
                        height: size.field,
                        child: Material(color: K.card, child: inside),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Kirana's name, what answers here, and 119 on every state of the page.
  Widget head(Widget action, {Json? plan, bool asked = false}) => Padding(
    padding: EdgeInsets.only(
      left: K.edge(context) + (asked ? 2 : 6),
      right: K.edge(context) - 3,
      top: 8,
    ),
    child: Row(
      children: [
        if (asked) ...[
          // The large flower becomes the small one.
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 1, end: 0),
            duration: K.motion(context, 420),
            curve: K.move,
            builder: (context, t, child) => Transform.translate(
              offset:
                  Offset(K.column(context) / 2 - K.edge(context) - 28, 100) * t,
              child: Transform.scale(scale: 1 + 2.2 * t, child: child),
            ),
            child: Carried(
              flowerTag,
              const Flower(26),
              grow: (bloom) => Flower(26, bloom: bloom),
            ),
          ),
          const SizedBox(width: 10),
        ],
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Big('Kirana', 20),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: author(plan ?? const {'provider': 'rules'}, 13.5),
              ),
            ],
          ),
        ),
        const SizedBox(width: 6),
        help(context),
        action,
      ],
    ),
  );

  /// The page scrolls. The question field, or the main button on a small
  /// screen, stays above the menu.
  Widget hold(
    Widget child, {
    Widget? action,
    bool suggest = true,
    Offset? centre,
    double radius = 84,
  }) {
    final link = DockLink.of(context), size = DockSize.of(context);
    final only = action != null && !typing;
    return OverlayPortal(
      controller: portal,
      overlayChildBuilder: (context) => _slot(context, only ? action : null),
      child: Column(
        children: [
          Expanded(
            child: Stack(
              children: [
                Positioned.fill(
                  child: MediaQuery.removePadding(
                    context: context,
                    removeBottom: true,
                    child: Ground(
                      centre: centre,
                      radius: radius,
                      room: 20,
                      child: child,
                    ),
                  ),
                ),
                fade,
              ],
            ),
          ),
          // The quick questions stay as long as the plan still has room.
          if (suggest && (!only || MediaQuery.sizeOf(context).height >= 700))
            TextFieldTapRegion(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Body(Moves(0, _chips, whole: true)),
              ),
            ),
          const SizedBox(height: 6),
          SizedBox(
            height: link.keyboard > 0
                ? size.field + 22
                : MediaQuery.paddingOf(context).bottom,
          ),
        ],
      ),
    );
  }

  void history(BuildContext c, List receipts) {
    panel(
      c,
      'Riwayat persetujuan',
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (receipts.isEmpty) hint('Belum ada rencana yang disetujui.'),
          for (final r in receipts.reversed) ...[
            heading(
              r == receipts.last ? 'Rencana sekarang' : 'Rencana sebelumnya',
              18,
            ),
            hint(
              '${origin(r['plan'])} · ${stamp(r['approved'], s.data['asOf'])}',
            ),
            for (final t in r['plan']['tasks'])
              line(
                t['owner'] == 'sari'
                    ? Icons.phone_outlined
                    : Icons.directions_car_outlined,
                actionNames[t['action']]!,
                owner(s, t['owner']),
              ),
            line(
              Icons.notifications_outlined,
              reminder(r['plan']['schedule']),
              'Pribadi · ${owner(s, 'sari')}',
            ),
            gap,
          ],
        ],
      ),
    );
  }

  Future<void> obstacle(BuildContext context, int rev) async {
    final reason = await panel<String>(
      context,
      'Ada kendala?',
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          hint(
            'Laporan dibagikan ke petugas. Perubahan tugas memerlukan persetujuan baru.',
          ),
          gap,
          pairs([
            _option(
              Icons.directions_car_outlined,
              'Kendaraan tidak tersedia',
              () => Navigator.pop(context, 'ride'),
            ),
            _option(
              Icons.nights_stay_outlined,
              'Malam hari tidak bisa',
              () => Navigator.pop(context, 'time'),
              pink: true,
            ),
          ]),
        ],
      ),
    );
    if (context.mounted && reason != null) {
      await s.change('obstacle', reason, rev);
    }
  }

  Future<void> report(BuildContext context, int rev) async {
    final ok = await panel<bool>(
      context,
      'Sudah hadir?',
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          heading(
            'Kontrol · ${shortDate(s.appointment.local)} ${s.appointment.local.year}',
            19,
          ),
          hint(
            'Puskesmas Melati · Laporan mandiri ini masih memerlukan verifikasi fasilitas.',
          ),
          gap,
          pairs([
            _option(
              Icons.how_to_reg_outlined,
              'Saya sudah hadir',
              () => Navigator.pop(context, true),
            ),
            _option(
              Icons.schedule_rounded,
              'Belum',
              () => Navigator.pop(context, false),
              pink: true,
            ),
          ]),
        ],
      ),
    );
    if (ok == true && context.mounted) await s.change('attended', null, rev);
  }

  /// One of two answers, as a large box.
  Widget _option(
    IconData icon,
    String text,
    VoidCallback tap, {
    bool pink = false,
  }) => Semantics(
    button: true,
    child: Material(
      color: pink ? const Color(0xfffde9e6) : K.fill,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: tap,
        borderRadius: BorderRadius.circular(22),
        child: Container(
          constraints: const BoxConstraints(minHeight: 128),
          padding: const EdgeInsets.all(14),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              medal(icon, pink: pink),
              const SizedBox(height: 8),
              Big(text, 16.5, align: TextAlign.center),
            ],
          ),
        ),
      ),
    ),
  );

  /// What a replanned proposal does differently, in one sentence.
  String _changed(Json p, Json? last) {
    final looks = (p['tasks'] as List).any(
      (t) => t['action'] == 'check_alternative',
    );
    final at = wib(p['schedule']);
    final moved = last == null || wib(last['schedule']) != at;
    final text = [
      if (looks) 'Dimas cari kendaraan pengganti',
      if (moved) 'pengingat pindah ke ${clock(at)}',
    ].join(', ');
    return text.isEmpty
        ? 'Jadwal kontrolmu tetap. Belum dijalankan.'
        : '${text[0].toUpperCase()}${text.substring(1)}. Belum dijalankan.';
  }

  Widget _box(int n, String name, List<String> who) {
    final on = choice == n;
    return Expanded(
      child: Target(
        name,
        s.busy ? null : () => setState(() => choice = n),
        selected: on,
        AnimatedContainer(
          duration: K.motion(context, 220),
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
          decoration: BoxDecoration(
            color: on ? K.peach : K.fill,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              width: 2,
              color: on ? K.active : K.active.withValues(alpha: 0),
            ),
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (final w in who)
                    Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: on ? Colors.white : K.card,
                          width: 2,
                        ),
                      ),
                      child: Disc.person(w, radius: 17),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Big(name, 16.5, align: TextAlign.center),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final edge = K.edge(context), column = K.column(context);
    if (reply case final r?) {
      final urgent = r.kind == Ask.danger || r.kind == Ask.ambulance;
      return hold(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            head(
              Round(
                Icons.close_rounded,
                'Tutup jawaban',
                () => setState(() => reply = null),
              ),
              asked: true,
            ),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: edge),
              child: Answer(
                s,
                r,
                said,
                book: book,
                saved: saved,
                save: save,
                health: widget.health,
                retry: () => setState(() => _book = null),
                key: ValueKey(r),
              ),
            ),
          ],
        ),
        suggest: !urgent && r.kind != Ask.unsure,
        centre: Offset(edge + 28, 34),
        radius: 26,
      );
    }
    final d = s.data, none = !s.scheduled;
    final mine = !none && s.subject == 'P-02';
    final pending = mine ? d['pending'] as Json? : null;
    final receipts = d['receipts'] as List;
    final last = receipts.isEmpty ? null : receipts.last['plan'] as Json;
    final p = pending?['plan'] as Json?;
    final blocked = d['obstacle']?['pending'] == true,
        reported = d['attendance'] != null,
        verified = d['verifications'].isNotEmpty,
        allowed = d['consent'] == true;
    final show = !mine || !allowed ? null : p ?? (blocked ? null : last);
    // The rows open one by one. They only repeat what was really read.
    final steps = (p?['steps'] as List? ?? []).cast<Json>();
    final fresh = show != null && steps.isNotEmpty && s.watched != p!['id'];
    if (fresh) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || s.watched == p['id']) return;
        s.watched = p['id'];
        if (MediaQuery.disableAnimationsOf(context)) {
          read.value = 1;
        } else {
          read
            ..duration = Duration(milliseconds: 250 * steps.length + 900)
            ..forward(from: 0);
        }
      });
    }
    final now =
        show != null &&
            !MediaQuery.disableAnimationsOf(context) &&
            (fresh || read.isAnimating)
        ? (fresh ? 0.0 : read.value) * (250 * steps.length + 900)
        : null;
    final rev = d['rev'] as int;
    final drafting = mine && s.operation == 'draft';
    final saving = s.operation == 'approve';
    final ride = d['obstacle']?['reason'] == 'ride';
    final left = s.asOf == null || none
        ? null
        : DateTime.utc(
            s.appointment.local.year,
            s.appointment.local.month,
            s.appointment.local.day,
          ).difference(s.asOf!).inDays;
    final (title, subtitle) = none
        ? (
            'Belum ada jadwal kontrol',
            s.pregnant
                ? '${s.booking} Sambil menunggu, ini yang bisa kubantu.'
                : 'Jadwal di sini untuk kontrol kehamilan. Untuk ${s.name(s.subject)}, ini yang bisa kubantu.',
          )
        : !mine
        ? (
            'Belum ada instruksi',
            'Tidak ada rencana aktif untuk ${s.name(s.subject)}.',
          )
        : saving
        ? ('Menyimpan persetujuan…', 'Tunggu sebentar.')
        : drafting
        ? (
            blocked
                ? 'Menyusun ulang…'
                : left != null && left > 0
                ? 'Kontrolmu $left hari lagi.'
                : 'Menyusun usulan…',
            'Kusiapkan, kamu tinggal cek.',
          )
        : verified
        ? ('Kunjungan terverifikasi', 'Bukti diperiksa Bidan Mira.')
        : reported
        ? ('Menunggu verifikasi', 'Laporan diterima oleh fasilitas.')
        : !allowed
        ? ('Koordinasi dijeda', 'Atur kembali izin melalui Profil.')
        : p != null
        ? blocked
              ? ('Rencananya kuubah.', _changed(p, last))
              : (
                  'Rencanamu siap.',
                  'Belum ada yang jalan sebelum kamu setujui.',
                )
        : blocked
        ? (
            ride ? 'Kita cari kendaraan lain.' : 'Kita ubah pengingatnya.',
            s.own ? 'Jadwal kontrolmu tetap.' : 'Jadwal kontrolmu tetap, Sari.',
          )
        : last != null
        ? ('Rencana aktif', 'Kamu sudah menyetujuinya.')
        : (
            'Persiapan kontrol',
            d['family'] == true
                ? 'Pilih siapa yang ikut, nanti kususun.'
                : 'Kususun untukmu, kamu tinggal cek.',
          );
    final view = MediaQuery.sizeOf(context);
    // What stays between the status bar and the question field.
    final free = view.height - MediaQuery.paddingOf(context).vertical - 46;
    final compact =
        column < MediaQuery.textScalerOf(context).scale(330) || free < 560;
    final action = none
        ? primary('Ke Beranda', home, snug: compact)
        : !mine
        ? primary(
            s.own ? 'Lihat kehamilan ini' : 'Lihat kehamilan kedua',
            () => s.selectSubject('P-02'),
            snug: compact,
          )
        : p != null
        ? primary(
            blocked ? 'Tinjau perubahan' : 'Tinjau & setujui',
            s.busy ? null : () => review(context, s),
            icon: Icons.arrow_forward_rounded,
            snug: compact,
          )
        : reported || !allowed
        ? primary('Ke Beranda', home, snug: compact)
        : drafting
        ? null
        : blocked || last == null
        ? primary(
            blocked ? 'Susun ulang' : 'Susun rencana',
            s.busy ? null : prepare,
            snug: compact,
          )
        : primary(
            'Laporkan kehadiran',
            s.busy ? null : () => report(context, rev),
            waiting: s.operation == 'attended' ? 'Mengirim laporan…' : null,
            snug: compact,
          );
    final small = column < 356 || view.height < 700;
    final radius = small
        ? 42.0
        : free < 645
        ? 72.0
        : 84.0;
    final centre = small ? 104.0 : 54 + radius;
    final card = centre + radius - (small ? 10 : 18);
    // Petals close with the part of the plan that an obstacle stopped.
    final tasks = (show?['tasks'] as List?) ?? [];
    final shut = {
      if (blocked && p == null) ...(ride ? {2, 3} : {4, 5}),
      if (show != null && !tasks.any((t) => t['owner'] == 'dimas')) ...{2, 3},
    };
    final open = now != null
        ? blocked
              ? 6
              : (6 * (now / 250 + .6).floor() / (steps.length + 1))
                    .floor()
                    .clamp(0, 6)
        : drafting && !blocked || show == null && !blocked
        ? 0
        : 6;
    Widget inside(Widget child) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: child,
    );
    return hold(
      Stack(
        children: [
          Positioned(
            top: centre - radius,
            left: 0,
            right: 0,
            child: Center(
              child: Carried(
                flowerTag,
                Flower(radius, open: open, shut: shut),
                grow: (bloom) =>
                    Flower(radius, open: open, shut: shut, bloom: bloom),
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: card,
                child: Align(
                  alignment: Alignment.topCenter,
                  child: head(
                    Round(
                      Icons.history_rounded,
                      'Riwayat persetujuan',
                      () => history(context, receipts),
                    ),
                    plan: show,
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: edge),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Cover(
                      (size) => Path()
                        ..addRRect(
                          RRect.fromRectAndRadius(
                            Offset.zero & size,
                            const Radius.circular(30),
                          ),
                        ),
                      Panel(
                        padding: EdgeInsets.fromLTRB(
                          K.pad(context) - 6,
                          18,
                          K.pad(context) - 6,
                          compact ? K.pad(context) - 4 : 8,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Semantics(
                              liveRegion: true,
                              child: swap(
                                context,
                                title,
                                Column(
                                  children: [
                                    Big(
                                      title,
                                      27,
                                      spacing: -.4,
                                      align: TextAlign.center,
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      subtitle,
                                      textAlign: TextAlign.center,
                                      style: K.type(15, color: K.muted),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            if (s.error != null) inside(notice(s.error!)),
                            if (none) ...[
                              const SizedBox(height: 12),
                              inside(rule),
                              for (final w in _ways(context)) inside(w),
                            ],
                            if (mine) ...[
                              const SizedBox(height: 14),
                              inside(rule),
                              const SizedBox(height: 10),
                            ],
                            if (drafting)
                              inside(const _Reading())
                            else if (now != null)
                              inside(_Reading(steps: steps, at: now))
                            else if (show != null)
                              grow(
                                context,
                                inside(
                                  _Plan(
                                    s,
                                    show,
                                    s.appointment,
                                    d['familyVersion'],
                                    pending != null,
                                    helped: d['helperReport'] != null,
                                    key: ValueKey(show['id']),
                                  ),
                                ),
                              )
                            else if (mine) ...[
                              inside(appointmentTile(context, s)),
                              if (!blocked &&
                                  allowed &&
                                  !reported &&
                                  d['family'] == true)
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 8,
                                    horizontal: 6,
                                  ),
                                  child: IntrinsicHeight(
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        _box(0, 'Bersama Dimas', [
                                          owner(s, 'sari'),
                                          'Dimas',
                                        ]),
                                        const SizedBox(width: 12),
                                        _box(1, 'Sendiri', [owner(s, 'sari')]),
                                      ],
                                    ),
                                  ),
                                )
                              else if (!blocked && allowed && !reported)
                                inside(
                                  hint(
                                    'Tugas Dimas dimatikan di Profil. Kirana menyiapkan untukmu.',
                                  ),
                                ),
                            ],
                            if (d['follow'] != null && mine)
                              inside(
                                line(
                                  Mark.bell,
                                  'Tindak lanjut petugas',
                                  d['follow']['task'] == 'transport'
                                      ? 'Koordinasi perjalanan'
                                      : 'Konfirmasi waktu',
                                ),
                              ),
                            if (p != null && !blocked)
                              inside(
                                Column(
                                  children: [
                                    rule,
                                    line(
                                      Icons.assignment_outlined,
                                      'Draf Care Passport',
                                      '${(d['history'] as List).length} pemeriksaan siap dibawa',
                                      () => turn(
                                        context,
                                        _History(s, 'P-02', draft: true),
                                      ),
                                      null,
                                      true,
                                    ),
                                  ],
                                ),
                              ),
                            if (show != null && p == null && !reported)
                              inside(
                                Column(
                                  children: [
                                    rule,
                                    line(
                                      const Disc(
                                        Icon(
                                          Icons.visibility_outlined,
                                          color: K.green,
                                          size: 21,
                                        ),
                                        color: K.mint,
                                      ),
                                      'Berikutnya yang kupantau',
                                      'Pengingat ${shortDate(wib(show['schedule']))}, lalu hadir ${shortDate(s.appointment.local)}',
                                    ),
                                  ],
                                ),
                              ),
                            if (!compact) ?action,
                          ],
                        ),
                      ),
                    ),
                    if (p != null)
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 22,
                        children: [
                          link('Nanti saja', () {
                            s.snooze();
                            home();
                          }),
                          link(
                            'Batalkan usulan',
                            s.busy
                                ? null
                                : () => s.change('discard', null, rev),
                          ),
                          if (!blocked && d['family'] == true)
                            link(
                              p['scenario'] == 'alone'
                                  ? 'Ajak Dimas'
                                  : 'Pergi sendiri',
                              s.busy
                                  ? null
                                  : () {
                                      final alone = p['scenario'] != 'alone';
                                      choice = alone ? 1 : 0;
                                      s.redraft(
                                        scenario: alone ? 'alone' : 'together',
                                      );
                                    },
                            ),
                        ],
                      )
                    else if (mine && allowed && !reported && !drafting)
                      if (last == null || blocked)
                        link(
                          'Instruksi dr. Ratih  ›',
                          () => instructions(context, s.appointment),
                        )
                      else if (d['obstacle'] == null)
                        link(
                          'Ada kendala',
                          s.busy ? null : () => obstacle(context, rev),
                        ),
                    if (s.busy &&
                        !drafting &&
                        !saving &&
                        s.operation != 'attended')
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: working('Memperbarui rencana…'),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      action: compact ? action : null,
      centre: Offset(column / 2, centre),
      radius: radius,
    );
  }
}

/// Text that scrolls under something fixed fades out first.
final fade = Positioned(
  left: 0,
  right: 0,
  bottom: 0,
  height: 24,
  child: IgnorePointer(
    child: Body(
      DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [K.paper.withValues(alpha: 0), K.paper],
          ),
        ),
      ),
    ),
  ),
);

/// What the service reads while it prepares a proposal. The results appear
/// once the proposal is here.
class _Reading extends StatelessWidget {
  const _Reading({this.steps = const [], this.at = 0});
  final List<Json> steps;

  /// Milliseconds since the proposal arrived.
  final double at;
  @override
  Widget build(BuildContext context) {
    final rows = steps.isEmpty
        ? [for (final name in readNames.values) (name, '')]
        : [
            for (final step in steps)
              (readNames[step['tool']] ?? '', readStep(step)),
          ];
    return Column(
      children: [
        for (final (i, (name, result)) in [...rows, ('Usulan', '')].indexed)
          Builder(
            builder: (context) {
              final t = steps.isEmpty
                  ? 0.0
                  : K.ease.transform(((at - 250 * i) / 240).clamp(0, 1));
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: Row(
                  children: [
                    SizedBox.square(
                      dimension: 23,
                      child: Stack(
                        children: [
                          const Positioned.fill(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: K.peach,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                          if (t > 0)
                            Transform.scale(
                              scale: t,
                              child: const Tick(11.5, edge: false),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            style: K.type(16.5, weight: FontWeight.w600),
                          ),
                          if (result.isNotEmpty)
                            Opacity(opacity: t, child: hint(result)),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
      ],
    );
  }
}

/// A person or time that travels between the plan and its review.
Widget flies(String id, Widget disc) => Hero(
  tag: 'plan-$id',
  child: Material(type: MaterialType.transparency, child: disc),
);

/// One plan as the people in it. Green ticks appear once she approved it.
class _Plan extends StatelessWidget {
  const _Plan(
    this.s,
    this.p,
    this.order,
    this.familyVersion,
    this.proposed, {
    required this.helped,
    super.key,
  });
  final Session s;
  final Json p;
  final Appointment order;
  final int familyVersion;
  final bool proposed, helped;
  @override
  Widget build(BuildContext context) {
    final tasks = (p['tasks'] as List)
        .where(
          (t) => t['owner'] == 'sari' || p['familyVersion'] == familyVersion,
        )
        .toList();
    final at = wib(p['schedule']);
    final narrow =
        K.column(context) < MediaQuery.textScalerOf(context).scale(350);
    final r = narrow ? 20.0 : 25.0;
    final parts = [
      for (final t in tasks)
        (
          disc: flies(
            t['owner'],
            Disc.person(owner(s, t['owner']), radius: r, done: !proposed),
          ),
          name: owner(s, t['owner']),
          note: t['owner'] == 'dimas' && helped && !proposed
              ? 'Dilaporkan selesai'
              : (narrow ? null : shortNames[t['action']]) ??
                    actionNames[t['action']]!,
        ),
      (
        disc: flies('bell', Disc.bell(radius: r, done: !proposed)),
        name: '${clock(at)} WIB',
        note: narrow
            ? 'Pengingat pribadi, ${shortDate(at)}'
            : 'Pengingat\n${shortDate(at)}',
      ),
    ];
    final pill = Pill(
      proposed ? 'Belum disetujui' : 'Disetujui',
      good: !proposed,
    );
    final count = Big('${tasks.length} tugas, 1 pengingat', 18.5, spacing: -.2);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Target(
          'Sumber ${proposed ? 'usulan' : 'rencana'}, ${origin(p)}',
          () => source(context, p),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (narrow) ...[
                count,
                const SizedBox(height: 4),
                pill,
                const SizedBox(height: 4),
              ] else
                Row(
                  children: [
                    Expanded(child: count),
                    pill,
                  ],
                ),
              hint('Kontrol ${visitLine(order)}'),
            ],
          ),
        ),
        const SizedBox(height: 10),
        if (narrow)
          for (final e in parts)
            MergeSemantics(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    e.disc,
                    const SizedBox(width: 13),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            e.name,
                            style: K.type(16, weight: FontWeight.w600),
                          ),
                          hint(e.note),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            )
        else
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (i, e) in parts.indexed)
                Expanded(
                  child: MergeSemantics(
                    child: Column(
                      children: [
                        Row(
                          children: [
                            for (final side in [0, 1, 2])
                              side == 1
                                  ? e.disc
                                  : Expanded(
                                      child: SizedBox(
                                        height: 4,
                                        child:
                                            (side == 0
                                                ? i == 0
                                                : i == parts.length - 1)
                                            ? null
                                            : Padding(
                                                padding: EdgeInsets.only(
                                                  left: side == 0 ? 0 : 5,
                                                  right: side == 0 ? 5 : 0,
                                                ),
                                                child: CustomPaint(
                                                  painter: Dots(
                                                    join: side == 0 ? -1 : 1,
                                                  ),
                                                ),
                                              ),
                                      ),
                                    ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          e.name,
                          textAlign: TextAlign.center,
                          style: K.type(16.5, weight: FontWeight.w600),
                        ),
                        Text(
                          e.note,
                          textAlign: TextAlign.center,
                          style: K.type(14.5, color: K.muted, height: 1.18),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        const SizedBox(height: 12),
      ],
    );
  }
}

/// One line of the approval page. Rows that belong together share one string
/// of dots.
Widget joined(
  Widget disc,
  Widget text, {
  bool first = false,
  bool last = false,
  double pad = 17,
}) {
  Widget dots(int join, bool shown) => Expanded(
    child: SizedBox(
      width: 6,
      child: shown
          ? Padding(
              padding: EdgeInsets.only(
                top: join > 0 ? 4 : 0,
                bottom: join < 0 ? 4 : 0,
              ),
              child: CustomPaint(painter: Dots(down: true, join: join)),
            )
          : null,
    ),
  );
  return IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Column(children: [dots(-1, !first), disc, dots(1, !last)]),
        const SizedBox(width: 14),
        Expanded(
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: pad),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [text],
            ),
          ),
        ),
      ],
    ),
  );
}

Widget before(String text) => Text(
  text,
  semanticsLabel: 'Sebelumnya $text',
  style: K
      .type(14, color: K.muted)
      .copyWith(
        decoration: TextDecoration.lineThrough,
        decorationColor: K.muted,
      ),
);

class Approval extends StatefulWidget {
  const Approval(
    this.s,
    this.pending,
    this.last,
    this.rev, {
    super.key,
    this.kirana = false,
  });

  /// Opened from Kirana's page, so its panel grows out of that menu.
  final bool kirana;
  final Session s;
  final Json pending;
  final Json? last;
  final int rev;
  @override
  State<Approval> createState() => _ApprovalState();
}

class _ApprovalState extends State<Approval>
    with SingleTickerProviderStateMixin {
  bool checked = false;

  /// The button closes into a tick after the service has saved the approval.
  late final done =
      AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 860),
        )
        ..addListener(() => setState(() {}))
        ..addStatusListener((state) {
          if (state == AnimationStatus.completed) leave();
        });
  bool approved = false;
  void leave() {
    if (mounted && ModalRoute.of(context)?.isCurrent == true) {
      Navigator.pop(context);
    }
  }

  @override
  void dispose() {
    done.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s, p = widget.pending['plan'] as Json, last = widget.last;
    final tasks = p['tasks'] as List;
    final prior = (last?['tasks'] as List?) ?? [];
    String? taskFor(List list, String name) {
      final match = list.where((t) => t['owner'] == name).firstOrNull;
      return match == null ? null : actionNames[match['action']]!;
    }

    void close() {
      if (!s.busy) Navigator.pop(context);
    }

    return ListenableBuilder(
      listenable: s,
      builder: (context, _) {
        if (s.current == null) return const SizedBox.shrink();
        final valid =
            approved ||
            s.data['rev'] == widget.rev &&
                s.data['pending']?['digest'] == widget.pending['digest'] &&
                s.data['consent'] == true;
        final order = s.appointment;
        final way = ModalRoute.of(context)!.animation!;
        final view = MediaQuery.sizeOf(context);
        final small = view.width < 356 || view.height < 700;
        final owners = {
          'sari',
          for (final t in [...prior, ...tasks]) t['owner'] as String,
        }.toList();
        final was = last == null ? null : wib(last['schedule']);
        final back = link('Kembali ke Kirana', s.busy ? null : close);
        final edge = K.edge(context);
        final tight =
            K.column(context) < MediaQuery.textScalerOf(context).scale(360);
        final radius = small ? 41.0 : 63.0;
        final centre = Offset(edge + (small ? 4 : 8) + radius, 64 + radius);
        final source = Target(
          'Instruksi dr. Ratih',
          () => instructions(context, order),
          Text('Instruksi dr. Ratih  ›', style: K.type(14, color: K.active)),
        );
        final place = Text(
          '${order.site} · ${owner(s, 'sari')} · ${s.name(order.subject)}',
          style: K.type(14, color: K.muted),
        );
        final now = wib(p['schedule']);
        Widget row(String id) {
          final task = taskFor(tasks, id), old = taskFor(prior, id);
          return joined(
            flies(id, Disc.person(owner(s, id))),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  task ?? 'Tidak ditugaskan',
                  style: K.type(17.5, weight: FontWeight.w600, height: 1.2),
                ),
                if (last != null && old != task)
                  old == null
                      ? hint('Sebelumnya tidak ditugaskan')
                      : before(old),
                hint(
                  id == 'dimas' && task != null
                      ? 'Dimas, hanya melihat tugas perjalanan'
                      : owner(s, id),
                ),
              ],
            ),
            first: id == owners.first,
          );
        }

        return PopScope(
          canPop: !s.busy,
          child: Scaffold(
            body: Column(
              children: [
                Expanded(
                  child: FadeTransition(
                    opacity: way.drive(
                      CurveTween(
                        curve: const Interval(90 / 420, 1, curve: K.ease),
                      ),
                    ),
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: MediaQuery.removePadding(
                            context: context,
                            removeBottom: valid,
                            child: Ground(
                              centre: centre,
                              radius: radius,
                              room: 24,
                              child: Padding(
                                padding: EdgeInsets.symmetric(horizontal: edge),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.only(
                                        top: 8,
                                        bottom: 8,
                                      ),
                                      child: Row(
                                        children: [
                                          Round(
                                            Icons.chevron_left_rounded,
                                            'Kembali',
                                            s.busy ? null : close,
                                          ),
                                          Expanded(
                                            child: Big(
                                              last == null
                                                  ? 'Tinjau rencana'
                                                  : 'Tinjau perubahan',
                                              17,
                                              align: TextAlign.center,
                                            ),
                                          ),
                                          Round(
                                            Icons.close_rounded,
                                            'Tutup',
                                            s.busy ? null : close,
                                          ),
                                        ],
                                      ),
                                    ),
                                    Padding(
                                      padding: EdgeInsets.only(
                                        left: small ? 4 : 8,
                                      ),
                                      child: Row(
                                        children: [
                                          Hero(
                                            tag: 'visit-day',
                                            child: Material(
                                              type: MaterialType.transparency,
                                              child: DayPage(
                                                order.local.day,
                                                radius,
                                                month:
                                                    months[order.local.month -
                                                            1]
                                                        .substring(0, 3)
                                                        .toUpperCase(),
                                                weekday:
                                                    weekdays[order
                                                            .local
                                                            .weekday -
                                                        1],
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 16),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                hint('Jadwal kontrol tetap'),
                                                Big(
                                                  '${order.local.day} ${months[order.local.month - 1]}',
                                                  small ? 23 : 28,
                                                  spacing: -.3,
                                                ),
                                                Text(
                                                  '${weekdays[order.local.weekday - 1]}, ${clock(order.local)} WIB',
                                                  style: K.type(
                                                    16,
                                                    color: K.active,
                                                  ),
                                                ),
                                                if (!small) place,
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (small)
                                      Padding(
                                        padding: const EdgeInsets.only(
                                          left: 4,
                                          top: 10,
                                        ),
                                        child: place,
                                      ),
                                    SizedBox(height: small ? 12 : 24),
                                    if (!valid)
                                      Panel(
                                        child: Column(
                                          children: [
                                            notice(
                                              s.error ?? 'Rencana berubah. Tinjau kembali sebelum menyetujui.',
                                            ),
                                            link('Kembali ke Kirana', close),
                                          ],
                                        ),
                                      )
                                    else ...[
                                      Panel(
                                        padding: EdgeInsets.fromLTRB(
                                          K.pad(context),
                                          K.pad(context),
                                          K.pad(context),
                                          6,
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.stretch,
                                          children: [
                                            Wrap(
                                              alignment:
                                                  WrapAlignment.spaceBetween,
                                              crossAxisAlignment:
                                                  WrapCrossAlignment.center,
                                              spacing: 12,
                                              children: [
                                                const Big('Yang berubah', 22),
                                                hint('Belum disetujui'),
                                              ],
                                            ),
                                            const SizedBox(height: 2),
                                            hint(
                                              last == null
                                                  ? 'Sebelumnya belum ada tugas atau pengingat.'
                                                  : 'Yang lama dicoret.',
                                            ),
                                            const SizedBox(height: 8),
                                            for (final id in owners) row(id),
                                            joined(
                                              flies('bell', Disc.bell()),
                                              Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  hint(
                                                    'Pengingat pribadi, ${shortDate(now)}',
                                                  ),
                                                  Wrap(
                                                    spacing: 14,
                                                    crossAxisAlignment:
                                                        WrapCrossAlignment
                                                            .center,
                                                    children: [
                                                      Big(
                                                        clock(now),
                                                        small ? 30 : 42,
                                                        unit: 'WIB',
                                                        spacing: -.6,
                                                      ),
                                                      if (was != null &&
                                                          was != now)
                                                        before(
                                                          '${was.day == now.day && was.month == now.month ? '' : '${shortDate(was)}, '}${clock(was)} WIB',
                                                        ),
                                                    ],
                                                  ),
                                                ],
                                              ),
                                              last: true,
                                            ),
                                          ],
                                        ),
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.only(
                                          left: 6,
                                          right: 4,
                                          top: 6,
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                Expanded(child: author(p)),
                                                if (!tight) source,
                                              ],
                                            ),
                                            Container(
                                              // The link above is 48 high.
                                              transform:
                                                  Matrix4.translationValues(
                                                    0,
                                                    tight ? 0 : -13,
                                                    0,
                                                  ),
                                              padding: const EdgeInsets.only(
                                                left: 23,
                                              ),
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  if (tasks.length < 2)
                                                    hint(
                                                      'Tidak ada tugas yang dibagikan.',
                                                    ),
                                                  hint(
                                                    'Tidak ada pemesanan otomatis.',
                                                  ),
                                                  if (last != null)
                                                    hint(
                                                      'Menggantikan rencana sebelumnya.',
                                                    ),
                                                  if (tight) source,
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (small) back,
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        if (valid) fade,
                      ],
                    ),
                  ),
                ),
                if (valid)
                  _Grown(
                    way,
                    kirana: widget.kirana,
                    build: (bare, box, button) => foot(
                      context,
                      box: box,
                      bare: bare,
                      [
                        if (s.error != null) notice(s.error!),
                        Semantics(
                          checked: checked,
                          child: Target(
                            'Saya sudah meninjau perubahan ini.',
                            s.busy || approved
                                ? null
                                : () => setState(() => checked = !checked),
                            Row(
                              children: [
                                const SizedBox(width: 2),
                                AnimatedContainer(
                                  duration: K.motion(context, 220),
                                  width: 24,
                                  height: 24,
                                  decoration: BoxDecoration(
                                    color: checked ? K.active : Colors.white,
                                    border: Border.all(
                                      color: K.active,
                                      width: 2,
                                    ),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: checked
                                      ? symbol(
                                          Icons.check_rounded,
                                          18,
                                          Colors.white,
                                        )
                                      : null,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'Saya sudah meninjau perubahan ini.',
                                    style: K.type(15, height: 1.2),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        KeyedSubtree(
                          key: button,
                          child: approved
                              ? _Approved(done.value * 860)
                              : primary(
                                  'Setujui ${tasks.length} tugas & 1 pengingat',
                                  !checked || s.busy
                                      ? null
                                      : () async {
                                          final ok = await s.change(
                                            'approve',
                                            widget.pending,
                                            widget.rev,
                                          );
                                          if (!ok || !context.mounted) return;
                                          if (MediaQuery.disableAnimationsOf(
                                            context,
                                          )) {
                                            Navigator.pop(context);
                                          } else {
                                            setState(() => approved = true);
                                            done.forward();
                                          }
                                        },
                                  waiting: s.operation == 'approve'
                                      ? 'Menyimpan persetujuan…'
                                      : null,
                                ),
                        ),
                        if (!small) back,
                      ],
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// The approve button on its way to a green tick, [at] in milliseconds.
class _Approved extends StatelessWidget {
  const _Approved(this.at, [this.said = 'Disetujui dan tersimpan']);
  final double at;
  final String said;
  @override
  Widget build(BuildContext context) {
    final close = K.move.transform((at / 320).clamp(0, 1));
    final drawn = K.move.transform(((at - 320) / 240).clamp(0, 1));
    return Semantics(
      liveRegion: true,
      label: said,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: LayoutBuilder(
          builder: (context, box) => Center(
            child: Container(
              width: box.maxWidth + (54 - box.maxWidth) * close,
              height: 54,
              decoration: BoxDecoration(
                color: Color.lerp(K.active, K.green, close),
                borderRadius: BorderRadius.circular(27),
              ),
              child: CustomPaint(painter: _Check(drawn)),
            ),
          ),
        ),
      ),
    );
  }
}

class _Check extends CustomPainter {
  const _Check(this.t);
  final double t;
  @override
  void paint(Canvas c, Size size) {
    if (t == 0) return;
    final o = size.center(Offset.zero);
    final path = Path()
      ..moveTo(o.dx - 10, o.dy + .5)
      ..lineTo(o.dx - 3, o.dy + 7.5)
      ..lineTo(o.dx + 10.5, o.dy - 7.5);
    final m = path.computeMetrics().first;
    c.drawPath(
      m.extractPath(0, m.length * t),
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.4
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_Check old) => old.t != t;
}

/// The arrow in the send button.
class _Send extends CustomPainter {
  const _Send(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) =>
      DockPainter.arrow(canvas, size.center(Offset.zero), color);
  @override
  bool shouldRepaint(_Send old) => old.color != color;
}

/// The approval panel, grown out of the menu of the page before.
class _Grown extends StatefulWidget {
  const _Grown(this.way, {required this.kirana, required this.build});
  final Animation<double> way;
  final bool kirana;
  final Widget Function(bool bare, Key box, Key button) build;
  @override
  State<_Grown> createState() => _GrownState();
}

class _GrownState extends State<_Grown> {
  final all = GlobalKey(), box = GlobalKey(), button = GlobalKey();

  /// Where one part ends up, measured from the bottom of the menu's column.
  Rect? _spot(GlobalKey key, double column, [double inset = 0]) {
    final part = key.currentContext?.findRenderObject() as RenderBox?;
    final whole = all.currentContext?.findRenderObject() as RenderBox?;
    if (part == null || whole == null || !part.hasSize) return null;
    final at = part.localToGlobal(Offset.zero, ancestor: whole);
    return Rect.fromLTWH(
      at.dx - (whole.size.width - column) / 2,
      whole.size.height - at.dy - inset,
      part.size.width,
      part.size.height - 2 * inset,
    );
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: widget.way,
    builder: (context, _) {
      final t = widget.way.value, moving = t < 1;
      final size = DockSize.of(context);
      final safe = MediaQuery.paddingOf(context).bottom;
      final from = widget.kirana ? 2.0 : 0.0;
      return Stack(
        key: all,
        alignment: Alignment.bottomCenter,
        clipBehavior: Clip.none,
        children: [
          Positioned(
            bottom: 0,
            width: size.width,
            height: math.max(320, size.tall + safe + 30),
            child: IgnorePointer(
              child: !moving
                  ? null
                  : CustomPaint(
                      painter: DockPainter(
                        size,
                        safe,
                        () => (
                          left: from,
                          right: from,
                          own: [for (var i = 0; i < 5; i++) i == from ? 1 : 0],
                          field: widget.kirana ? 1 : 0,
                          dot: 0,
                          ring: 1,
                          panel: K.move.transform(t),
                        ),
                        panel: () => _spot(box, size.width),
                        button: () => _spot(button, size.width, 6),
                        repaint: widget.way,
                      ),
                    ),
            ),
          ),
          Opacity(
            opacity: ((t * 420 - 230) / 190).clamp(0, 1),
            child: widget.build(moving, box, button),
          ),
        ],
      );
    },
  );
}
