import 'dart:io';

import 'package:flutter/material.dart';

import '../settings.dart';
import '../theme/app_theme.dart';

/// پس‌زمینه هر صفحه بر اساس «پایه» تم:
///  - شیشه‌ای تاریک/روشن: گرادیان + لکه‌های رنگی محو (بدون blur واقعی، سبک برای A02s)
///  - کاغذی: کرم گرم با خط‌های افقی خیلی کم‌رنگ (مثل دفتر)
///  - پس‌زمینه شخصی: عکس کاربر + پوشش مات/تیره با شدت قابل تنظیم
class AuroraBackground extends StatelessWidget {
  final Widget child;
  const AuroraBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final n = NeoTheme.of(context);
    final path = appSettings.bgImagePath;
    final Widget back;
    if (path != null && n.customBg) {
      back = _PhotoBack(path: path, neo: n);
    } else if (n.isPaper) {
      back = const _PaperBack();
    } else {
      back = _GlassBack(neo: n);
    }
    return Stack(children: [
      Positioned.fill(child: RepaintBoundary(child: back)),
      Positioned.fill(child: child),
    ]);
  }
}

/// پس‌زمینه شیشه‌ای (مقادیر از styles-v4.css)
class _GlassBack extends StatelessWidget {
  final NeoTheme neo;
  const _GlassBack({required this.neo});

  @override
  Widget build(BuildContext context) {
    final dark = neo.isDark;
    Widget blob(Color c, double size) => Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(colors: [c, c.withOpacity(0)]),
          ),
        );
    return Stack(children: [
      Positioned.fill(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: dark
                  ? const [Color(0xFF0B1128), Color(0xFF0A0F1F), Color(0xFF0D1430)]
                  : const [Color(0xFFEDF1FA), Color(0xFFE7ECF6), Color(0xFFE4EAF5)],
            ),
          ),
        ),
      ),
      Positioned(
          top: -140,
          right: -120,
          child: blob(
              dark
                  ? const Color(0xFF1E40AF).withOpacity(.42)
                  : const Color(0xFF3B82F6).withOpacity(.20),
              420)),
      Positioned(
          bottom: -120,
          left: -140,
          child: blob(
              dark
                  ? const Color(0xFF4C1D95).withOpacity(.38)
                  : const Color(0xFFA855F7).withOpacity(.15),
              400)),
      // لکه کم‌رنگ رنگ تم، تا انتخاب رنگ در کل صفحه حس شود
      Positioned(
          top: 220,
          left: -100,
          child: blob(neo.ac.withOpacity(dark ? .16 : .14), 300)),
    ]);
  }
}

/// پس‌زمینه کاغذی: رنگ صلب + خط‌های افقی هر ۲۸ پیکسل
class _PaperBack extends StatelessWidget {
  const _PaperBack();

  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _RulePainter(), child: const SizedBox.expand());
}

class _RulePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    canvas.drawRect(Offset.zero & s, Paint()..color = AppColors.paperBg);
    final p = Paint()..color = const Color(0xFFF1EFE7);
    for (double y = 27; y < s.height; y += 28) {
      canvas.drawRect(Rect.fromLTWH(0, y, s.width, 1), p);
    }
  }

  @override
  bool shouldRepaint(_RulePainter o) => false;
}

/// عکس شخصی کاربر با پوشش مات قابل تنظیم.
/// عکس با عرض محدود (۷۲۰) خوانده می‌شود تا رم کم مصرف شود؛
/// چون کلید تصویر ثابت است، همه صفحه‌ها از یک نسخه کش‌شده استفاده می‌کنند.
class _PhotoBack extends StatelessWidget {
  final String path;
  final NeoTheme neo;
  const _PhotoBack({required this.path, required this.neo});

  @override
  Widget build(BuildContext context) {
    final overlay = neo.isDark ? const Color(0xFF060A18) : neo.bg;
    return Stack(fit: StackFit.expand, children: [
      ColoredBox(color: neo.bg),
      Image(
        image: ResizeImage(FileImage(File(path)), width: 720),
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (_, __, ___) => const SizedBox(),
      ),
      // پوشش شیشه‌ای مات: کمی رنگ پایه روی عکس
      ColoredBox(color: overlay.withOpacity(appSettings.bgDim)),
    ]);
  }
}

/// انتقال صفحه‌ها: هر صفحه پس‌زمینه خودش را دارد (برای همه صفحه‌ها یکسان)
class AuroraPageTransitions extends PageTransitionsBuilder {
  const AuroraPageTransitions();

  @override
  Widget buildTransitions<T>(
          PageRoute<T> route,
          BuildContext context,
          Animation<double> animation,
          Animation<double> secondaryAnimation,
          Widget child) =>
      const ZoomPageTransitionsBuilder().buildTransitions(route, context,
          animation, secondaryAnimation, AuroraBackground(child: child));
}
