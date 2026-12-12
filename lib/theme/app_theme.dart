import 'package:flutter/material.dart';

import '../widgets/aurora.dart';

/// معماری تم نسخه ۰.۱۲ (ماک‌آپ v8):
/// سه «پایه» × هشت «رنگ تم».
///  - dark  : شیشه‌ای مات تاریک (پایه اصلی)
///  - light : شیشه‌ای مات روشن
///  - paper : کاغذی؛ سطح صلب، بدون شیشه و مات، حاشیه خطی، کنتراست بالا
/// تم‌های آماده «معروف» حذف شدند.

/// شناسه پایه‌ها (همان مقدارهایی که در تنظیمات ذخیره می‌شوند)
const themeBases = ['dark', 'light', 'paper'];
const themeBaseNames = {
  'dark': 'شیشه‌ای تاریک',
  'light': 'شیشه‌ای روشن',
  'paper': 'کاغذی',
};

/// هشت رنگ تم: (رنگ اصلی ac، رنگ دوم ac2) دقیقاً از styles-v8.css
const accentPairs = [
  (Color(0xFF3B82F6), Color(0xFF60A5FA)), // آبی
  (Color(0xFFEF4444), Color(0xFFF87171)), // قرمز
  (Color(0xFFF97316), Color(0xFFFB923C)), // نارنجی
  (Color(0xFF0D9488), Color(0xFF2DD4BF)), // یشمی
  (Color(0xFF10B981), Color(0xFF34D399)), // سبز
  (Color(0xFFEAB308), Color(0xFFFACC15)), // زرد
  (Color(0xFFD4A017), Color(0xFFF0B429)), // طلایی
  (Color(0xFF6D64E8), Color(0xFF8F86F2)), // نیلوفر
];

/// همان هشت رنگ، کمی تیره‌تر برای پایه کاغذی (کنتراست بهتر روی کرم)
const paperAccentPairs = [
  (Color(0xFF1D6FDB), Color(0xFF4A94F0)),
  (Color(0xFFC42B2B), Color(0xFFE45454)),
  (Color(0xFFC2590F), Color(0xFFE47B34)),
  (Color(0xFF0B7A6E), Color(0xFF2BA394)),
  (Color(0xFF15803D), Color(0xFF35A45F)),
  (Color(0xFFA16207), Color(0xFFC98A1B)),
  (Color(0xFFA67C00), Color(0xFFC9A21B)),
  (Color(0xFF5B4BC4), Color(0xFF7F70DD)),
];

/// فهرست ساده رنگ‌ها (برای کدهای قدیمی که فقط یک رنگ می‌خواهند)
final accents = [for (final p in accentPairs) p.$1];
const accentNames = [
  'آبی',
  'قرمز',
  'نارنجی',
  'یشمی',
  'سبز',
  'زرد',
  'طلایی',
  'نیلوفر'
];

/// رنگ‌های ثابت برند و سازگاری با کدهای قبلی
class AppColors {
  static const primary = Color(0xFF3B82F6);
  static const lightBg = Color(0xFFE9EDF6);
  static const darkBg = Color(0xFF0A0F1F); // سرمه‌ای تیره برند
  static const darkCard = Color(0xFF171F3A);
  static const paperBg = Color(0xFFF6F4EE); // کرم گرم کاغذی

  // کاشی‌های پاستلی داشبورد
  static const tiles = [
    Color(0xFFDCE7FF),
    Color(0xFFFFE4D6),
    Color(0xFFDDF5E6),
    Color(0xFFF1E3FF),
  ];
  static const tilesDark = [
    Color(0xFF233154),
    Color(0xFF4A2F24),
    Color(0xFF1F3D2E),
    Color(0xFF3A2852),
  ];
}

const radius = 22.0;

/// اطلاعات اضافه تم که ColorScheme ندارد (پایه، رنگ دوم، سطح کارت، حاشیه…)
/// هر ویجتی با NeoTheme.of(context) به آن دسترسی دارد.
@immutable
class NeoTheme extends ThemeExtension<NeoTheme> {
  final String base; // dark | light | paper
  final bool customBg; // عکس شخصی پشت برنامه هست؟
  final Color ac, ac2, acSoft;
  final Color bg; // رنگ پایه پس‌زمینه
  final Color card, card2; // سطح کارت‌ها (بالا/پایین گرادیان)
  final Color brd, brd2; // حاشیه نازک / پررنگ‌تر
  final Color inp; // پس‌زمینه ورودی‌ها
  final Color nav; // نوار پایین
  final Color tx2, tx3; // متن ثانویه و کم‌رنگ
  const NeoTheme({
    required this.base,
    required this.customBg,
    required this.ac,
    required this.ac2,
    required this.acSoft,
    required this.bg,
    required this.card,
    required this.card2,
    required this.brd,
    required this.brd2,
    required this.inp,
    required this.nav,
    required this.tx2,
    required this.tx3,
  });

  bool get isPaper => base == 'paper';
  bool get isDark => base == 'dark';

  /// گرادیان رنگ تم (دکمه‌ها، دایره خانه، …)
  LinearGradient get acGradient => LinearGradient(
      begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [ac, ac2]);

  static NeoTheme of(BuildContext context) =>
      Theme.of(context).extension<NeoTheme>() ??
      neoFor('dark', 0, customBg: false);

  @override
  NeoTheme copyWith({String? base}) => neoFor(base ?? this.base,
      accentPairs.indexWhere((p) => p.$1 == ac).clamp(0, 7),
      customBg: customBg);

  @override
  NeoTheme lerp(NeoTheme? other, double t) =>
      (other == null || t < .5) ? this : other;
}

/// ساخت مقادیر هر پایه (مقادیر از styles-v4.css و styles-v8.css)
NeoTheme neoFor(String base, int accent, {required bool customBg}) {
  final a = accent.clamp(0, 7);
  switch (base) {
    case 'paper':
      final p = paperAccentPairs[a];
      return NeoTheme(
        base: 'paper',
        customBg: customBg,
        ac: p.$1,
        ac2: p.$2,
        acSoft: p.$1.withOpacity(.10),
        bg: AppColors.paperBg,
        // روی عکس شخصی هم کاغذ صلب می‌ماند، فقط کمی شفاف‌تر
        card: customBg ? Colors.white.withOpacity(.93) : Colors.white,
        card2: customBg
            ? const Color(0xFFFAF8F3).withOpacity(.93)
            : const Color(0xFFFAF8F3),
        brd: const Color(0xFFE3E0D6),
        brd2: const Color(0xFFC9C5B6),
        inp: const Color(0xFFF2F0E9),
        nav: Colors.white.withOpacity(.97),
        tx2: const Color(0xFF4E5A7A),
        tx3: const Color(0xFF8B94AC),
      );
    case 'light':
      final p = accentPairs[a];
      return NeoTheme(
        base: 'light',
        customBg: customBg,
        ac: p.$1,
        ac2: p.$2,
        acSoft: p.$1.withOpacity(.16),
        bg: AppColors.lightBg,
        card: Colors.white.withOpacity(customBg ? .66 : .74),
        card2: Colors.white.withOpacity(customBg ? .78 : .9),
        brd: Colors.white.withOpacity(.95),
        brd2: const Color(0xFF697DBE).withOpacity(.42),
        inp: Colors.white.withOpacity(.82),
        nav: const Color(0xFFFAFCFF).withOpacity(.84),
        tx2: const Color(0xFF43537D),
        tx3: const Color(0xFF7684A9),
      );
    default:
      final p = accentPairs[a];
      return NeoTheme(
        base: 'dark',
        customBg: customBg,
        ac: p.$1,
        ac2: p.$2,
        acSoft: p.$1.withOpacity(.16),
        bg: AppColors.darkBg,
        card: customBg
            ? const Color(0xFF0A0E20).withOpacity(.62)
            : const Color(0xFF171F3A).withOpacity(.66),
        card2: customBg
            ? const Color(0xFF0A0E20).withOpacity(.70)
            : const Color(0xFF1E284A).withOpacity(.74),
        brd: Colors.white.withOpacity(.13),
        brd2: Colors.white.withOpacity(.24),
        inp: Colors.white.withOpacity(.075),
        nav: const Color(0xFF0F152C).withOpacity(.80),
        tx2: const Color(0xFFA3B2D9),
        tx3: const Color(0xFF6E7FAB),
      );
  }
}

/// گرادیان کارت اصلی (قهرمان) بر اساس رنگ تم
LinearGradient heroGradient(BuildContext context) {
  final n = NeoTheme.of(context);
  final hsl = HSLColor.fromColor(n.ac);
  return LinearGradient(
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
    colors: [
      n.ac2,
      n.ac,
      hsl.withLightness((hsl.lightness - .16).clamp(.12, 1.0)).toColor(),
    ],
  );
}

/// سایه نرم برای کارت‌های شناور
List<BoxShadow> softShadow(BuildContext context) {
  final n = NeoTheme.of(context);
  if (n.isDark) return const [];
  return [
    BoxShadow(
        color: (n.isPaper ? const Color(0xFF3C3723) : const Color(0xFF23377D))
            .withOpacity(n.isPaper ? .12 : .10),
        blurRadius: n.isPaper ? 14 : 24,
        offset: Offset(0, n.isPaper ? 4 : 8)),
  ];
}

/// سازگاری با کد قبلی: تم از روی روشنایی + رنگ
ThemeData buildTheme(Brightness b, [Color seed = AppColors.primary]) {
  final i = accents.indexOf(seed);
  return buildNeoTheme(
      b == Brightness.dark ? 'dark' : 'light', i < 0 ? 0 : i);
}

/// ساخت ThemeData کامل از پایه + رنگ تم
ThemeData buildNeoTheme(String base, int accent, {bool customBg = false}) {
  final n = neoFor(base, accent, customBg: customBg);
  final dark = n.isDark;
  final paper = n.isPaper;
  final b = dark ? Brightness.dark : Brightness.light;
  final onSurface = dark
      ? const Color(0xFFEAF0FF)
      : (paper ? const Color(0xFF1B2540) : const Color(0xFF101A38));
  final scheme = ColorScheme.fromSeed(
    seedColor: n.ac,
    brightness: b,
  ).copyWith(
    primary: n.ac,
    secondary: n.ac2,
    surface: dark
        ? const Color(0xFF151C36)
        : (paper ? Colors.white : const Color(0xFFF7F9FE)),
    onSurface: onSurface,
    onSurfaceVariant: n.tx2,
    outline: n.brd2,
    outlineVariant: n.brd,
  );
  // گوشه‌ها: شیشه‌ای گرد و نرم، کاغذی تیزتر و خطی
  final r = paper ? 10.0 : radius;
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(r));
  return ThemeData(
    useMaterial3: true,
    brightness: b,
    colorScheme: scheme,
    fontFamily: 'Vazirmatn',
    extensions: [n],
    // هر صفحه با پس‌زمینه خود پایه (aurora.dart)
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: AuroraPageTransitions(),
    }),
    scaffoldBackgroundColor: Colors.transparent,
    dividerColor: n.brd,
    dividerTheme: DividerThemeData(color: n.brd, space: 1),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      foregroundColor: onSurface,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
          fontFamily: 'Vazirmatn',
          fontSize: 22,
          fontWeight: FontWeight.w700,
          color: onSurface),
    ),
    // کارت‌ها: شیشه‌ای = نیمه‌شفاف؛ کاغذی = سفید صلب با خط نازک
    cardTheme: CardTheme(
      elevation: 0,
      color: n.card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(r),
        side: BorderSide(color: n.brd),
      ),
      margin: const EdgeInsets.symmetric(vertical: 5),
    ),
    listTileTheme: ListTileThemeData(
      shape: shape,
      iconColor: n.tx2,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: paper
          ? n.inp
          : (dark ? const Color(0xFF1E2643) : const Color(0xFFF1F3F9)),
      border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(paper ? 8 : 16),
          borderSide: paper ? BorderSide(color: n.brd) : BorderSide.none),
      enabledBorder: paper
          ? OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: n.brd))
          : null,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(paper ? 8 : 16)),
        textStyle: const TextStyle(
            fontFamily: 'Vazirmatn', fontWeight: FontWeight.w700, fontSize: 16),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(48),
        side: BorderSide(color: n.brd2),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(paper ? 8 : 16)),
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: n.ac,
      foregroundColor: Colors.white,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(paper ? 10 : 18)),
    ),
    chipTheme: ChipThemeData(
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(paper ? 7 : 12)),
      side: paper ? BorderSide(color: n.brd) : BorderSide.none,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      showDragHandle: true,
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
          borderRadius:
              BorderRadius.vertical(top: Radius.circular(paper ? 14 : 28))),
    ),
    dialogTheme: DialogTheme(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(paper ? 12 : 24))),
    navigationBarTheme: NavigationBarThemeData(
      height: 68,
      elevation: 0,
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      indicatorColor: n.acSoft,
      labelTextStyle: WidgetStatePropertyAll(TextStyle(
          fontFamily: 'Vazirmatn', fontSize: 12, color: scheme.onSurface)),
    ),
    tabBarTheme: TabBarTheme(
      dividerColor: Colors.transparent,
      indicatorSize: TabBarIndicatorSize.tab,
      indicator: BoxDecoration(
          gradient: LinearGradient(colors: [n.ac, n.ac2]),
          borderRadius: BorderRadius.circular(paper ? 8 : 14)),
      labelColor: Colors.white,
      unselectedLabelColor: n.tx2,
      labelStyle:
          const TextStyle(fontFamily: 'Vazirmatn', fontWeight: FontWeight.w700),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) =>
          s.contains(WidgetState.selected) ? Colors.white : n.tx3),
      trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? n.ac : n.inp),
    ),
    sliderTheme: SliderThemeData(
        activeTrackColor: n.ac,
        thumbColor: n.ac,
        inactiveTrackColor: n.acSoft),
  );
}

/// عنوان بخش با دکمه اختیاری
class SectionTitle extends StatelessWidget {
  final String text;
  final String? action;
  final VoidCallback? onAction;
  const SectionTitle(this.text, {super.key, this.action, this.onAction});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 18, 4, 6),
        child: Row(children: [
          Expanded(
              child: Text(text,
                  style: const TextStyle(
                      fontSize: 17, fontWeight: FontWeight.w700))),
          if (action != null)
            TextButton(onPressed: onAction, child: Text(action!)),
        ]),
      );
}

/// کارت خالی (وقتی چیزی نیست)
class EmptyHint extends StatelessWidget {
  final IconData icon;
  final String text;
  const EmptyHint(this.icon, this.text, {super.key});

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(children: [
            Icon(icon, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 12),
            Expanded(child: Text(text)),
          ]),
        ),
      );
}
