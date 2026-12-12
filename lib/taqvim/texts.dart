// متن‌های تقویم: نام ماه‌ها و روزها، ذکر روزهای هفته، آیه و حدیث (افزونه Taqvim).

part 'texts_data.dart';

/// ذکر یک روز هفته
class TvZikr {
  final String key, meaning, benefit, note;
  const TvZikr(this.key, this.meaning, this.benefit, this.note);
}

/// آیه یا حدیث: عنوان، متن عربی، ترجمه، منبع
class TvQuote {
  final String title, text, tr, sr;
  const TvQuote(this.title, this.text, this.tr, this.sr);
}

const jalaliMonthsFa = [
  'فروردین', 'اردیبهشت', 'خرداد', 'تیر', 'مرداد', 'شهریور', //
  'مهر', 'آبان', 'آذر', 'دی', 'بهمن', 'اسفند',
];
const hijriMonthsFa = [
  'محرم', 'صفر', 'ربیع‌الاول', 'ربیع‌الثانی', 'جمادی‌الاول', 'جمادی‌الثانی', //
  'رجب', 'شعبان', 'رمضان', 'شوال', 'ذی‌القعده', 'ذی‌الحجه',
];
const gregMonthsEn = [
  'January', 'February', 'March', 'April', 'May', 'June', //
  'July', 'August', 'September', 'October', 'November', 'December',
];
const gregMonthsFa = [
  'ژانویه', 'فوریه', 'مارس', 'آوریل', 'مه', 'ژوئن', //
  'ژوئیه', 'اوت', 'سپتامبر', 'اکتبر', 'نوامبر', 'دسامبر',
];

/// نام روزها با اندیس موتور: ۰ = یکشنبه ... ۶ = شنبه
const weekdayFa = ['یکشنبه', 'دوشنبه', 'سه‌شنبه', 'چهارشنبه', 'پنجشنبه', 'جمعه', 'شنبه'];

const seasonNamesFa = [
  'اعتدال بهاری (تحویل سال)',
  'انقلاب تابستانی',
  'اعتدال پاییزی',
  'انقلاب زمستانی (یلدا)',
];

/// ذکر روز برای روز هفته موتور (۰ = یکشنبه)
TvZikr zikrOf(int weekday) => tvHafteh[weekday];

/// آیه و حدیث روز: هر روز یکی ثابت (چرخشی بر اساس شماره روز) تا با هر بار باز شدن عوض نشود
TvQuote ayahOfDay(int dn, [int shift = 0]) => tvAyah[(dn + shift) % tvAyah.length];
TvQuote hadithOfDay(int dn, [int shift = 0]) =>
    tvHadith[(dn + 3 + shift) % tvHadith.length];
