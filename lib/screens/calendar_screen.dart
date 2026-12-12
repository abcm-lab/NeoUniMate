// تقویم ماهانه روی موتور Taqvim (نسخه ۰.۱۲، نکته ۴ ماکاپ):
// جدول ماه با اعداد شمسی/قمری/میلادی، نقطه رنگی مناسبت‌ها و تعطیلات رسمی،
// لمس روز ← جزئیات روز (مناسبت‌ها + کلاس، تکلیف، امتحان و کارهای کاربر)،
// و سه تب زیر تقویم: مناسبت‌های سال، اوقات شرعی، و «ذکر و ماه» (فاز ماه، قمر در عقرب، ذکر، آیه و حدیث).
// همه محاسبات آفلاین است.

import 'package:flutter/material.dart';

import '../db/app_db.dart';
import '../models/models.dart';
import '../taqvim/taqvim.dart';
import '../utils/fa.dart';
import '../widgets/glass.dart';
import '../widgets/weather_card.dart' show showCityPicker;

/// نام قدیمی برای سازگاری با صفحه‌های دیگر (CalendarScreen(embedded: true))
typedef CalendarScreen = TaqvimCalendarScreen;

class TaqvimCalendarScreen extends StatefulWidget {
  final bool embedded; // داخل تب برنامه (بدون نوار عنوان)
  const TaqvimCalendarScreen({super.key, this.embedded = false});

  @override
  State<TaqvimCalendarScreen> createState() => _TaqvimCalendarScreenState();
}

// یک ردیف فهرست مناسبت‌ها: یا سرتیتر ماه یا یک مناسبت
class _OccRow {
  final int? month; // سرتیتر
  final int count;
  final int dn;
  final DayEvent? ev;
  const _OccRow.header(this.month, this.count)
      : dn = 0,
        ev = null;
  const _OccRow.event(this.dn, this.ev)
      : month = null,
        count = 0;
}

class _TaqvimCalendarScreenState extends State<TaqvimCalendarScreen> {
  final t = Taqvim.I;
  Cal cal = Cal.jalali;
  late int todayDn = t.todayDN();
  late int selDn = todayDn;
  late int viewY, viewM; // ماه در حال نمایش (در گاه‌شماری cal)

  // داده‌های کاربر
  Map<int, List<Map<String, Object?>>> itemsByDn = {};
  List<SessionView> sessions = [];
  List<Todo> todos = [];

  int tab = 0; // ۰ مناسبت‌ها، ۱ اوقات شرعی، ۲ ذکر و ماه
  String occKind = 'all';
  TvCity city = cityById('tehran')!;
  String method = 'tehran';
  int quoteShift = 0;

  // کش مناسبت‌های یک سال شمسی
  int? _occYear;
  List<(int, DayEvent)> _occAll = [];
  List<ScorpioInfo>? _scorpioUpcoming;

  @override
  void initState() {
    super.initState();
    final p = t.parts(cal, selDn);
    viewY = p.y;
    viewM = p.m;
    _loadPrefs();
    _load();
  }

  Future<void> _loadPrefs() async {
    final db = AppDb.instance;
    final c = cityById(await db.getSetting('taqvim.city'));
    final m = await db.getSetting('taqvim.method');
    if (!mounted) return;
    setState(() {
      if (c != null) city = c;
      if (m != null && prayerMethods.any((x) => x.id == m)) method = m;
    });
  }

  // بازه روزهای جدول فعلی (با روزهای ماه قبل/بعد)
  (int, int) _gridRange() {
    final g = t.monthGrid(cal, viewY, viewM);
    return (g.first.first.dn, g.last.last.dn);
  }

  Future<void> _load() async {
    final db = AppDb.instance;
    final (a, b) = _gridRange();
    final it = await db.datedItems(dateOfDn(a), dateOfDn(b + 1));
    final term = await db.activeTerm();
    final s = term == null ? <SessionView>[] : await db.sessionsOfTerm(term.id!);
    final map = <int, List<Map<String, Object?>>>{};
    for (final m in it) {
      final at = DateTime.tryParse('${m['at']}');
      if (at == null) continue;
      (map[dnOfDate(at)] ??= []).add(m);
    }
    if (!mounted) return;
    setState(() {
      itemsByDn = map;
      sessions = s;
    });
    _loadTodos();
  }

  Future<void> _loadTodos() async {
    final list = await AppDb.instance.todosFor(dateOfDn(selDn));
    if (mounted) setState(() => todos = list);
  }

  void _shift(int d) {
    var y = viewY, m = viewM + d;
    if (m > 12) {
      m = 1;
      y++;
    } else if (m < 1) {
      m = 12;
      y--;
    }
    setState(() {
      viewY = y;
      viewM = m;
      final p = t.parts(cal, todayDn);
      selDn = (p.y == y && p.m == m) ? todayDn : t.toDN(cal, y, m, 1);
    });
    _load();
  }

  /// رفتن به یک روز (از فهرست مناسبت‌ها یا دکمه امروز)
  void _goTo(int dn) {
    final p = t.parts(cal, dn);
    final changed = p.y != viewY || p.m != viewM;
    setState(() {
      selDn = dn;
      viewY = p.y;
      viewM = p.m;
    });
    changed ? _load() : _loadTodos();
  }

  void _setCal(Cal c) {
    final p = t.parts(c, selDn);
    setState(() {
      cal = c;
      viewY = p.y;
      viewM = p.m;
    });
    _load();
  }

  List<SessionView> _classesOn(int dn) {
    final wd = t.faWeekday(dn); // شنبه=۰
    return sessions.where((s) => s.session.weekday == wd).toList();
  }

  String _label(Cal c, DateParts p) => c == Cal.gregorian
      ? '${p.d} ${gregMonthsEn[p.m - 1]} ${p.y}'
      : '${faNum(p.d)} ${Taqvim.monthName(c, p.m)} ${faNum(p.y)}';

  @override
  Widget build(BuildContext context) {
    final slivers = <Widget>[
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
        sliver: SliverList.list(children: [
          _monthCard(context),
          const SizedBox(height: 12),
          _dayDetail(context),
          const SizedBox(height: 12),
          _tabs(),
          const SizedBox(height: 10),
          if (tab == 0) _occFilters(context),
          if (tab == 1) _prayerPanel(context),
          if (tab == 2) ..._extrasPanel(context),
        ]),
      ),
      if (tab == 0) _occList(context),
      const SliverToBoxAdapter(child: SizedBox(height: 28)),
    ];
    final body = GestureDetector(
      // کشیدن افقی روی صفحه = ماه بعد/قبل
      onHorizontalDragEnd: (d) {
        final v = d.primaryVelocity ?? 0;
        if (v.abs() > 300) _shift(v > 0 ? 1 : -1);
      },
      child: CustomScrollView(slivers: slivers),
    );
    if (widget.embedded) return body;
    return Scaffold(appBar: AppBar(title: const Text('تقویم')), body: body);
  }

  // ───────────── جدول ماه ─────────────
  Widget _monthCard(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final first = t.toDN(cal, viewY, viewM, 1);
    final g = dnToGreg(first);
    final weeks = t.monthGrid(cal, viewY, viewM);
    final tp = t.parts(cal, todayDn);
    final isCurrent = tp.y == viewY && tp.m == viewM;
    final title = cal == Cal.gregorian
        ? '${gregMonthsFa[viewM - 1]} ${faNum(viewY)}'
        : '${Taqvim.monthName(cal, viewM)} ${faNum(viewY)}';
    final sub = cal == Cal.gregorian
        ? '${_label(Cal.jalali, t.jalali(first))} • هفته ${faNum(Taqvim.isoWeek(g.y, g.m, g.d))}'
        : '${g.d} ${gregMonthsEn[g.m - 1]} ${g.y} • هفته ISO ${faNum(Taqvim.isoWeek(g.y, g.m, g.d))}';
    const heads = ['ش', 'ی', 'د', 'س', 'چ', 'پ', 'ج'];
    return Glass(
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 12),
      child: Column(children: [
        Row(children: [
          IconButton(
              tooltip: 'ماه قبل',
              onPressed: () => _shift(-1),
              icon: const Icon(Icons.chevron_right)),
          Expanded(
            child: Column(children: [
              Text(title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              Text(sub,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
            ]),
          ),
          IconButton(
              tooltip: 'ماه بعد',
              onPressed: () => _shift(1),
              icon: const Icon(Icons.chevron_left)),
        ]),
        const SizedBox(height: 6),
        Row(children: [
          for (final (c, l) in [(Cal.jalali, 'شمسی'), (Cal.hijri, 'قمری'), (Cal.gregorian, 'میلادی')])
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 6),
              child: ChoiceChip(
                label: Text(l),
                selected: cal == c,
                visualDensity: VisualDensity.compact,
                onSelected: (_) => _setCal(c),
              ),
            ),
          const Spacer(),
          if (!isCurrent || selDn != todayDn)
            TextButton.icon(
              onPressed: () => _goTo(todayDn),
              icon: const Icon(Icons.today, size: 18),
              label: const Text('امروز'),
            ),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          for (final (i, h) in heads.indexed)
            Expanded(
              child: Center(
                child: Text(h,
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: i == 6 ? const Color(holidayColor) : cs.onSurfaceVariant)),
              ),
            ),
        ]),
        const SizedBox(height: 4),
        for (final w in weeks)
          Row(children: [for (final c in w) Expanded(child: _cell(context, c))]),
        const SizedBox(height: 10),
        // راهنمای رنگ‌ها
        Wrap(spacing: 10, runSpacing: 4, alignment: WrapAlignment.center, children: [
          for (final k in ['religious', 'national', 'ancient', 'cultural', 'world'])
            _legend(Color(tvKinds[k]!.color), tvKinds[k]!.fa),
          _legend(const Color(holidayColor), 'تعطیل'),
          _legend(Colors.orange, 'تکلیف'),
          _legend(Colors.red.shade700, 'امتحان'),
        ]),
      ]),
    );
  }

  Widget _legend(Color c, String s) => Row(mainAxisSize: MainAxisSize.min, children: [
        _dot(c),
        const SizedBox(width: 3),
        Text(s, style: const TextStyle(fontSize: 10.5)),
      ]);

  Widget _cell(BuildContext context, TvCell c) {
    final cs = Theme.of(context).colorScheme;
    final evs = t.events(c.dn);
    final official = evs.any((e) => e.holiday);
    final friday = weekdayOf(c.dn) == 5;
    final sel = c.dn == selDn;
    final isToday = c.dn == todayDn;
    final its = itemsByDn[c.dn] ?? const [];
    final hasExam = its.any((m) => m['kind'] == 'e');
    final hasTask = its.any((m) => m['kind'] == 'a');
    final hasClass = _classesOn(c.dn).isNotEmpty;
    // دو عدد کوچک: دو گاه‌شماری دیگر
    final others = Cal.values.where((x) => x != cal).toList();
    String small(Cal x) {
      final p = t.parts(x, c.dn);
      return x == Cal.gregorian ? '${p.d}' : faNum(p.d);
    }

    const red = Color(holidayColor);
    final fg = sel ? cs.onPrimary : (official || friday ? red : cs.onSurface);
    final kinds = <String>{for (final e in evs) e.event.kind}.take(3).toList();
    return GestureDetector(
      onTap: () {
        setState(() => selDn = c.dn);
        if (c.other) {
          _goTo(c.dn);
        } else {
          _loadTodos();
        }
      },
      child: Opacity(
        opacity: c.other ? .35 : 1,
        child: Container(
          height: 54,
          margin: const EdgeInsets.all(1.5),
          decoration: BoxDecoration(
            color: sel
                ? cs.primary
                : official
                    ? red.withOpacity(.12)
                    : isToday
                        ? cs.primary.withOpacity(.12)
                        : null,
            borderRadius: BorderRadius.circular(12),
            border: isToday && !sel ? Border.all(color: cs.primary, width: 1.4) : null,
          ),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text(cal == Cal.gregorian ? '${c.parts.d}' : faNum(c.parts.d),
                style: TextStyle(
                    fontSize: 15,
                    height: 1.1,
                    fontWeight: FontWeight.w700,
                    color: fg,
                    decoration: hasClass ? TextDecoration.underline : null,
                    decorationColor: sel ? cs.onPrimary : cs.primary)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                for (final x in others)
                  Text(small(x),
                      style: TextStyle(
                          fontSize: 8.5,
                          height: 1.2,
                          color: sel ? cs.onPrimary.withOpacity(.85) : cs.onSurfaceVariant)),
              ]),
            ),
            const SizedBox(height: 2),
            SizedBox(
              height: 5,
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                if (hasTask) _dot(Colors.orange, 4.5),
                if (hasExam) _dot(Colors.red.shade700, 4.5),
                for (final k in kinds) _dot(Color(kindOf(k).color), 4.5),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _dot(Color c, [double s = 6]) => Container(
        width: s,
        height: s,
        margin: const EdgeInsets.symmetric(horizontal: 1),
        decoration: BoxDecoration(color: c, shape: BoxShape.circle),
      );

  // ───────────── جزئیات روز انتخابی ─────────────
  Widget _dayDetail(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final a = t.all(selDn);
    final evs = t.events(selDn);
    final seasons = t.seasons(selDn);
    final sc = t.scorpio(selDn);
    final classes = _classesOn(selDn);
    final items = itemsByDn[selDn] ?? const [];
    final rel = selDn - todayDn;
    final relText = rel == 0
        ? 'امروز'
        : rel == 1
            ? 'فردا'
            : rel == -1
                ? 'دیروز'
                : rel > 0
                    ? '${faNum(rel)} روز دیگر'
                    : '${faNum(-rel)} روز پیش';
    return Glass(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text('${t.weekdayName(selDn)} ${_label(Cal.jalali, a.jalali)}',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
                color: cs.primary.withOpacity(.12), borderRadius: BorderRadius.circular(10)),
            child: Text(relText, style: TextStyle(fontSize: 11, color: cs.primary)),
          ),
        ]),
        const SizedBox(height: 2),
        Text('${_label(Cal.hijri, a.hijri)} — ${a.gregorian.y}/${a.gregorian.m}/${a.gregorian.d}',
            style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
        const SizedBox(height: 6),
        for (final e in evs) _evRow(context, e.event, holiday: e.holiday),
        for (final s in seasons)
          _infoRow(context, Icons.wb_twilight, const Color(0xFFF59E0B), seasonNamesFa[s.kind],
              'ساعت ${_tehranClock(DateTime.fromMillisecondsSinceEpoch(s.ms.round(), isUtc: true))} به وقت تهران'),
        if (weekdayOf(selDn) == 5 && !evs.any((e) => e.holiday))
          _infoRow(context, Icons.weekend_outlined, const Color(holidayColor), 'جمعه', 'تعطیل هفتگی'),
        if (sc.active)
          _infoRow(context, Icons.nightlight_round, const Color(0xFFF59E0B), 'قمر در عقرب',
              sc.enteredToday
                  ? 'ورود: ${_tehranText(sc.entry!)}'
                  : 'تا ${_tehranText(sc.exit!)}'),
        if (evs.isEmpty && seasons.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Text('مناسبت رسمی ندارد.',
                style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
          ),
        // برنامه‌های خود کاربر
        if (classes.isNotEmpty || items.isNotEmpty || todos.isNotEmpty) ...[
          const Divider(height: 18),
          for (final s in classes)
            _infoRow(context, Icons.class_outlined, Color(s.course.color), s.course.name,
                'کلاس • ${minutesToText(s.session.startMin)} تا ${minutesToText(s.session.endMin)}'),
          for (final m in items) _itemRow(context, m),
          for (final td in todos)
            InkWell(
              onTap: () async {
                await AppDb.instance.saveTodo(td.copyWith(done: !td.done));
                _loadTodos();
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(children: [
                  Icon(td.done ? Icons.check_circle : Icons.radio_button_unchecked,
                      size: 20, color: td.done ? cs.primary : cs.outline),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(td.title,
                        style: TextStyle(
                            decoration: td.done ? TextDecoration.lineThrough : null)),
                  ),
                  Text('کار روزانه', style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
                ]),
              ),
            ),
        ] else ...[
          const Divider(height: 18),
          Row(children: [
            Icon(Icons.wb_sunny_outlined, size: 18, color: cs.onSurfaceVariant),
            const SizedBox(width: 8),
            Text('برنامه‌ای برای این روز نیست',
                style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant)),
          ]),
        ],
      ]),
    );
  }

  Widget _itemRow(BuildContext context, Map<String, Object?> m) {
    final exam = m['kind'] == 'e';
    final at = DateTime.tryParse('${m['at']}') ?? DateTime.now();
    final done = (m['done'] as int? ?? 0) == 1;
    final c = exam ? Colors.red.shade700 : Colors.orange;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(children: [
        Icon(exam ? Icons.quiz_outlined : Icons.assignment_outlined, color: c, size: 20),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(exam ? 'امتحان ${m['title']} ${m['course']}' : '${m['title']}',
                style: TextStyle(
                    fontWeight: FontWeight.w600,
                    decoration: done ? TextDecoration.lineThrough : null)),
            Text('${exam ? '' : '${m['course']} • '}ساعت ${minutesToText(at.hour * 60 + at.minute)}',
                style: TextStyle(
                    fontSize: 11.5, color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ]),
        ),
      ]),
    );
  }

  Widget _evRow(BuildContext context, TvEvent e, {bool holiday = false, int? dn}) {
    final cs = Theme.of(context).colorScheme;
    final k = kindOf(e.kind);
    String date = '';
    if (dn != null) {
      final j = t.jalali(dn);
      date = '${faNum(j.d)} ${jalaliMonthsFa[j.m - 1]}';
    }
    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(children: [
        Container(
            width: 4,
            height: 30,
            decoration: BoxDecoration(
                color: Color(k.color), borderRadius: BorderRadius.circular(3))),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(e.fa, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
            Text(
                '${k.fa}${holiday ? ' • تعطیل رسمی' : ''}${e.cal == Cal.hijri ? ' • قمری' : e.cal == Cal.gregorian ? ' • میلادی' : ''}',
                style: TextStyle(
                    fontSize: 11, color: holiday ? const Color(holidayColor) : cs.onSurfaceVariant)),
          ]),
        ),
        if (date.isNotEmpty)
          Text(date, style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
      ]),
    );
    if (dn == null) return row;
    return InkWell(onTap: () => _goTo(dn), child: row);
  }

  Widget _infoRow(BuildContext context, IconData icon, Color c, String title, String sub) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Icon(icon, color: c, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
              Text(sub,
                  style: TextStyle(
                      fontSize: 11.5, color: Theme.of(context).colorScheme.onSurfaceVariant)),
            ]),
          ),
        ]),
      );

  /// زمان UTC ← «۲۰ آذر ساعت ۱۴:۰۵» به وقت تهران
  String _tehranText(DateTime utc) {
    final l = utc.add(const Duration(minutes: 210));
    final j = t.jalali(gregToDN(l.year, l.month, l.day));
    return '${faNum(j.d)} ${jalaliMonthsFa[j.m - 1]} ساعت ${minutesToText(l.hour * 60 + l.minute)}';
  }

  String _tehranClock(DateTime utc) {
    final l = utc.add(const Duration(minutes: 210));
    return minutesToText(l.hour * 60 + l.minute);
  }

  // ───────────── سه تب زیر تقویم ─────────────
  Widget _tabs() => SegmentedButton<int>(
        showSelectedIcon: false,
        segments: const [
          ButtonSegment(value: 0, icon: Icon(Icons.star_outline, size: 18), label: Text('مناسبت‌ها')),
          ButtonSegment(value: 1, icon: Icon(Icons.mosque_outlined, size: 18), label: Text('اوقات شرعی')),
          ButtonSegment(value: 2, icon: Icon(Icons.nightlight_outlined, size: 18), label: Text('ذکر و ماه')),
        ],
        selected: {tab},
        onSelectionChanged: (v) => setState(() => tab = v.first),
      );

  // ── مناسبت‌ها ──
  int get _occJalaliYear => t.jalali(selDn).y;

  List<(int, DayEvent)> _occurrences(int jy) {
    if (_occYear == jy) return _occAll;
    final a = t.toDN(Cal.jalali, jy, 1, 1), b = t.toDN(Cal.jalali, jy + 1, 1, 1);
    final out = <(int, DayEvent)>[];
    for (var dn = a; dn < b; dn++) {
      for (final e in t.events(dn)) {
        out.add((dn, e));
      }
    }
    _occYear = jy;
    return _occAll = out;
  }

  Widget _occFilters(BuildContext context) {
    final jy = _occJalaliYear;
    final all = _occurrences(jy);
    final chips = <(String, String)>[
      ('all', 'همه'),
      for (final k in ['religious', 'national', 'ancient', 'cultural', 'world']) (k, tvKinds[k]!.fa),
      ('holiday', 'تعطیلات'),
      ('scorpio', 'قمر در عقرب'),
    ];
    return Glass(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text('مناسبت‌های سال ${faNum(jy)}',
                style: const TextStyle(fontWeight: FontWeight.w800)),
          ),
          Text('${faNum(all.length)} مورد',
              style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
        ]),
        const SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final (k, l) in chips)
            ChoiceChip(
              label: Text(l, style: const TextStyle(fontSize: 12)),
              avatar: k == 'all' || k == 'holiday' || k == 'scorpio'
                  ? null
                  : _dot(Color(kindOf(k).color), 8),
              selected: occKind == k,
              visualDensity: VisualDensity.compact,
              onSelected: (_) => setState(() => occKind = k),
            ),
        ]),
        if (occKind == 'scorpio') ...[
          const SizedBox(height: 10),
          ..._scorpioBlock(context),
        ],
      ]),
    );
  }

  List<Widget> _scorpioBlock(BuildContext context) {
    final sc = t.scorpio(todayDn);
    final list = _scorpioUpcoming ??= upcomingScorpio(todayDn, count: 5, days: 160);
    return [
      _infoRow(
          context,
          Icons.nightlight_round,
          sc.active ? const Color(0xFFF59E0B) : Theme.of(context).colorScheme.primary,
          sc.active ? 'قمر در عقرب — امروز فعال است' : 'قمر در عقرب — امروز فعال نیست',
          sc.active
              ? 'ماه در برج عقرب است؛ طبق سنت برای شروع کارهای مهم ملاحظه شود.'
              : 'پنجره‌های پیش‌رو در زیر آمده است.'),
      for (final w in list)
        Padding(
          padding: const EdgeInsetsDirectional.only(start: 30, top: 2),
          child: Text('از ${_tehranText(w.entry!)} تا ${_tehranText(w.exit!)}',
              style: const TextStyle(fontSize: 12)),
        ),
      Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text('بازه طول دایرةالبروجی ۲۱۰ تا ۲۴۰ درجه، به وقت تهران.',
            style: TextStyle(fontSize: 10.5, color: Theme.of(context).colorScheme.onSurfaceVariant)),
      ),
    ];
  }

  // فهرست تنبل مناسبت‌ها (گروه‌بندی به ماه شمسی)
  Widget _occList(BuildContext context) {
    if (occKind == 'scorpio') return const SliverToBoxAdapter(child: SizedBox());
    final all = _occurrences(_occJalaliYear);
    final filtered = all.where((x) {
      final e = x.$2;
      if (occKind == 'all') return true;
      if (occKind == 'holiday') return e.holiday;
      return e.event.kind == occKind;
    }).toList();
    final rows = <_OccRow>[];
    var lastM = 0;
    for (final (dn, e) in filtered) {
      final m = t.jalali(dn).m;
      if (m != lastM) {
        rows.add(_OccRow.header(m, filtered.where((x) => t.jalali(x.$1).m == m).length));
        lastM = m;
      }
      rows.add(_OccRow.event(dn, e));
    }
    if (rows.isEmpty) {
      return const SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Center(child: Text('موردی با این فیلتر نیست.')),
        ),
      );
    }
    final cs = Theme.of(context).colorScheme;
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
      sliver: SliverList.builder(
        itemCount: rows.length,
        itemBuilder: (_, i) {
          final r = rows[i];
          if (r.month != null) {
            return Padding(
              padding: const EdgeInsets.only(top: 12, bottom: 2),
              child: Row(children: [
                Text(jalaliMonthsFa[r.month! - 1],
                    style: TextStyle(fontWeight: FontWeight.w800, color: cs.primary)),
                const SizedBox(width: 8),
                Text('${faNum(r.count)} مناسبت',
                    style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
                const SizedBox(width: 8),
                Expanded(child: Divider(color: cs.outlineVariant)),
              ]),
            );
          }
          return _evRow(context, r.ev!.event, holiday: r.ev!.holiday, dn: r.dn);
        },
      ),
    );
  }

  // ── اوقات شرعی ──
  Future<void> _pickCity() async {
    final c = await showCityPicker(context, online: false, title: 'شهر اوقات شرعی');
    final tc = cityById(c?.taqvimId);
    if (tc == null || !mounted) return;
    setState(() => city = tc);
    await AppDb.instance.setSetting('taqvim.city', tc.id);
  }

  Widget _prayerPanel(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final p = t.prayers(selDn, city, method: method);
    final isToday = selDn == todayDn;
    // ساعت فعلی به وقت محلی شهر
    final nowCity = DateTime.now().toUtc().add(Duration(minutes: (p.offset * 60).round()));
    final nowMin = nowCity.hour * 60 + nowCity.minute;
    final next = isToday
        ? nextPrayer(p, nowMin, tomorrow: t.prayers(selDn + 1, city, method: method))
        : null;
    final qb = t.qibla(city);
    const rows = [
      ('fajr', Icons.wb_twilight),
      ('sunrise', Icons.wb_sunny_outlined),
      ('dhuhr', Icons.light_mode_outlined),
      ('asr', Icons.sunny_snowing),
      ('sunset', Icons.wb_twighlight),
      ('maghrib', Icons.mosque_outlined),
      ('isha', Icons.nightlight_outlined),
      ('midnight', Icons.dark_mode_outlined),
    ];
    final sunRep = sunQiblaReport(selDn, city.lat, city.lon, p.offset, qb);
    return Glass(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: _pickCity,
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.location_on_outlined, color: cs.primary, size: 20),
                const SizedBox(width: 4),
                Text(city.fa, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                const Icon(Icons.keyboard_arrow_down_rounded, size: 20),
              ]),
            ),
          ),
          const Spacer(),
          Flexible(
            child: DropdownButton<String>(
              value: method,
              isDense: true,
              isExpanded: true,
              underline: const SizedBox(),
              style: TextStyle(fontSize: 12, color: cs.onSurface),
              items: [
                for (final m in prayerMethods)
                  DropdownMenuItem(
                      value: m.id, child: Text(m.fa, overflow: TextOverflow.ellipsis)),
              ],
              onChanged: (v) async {
                if (v == null) return;
                setState(() => method = v);
                await AppDb.instance.setSetting('taqvim.method', v);
              },
            ),
          ),
        ]),
        if (next != null)
          Container(
            margin: const EdgeInsets.only(top: 8),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
                color: cs.primary.withOpacity(.12), borderRadius: BorderRadius.circular(14)),
            child: Row(children: [
              Icon(Icons.timer_outlined, color: cs.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                    '${next.tomorrow ? 'اذان صبح فردا' : prayerNamesFa[next.key]} — ${faNum(next.at)}',
                    style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
              if (next.inMin != null)
                Text(
                    'مانده ${faNum(next.inMin! ~/ 60)}:${faNum((next.inMin! % 60).toString().padLeft(2, '0'))}',
                    style: TextStyle(color: cs.primary, fontWeight: FontWeight.w700, fontSize: 12.5)),
            ]),
          ),
        const SizedBox(height: 8),
        GridView.count(
          crossAxisCount: 4,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          childAspectRatio: .95,
          mainAxisSpacing: 6,
          crossAxisSpacing: 6,
          children: [
            for (final (k, ic) in rows)
              Container(
                decoration: BoxDecoration(
                  color: next?.key == k && !next!.tomorrow
                      ? cs.primary.withOpacity(.18)
                      : cs.surfaceContainerHighest.withOpacity(.35),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(ic, size: 18, color: cs.primary),
                  const SizedBox(height: 4),
                  Text(faNum(p.text(k)),
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                  Text(prayerNamesFa[k]!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 10, color: cs.onSurfaceVariant)),
                ]),
              ),
          ],
        ),
        const SizedBox(height: 8),
        _infoRow(context, Icons.explore_outlined, const Color(0xFF10B981),
            'قبله: ${faNum(qb.toStringAsFixed(1))}° از شمال',
            [
              for (final s in sunRep)
                if (s.alt > 0)
                  'ساعت ${faNum(s.hour)}: خورشید ${faNum(s.delta.abs().round())}° ${s.delta < 0 ? 'چپ' : 'راست'} قبله',
            ].join(' • ')),
        Text('زمان‌ها به وقت محلی ${city.fa} (UTC${p.offset >= 0 ? '+' : ''}${_offText(p.offset)})',
            style: TextStyle(fontSize: 10.5, color: cs.onSurfaceVariant)),
      ]),
    );
  }

  String _offText(double o) {
    final m = (o.abs() * 60).round();
    return faNum('${o < 0 ? '-' : ''}${m ~/ 60}${m % 60 == 0 ? '' : ':${(m % 60).toString().padLeft(2, '0')}'}');
  }

  // ── ذکر و ماه ──
  List<Widget> _extrasPanel(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final moon = t.moon(selDn);
    final sc = t.scorpio(selDn);
    final z = t.zikr(selDn);
    final ayah = ayahOfDay(selDn, quoteShift), hadith = hadithOfDay(selDn, quoteShift);
    return [
      Glass(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: Column(children: [
          _infoRow(
              context,
              moon.phase == 0 ? Icons.brightness_1_outlined : Icons.brightness_3,
              const Color(0xFF8B5CF6),
              'ماه: ${moon.nameFa}',
              '${faNum((moon.illum * 100).round())}٪ روشنایی • ${moon.waxing ? 'رو به افزایش' : 'رو به کاهش'} • ${_label(Cal.hijri, t.hijri(selDn))}'),
          _infoRow(
              context,
              Icons.nightlight_round,
              sc.active ? const Color(0xFFF59E0B) : cs.onSurfaceVariant,
              sc.active ? 'قمر در عقرب فعال است' : 'قمر در عقرب نیست',
              sc.active
                  ? 'از ${_tehranText(sc.entry!)} تا ${_tehranText(sc.exit!)}'
                  : (sc.entry != null ? 'پنجره بعدی از ${_tehranText(sc.entry!)}' : 'برای دیدن پنجره‌های بعدی، فیلتر «قمر در عقرب» در مناسبت‌ها')),
        ]),
      ),
      const SizedBox(height: 10),
      Glass(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Expanded(
                child: Text('ذکر روز', style: TextStyle(fontWeight: FontWeight.w800))),
            Text(t.weekdayName(selDn), style: TextStyle(fontSize: 12, color: cs.primary)),
          ]),
          const SizedBox(height: 8),
          Center(
            child: Text(z.key,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: cs.primary)),
          ),
          const SizedBox(height: 6),
          Text('معنی: ${z.meaning}', style: const TextStyle(fontSize: 12.5)),
          Text('ثواب: ${z.benefit}', style: const TextStyle(fontSize: 12.5)),
          Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              tilePadding: EdgeInsets.zero,
              dense: true,
              title: const Text('توضیح بیشتر', style: TextStyle(fontSize: 12.5)),
              children: [
                Text(z.note, style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
              ],
            ),
          ),
        ]),
      ),
      const SizedBox(height: 10),
      Glass(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Expanded(
                child: Text('آیه و حدیث', style: TextStyle(fontWeight: FontWeight.w800))),
            TextButton.icon(
              onPressed: () => setState(() => quoteShift++),
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('تازه'),
            ),
          ]),
          _quote(context, 'آیه', const Color(0xFF10B981), ayah),
          const SizedBox(height: 10),
          _quote(context, 'حدیث', const Color(0xFF3B82F6), hadith),
        ]),
      ),
    ];
  }

  Widget _quote(BuildContext context, String tag, Color c, TvQuote q) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
          color: c.withOpacity(.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: c.withOpacity(.25))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(8)),
            child: Text(tag, style: const TextStyle(color: Colors.white, fontSize: 11)),
          ),
          const SizedBox(width: 8),
          Text(q.title, style: const TextStyle(fontWeight: FontWeight.w700)),
        ]),
        const SizedBox(height: 8),
        Text(q.text, style: const TextStyle(fontSize: 16, height: 1.7)),
        const SizedBox(height: 4),
        Text('${q.tr} — ${q.sr}', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
      ]),
    );
  }
}
