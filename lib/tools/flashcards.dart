import 'dart:math';

import 'package:flutter/material.dart';

import '../db/app_db.dart';
import '../models/models.dart';
import '../screens/terms_screen.dart' show confirmDelete;
import '../utils/fa.dart';
import '../widgets/anim.dart';
import '../widgets/glass.dart';

// ---------- منطق لایتنر ----------

/// فاصله مرور هر جعبه (روز): جعبه ۱ تا ۵
const _intervals = [0, 1, 3, 7, 14];

/// رنگ هر جعبه
const _boxColors = [
  Color(0xFFEF4444),
  Color(0xFFF97316),
  Color(0xFFF59E0B),
  Color(0xFF0EA5E9),
  Color(0xFF10B981),
];

/// پایان امروز به‌صورت متن ISO برای مقایسه در SQL
String _endOfToday() {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day, 23, 59, 59).toIso8601String();
}

/// آیا کارت امروز باید مرور شود؟ (null یعنی بله)
bool _isDue(String? due) =>
    due == null || due.compareTo(_endOfToday()) <= 0;

/// زمان مرور همه کارت‌های یک دسته: id → due
Future<Map<int, String?>> _dueMap(int deckId) async {
  final db = await AppDb.instance.db;
  final rows = await db.query('flashcards',
      columns: ['id', 'due'], where: 'deck_id = ?', whereArgs: [deckId]);
  return {for (final r in rows) r['id'] as int: r['due'] as String?};
}

/// تعداد کارت‌های «امروز» هر دسته: deckId → تعداد
Future<Map<int, int>> _dueCounts() async {
  final db = await AppDb.instance.db;
  final rows = await db.rawQuery(
      'SELECT deck_id, COUNT(*) AS n FROM flashcards '
      'WHERE due IS NULL OR due <= ? GROUP BY deck_id',
      [_endOfToday()]);
  return {for (final r in rows) r['deck_id'] as int: r['n'] as int};
}

/// ثبت جواب در لایتنر: درست → جعبه بعد، غلط → جعبه اول و همین امروز
Future<int> _applyLeitner(Flashcard c, bool knew) async {
  final box = knew ? min(c.box + 1, 4) : 0;
  final due = knew
      ? DateTime.now().add(Duration(days: _intervals[box]))
      : DateTime.now();
  final db = await AppDb.instance.db;
  await db.update(
      'flashcards', {'box': box, 'due': due.toIso8601String()},
      where: 'id = ?', whereArgs: [c.id]);
  return box;
}

/// متن «کی مرور شود»
String _dueText(String? due) {
  if (_isDue(due)) return 'امروز';
  final d = DateTime.tryParse(due!);
  if (d == null) return 'امروز';
  final n = DateTime.now();
  final days = DateTime(d.year, d.month, d.day)
      .difference(DateTime(n.year, n.month, n.day))
      .inDays;
  return days == 1 ? 'فردا' : '${faNum(days)} روز دیگر';
}

/// کارت توضیح کوتاه بالای صفحه
class _Info extends StatelessWidget {
  final String text;
  const _Info(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Glass(
          tint: palette[5],
          padding: const EdgeInsets.all(14),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.info_outline, color: palette[5], size: 20),
            const SizedBox(width: 10),
            Expanded(child: Text(text, style: const TextStyle(height: 1.6))),
          ]),
        ),
      );
}

// ---------- فهرست دسته‌ها ----------

/// فهرست دسته‌های فلش‌کارت
class DecksScreen extends StatefulWidget {
  const DecksScreen({super.key});

  @override
  State<DecksScreen> createState() => _DecksScreenState();
}

class _DecksScreenState extends State<DecksScreen> {
  List<Deck> decks = [];
  Map<int, int> due = {};
  List<Course> courses = [];
  int? courseFilter; // null = همه
  bool showInfo = true;
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final d = await AppDb.instance.decks();
    final du = await _dueCounts();
    final cs = await AppDb.instance.allCourses();
    if (mounted) {
      setState(() {
        decks = d;
        due = du;
        courses = cs;
        loading = false;
      });
    }
  }

  String? _courseName(int? id) {
    for (final c in courses) {
      if (c.id == id) return c.name;
    }
    return null;
  }

  /// ساخت یا ویرایش دسته (نام + درس)
  Future<void> _editDeck([Deck? old]) async {
    final name = TextEditingController(text: old?.name ?? '');
    int? course = old?.courseId;
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Padding(
          padding: EdgeInsets.fromLTRB(
              16, 0, 16, 16 + MediaQuery.of(ctx).viewInsets.bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(old == null ? 'دسته جدید' : 'ویرایش دسته',
                  style: Theme.of(ctx).textTheme.titleLarge),
              const SizedBox(height: 16),
              TextField(
                controller: name,
                autofocus: old == null,
                decoration: const InputDecoration(
                    labelText: 'نام دسته', hintText: 'مثلاً اصطلاحات شبکه'),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int?>(
                value: courses.any((c) => c.id == course) ? course : null,
                decoration: const InputDecoration(labelText: 'درس (اختیاری)'),
                items: [
                  const DropdownMenuItem(value: null, child: Text('بدون درس')),
                  ...courses.map((c) =>
                      DropdownMenuItem(value: c.id, child: Text(c.name))),
                ],
                onChanged: (v) => setS(() => course = v),
              ),
              const SizedBox(height: 16),
              FilledButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('ذخیره')),
            ],
          ),
        ),
      ),
    );
    final n = name.text.trim();
    name.dispose();
    if (ok != true || n.isEmpty) return;
    await AppDb.instance.saveDeck(Deck(id: old?.id, name: n, courseId: course));
    _load();
  }

  Future<void> _deckMenu(Deck d) async {
    final a = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('ویرایش نام و درس'),
              onTap: () => Navigator.pop(ctx, 'e')),
          ListTile(
              leading: const Icon(Icons.delete_outline),
              title: const Text('حذف دسته'),
              onTap: () => Navigator.pop(ctx, 'd')),
        ]),
      ),
    );
    if (!mounted) return;
    if (a == 'e') _editDeck(d);
    if (a == 'd' &&
        await confirmDelete(context, 'دسته «${d.name}» و همه کارت‌هایش حذف شود؟')) {
      await AppDb.instance.deleteDeck(d.id!);
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    // فقط درس‌هایی که دسته دارند در فیلتر می‌آیند
    final usedCourses = courses
        .where((c) => decks.any((d) => d.courseId == c.id))
        .toList();
    final shown = courseFilter == null
        ? decks
        : decks.where((d) => d.courseId == courseFilter).toList();
    final totalDue = due.values.fold<int>(0, (a, b) => a + b);
    return Scaffold(
      appBar: AppBar(title: const Text('فلش‌کارت'), actions: [
        IconButton(
            tooltip: 'راهنما',
            icon: Icon(showInfo ? Icons.info : Icons.info_outline),
            onPressed: () => setState(() => showInfo = !showInfo)),
      ]),
      floatingActionButton: FloatingActionButton.extended(
          onPressed: _editDeck,
          icon: const Icon(Icons.add),
          label: const Text('دسته جدید')),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
              children: [
                if (showInfo)
                  const _Info(
                      'کارت‌ها را در دسته‌ها بنویس و با روش لایتنر مرور کن: '
                      'هر کارتی که بلد باشی دیرتر دوباره می‌آید. نگه‌داشتن روی دسته = ویرایش.'),
                if (decks.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Row(children: [
                      Expanded(
                        child: PastelTile(
                            icon: Icons.style_outlined,
                            color: palette[0],
                            title: 'دسته‌ها',
                            value: Text(faNum(decks.length),
                                style: const TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w800))),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: PastelTile(
                            icon: Icons.today_outlined,
                            color: palette[3],
                            title: 'مرور امروز',
                            value: Text(faNum(totalDue),
                                style: const TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w800))),
                      ),
                    ]),
                  ),
                if (usedCourses.isNotEmpty)
                  SizedBox(
                    height: 44,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        Padding(
                          padding: const EdgeInsetsDirectional.only(end: 8),
                          child: ChoiceChip(
                              label: const Text('همه'),
                              selected: courseFilter == null,
                              onSelected: (_) =>
                                  setState(() => courseFilter = null)),
                        ),
                        ...usedCourses.map((c) => Padding(
                              padding:
                                  const EdgeInsetsDirectional.only(end: 8),
                              child: ChoiceChip(
                                  label: Text(c.name),
                                  selected: courseFilter == c.id,
                                  onSelected: (_) =>
                                      setState(() => courseFilter = c.id)),
                            )),
                      ],
                    ),
                  ),
                const SizedBox(height: 8),
                if (shown.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(40),
                    child: Text(
                        decks.isEmpty
                            ? 'یک دسته بساز، مثلاً «اصطلاحات شبکه» 🃏'
                            : 'برای این درس دسته‌ای نیست',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: cs.onSurfaceVariant)),
                  ),
                ...stagger(shown.map((d) => _deckCard(d)).toList()),
              ],
            ),
    );
  }

  Widget _deckCard(Deck d) {
    final cs = Theme.of(context).colorScheme;
    final p = d.total == 0 ? 0.0 : d.known / d.total;
    final dn = due[d.id] ?? 0;
    final color = palette[(d.id ?? 0) % palette.length];
    final course = _courseName(d.courseId);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Pressable(
        onTap: () async {
          await Navigator.push(context,
              MaterialPageRoute(builder: (_) => DeckScreen(deck: d)));
          _load();
        },
        onLongPress: () => _deckMenu(d),
        child: Glass(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [
                IconBadge(Icons.style, color),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(d.name,
                          style: const TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 16)),
                      const SizedBox(height: 2),
                      Text(
                          [
                            '${faNum(d.total)} کارت',
                            if (course != null) course,
                          ].join(' • '),
                          style: TextStyle(
                              color: cs.onSurfaceVariant, fontSize: 13)),
                    ],
                  ),
                ),
                if (dn > 0)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                        color: palette[3].withOpacity(.15),
                        borderRadius: BorderRadius.circular(20)),
                    child: Text('${faNum(dn)} امروز',
                        style: TextStyle(
                            color: palette[3],
                            fontWeight: FontWeight.w700,
                            fontSize: 12)),
                  ),
                const SizedBox(width: 6),
                ArrowDot(color: color),
              ]),
              const SizedBox(height: 12),
              StripedProgress(
                  value: p,
                  color: color,
                  label: '${faNum((p * 100).round())}٪'),
              const SizedBox(height: 4),
              Text('یادگرفته: ${faNum(d.known)} از ${faNum(d.total)}',
                  style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12)),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------- جزئیات یک دسته ----------

/// کارت‌های یک دسته
class DeckScreen extends StatefulWidget {
  final Deck deck;
  const DeckScreen({super.key, required this.deck});

  @override
  State<DeckScreen> createState() => _DeckScreenState();
}

class _DeckScreenState extends State<DeckScreen> {
  List<Flashcard> cards = [];
  Map<int, String?> due = {};
  final search = TextEditingController();
  int? boxFilter; // null = همه جعبه‌ها
  bool showInfo = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final c = await AppDb.instance.cards(widget.deck.id!);
    final d = await _dueMap(widget.deck.id!);
    if (mounted) {
      setState(() {
        cards = c;
        due = d;
      });
    }
  }

  List<Flashcard> get _dueCards =>
      cards.where((c) => _isDue(due[c.id])).toList();

  /// ویرایشگر چندخطی کارت
  Future<void> _edit([Flashcard? c]) async {
    final front = TextEditingController(text: c?.front);
    final back = TextEditingController(text: c?.back);
    var added = 0;
    // نتیجه: 'save' ذخیره و بستن، 'next' ذخیره و کارت بعدی
    Future<String?> open() => showModalBottomSheet<String>(
          context: context,
          isScrollControlled: true,
          showDragHandle: true,
          builder: (ctx) => Padding(
            padding: EdgeInsets.fromLTRB(
                16, 0, 16, 16 + MediaQuery.of(ctx).viewInsets.bottom),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                      c == null
                          ? (added == 0
                              ? 'کارت جدید'
                              : 'کارت جدید (${faNum(added)} اضافه شد)')
                          : 'ویرایش کارت',
                      style: Theme.of(ctx).textTheme.titleLarge),
                  const SizedBox(height: 16),
                  TextField(
                      controller: front,
                      autofocus: true,
                      minLines: 2,
                      maxLines: 6,
                      keyboardType: TextInputType.multiline,
                      decoration: const InputDecoration(
                          labelText: 'رو (سؤال)',
                          alignLabelWithHint: true)),
                  const SizedBox(height: 12),
                  TextField(
                      controller: back,
                      minLines: 3,
                      maxLines: 8,
                      keyboardType: TextInputType.multiline,
                      decoration: const InputDecoration(
                          labelText: 'پشت (جواب)', alignLabelWithHint: true)),
                  const SizedBox(height: 16),
                  Row(children: [
                    if (c == null) ...[
                      Expanded(
                        child: OutlinedButton(
                            onPressed: () => Navigator.pop(ctx, 'next'),
                            child: const Text('ذخیره و بعدی')),
                      ),
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      child: FilledButton(
                          onPressed: () => Navigator.pop(ctx, 'save'),
                          child: const Text('ذخیره')),
                    ),
                  ]),
                ],
              ),
            ),
          ),
        );

    while (true) {
      final r = await open();
      if (r == null || front.text.trim().isEmpty) break;
      // ویرایش، جعبه را نگه می‌دارد؛ ستون due دست نمی‌خورد
      await AppDb.instance.saveCard(Flashcard(
          id: c?.id,
          deckId: widget.deck.id!,
          front: front.text.trim(),
          back: back.text.trim(),
          box: c?.box ?? 0));
      added++;
      if (r != 'next' || !mounted) break;
      front.clear();
      back.clear();
    }
    front.dispose();
    back.dispose();
    _load();
  }

  Future<void> _delete(Flashcard c) async {
    if (!await confirmDelete(context, 'این کارت حذف شود؟')) return;
    await AppDb.instance.deleteCard(c.id!);
    _load();
  }

  /// ورود گروهی کارت‌ها: هر خط «سؤال :: جواب» (یا با Tab)
  Future<void> _import() async {
    final ctl = TextEditingController();
    final text = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
            16, 0, 16, 16 + MediaQuery.of(ctx).viewInsets.bottom),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('ورود گروهی کارت',
                  style: Theme.of(ctx).textTheme.titleLarge),
              const SizedBox(height: 6),
              const Text('هر خط یک کارت:  سؤال :: جواب'),
              const SizedBox(height: 12),
              TextField(
                  controller: ctl,
                  maxLines: 8,
                  minLines: 4,
                  decoration: const InputDecoration(
                      hintText: 'RAM :: حافظه موقت\nCPU :: پردازنده')),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                icon: const Icon(Icons.sticky_note_2_outlined),
                label: const Text('برداشتن از یک یادداشت'),
                onPressed: () async {
                  final notes = await AppDb.instance.notes();
                  if (!ctx.mounted) return;
                  final n = await showModalBottomSheet<Note>(
                    context: ctx,
                    builder: (c2) => SafeArea(
                      child: ListView.builder(
                        shrinkWrap: true,
                        itemCount: notes.length,
                        itemBuilder: (_, i) => ListTile(
                          leading: const Icon(Icons.notes),
                          title: Text(notes[i].title.isEmpty
                              ? 'بی‌عنوان'
                              : notes[i].title),
                          onTap: () => Navigator.pop(c2, notes[i]),
                        ),
                      ),
                    ),
                  );
                  if (n != null) ctl.text = n.body;
                },
              ),
              const SizedBox(height: 12),
              FilledButton(
                  onPressed: () => Navigator.pop(ctx, ctl.text),
                  child: const Text('ساخت کارت‌ها')),
            ],
          ),
        ),
      ),
    );
    ctl.dispose();
    if (text == null) return;
    var n = 0;
    for (final raw in text.split('\n')) {
      final l = raw.trim().replaceFirst(RegExp(r'^[-*•]\s*'), '');
      final parts = l.contains('::') ? l.split('::') : l.split('\t');
      if (parts.length < 2) continue;
      final f = parts.first.trim(), b = parts.sublist(1).join(' ').trim();
      if (f.isEmpty || b.isEmpty) continue;
      await AppDb.instance
          .saveCard(Flashcard(deckId: widget.deck.id!, front: f, back: b));
      n++;
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(
              n == 0 ? 'خطی با «::» پیدا نشد' : '${faNum(n)} کارت اضافه شد')));
    }
    _load();
  }

  /// انتخاب نوع مطالعه با توضیح هر حالت
  Future<void> _chooseStudy() async {
    final dueCards = _dueCards;
    var shuffle = true;
    final mode = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('چطور مطالعه کنی؟',
                    style: Theme.of(ctx).textTheme.titleLarge),
                const SizedBox(height: 16),
                _ModeTile(
                  icon: Icons.auto_awesome_motion,
                  color: palette[0],
                  title: 'مرور لایتنر',
                  desc: dueCards.isEmpty
                      ? 'امروز کارتی برای مرور نمانده 🎉 فردا سر بزن.'
                      : 'فقط ${faNum(dueCards.length)} کارتِ موعد امروز. '
                          'بلد بودی → جعبه بعد و دیرتر برمی‌گردد؛ '
                          'بلد نبودی → جعبه ۱ و همین امروز.',
                  onTap: dueCards.isEmpty
                      ? null
                      : () => Navigator.pop(ctx, 'l'),
                ),
                const SizedBox(height: 12),
                _ModeTile(
                  icon: Icons.menu_book_outlined,
                  color: palette[2],
                  title: 'مطالعه عادی',
                  desc: 'همه ${faNum(cards.length)} کارت، بدون تغییر جعبه‌ها. '
                      'برای دوره سریع قبل از امتحان.',
                  onTap: () => Navigator.pop(ctx, 'n'),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Text('درهم', style: TextStyle(fontSize: 12)),
                    Switch(
                        value: shuffle,
                        onChanged: (v) => setS(() => shuffle = v)),
                  ]),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (mode == null || !mounted) return;
    await Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => mode == 'l'
                ? StudyScreen(cards: dueCards)
                : StudyScreen(cards: cards, leitner: false, shuffle: shuffle)));
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final counts = List.filled(5, 0);
    for (final c in cards) {
      counts[c.box.clamp(0, 4)]++;
    }
    final q = search.text.trim().toLowerCase();
    final shown = cards.where((c) {
      if (boxFilter != null && c.box != boxFilter) return false;
      if (q.isEmpty) return true;
      return c.front.toLowerCase().contains(q) ||
          c.back.toLowerCase().contains(q);
    }).toList();
    final dueN = _dueCards.length;

    return Scaffold(
      appBar: AppBar(title: Text(widget.deck.name), actions: [
        IconButton(
            tooltip: 'راهنما',
            icon: Icon(showInfo ? Icons.info : Icons.info_outline),
            onPressed: () => setState(() => showInfo = !showInfo)),
        IconButton(
          tooltip: 'ورود گروهی',
          icon: const Icon(Icons.playlist_add),
          onPressed: _import,
        ),
        IconButton(
          tooltip: 'حذف دسته',
          icon: const Icon(Icons.delete_outline),
          onPressed: () async {
            if (await confirmDelete(context, 'دسته و همه کارت‌هایش حذف شود؟')) {
              await AppDb.instance.deleteDeck(widget.deck.id!);
              if (context.mounted) Navigator.pop(context);
            }
          },
        ),
      ]),
      floatingActionButton: FloatingActionButton(
          tooltip: 'کارت جدید',
          onPressed: _edit,
          child: const Icon(Icons.add)),
      body: CustomScrollView(slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              if (showInfo)
                const _Info(
                    'هر کارت در یکی از ۵ جعبه است. جعبه ۱ هر روز، ۲ بعد از ۱ روز، '
                    '۳ بعد از ۳ روز، ۴ بعد از ۷ روز و ۵ بعد از ۱۴ روز مرور می‌شود. '
                    'روی هر جعبه بزن تا فقط کارت‌های آن را ببینی.'),
              // نمای ۵ جعبه
              Row(
                children: List.generate(5, (b) {
                  final sel = boxFilter == b;
                  return Expanded(
                    child: Padding(
                      padding: EdgeInsetsDirectional.only(end: b < 4 ? 8 : 0),
                      child: Pressable(
                        onTap: () =>
                            setState(() => boxFilter = sel ? null : b),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            color: _boxColors[b].withOpacity(sel ? .30 : .12),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                                color: sel
                                    ? _boxColors[b]
                                    : _boxColors[b].withOpacity(.25),
                                width: sel ? 2 : 1),
                          ),
                          child: Column(children: [
                            Icon(Icons.inventory_2_outlined,
                                color: _boxColors[b], size: 20),
                            const SizedBox(height: 4),
                            Text(faNum(counts[b]),
                                style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 18,
                                    color: _boxColors[b])),
                            Text('جعبه ${faNum(b + 1)}',
                                style: const TextStyle(fontSize: 11)),
                            Text(
                                _intervals[b] == 0
                                    ? 'هر روز'
                                    : '${faNum(_intervals[b])} روز',
                                style: TextStyle(
                                    fontSize: 10,
                                    color: cs.onSurfaceVariant)),
                          ]),
                        ),
                      ),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20))),
                onPressed: cards.isEmpty ? null : _chooseStudy,
                icon: const Icon(Icons.play_arrow),
                label: Text(cards.isEmpty
                    ? 'اول چند کارت بساز'
                    : dueN == 0
                        ? 'مطالعه (امروز مرور نداری)'
                        : 'شروع مطالعه • ${faNum(dueN)} کارت امروز'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: search,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'جستجو در کارت‌ها',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: search.text.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => setState(search.clear)),
                ),
              ),
              const SizedBox(height: 12),
              if (shown.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(32),
                  child: Text(
                      cards.isEmpty
                          ? 'با دکمه + کارت بساز یا از «ورود گروهی» استفاده کن.'
                          : 'کارتی پیدا نشد',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: cs.onSurfaceVariant)),
                ),
            ]),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 90),
          sliver: SliverList(
            delegate: SliverChildBuilderDelegate(
              (_, i) => _cardTile(shown[i]),
              childCount: shown.length,
            ),
          ),
        ),
      ]),
    );
  }

  Widget _cardTile(Flashcard c) {
    final cs = Theme.of(context).colorScheme;
    final col = _boxColors[c.box.clamp(0, 4)];
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Glass(
        padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
        onTap: () => _edit(c),
        child: Row(children: [
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
                color: col.withOpacity(.15), shape: BoxShape.circle),
            child: Text(faNum(c.box + 1),
                style: TextStyle(color: col, fontWeight: FontWeight.w800)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(c.front,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(c.back,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: cs.onSurfaceVariant)),
                const SizedBox(height: 2),
                Text('مرور: ${_dueText(due[c.id])}',
                    style: TextStyle(fontSize: 11, color: col)),
              ],
            ),
          ),
          PopupMenuButton<String>(
            onSelected: (v) => v == 'e' ? _edit(c) : _delete(c),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'e', child: Text('ویرایش')),
              PopupMenuItem(value: 'd', child: Text('حذف')),
            ],
          ),
        ]),
      ),
    );
  }
}

/// گزینه حالت مطالعه
class _ModeTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title, desc;
  final VoidCallback? onTap;
  final Widget? trailing;
  const _ModeTile(
      {required this.icon,
      required this.color,
      required this.title,
      required this.desc,
      this.onTap,
      this.trailing});

  @override
  Widget build(BuildContext context) => Opacity(
        opacity: onTap == null ? .55 : 1,
        child: Glass(
          tint: color,
          onTap: onTap,
          child: Row(children: [
            IconBadge(icon, color),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 16)),
                  const SizedBox(height: 4),
                  Text(desc, style: const TextStyle(fontSize: 13, height: 1.5)),
                ],
              ),
            ),
            if (trailing != null) trailing!,
          ]),
        ),
      );
}

// ---------- صفحه مطالعه ----------

/// حالت مرور: لمس = برگرداندن، کشیدن به راست = بلد بودم، به چپ = بلد نبودم
class StudyScreen extends StatefulWidget {
  final List<Flashcard> cards;
  final bool leitner; // true: جعبه‌ها عوض می‌شوند
  final bool shuffle;
  const StudyScreen(
      {super.key, required this.cards, this.leitner = true, this.shuffle = true});

  @override
  State<StudyScreen> createState() => _StudyScreenState();
}

class _StudyScreenState extends State<StudyScreen> {
  late final List<Flashcard> queue = () {
    final q = [...widget.cards];
    if (widget.shuffle) q.shuffle();
    return q;
  }();
  int i = 0, right = 0, promoted = 0;
  final List<Flashcard> wrong = [];
  bool flipped = false, busy = false;
  double dx = 0; // جابه‌جایی افقی کارت هنگام کشیدن

  Future<void> _answer(bool knew) async {
    if (busy || i >= queue.length) return;
    busy = true;
    final c = queue[i];
    if (widget.leitner && c.id != null) {
      final nb = await _applyLeitner(c, knew);
      if (nb > c.box) promoted++;
    }
    if (!mounted) return;
    setState(() {
      if (knew) {
        right++;
      } else {
        wrong.add(c);
      }
      i++;
      flipped = false;
      dx = 0;
    });
    busy = false;
  }

  @override
  Widget build(BuildContext context) {
    if (queue.isEmpty) {
      return Scaffold(
          appBar: AppBar(title: const Text('مطالعه')),
          body: const Center(child: Text('کارتی برای مطالعه نیست')));
    }
    if (i >= queue.length) return _summary();
    final cs = Theme.of(context).colorScheme;
    final c = queue[i];
    // رنگ راهنما هنگام کشیدن
    final hint = dx > 30
        ? palette[2]
        : dx < -30
            ? palette[8]
            : null;
    return Scaffold(
      appBar: AppBar(
          title: Text(widget.leitner ? 'مرور لایتنر' : 'مطالعه عادی')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(children: [
          Row(children: [
            Text('${faNum(i + 1)} از ${faNum(queue.length)}',
                style: const TextStyle(fontWeight: FontWeight.w700)),
            const Spacer(),
            Icon(Icons.check_circle, color: palette[2], size: 18),
            Text(' ${faNum(right)}   '),
            Icon(Icons.cancel, color: palette[8], size: 18),
            Text(' ${faNum(wrong.length)}'),
          ]),
          const SizedBox(height: 8),
          LinearProgressIndicator(
              value: i / queue.length,
              minHeight: 8,
              borderRadius: BorderRadius.circular(8)),
          const SizedBox(height: 16),
          Expanded(
            child: GestureDetector(
              onTap: () => setState(() => flipped = !flipped),
              onHorizontalDragUpdate: (d) => setState(() => dx += d.delta.dx),
              onHorizontalDragEnd: (_) {
                if (dx > 110) {
                  _answer(true);
                } else if (dx < -110) {
                  _answer(false);
                } else {
                  setState(() => dx = 0);
                }
              },
              child: Transform.translate(
                offset: Offset(dx, 0),
                child: Transform.rotate(
                  angle: dx / 1500,
                  child: TweenAnimationBuilder<double>(
                    key: ValueKey(i), // کارت جدید بدون انیمیشن برگشت
                    tween: Tween(end: flipped ? pi : 0),
                    duration: const Duration(milliseconds: 380),
                    curve: Curves.easeInOut,
                    builder: (_, angle, __) {
                      final showBack = angle > pi / 2;
                      return Transform(
                        alignment: Alignment.center,
                        transform: Matrix4.identity()
                          ..setEntry(3, 2, .001)
                          ..rotateY(angle),
                        child: Transform(
                          alignment: Alignment.center,
                          transform: Matrix4.identity()
                            ..rotateY(showBack ? pi : 0),
                          child: _face(c, showBack, hint, cs),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
              flipped
                  ? 'بلد بودی؟ بکش به راست ✓ یا چپ ✗'
                  : 'لمس کن تا جواب را ببینی',
              style: TextStyle(color: cs.onSurfaceVariant)),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(50),
                    foregroundColor: palette[8]),
                onPressed: () => _answer(false),
                icon: const Icon(Icons.close),
                label: const Text('بلد نبودم'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(50),
                    backgroundColor: palette[2]),
                onPressed: () => _answer(true),
                icon: const Icon(Icons.check),
                label: const Text('بلد بودم'),
              ),
            ),
          ]),
        ]),
      ),
    );
  }

  Widget _face(Flashcard c, bool back, Color? hint, ColorScheme cs) =>
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: back ? cs.primaryContainer : cs.surface,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(
              color: hint ?? Colors.transparent, width: hint == null ? 0 : 3),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withOpacity(.08),
                blurRadius: 24,
                offset: const Offset(0, 8))
          ],
        ),
        child: Column(children: [
          Text(back ? 'جواب' : 'سؤال',
              style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12)),
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                child: Text(back ? (c.back.isEmpty ? '—' : c.back) : c.front,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontSize: back ? 20 : 24,
                        fontWeight: FontWeight.w700,
                        height: 1.6)),
              ),
            ),
          ),
          if (widget.leitner)
            Text('جعبه ${faNum(c.box + 1)}',
                style: TextStyle(
                    color: _boxColors[c.box.clamp(0, 4)], fontSize: 12)),
        ]),
      );

  /// خلاصه پایان مطالعه
  Widget _summary() {
    final cs = Theme.of(context).colorScheme;
    final p = right / queue.length;
    return Scaffold(
      appBar: AppBar(title: const Text('پایان مطالعه')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const SizedBox(height: 16),
          Center(
            child: Ring(
              value: p,
              color: palette[2],
              size: 140,
              center: Text('${faNum((p * 100).round())}٪',
                  style: const TextStyle(
                      fontSize: 28, fontWeight: FontWeight.w800)),
            ),
          ),
          const SizedBox(height: 16),
          Text(p >= .8 ? 'عالی بود! 🎉' : p >= .5 ? 'خوبه، ادامه بده 💪' : 'تمرین بیشتر لازمه 📚',
              textAlign: TextAlign.center,
              style:
                  const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(
              child: PastelTile(
                  icon: Icons.check_circle_outline,
                  color: palette[2],
                  title: 'بلد بودم',
                  value: Text(faNum(right),
                      style: const TextStyle(
                          fontSize: 22, fontWeight: FontWeight.w800))),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: PastelTile(
                  icon: Icons.highlight_off,
                  color: palette[8],
                  title: 'بلد نبودم',
                  value: Text(faNum(wrong.length),
                      style: const TextStyle(
                          fontSize: 22, fontWeight: FontWeight.w800))),
            ),
          ]),
          const SizedBox(height: 12),
          if (widget.leitner)
            Glass(
              child: Text(
                  '${faNum(promoted)} کارت به جعبه بعد رفت و '
                  '${faNum(wrong.length)} کارت به جعبه ۱ برگشت.',
                  style: TextStyle(color: cs.onSurfaceVariant, height: 1.6)),
            )
          else
            Glass(
              child: Text('در مطالعه عادی جعبه‌ها تغییر نکردند.',
                  style: TextStyle(color: cs.onSurfaceVariant)),
            ),
          const SizedBox(height: 16),
          if (wrong.isNotEmpty)
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(50)),
              icon: const Icon(Icons.replay),
              label: Text('دوباره کارت‌های اشتباه (${faNum(wrong.length)})'),
              onPressed: () => Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(
                      builder: (_) =>
                          StudyScreen(cards: wrong, leitner: false))),
            ),
          const SizedBox(height: 12),
          FilledButton(
              style:
                  FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
              onPressed: () => Navigator.pop(context),
              child: const Text('تمام')),
        ],
      ),
    );
  }
}

/// دیالوگ ساده گرفتن متن
Future<String?> askText(BuildContext context, String title,
    {String initial = ''}) {
  final c = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(controller: c, autofocus: true),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx), child: const Text('انصراف')),
        FilledButton(
            onPressed: () => Navigator.pop(ctx, c.text.trim()),
            child: const Text('ثبت')),
      ],
    ),
  );
}
