import 'package:flutter/material.dart';

/// پیش‌نمایش یادداشت با قالب‌بندی ساده:
/// «# » / «## » / «### » عنوان، «• » یا «- » فهرست، «۱. » فهرست شماره‌دار،
/// «☐ / ☑» چک‌لیست (با لمس تیک می‌خورد)، «**پررنگ**»، «*کج*»، «==هایلایت==»،
/// «`کد`»، «> » نقل‌قول، «```» بلوک کد، «---» خط جداکننده، «| جدول |»
class NotePreview extends StatelessWidget {
  final String text;
  final ValueChanged<int>? onToggleLine; // شماره خط چک‌لیست
  final bool sectioned; // هر «## » یک کارت رنگی جدا (جزوه کلاس و ...)
  final bool bigChecks; // چک‌لیست بزرگ‌تر (لیست کارها)
  final double fontSize;
  const NotePreview(
      {super.key,
      required this.text,
      this.onToggleLine,
      this.sectioned = false,
      this.bigChecks = false,
      this.fontSize = 16});

  /// رنگ ثابت بخش‌های جزوه کلاس
  static const sectionColors = {
    'موضوع جلسه': Color(0xFF6366F1),
    'نکات اصلی': Color(0xFF10B981),
    'مثال‌ها': Color(0xFF0EA5E9),
    'سؤال‌هایی که باید بپرسم': Color(0xFFF97316),
    'جمع‌بندی': Color(0xFF8B5CF6),
  };
  static const _cycle = [
    Color(0xFF6366F1),
    Color(0xFF10B981),
    Color(0xFF0EA5E9),
    Color(0xFFF97316),
    Color(0xFF8B5CF6),
    Color(0xFFEC4899),
    Color(0xFF14B8A6),
  ];

  static final _numRe = RegExp(r'^([0-9۰-۹]+)[.)] ');
  static final _inlineRe = RegExp(r'\*\*(.+?)\*\*|==(.+?)==|\*(.+?)\*|`(.+?)`');

  /// تبدیل قالب‌های داخل خط به TextSpan
  static List<InlineSpan> _inline(String s, BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final spans = <InlineSpan>[];
    var last = 0;
    for (final m in _inlineRe.allMatches(s)) {
      if (m.start > last) spans.add(TextSpan(text: s.substring(last, m.start)));
      if (m.group(1) != null) {
        spans.add(TextSpan(
            text: m.group(1),
            style: const TextStyle(fontWeight: FontWeight.w700)));
      } else if (m.group(2) != null) {
        spans.add(TextSpan(
            text: m.group(2),
            style: TextStyle(
                backgroundColor:
                    dark ? const Color(0xFF7A6500) : const Color(0xFFFFF176))));
      } else if (m.group(3) != null) {
        spans.add(TextSpan(
            text: m.group(3),
            style: const TextStyle(fontStyle: FontStyle.italic)));
      } else {
        spans.add(TextSpan(
            text: m.group(4),
            style: TextStyle(
                fontFamily: 'monospace',
                backgroundColor: cs.surfaceContainerHighest)));
      }
      last = m.end;
    }
    if (last < s.length) spans.add(TextSpan(text: s.substring(last)));
    return spans;
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final base =
        TextStyle(fontSize: fontSize, height: 1.7, color: cs.onSurface);
    final lines = text.split('\n');
    final done = lines.where((l) => l.startsWith('☑')).length;
    final total = done + lines.where((l) => l.startsWith('☐')).length;

    // بخش‌ها: عنوان (یا null برای قبل از اولین بخش) + ویجت‌ها
    final sections = <(String?, List<Widget>)>[(null, [])];
    var i = 0;
    while (i < lines.length) {
      final l = lines[i];
      // بلوک کد
      if (l.trimLeft().startsWith('```')) {
        final buf = <String>[];
        i++;
        while (i < lines.length && !lines[i].trimLeft().startsWith('```')) {
          buf.add(lines[i]);
          i++;
        }
        i++; // رد کردن ``` پایانی
        sections.last.$2.add(_code(context, buf.join('\n')));
        continue;
      }
      // جدول
      if (l.trimLeft().startsWith('|')) {
        final rows = <String>[];
        while (i < lines.length && lines[i].trimLeft().startsWith('|')) {
          rows.add(lines[i]);
          i++;
        }
        sections.last.$2.add(_table(context, rows, base));
        continue;
      }
      if (sectioned && l.startsWith('## ')) {
        sections.add((l.substring(3).trim(), []));
        i++;
        continue;
      }
      sections.last.$2.add(_line(context, i, l, base));
      i++;
    }

    final children = <Widget>[
      if (total > 0) ...[
        Row(children: [
          Expanded(
            child: LinearProgressIndicator(
                value: done / total,
                minHeight: 8,
                borderRadius: BorderRadius.circular(8)),
          ),
          const SizedBox(width: 10),
          Text('$done/$total'),
        ]),
        const SizedBox(height: 12),
      ],
      ...sections.first.$2,
    ];
    var idx = 0;
    for (final s in sections.skip(1)) {
      final color = sectionColors[s.$1] ?? _cycle[idx % _cycle.length];
      idx++;
      children.add(_sectionCard(context, s.$1 ?? '', color, s.$2));
    }
    return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
  }

  /// کارت رنگی یک بخش
  Widget _sectionCard(
      BuildContext context, String title, Color color, List<Widget> body) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    // خط‌های خالی آخر بخش حذف شوند
    while (body.isNotEmpty && body.last is _Blank) {
      body.removeLast();
    }
    return Container(
      margin: const EdgeInsets.only(top: 12),
      decoration: BoxDecoration(
        color: color.withOpacity(dark ? .16 : .10),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(.35)),
      ),
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(title,
                style: TextStyle(
                    fontSize: fontSize + 1,
                    fontWeight: FontWeight.w800,
                    color: color)),
          ),
        ]),
        const SizedBox(height: 4),
        if (body.isEmpty)
          Text('—', style: TextStyle(color: color.withOpacity(.6)))
        else
          ...body,
      ]),
    );
  }

  Widget _code(BuildContext context, String code) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
          color: dark ? const Color(0xFF0F172A) : const Color(0xFF1E293B),
          borderRadius: BorderRadius.circular(14)),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Text(code,
              style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: fontSize - 2,
                  height: 1.5,
                  color: const Color(0xFFE2E8F0))),
        ),
      ),
    );
  }

  Widget _table(BuildContext context, List<String> rows, TextStyle base) {
    final cs = Theme.of(context).colorScheme;
    List<String> cells(String r) {
      var t = r.trim();
      if (t.startsWith('|')) t = t.substring(1);
      if (t.endsWith('|')) t = t.substring(0, t.length - 1);
      return t.split('|').map((c) => c.trim()).toList();
    }

    // ردیف جداکننده (|---|---|) حذف شود
    final data = rows
        .map(cells)
        .where((c) => !c.every((x) => RegExp(r'^:?-{2,}:?$').hasMatch(x)))
        .toList();
    if (data.isEmpty) return const SizedBox.shrink();
    final n = data.map((r) => r.length).reduce((a, b) => a > b ? a : b);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Table(
          defaultColumnWidth: const IntrinsicColumnWidth(),
          border: TableBorder.all(
              color: cs.outlineVariant,
              borderRadius: BorderRadius.circular(10)),
          children: [
            for (var r = 0; r < data.length; r++)
              TableRow(
                decoration: r == 0
                    ? BoxDecoration(color: cs.primaryContainer.withOpacity(.5))
                    : null,
                children: [
                  for (var c = 0; c < n; c++)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                      child: Text.rich(TextSpan(
                          style: r == 0
                              ? base.copyWith(fontWeight: FontWeight.w700)
                              : base,
                          children: _inline(
                              c < data[r].length ? data[r][c] : '', context))),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _line(BuildContext context, int i, String l, TextStyle base) {
    final cs = Theme.of(context).colorScheme;
    Widget rich(String s, TextStyle st) =>
        Text.rich(TextSpan(style: st, children: _inline(s, context)));
    if (l.trim().isEmpty) return const _Blank();
    if (l.trim() == '---') {
      return const Padding(
          padding: EdgeInsets.symmetric(vertical: 6),
          child: Divider(thickness: 1.2));
    }
    if (l.startsWith('### ')) {
      return Padding(
        padding: const EdgeInsets.only(top: 6),
        child: rich(l.substring(4),
            base.copyWith(fontSize: fontSize + 1, fontWeight: FontWeight.w700)),
      );
    }
    if (l.startsWith('## ')) {
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: rich(l.substring(3),
            base.copyWith(fontSize: fontSize + 2, fontWeight: FontWeight.w700)),
      );
    }
    if (l.startsWith('# ')) {
      return Padding(
        padding: const EdgeInsets.only(top: 10, bottom: 2),
        child: rich(
            l.substring(2),
            base.copyWith(
                fontSize: fontSize + 6,
                fontWeight: FontWeight.w700,
                color: cs.primary)),
      );
    }
    if (l.startsWith('☐') || l.startsWith('☑')) {
      final checked = l.startsWith('☑');
      final row = Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: EdgeInsets.only(top: bigChecks ? 2 : 4),
          child: Icon(checked ? Icons.check_circle : Icons.circle_outlined,
              size: bigChecks ? 28 : 20,
              color: checked ? cs.primary : cs.outline),
        ),
        SizedBox(width: bigChecks ? 12 : 8),
        Expanded(
          child: rich(
              l.substring(1).trimLeft(),
              base.copyWith(
                  fontSize: bigChecks ? fontSize + 2 : null,
                  decoration: checked ? TextDecoration.lineThrough : null,
                  color: checked ? cs.onSurfaceVariant : null)),
        ),
      ]);
      return InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => onToggleLine?.call(i),
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: bigChecks ? 6 : 0),
          child: row,
        ),
      );
    }
    if (l.startsWith('• ') || l.startsWith('- ')) {
      return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: EdgeInsets.only(top: fontSize * .7, left: 8, right: 4),
          child: Container(
              width: 6,
              height: 6,
              decoration:
                  BoxDecoration(color: cs.primary, shape: BoxShape.circle)),
        ),
        const SizedBox(width: 6),
        Expanded(child: rich(l.substring(2), base)),
      ]);
    }
    final num = _numRe.firstMatch(l);
    if (num != null) {
      return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.only(right: 4, left: 6),
          child: Text('${num.group(1)}.',
              style: base.copyWith(
                  color: cs.primary, fontWeight: FontWeight.w700)),
        ),
        Expanded(child: rich(l.substring(num.end), base)),
      ]);
    }
    if (l.startsWith('> ') || l == '>') {
      return Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
            color: cs.primaryContainer.withOpacity(.5),
            border: BorderDirectional(
                start: BorderSide(color: cs.primary, width: 3)),
            borderRadius: BorderRadius.circular(12)),
        child: rich(l.length > 2 ? l.substring(2) : '',
            base.copyWith(fontStyle: FontStyle.italic)),
      );
    }
    return rich(l, base);
  }
}

/// خط خالی (برای حذف خط‌های خالی آخر بخش‌ها)
class _Blank extends StatelessWidget {
  const _Blank();
  @override
  Widget build(BuildContext context) => const SizedBox(height: 10);
}

/// قالب‌های آماده یادداشت (نسخه قدیمی؛ برای سازگاری)
const noteTemplates = <(String, IconData, String, String)>[
  ('یادداشت خالی', Icons.note_add_outlined, '', ''),
  (
    'جزوه کلاس',
    Icons.school_outlined,
    'جزوه جلسه',
    '## موضوع جلسه\n\n## نکات اصلی\n• \n\n## مثال‌ها\n• \n\n## سؤال‌هایی که باید بپرسم\n☐ \n\n## جمع‌بندی\n'
  ),
  (
    'خلاصه',
    Icons.auto_stories_outlined,
    'خلاصه',
    '## تعریف‌ها\n• \n\n## فرمول‌ها و نکته‌ها\n> \n\n## جمع‌بندی\n'
  ),
  ('لیست کارها', Icons.checklist, 'کارهای امروز', '☐ \n☐ \n☐ \n'),
  (
    'آمادگی امتحان',
    Icons.quiz_outlined,
    'برنامه امتحان',
    '## مباحث\n☐ \n☐ \n\n## منابع\n• \n\n## سؤال‌های مهم\n• \n'
  ),
];
