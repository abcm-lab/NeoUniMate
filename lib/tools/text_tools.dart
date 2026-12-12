import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../utils/fa.dart';
import '../widgets/glass.dart';

/// ابزار متن (صفحه مستقل)
class TextToolsScreen extends StatelessWidget {
  const TextToolsScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('ابزار متن')),
      body: const TextToolsBody());
}

/// بدنه ابزار متن بدون Scaffold: شمارش، تبدیل‌ها، جستجو و جایگزینی
class TextToolsBody extends StatefulWidget {
  const TextToolsBody({super.key});

  @override
  State<TextToolsBody> createState() => _TextToolsBodyState();
}

const _faD = '۰۱۲۳۴۵۶۷۸۹', _arD = '٠١٢٣٤٥٦٧٨٩';

/// ارقام فارسی/عربی → انگلیسی
String digitsToEn(String s) {
  final b = StringBuffer();
  for (final ch in s.split('')) {
    final i = _faD.indexOf(ch), j = _arD.indexOf(ch);
    b.write(i >= 0
        ? '$i'
        : j >= 0
            ? '$j'
            : ch);
  }
  return b.toString();
}

/// ارقام انگلیسی → فارسی
String digitsToFa(String s) =>
    s.replaceAllMapped(RegExp(r'[0-9]'), (m) => _faD[int.parse(m[0]!)]);

class _TextToolsBodyState extends State<TextToolsBody>
    with AutomaticKeepAliveClientMixin {
  final ctl = TextEditingController();
  final find = TextEditingController();
  final repl = TextEditingController();
  final _undo = <String>[]; // متن‌های قبلی برای برگرداندن

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    ctl.dispose();
    find.dispose();
    repl.dispose();
    super.dispose();
  }

  late final actions = <(String, IconData, String Function(String))>[
    (
      'ي→ی  ك→ک',
      Icons.translate,
      (s) => s
          .replaceAll('ي', 'ی')
          .replaceAll('ى', 'ی')
          .replaceAll('ك', 'ک')
    ),
    ('اعداد → فارسی', Icons.looks_one, digitsToFa),
    ('اعداد → انگلیسی', Icons.looks_one_outlined, digitsToEn),
    (
      'حذف فاصله اضافه',
      Icons.space_bar,
      (s) => s
          .split('\n')
          .map((l) => l.trim().replaceAll(RegExp(r'[ \t]+'), ' '))
          .join('\n')
    ),
    (
      'حذف خط خالی',
      Icons.format_line_spacing,
      (s) => s.split('\n').where((l) => l.trim().isNotEmpty).join('\n')
    ),
    ('HELLO حروف بزرگ', Icons.text_increase, (s) => s.toUpperCase()),
    ('hello حروف کوچک', Icons.text_decrease, (s) => s.toLowerCase()),
    (
      'Hello Title',
      Icons.title,
      (s) => s.replaceAllMapped(RegExp(r'\b([a-zA-Z])([a-zA-Z]*)'),
          (m) => '${m[1]!.toUpperCase()}${m[2]!.toLowerCase()}')
    ),
    (
      'مرتب‌سازی خطوط',
      Icons.sort_by_alpha,
      (s) => (s.split('\n')..sort()).join('\n')
    ),
    (
      'حذف خط تکراری',
      Icons.filter_list,
      (s) => s.split('\n').toSet().join('\n')
    ),
    (
      'وارونه کردن خطوط',
      Icons.swap_vert,
      (s) => s.split('\n').reversed.join('\n')
    ),
    (
      'Base64 رمزکردن',
      Icons.lock_outline,
      (s) => base64.encode(utf8.encode(s))
    ),
    (
      'Base64 بازکردن',
      Icons.lock_open,
      (s) {
        try {
          return utf8.decode(base64.decode(s.trim()));
        } catch (_) {
          throw const FormatException('متن Base64 معتبر نیست');
        }
      }
    ),
  ];

  void _snack(String m) => ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(m), duration: const Duration(seconds: 1)));

  void _set(String out) {
    if (out == ctl.text) {
      _snack('تغییری لازم نبود');
      return;
    }
    setState(() {
      _undo.add(ctl.text);
      if (_undo.length > 20) _undo.removeAt(0);
      ctl.text = out;
    });
  }

  void _apply(String Function(String) f) {
    if (ctl.text.isEmpty) {
      _snack('اول متنی بنویس یا جای‌گذاری کن');
      return;
    }
    try {
      _set(f(ctl.text));
    } on FormatException catch (e) {
      _snack(e.message);
    }
  }

  void _replace() {
    final f = find.text;
    if (f.isEmpty || ctl.text.isEmpty) return;
    final n = f.allMatches(ctl.text).length;
    if (n == 0) {
      _snack('«$f» پیدا نشد');
      return;
    }
    _set(ctl.text.replaceAll(f, repl.text));
    _snack('${faNum(n)} مورد جایگزین شد');
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final cs = Theme.of(context).colorScheme;
    final t = ctl.text;
    final words = t.trim().isEmpty ? 0 : t.trim().split(RegExp(r'\s+')).length;
    final lines = t.isEmpty ? 0 : '\n'.allMatches(t).length + 1;
    final noSpace = t.replaceAll(RegExp(r'\s'), '').length;
    // زمان مطالعه با سرعت حدود ۲۰۰ کلمه در دقیقه
    final readSec = (words * 60 / 200).ceil();
    final readTxt = readSec < 60
        ? '${faNum(readSec)} ثانیه'
        : '${faNum((readSec / 60).ceil())} دقیقه';
    final hits = find.text.isEmpty ? 0 : find.text.allMatches(t).length;

    Widget stat(String label, String v, Color c) => Expanded(
          child: Glass(
            tint: c,
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
            radius: 18,
            child: Column(children: [
              FittedBox(
                child: Text(v,
                    style: const TextStyle(
                        fontSize: 17, fontWeight: FontWeight.w800)),
              ),
              Text(label, style: const TextStyle(fontSize: 11)),
            ]),
          ),
        );

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // نوار ابزار: جای‌گذاری، کپی، برگرداندن، پاک کردن
        Row(children: [
          Expanded(
            child: FilledButton.tonalIcon(
                onPressed: () async {
                  final d = await Clipboard.getData('text/plain');
                  if (d?.text != null) _set(d!.text!);
                },
                icon: const Icon(Icons.content_paste, size: 18),
                label: const Text('جای‌گذاری')),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: FilledButton.icon(
                onPressed: t.isEmpty
                    ? null
                    : () async {
                        await Clipboard.setData(ClipboardData(text: t));
                        _snack('نتیجه کپی شد');
                      },
                icon: const Icon(Icons.copy, size: 18),
                label: const Text('کپی نتیجه')),
          ),
          const SizedBox(width: 4),
          IconButton(
              tooltip: 'برگرداندن',
              icon: const Icon(Icons.undo),
              onPressed: _undo.isEmpty
                  ? null
                  : () => setState(() => ctl.text = _undo.removeLast())),
          IconButton(
              tooltip: 'پاک کردن',
              icon: const Icon(Icons.delete_sweep_outlined),
              onPressed: t.isEmpty ? null : () => _set('')),
        ]),
        const SizedBox(height: 12),
        TextField(
          controller: ctl,
          minLines: 5,
          maxLines: 10,
          style: const TextStyle(fontSize: 15, height: 1.6),
          decoration: const InputDecoration(
              hintText: 'متن را اینجا بنویس یا جای‌گذاری کن'),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 12),
        Row(children: [
          stat('کلمه', faNum(words), palette[2]),
          const SizedBox(width: 6),
          stat('کاراکتر', faNum(t.length), palette[4]),
          const SizedBox(width: 6),
          stat('بی‌فاصله', faNum(noSpace), palette[5]),
          const SizedBox(width: 6),
          stat('خط', faNum(lines), palette[1]),
          const SizedBox(width: 6),
          stat('خواندن', words == 0 ? '—' : readTxt, palette[3]),
        ]),
        const GlassHeader('تبدیل‌ها'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: actions
              .map((a) => ActionChip(
                    avatar: Icon(a.$2, size: 18),
                    label: Text(a.$1),
                    onPressed: () => _apply(a.$3),
                  ))
              .toList(),
        ),
        const GlassHeader('جستجو و جایگزینی'),
        Glass(
          child: Column(children: [
            TextField(
              controller: find,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                  labelText: 'پیدا کن',
                  prefixIcon: const Icon(Icons.search),
                  suffixText: find.text.isEmpty ? null : '${faNum(hits)} مورد'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: repl,
              decoration: const InputDecoration(
                  labelText: 'جایگزین کن با (خالی = حذف)',
                  prefixIcon: Icon(Icons.find_replace)),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                  onPressed: hits == 0 ? null : _replace,
                  icon: const Icon(Icons.done_all),
                  label: const Text('جایگزینی همه')),
            ),
          ]),
        ),
        const SizedBox(height: 8),
        Text('هر تغییر را می‌توانی با دکمه ↶ برگردانی.',
            style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
      ],
    );
  }
}
