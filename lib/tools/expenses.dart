import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shamsi_date/shamsi_date.dart';

import '../db/app_db.dart';
import '../models/models.dart';
import '../utils/fa.dart';
import '../widgets/glass.dart';
import '../widgets/jalali_picker.dart';

/// دسته‌های هزینه
const expenseCats = [
  'خوراک',
  'رفت‌وآمد',
  'کتاب و جزوه',
  'خوابگاه',
  'قبض',
  'تفریح',
  'پوشاک',
  'سلامت',
  'سایر',
];

/// دسته‌های درآمد
const incomeCats = ['پول توجیبی', 'کار', 'بورسیه'];

/// آیکون هر دسته (نام‌های قدیمی هم پوشش داده شده‌اند)
const _icons = <String, IconData>{
  'خوراک': Icons.restaurant,
  'رفت‌وآمد': Icons.directions_bus,
  'کتاب و جزوه': Icons.menu_book,
  'خوابگاه': Icons.home_outlined,
  'قبض': Icons.receipt_long_outlined,
  'تفریح': Icons.celebration_outlined,
  'پوشاک': Icons.checkroom,
  'سلامت': Icons.healing_outlined,
  'سایر': Icons.category_outlined,
  'پول توجیبی': Icons.savings_outlined,
  'کار': Icons.work_outline,
  'بورسیه': Icons.school_outlined,
  // نام‌های نسخه‌های قبل
  'شهریه': Icons.school,
  'اینترنت و شارژ': Icons.wifi,
  'درآمد': Icons.add_card,
};

IconData catIcon(String c) => _icons[c] ?? Icons.category_outlined;

/// رنگ ثابت هر دسته
Color catColor(String c) {
  var i = expenseCats.indexOf(c);
  if (i < 0) i = incomeCats.indexOf(c) + 3;
  if (i < 0) i = c.hashCode.abs();
  return palette[i % palette.length];
}

/// مبلغ با جداکننده هزارگان: ۱۲٬۵۰۰
String money(int v) {
  final s = v.abs().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write('٬');
    b.write(s[i]);
  }
  return '${v < 0 ? '-' : ''}${faNum(b.toString())}';
}

/// تبدیل ارقام فارسی/عربی به انگلیسی و حذف جداکننده
int? parseAmount(String s) {
  const fa = '۰۱۲۳۴۵۶۷۸۹', ar = '٠١٢٣٤٥٦٧٨٩';
  final b = StringBuffer();
  for (final ch in s.split('')) {
    final i = fa.indexOf(ch), j = ar.indexOf(ch);
    if (i >= 0) {
      b.write(i);
    } else if (j >= 0) {
      b.write(j);
    } else if (RegExp(r'[0-9]').hasMatch(ch)) {
      b.write(ch);
    }
  }
  return int.tryParse(b.toString());
}

/// دخل و خرج دانشجویی (ماه شمسی)
class ExpensesScreen extends StatefulWidget {
  const ExpensesScreen({super.key});

  @override
  State<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends State<ExpensesScreen> {
  late Jalali month = Jalali(Jalali.now().year, Jalali.now().month, 1);
  List<Expense> items = [];
  int budget = 0; // بودجه ماهانه (۰ = تعیین نشده)
  bool showInfo = false;
  // فیلترها: null = همه، true = درآمد، false = هزینه
  bool? typeFilter;
  String? catFilter;
  final search = TextEditingController();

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

  Jalali get _next => month.month == 12
      ? Jalali(month.year + 1, 1, 1)
      : Jalali(month.year, month.month + 1, 1);

  Future<void> _load() async {
    final l =
        await AppDb.instance.expenses(month.toDateTime(), _next.toDateTime());
    final b = await AppDb.instance.getSetting('budget_month');
    if (mounted) {
      setState(() {
        items = l;
        budget = int.tryParse(b ?? '') ?? 0;
      });
    }
  }

  void _shift(int d) {
    var m = month.month + d, y = month.year;
    if (m < 1) {
      m = 12;
      y--;
    } else if (m > 12) {
      m = 1;
      y++;
    }
    setState(() => month = Jalali(y, m, 1));
    _load();
  }

  void _msg(String t) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  // ---------- بودجه ----------
  Future<void> _editBudget() async {
    final c = TextEditingController(text: budget == 0 ? '' : '$budget');
    final r = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('بودجه ماهانه'),
        content: TextField(
          controller: c,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
              labelText: 'مبلغ (تومان)', helperText: 'خالی = بدون بودجه'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('انصراف')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, parseAmount(c.text) ?? 0),
              child: const Text('ذخیره')),
        ],
      ),
    );
    c.dispose();
    if (r == null) return;
    await AppDb.instance.setSetting('budget_month', '$r');
    _load();
  }

  // ---------- خروجی CSV ----------
  Future<void> _exportCsv() async {
    if (items.isEmpty) return _msg('این ماه تراکنشی ندارد.');
    String q(String s) => '"${s.replaceAll('"', '""')}"';
    final b = StringBuffer('\uFEFFتاریخ,نوع,دسته,عنوان,مبلغ\n');
    for (final e in items) {
      final j = Jalali.fromDateTime(e.date);
      b.writeln([
        '${j.year}/${j.month.toString().padLeft(2, '0')}/${j.day.toString().padLeft(2, '0')}',
        e.income ? 'درآمد' : 'هزینه',
        q(e.category),
        q(e.title),
        e.amount,
      ].join(','));
    }
    try {
      final f = File(
          '${Directory.systemTemp.path}/expenses_${month.year}_${month.month}.csv');
      await f.writeAsString(b.toString(), encoding: utf8, flush: true);
      await Share.shareXFiles([XFile(f.path, mimeType: 'text/csv')],
          subject: 'دخل و خرج ${month.formatter.mN} ${month.year}');
    } catch (e) {
      _msg('خروجی ساخته نشد: $e');
    }
  }

  // ---------- افزودن / ویرایش ----------
  Future<void> _edit([Expense? old]) async {
    final title = TextEditingController(text: old?.title);
    final amount =
        TextEditingController(text: old == null ? '' : '${old.amount}');
    var income = old?.income ?? false;
    var cat = old?.category ?? expenseCats.first;
    var date = old?.date ?? DateTime.now();
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setS) {
        final cats = income ? incomeCats : expenseCats;
        // دسته قدیمی که در فهرست نیست هم نمایش داده شود
        final shown = [...cats, if (!cats.contains(cat)) cat];
        return Padding(
          padding: EdgeInsets.fromLTRB(
              16, 0, 16, 16 + MediaQuery.of(ctx).viewInsets.bottom),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(old == null ? 'تراکنش تازه' : 'ویرایش تراکنش',
                    style: const TextStyle(
                        fontSize: 17, fontWeight: FontWeight.w700)),
                const SizedBox(height: 12),
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(
                        value: false,
                        label: Text('هزینه'),
                        icon: Icon(Icons.remove)),
                    ButtonSegment(
                        value: true,
                        label: Text('درآمد'),
                        icon: Icon(Icons.add)),
                  ],
                  selected: {income},
                  onSelectionChanged: (s) => setS(() {
                    income = s.first;
                    cat = income ? incomeCats.first : expenseCats.first;
                  }),
                ),
                const SizedBox(height: 12),
                TextField(
                    controller: amount,
                    autofocus: old == null,
                    keyboardType: TextInputType.number,
                    decoration:
                        const InputDecoration(labelText: 'مبلغ (تومان)')),
                const SizedBox(height: 12),
                TextField(
                    controller: title,
                    decoration:
                        const InputDecoration(labelText: 'عنوان (اختیاری)')),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final c in shown)
                      ChoiceChip(
                        avatar: Icon(catIcon(c), size: 16),
                        label: Text(c),
                        selected: cat == c,
                        onSelected: (_) => setS(() => cat = c),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    onPressed: () async {
                      final d = await showJalaliDatePicker(ctx, initial: date);
                      if (d != null) setS(() => date = d);
                    },
                    icon: const Icon(Icons.event),
                    label: Text(jalaliLong(date)),
                  ),
                ),
                const SizedBox(height: 8),
                Row(children: [
                  if (old != null)
                    TextButton.icon(
                        style:
                            TextButton.styleFrom(foregroundColor: Colors.red),
                        onPressed: () async {
                          await AppDb.instance.deleteExpense(old.id!);
                          if (ctx.mounted) Navigator.pop(ctx, false);
                          _load();
                        },
                        icon: const Icon(Icons.delete_outline),
                        label: const Text('حذف')),
                  const Spacer(),
                  FilledButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('ثبت')),
                ]),
              ],
            ),
          ),
        );
      }),
    );
    final a = parseAmount(amount.text);
    final t = title.text.trim();
    title.dispose();
    amount.dispose();
    if (ok != true) return;
    if (a == null || a <= 0) return _msg('مبلغ معتبر نیست.');
    await AppDb.instance.saveExpense(Expense(
        id: old?.id,
        title: t.isEmpty ? cat : t,
        amount: a,
        income: income,
        category: cat,
        date: date));
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final inc = items.where((e) => e.income).fold(0, (n, e) => n + e.amount);
    final exp = items.where((e) => !e.income).fold(0, (n, e) => n + e.amount);

    // هزینه به تفکیک دسته
    final byCat = <String, int>{};
    for (final e in items.where((e) => !e.income)) {
      byCat[e.category] = (byCat[e.category] ?? 0) + e.amount;
    }
    final cats = byCat.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    // هزینه هر روز ماه
    final daysInMonth = month.monthLength;
    final perDay = List.filled(daysInMonth, 0);
    for (final e in items.where((e) => !e.income)) {
      final d = Jalali.fromDateTime(e.date).day;
      if (d >= 1 && d <= daysInMonth) perDay[d - 1] += e.amount;
    }
    final now = Jalali.now();
    final todayIdx =
        now.year == month.year && now.month == month.month ? now.day - 1 : -1;

    // فهرست پس از فیلتر و جستجو
    final q = search.text.trim();
    final list = items.where((e) {
      if (typeFilter != null && e.income != typeFilter) return false;
      if (catFilter != null && e.category != catFilter) return false;
      if (q.isNotEmpty &&
          !e.title.contains(q) &&
          !e.category.contains(q) &&
          !money(e.amount).contains(q) &&
          !'${e.amount}'.contains(q)) {
        return false;
      }
      return true;
    }).toList();
    final usedCats = {for (final e in items) e.category}.toList();

    final f = month.formatter;
    final ratio = budget == 0 ? 0.0 : exp / budget;
    final budgetColor = ratio > 1
        ? Colors.red
        : ratio > .8
            ? Colors.orange
            : palette[2];

    return Scaffold(
      appBar: AppBar(title: const Text('دخل و خرج'), actions: [
        IconButton(
            tooltip: 'راهنما',
            onPressed: () => setState(() => showInfo = !showInfo),
            icon: const Icon(Icons.info_outline)),
        IconButton(
            tooltip: 'خروجی CSV',
            onPressed: _exportCsv,
            icon: const Icon(Icons.ios_share)),
      ]),
      floatingActionButton: FloatingActionButton.extended(
          onPressed: _edit,
          icon: const Icon(Icons.add),
          label: const Text('تراکنش')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
        children: [
          AnimatedCrossFade(
            duration: const Duration(milliseconds: 250),
            crossFadeState:
                showInfo ? CrossFadeState.showFirst : CrossFadeState.showSecond,
            firstChild: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Glass(
                tint: palette[1],
                padding: const EdgeInsets.all(12),
                child: const Text(
                    'درآمد و هزینه‌های هر ماه را ثبت کن تا ببینی پولت کجا می‌رود. '
                    'برای ویرایش روی هر تراکنش بزن؛ با دکمه بالا خروجی CSV بگیر.',
                    style: TextStyle(fontSize: 13)),
              ),
            ),
            secondChild: const SizedBox(width: double.infinity),
          ),
          // انتخاب ماه
          Glass(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            child: Row(children: [
              IconButton(
                  tooltip: 'ماه قبل',
                  onPressed: () => _shift(-1),
                  icon: const Icon(Icons.chevron_right)),
              Expanded(
                child: InkWell(
                  onTap: () {
                    setState(() => month =
                        Jalali(Jalali.now().year, Jalali.now().month, 1));
                    _load();
                  },
                  child: Text('${f.mN} ${faNum(f.yyyy)}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          fontSize: 17, fontWeight: FontWeight.w700)),
                ),
              ),
              IconButton(
                  tooltip: 'ماه بعد',
                  onPressed: () => _shift(1),
                  icon: const Icon(Icons.chevron_left)),
            ]),
          ),
          const SizedBox(height: 12),
          // کارت‌های خلاصه
          Row(children: [
            Expanded(
                child: _SumCard('درآمد', inc, Colors.green, Icons.south_west)),
            const SizedBox(width: 8),
            Expanded(
                child: _SumCard('هزینه', exp, Colors.red, Icons.north_east)),
            const SizedBox(width: 8),
            Expanded(
                child: _SumCard('مانده', inc - exp,
                    inc - exp < 0 ? Colors.red : palette[0], Icons.wallet)),
          ]),
          const SizedBox(height: 12),
          // بودجه
          Glass(
            onTap: _editBudget,
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                IconBadge(Icons.account_balance_wallet_outlined, budgetColor,
                    size: 38),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                      budget == 0
                          ? 'بودجه ماهانه تعیین نشده (بزن تا تعیین کنی)'
                          : 'بودجه: ${money(budget)} تومان',
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                ),
                const Icon(Icons.edit_outlined, size: 18),
              ]),
              if (budget > 0) ...[
                const SizedBox(height: 10),
                StripedProgress(
                    value: ratio,
                    color: budgetColor,
                    label: '${faNum((ratio * 100).round())}٪'),
                const SizedBox(height: 6),
                Text(
                    ratio > 1
                        ? '⚠️ ${money(exp - budget)} تومان بیشتر از بودجه خرج شده!'
                        : ratio > .8
                            ? '⚠️ بیش از ۸۰٪ بودجه خرج شده؛ مراقب باش.'
                            : 'باقی‌مانده: ${money(budget - exp)} تومان',
                    style: TextStyle(
                        fontSize: 12.5,
                        color: ratio > .8 ? budgetColor : null)),
              ],
            ]),
          ),
          // نمودار دایره‌ای دسته‌ها
          if (cats.isNotEmpty) ...[
            const GlassHeader('هزینه به تفکیک دسته'),
            Glass(
              child: Column(children: [
                SizedBox(
                  height: 170,
                  child: Center(
                    child: SizedBox(
                      width: 170,
                      height: 170,
                      child: CustomPaint(
                        painter: _DonutPainter([
                          for (final c in cats)
                            (c.value.toDouble(), catColor(c.key))
                        ], cs.onSurface.withOpacity(.06)),
                        child: Center(
                          child:
                              Column(mainAxisSize: MainAxisSize.min, children: [
                            const Text('کل هزینه',
                                style: TextStyle(fontSize: 11)),
                            Text(money(exp),
                                style: const TextStyle(
                                    fontSize: 15, fontWeight: FontWeight.w800)),
                          ]),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                for (final c in cats)
                  InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => setState(() {
                      catFilter = catFilter == c.key ? null : c.key;
                      typeFilter = null;
                    }),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(children: [
                        Icon(catIcon(c.key), size: 18, color: catColor(c.key)),
                        const SizedBox(width: 8),
                        Expanded(child: Text(c.key)),
                        Text(money(c.value),
                            style:
                                const TextStyle(fontWeight: FontWeight.w600)),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                              color: catColor(c.key).withOpacity(.14),
                              borderRadius: BorderRadius.circular(10)),
                          child: Text(
                              '${faNum((c.value * 100 / exp).round())}٪',
                              style: TextStyle(
                                  fontSize: 12, color: catColor(c.key))),
                        ),
                      ]),
                    ),
                  ),
              ]),
            ),
            const GlassHeader('هزینه روزانه'),
            Glass(child: _DailyBars(perDay, todayIdx)),
          ],
          const GlassHeader('ریز تراکنش‌ها'),
          TextField(
            controller: search,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: 'جستجو در عنوان، دسته یا مبلغ',
              suffixIcon: search.text.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => setState(search.clear)),
            ),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              _chip('همه', typeFilter == null && catFilter == null, () {
                typeFilter = null;
                catFilter = null;
              }),
              _chip('درآمد', typeFilter == true, () {
                typeFilter = typeFilter == true ? null : true;
                catFilter = null;
              }),
              _chip('هزینه', typeFilter == false, () {
                typeFilter = typeFilter == false ? null : false;
                catFilter = null;
              }),
              for (final c in usedCats)
                _chip(c, catFilter == c, () {
                  catFilter = catFilter == c ? null : c;
                  typeFilter = null;
                }, icon: catIcon(c)),
            ]),
          ),
          const SizedBox(height: 10),
          if (items.isEmpty)
            const Padding(
                padding: EdgeInsets.all(24),
                child: Text('چیزی ثبت نشده. با «تراکنش» اولین مورد را بنویس.',
                    textAlign: TextAlign.center))
          else if (list.isEmpty)
            const Padding(
                padding: EdgeInsets.all(24),
                child: Text('موردی با این فیلتر پیدا نشد.',
                    textAlign: TextAlign.center)),
          for (final e in list)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Glass(
                padding: const EdgeInsets.all(10),
                radius: 20,
                onTap: () => _edit(e),
                child: Row(children: [
                  IconBadge(catIcon(e.category),
                      e.income ? Colors.green : catColor(e.category),
                      size: 40),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(e.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w600)),
                          Text('${e.category} · ${jalaliShort(e.date)}',
                              style: Theme.of(context).textTheme.bodySmall),
                        ]),
                  ),
                  Text('${e.income ? '+' : '-'}${money(e.amount)}',
                      style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: e.income ? Colors.green : Colors.red)),
                ]),
              ),
            ),
        ],
      ),
    );
  }

  Widget _chip(String t, bool sel, VoidCallback on, {IconData? icon}) =>
      Padding(
        padding: const EdgeInsetsDirectional.only(end: 6),
        child: ChoiceChip(
          avatar: icon == null ? null : Icon(icon, size: 16),
          label: Text(t),
          selected: sel,
          onSelected: (_) => setState(on),
        ),
      );
}

/// کارت کوچک خلاصه با عدد شمارنده
class _SumCard extends StatelessWidget {
  final String title;
  final int value;
  final Color color;
  final IconData icon;
  const _SumCard(this.title, this.value, this.color, this.icon);

  @override
  Widget build(BuildContext context) => Glass(
        tint: color,
        padding: const EdgeInsets.all(12),
        radius: 20,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 6),
          FittedBox(
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: value.toDouble()),
              duration: const Duration(milliseconds: 900),
              curve: Curves.easeOutCubic,
              builder: (_, v, __) => Text(money(v.round()),
                  style: TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w800, color: color)),
            ),
          ),
          Text(title, style: const TextStyle(fontSize: 12)),
        ]),
      );
}

/// نمودار حلقه‌ای (دونات) دسته‌ها
class _DonutPainter extends CustomPainter {
  final List<(double, Color)> parts;
  final Color track;
  _DonutPainter(this.parts, this.track);

  @override
  void paint(Canvas canvas, Size s) {
    final total = parts.fold(0.0, (a, b) => a + b.$1);
    final st = s.width * .16;
    final rect = Offset(st / 2, st / 2) & Size(s.width - st, s.height - st);
    canvas.drawArc(
        rect,
        0,
        math.pi * 2,
        false,
        Paint()
          ..color = track
          ..style = PaintingStyle.stroke
          ..strokeWidth = st);
    if (total <= 0) return;
    var a = -math.pi / 2;
    final gap = parts.length > 1 ? .03 : 0.0; // فاصله کوچک بین بخش‌ها
    for (final p in parts) {
      final sweep = math.pi * 2 * p.$1 / total;
      canvas.drawArc(
          rect,
          a + gap / 2,
          math.max(0.001, sweep - gap),
          false,
          Paint()
            ..color = p.$2
            ..style = PaintingStyle.stroke
            ..strokeWidth = st);
      a += sweep;
    }
  }

  @override
  bool shouldRepaint(_DonutPainter o) => true;
}

/// نمودار میله‌ای هزینه روزانه ماه
class _DailyBars extends StatelessWidget {
  final List<int> perDay;
  final int today;
  const _DailyBars(this.perDay, this.today);

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    final maxV = perDay.fold(0, math.max);
    final maxDay = maxV == 0 ? -1 : perDay.indexOf(maxV);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (maxDay >= 0)
        Text('پرخرج‌ترین روز: ${faNum(maxDay + 1)}ام با ${money(maxV)} تومان',
            style: const TextStyle(fontSize: 12.5)),
      const SizedBox(height: 10),
      SizedBox(
        height: 120,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: List.generate(perDay.length, (i) {
            final t = maxV == 0 ? 0.0 : perDay[i] / maxV;
            final c = i == today
                ? accent
                : (i == maxDay ? Colors.red : accent.withOpacity(.35));
            return Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 1),
                child:
                    Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                  Container(
                    height: 3 + 92 * t,
                    decoration: BoxDecoration(
                        color: c, borderRadius: BorderRadius.circular(4)),
                  ),
                  const SizedBox(height: 4),
                  SizedBox(
                    height: 14,
                    child: Text(i == 0 || (i + 1) % 5 == 0 ? faNum(i + 1) : '',
                        style: const TextStyle(fontSize: 9)),
                  ),
                ]),
              ),
            );
          }),
        ),
      ),
    ]);
  }
}
