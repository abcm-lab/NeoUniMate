import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../utils/fa.dart';
import '../widgets/glass.dart';
import 'calculator.dart' show formatNumber;

/// تبدیل واحد. هر واحد = ضریب نسبت به واحد پایه (دما جدا حساب می‌شود)
const _cats = <String, Map<String, double>>{
  'طول': {
    'میلی‌متر': .001,
    'سانتی‌متر': .01,
    'متر': 1,
    'کیلومتر': 1000,
    'اینچ': .0254,
    'فوت': .3048,
    'یارد': .9144,
    'مایل': 1609.344
  },
  'جرم': {
    'میلی‌گرم': .001,
    'گرم': 1,
    'کیلوگرم': 1000,
    'تن': 1e6,
    'مثقال': 4.608,
    'سیر': 75,
    'پوند': 453.59237,
    'اونس': 28.349523125
  },
  'دما': {'سلسیوس': 0, 'فارنهایت': 0, 'کلوین': 0},
  'داده': {
    'بیت (b)': .125,
    'بایت (B)': 1,
    'کیلوبیت (kb)': 125,
    'کیلوبایت (KB)': 1e3,
    'کیبی‌بایت (KiB)': 1024,
    'مگابیت (Mb)': 125000,
    'مگابایت (MB)': 1e6,
    'مبی‌بایت (MiB)': 1048576,
    'گیگابایت (GB)': 1e9,
    'گیبی‌بایت (GiB)': 1073741824,
    'ترابایت (TB)': 1e12,
    'تبی‌بایت (TiB)': 1099511627776
  },
  'زمان': {
    'میلی‌ثانیه': .001,
    'ثانیه': 1,
    'دقیقه': 60,
    'ساعت': 3600,
    'روز': 86400,
    'هفته': 604800,
    'ماه (۳۰ روز)': 2592000,
    'سال (۳۶۵ روز)': 31536000
  },
  'سرعت': {
    'متر بر ثانیه': 1,
    'کیلومتر بر ساعت': 1 / 3.6,
    'مایل بر ساعت': .44704,
    'گره (knot)': 1852 / 3600
  },
  'مساحت': {
    'سانتی‌متر مربع': 1e-4,
    'متر مربع': 1,
    'هکتار': 10000,
    'کیلومتر مربع': 1e6,
    'فوت مربع': .09290304,
    'جریب': 10000
  },
  'حجم': {
    'میلی‌لیتر': 1e-6,
    'لیتر': .001,
    'متر مکعب': 1,
    'سانتی‌متر مکعب (cc)': 1e-6,
    'گالن آمریکا': .003785411784,
    'فنجان (cup)': .0002365882365,
    'قاشق غذاخوری': 1.47867648e-5
  },
};

/// تبدیل واحد (صفحه مستقل)
class ConverterScreen extends StatelessWidget {
  const ConverterScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('تبدیل واحد')),
      body: const ConverterBody());
}

/// بدنه تبدیل واحد بدون Scaffold
class ConverterBody extends StatefulWidget {
  const ConverterBody({super.key});

  @override
  State<ConverterBody> createState() => _ConverterBodyState();
}

class _ConverterBodyState extends State<ConverterBody>
    with AutomaticKeepAliveClientMixin {
  String cat = 'طول';
  late String from = _cats[cat]!.keys.elementAt(2);
  late String to = _cats[cat]!.keys.elementAt(1);
  final input = TextEditingController(text: '1');

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  double? _conv(double v, String f, String t) {
    if (cat == 'دما') {
      final c = switch (f) {
        'فارنهایت' => (v - 32) * 5 / 9,
        'کلوین' => v - 273.15,
        _ => v,
      };
      return switch (t) {
        'فارنهایت' => c * 9 / 5 + 32,
        'کلوین' => c + 273.15,
        _ => c,
      };
    }
    final u = _cats[cat]!;
    return v * u[f]! / u[t]!;
  }

  double? get _value => double.tryParse(_toEn(input.text));

  /// ارقام فارسی ورودی به انگلیسی
  String _toEn(String s) {
    const fa = '۰۱۲۳۴۵۶۷۸۹', ar = '٠١٢٣٤٥٦٧٨٩';
    return s
        .split('')
        .map((c) => fa.contains(c)
            ? '${fa.indexOf(c)}'
            : ar.contains(c)
                ? '${ar.indexOf(c)}'
                : c)
        .join()
        .replaceAll('٫', '.')
        .replaceAll(',', '')
        .trim();
  }

  /// عدد خیلی بزرگ/کوچک به شکل علمی، بقیه ساده
  String _fmt(double v) {
    final a = v.abs();
    if (a != 0 && (a < 1e-6 || a >= 1e15)) return v.toStringAsExponential(4);
    return formatNumber(v);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final cs = Theme.of(context).colorScheme;
    final units = _cats[cat]!.keys.toList();
    final v = _value;
    final r = v == null ? null : _conv(v, from, to);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: _cats.keys
                .map((c) => Padding(
                      padding: const EdgeInsetsDirectional.only(end: 6),
                      child: ChoiceChip(
                        label: Text(c),
                        selected: c == cat,
                        onSelected: (_) => setState(() {
                          cat = c;
                          final k = _cats[c]!.keys;
                          from = k.first;
                          to = k.elementAt(1);
                        }),
                      ),
                    ))
                .toList(),
          ),
        ),
        const SizedBox(height: 12),
        Glass(
          child: Column(children: [
            TextField(
              controller: input,
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.left,
              keyboardType: const TextInputType.numberWithOptions(
                  decimal: true, signed: true),
              onChanged: (_) => setState(() {}),
              style: const TextStyle(fontSize: 22),
              decoration: InputDecoration(
                  labelText: 'مقدار',
                  errorText: input.text.isNotEmpty && v == null
                      ? 'عدد معتبر نیست'
                      : null),
            ),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: _drop(units, from, (x) => from = x)),
              IconButton.filledTonal(
                tooltip: 'جابه‌جایی',
                icon: const Icon(Icons.swap_horiz),
                onPressed: () => setState(() {
                  final t = from;
                  from = to;
                  to = t;
                }),
              ),
              Expanded(child: _drop(units, to, (x) => to = x)),
            ]),
          ]),
        ),
        const SizedBox(height: 12),
        Glass(
          tint: cs.primary,
          padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
          onTap: r == null
              ? null
              : () async {
                  await Clipboard.setData(ClipboardData(text: _fmt(r)));
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('نتیجه کپی شد')));
                  }
                },
          child: Column(children: [
            FittedBox(
              child: Text(r == null ? '—' : faNum(_fmt(r)),
                  textDirection: TextDirection.ltr,
                  style: const TextStyle(
                      fontSize: 34, fontWeight: FontWeight.w800)),
            ),
            const SizedBox(height: 4),
            Text(to),
            if (r != null)
              Text('برای کپی لمس کن',
                  style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
          ]),
        ),
        // همه واحدهای این دسته یکجا
        if (v != null) ...[
          const GlassHeader('همه واحدها'),
          Glass(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Column(
              children: units.where((u) => u != from).map((u) {
                final x = _conv(v, from, u)!;
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(children: [
                    Expanded(
                        child: Text(u,
                            style: TextStyle(color: cs.onSurfaceVariant))),
                    Text(faNum(_fmt(x)),
                        textDirection: TextDirection.ltr,
                        style: const TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w600)),
                  ]),
                );
              }).toList(),
            ),
          ),
        ],
        if (cat == 'داده')
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
                'KB = ۱۰۰۰ بایت، KiB = ۱۰۲۴ بایت. سرعت اینترنت معمولاً به بیت (Mb) است.',
                style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
          ),
      ],
    );
  }

  Widget _drop(List<String> units, String value, void Function(String) set) =>
      DropdownButtonFormField<String>(
        value: value,
        isExpanded: true,
        items: units
            .map((u) => DropdownMenuItem(
                value: u,
                child: Text(u,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 14))))
            .toList(),
        onChanged: (x) => setState(() => set(x!)),
      );
}
