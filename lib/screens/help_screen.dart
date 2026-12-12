import 'package:flutter/material.dart';

import '../widgets/glass.dart';

/// صفحه راهنما (نسخه ۰.۱۲)
/// دو بخش دارد:
/// ۱) «راهنمای سریع»: هر بخش برنامه با یک خط توضیح که کجاست.
/// ۲) «پرسش و پاسخ»: سؤال را می‌نویسی، برنامه بدون اینترنت
///    با پیدا کردن کلمه‌های کلیدی، نزدیک‌ترین جواب را نشان می‌دهد.
class HelpScreen extends StatefulWidget {
  const HelpScreen({super.key});

  @override
  State<HelpScreen> createState() => _HelpScreenState();
}

// یک مسیر راهنما: آیکون، عنوان، یک خط توضیح
class _Guide {
  final IconData icon;
  final String title, line;
  const _Guide(this.icon, this.title, this.line);
}

// یک پرسش آماده: کلمه‌های کلیدی و جواب
class _Qa {
  final List<String> keys;
  final String q, a;
  const _Qa(this.keys, this.q, this.a);
}

const _guides = <(String, List<_Guide>)>[
  ('شروع', [
    _Guide(Icons.home_rounded, 'خانه', 'دکمه گرد وسط نوار پایین: آب‌وهوا، تقویم و خلاصه روز'),
    _Guide(Icons.settings_outlined, 'تنظیمات', 'آیکون چرخ‌دنده بالای خانه: ظاهر، قفل، پشتیبان'),
  ]),
  ('دانشگاه', [
    _Guide(Icons.school_outlined, 'آکادمی', 'نوار پایین: ترم، درس‌ها، نمره، غیبت و ابزار معدل'),
    _Guide(Icons.calendar_month_outlined, 'برنامه و تقویم', 'نوار پایین: برنامه هفتگی و تقویم با مناسبت‌ها و اوقات شرعی'),
  ]),
  ('یادداشت و ابزار', [
    _Guide(Icons.sticky_note_2_outlined, 'یادداشت‌ها', 'نوار پایین: پوشه، برچسب، چک‌لیست، صدا و سطل زباله'),
    _Guide(Icons.document_scanner_outlined, 'اسکنر', 'ابزارها: اسکن سند، متن‌خوان فارسی و QR'),
    _Guide(Icons.grid_view_rounded, 'ابزارها', 'نوار پایین: زمان‌سنج، فلش‌کارت، دخل و خرج، شبکه و کدنویسی'),
  ]),
];

const _qas = <_Qa>[
  _Qa(['پشتیبان', 'بکاپ', 'backup', 'بازگردانی', 'ریستور'], 'چطور از اطلاعاتم پشتیبان بگیرم؟',
      'تنظیمات ← پشتیبان‌گیری ← ساخت فایل ZIP. برای برگرداندن، همان‌جا «بازگردانی» را بزن و فایل را انتخاب کن.'),
  _Qa(['قفل', 'رمز', 'پین', 'امنیت'], 'قفل برنامه را چطور فعال کنم؟',
      'تنظیمات ← امنیت ← قفل برنامه. یک رمز چهار رقمی بگذار؛ اگر اشتباه بزنی صفحه می‌لرزد و پاک می‌شود.'),
  _Qa(['تم', 'رنگ', 'پس‌زمینه', 'کاغذی', 'روشن', 'تیره', 'ظاهر'], 'رنگ و ظاهر را چطور عوض کنم؟',
      'تنظیمات ← ظاهر و تم: سه پایه (شیشه تیره، شیشه روشن، کاغذی)، هشت رنگ و عکس دلخواه برای پس‌زمینه.'),
  _Qa(['درس', 'نمره', 'معدل', 'ترم'], 'نمره و معدل را کجا ثبت کنم؟',
      'آکادمی ← روی درس بزن ← بخش نمره. معدل ترم و معدل کل خودکار حساب می‌شود؛ شبیه‌ساز معدل هم در «ابزارها»ی آکادمی است.'),
  _Qa(['غیبت', 'حضور'], 'غیبت‌ها را چطور ثبت کنم؟',
      'آکادمی ← درس ← بخش غیبت. سقف هشدار را می‌توانی برای هر درس یا همه درس‌ها تعیین کنی.'),
  _Qa(['فایل', 'جزوه', 'pdf'], 'جزوه و فایل درس را کجا بگذارم؟',
      'آکادمی ← درس ← بخش فایل‌ها، یا ابزارها ← مدیریت فایل. یک فایل را می‌شود بدون کپی به درس دیگر هم لینک کرد.'),
  _Qa(['اسکن', 'اسکنر', 'ocr', 'متن', 'عکس'], 'چطور از کاغذ متن بگیرم؟',
      'ابزارها ← اسکنر ← سند را اسکن کن و «متن» را بزن، یا مستقیم بخش OCR. فقط متن چاپی فارسی و تک‌ستونی خوب خوانده می‌شود.'),
  _Qa(['qr', 'بارکد', 'کیوآر'], 'QR را کجا بسازم یا بخوانم؟',
      'ابزارها ← اسکنر ← بخش QR و بارکد: خواندن با دوربین یا از گالری، و ساخت هشت نوع QR.'),
  _Qa(['آب', 'هوا', 'شهر', 'دما'], 'شهر آب‌وهوا را چطور عوض کنم؟',
      'روی اسم شهر در کارت آب‌وهوای خانه بزن. بدون اینترنت آخرین اطلاعات ذخیره‌شده نشان داده می‌شود.'),
  _Qa(['اذان', 'شرعی', 'قبله', 'مناسبت', 'تعطیل', 'تقویم', 'عقرب'], 'اوقات شرعی و مناسبت‌ها کجاست؟',
      'برنامه ← تقویم. زیر تقویم سه بخش هست: مناسبت‌ها، اوقات شرعی (شهر و روش محاسبه قابل تغییر) و ذکر و ماه.'),
  _Qa(['یادداشت', 'پوشه', 'برچسب', 'سطل', 'حذف'], 'یادداشت پاک‌شده برمی‌گردد؟',
      'بله. یادداشت حذف‌شده ۳۰ روز در «سطل زباله» (چیپ بالای یادداشت‌ها) می‌ماند و می‌شود برگرداند.'),
  _Qa(['آپدیت', 'نصب', 'بروزرسانی', 'نسخه'], 'نسخه جدید را بدون پاک کردن نصب کنم؟',
      'اگر نسخه با همان کلید امضا ساخته شده باشد، فایل جدید را روی قبلی نصب کن؛ اطلاعات می‌ماند.'),
];

class _HelpScreenState extends State<HelpScreen> {
  final _ctrl = TextEditingController();
  _Qa? _answer;
  bool _asked = false;

  // پیدا کردن جواب: هر کلمه کلیدی که در سؤال باشد یک امتیاز دارد
  void _ask() {
    final t = _ctrl.text.trim().toLowerCase();
    if (t.isEmpty) return;
    _Qa? best;
    var bestScore = 0;
    for (final qa in _qas) {
      var s = 0;
      for (final k in qa.keys) {
        if (t.contains(k)) s++;
      }
      if (s > bestScore) {
        bestScore = s;
        best = qa;
      }
    }
    setState(() {
      _asked = true;
      _answer = best;
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('راهنما')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('راهنمای سریع',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          for (final g in _guides) ...[
            Padding(
              padding: const EdgeInsets.only(top: 8, bottom: 4),
              child: Text(g.$1, style: TextStyle(color: cs.primary)),
            ),
            for (final it in g.$2)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Glass(
                  padding: EdgeInsets.zero,
                  child: ListTile(
                    leading: Icon(it.icon, color: cs.primary),
                    title: Text(it.title),
                    subtitle: Text(it.line),
                  ),
                ),
              ),
          ],
          const SizedBox(height: 16),
          const Text('پرسش و پاسخ',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          TextField(
            controller: _ctrl,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _ask(),
            decoration: InputDecoration(
              hintText: 'مثلاً: چطور پشتیبان بگیرم؟',
              suffixIcon: IconButton(
                  icon: const Icon(Icons.send_rounded), onPressed: _ask),
            ),
          ),
          const SizedBox(height: 8),
          // جعبه جواب با ارتفاع ثابت تا صفحه بالا و پایین نپرد
          SizedBox(
            height: 140,
            child: Glass(
              padding: const EdgeInsets.all(12),
              child: Padding(
                padding: EdgeInsets.zero,
                child: SingleChildScrollView(
                  child: !_asked
                      ? Text('سؤالت را درباره برنامه بنویس.',
                          style: TextStyle(color: cs.onSurfaceVariant))
                      : _answer == null
                          ? const Text(
                              'جوابی پیدا نکردم. با کلمه دیگری بپرس، مثلاً «نمره»، «قفل» یا «اسکن».')
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(_answer!.q,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w700)),
                                const SizedBox(height: 6),
                                Text(_answer!.a),
                              ],
                            ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final qa in _qas.take(6))
              ActionChip(
                label: Text(qa.q, style: const TextStyle(fontSize: 12)),
                onPressed: () => setState(() {
                  _asked = true;
                  _answer = qa;
                  _ctrl.text = qa.q;
                }),
              ),
          ]),
        ],
      ),
    );
  }
}
