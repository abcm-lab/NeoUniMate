import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'anim.dart';

/// رنگ‌های پاستلی کاشی‌ها و نشان‌ها (هر ابزار یک رنگ)
const palette = [
  Color(0xFF6366F1), // نیلی
  Color(0xFF0EA5E9), // آسمانی
  Color(0xFF10B981), // زمردی
  Color(0xFFF97316), // نارنجی
  Color(0xFFEC4899), // صورتی
  Color(0xFF8B5CF6), // بنفش
  Color(0xFFF59E0B), // کهربایی
  Color(0xFF14B8A6), // فیروزه‌ای
  Color(0xFFEF4444), // قرمز
  Color(0xFF3B82F6), // آبی
];

Color _lighten(Color c, double a) {
  final h = HSLColor.fromColor(c);
  return h.withLightness((h.lightness + a).clamp(0.0, 1.0)).toColor();
}

bool _dark(BuildContext c) => Theme.of(c).brightness == Brightness.dark;

/// آیا پایه «کاغذی» فعال است؟ (کارت‌ها صلب و خطی می‌شوند)
bool isPaperTheme(BuildContext c) => NeoTheme.of(c).isPaper;

/// گوشه کارت در پایه کاغذی تیزتر است
double _r(BuildContext c, double r) =>
    isPaperTheme(c) ? (r * .45).clamp(6.0, 12.0) : r;

/// کارت شیشه‌ای مات: نیمه‌شفاف، لبه روشن، برق ملایم بالا
class Glass extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final double radius;
  final VoidCallback? onTap;
  final Color? tint; // رنگ ملایم پس‌زمینه (اختیاری)
  const Glass(
      {super.key,
      required this.child,
      this.padding = const EdgeInsets.all(16),
      this.radius = 24,
      this.onTap,
      this.tint});

  @override
  Widget build(BuildContext context) {
    final n = NeoTheme.of(context);
    final br = BorderRadius.circular(_r(context, radius));
    final Color top, bottom;
    if (n.isPaper) {
      // کاغذی: سطح صلب سفید، بدون شفافیت و گرادیان
      top = tint == null ? n.card : Color.lerp(n.card, tint, .07)!;
      bottom = top;
    } else {
      top = tint == null
          ? n.card2
          : Color.lerp(n.card2, tint, n.isDark ? .30 : .22)!;
      bottom = n.card;
    }
    return Container(
      decoration: BoxDecoration(
        borderRadius: br,
        color: n.isPaper ? top : null,
        gradient: n.isPaper
            ? null
            : LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [top, bottom]),
        border: Border.all(color: n.brd),
        boxShadow: softShadow(context),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: br,
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

/// نشان آیکون «سه‌بعدی»: مربع گرد با گرادیان، برق بالا و سایه رنگی
class IconBadge extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;
  const IconBadge(this.icon, this.color, {super.key, this.size = 46});

  @override
  Widget build(BuildContext context) {
    final paper = isPaperTheme(context);
    final r = BorderRadius.circular(size * (paper ? .22 : .32));
    if (paper) {
      // کاغذی: مربع رنگی ساده بدون برق و سایه
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(borderRadius: r, color: color),
        child: Icon(icon, color: Colors.white, size: size * .5),
      );
    }
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: r,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_lighten(color, .18), color],
        ),
        boxShadow: [
          BoxShadow(
              color: color.withOpacity(.35),
              blurRadius: 12,
              offset: const Offset(0, 6)),
        ],
      ),
      child: Stack(children: [
        // برق شیشه‌ای نیمه بالا
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: size * .5,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.vertical(top: r.topLeft),
              gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.white.withOpacity(.35),
                    Colors.white.withOpacity(0)
                  ]),
            ),
          ),
        ),
        Center(child: Icon(icon, color: Colors.white, size: size * .5)),
      ]),
    );
  }
}

/// دکمه گرد شیشه‌ای (سربرگ صفحه‌ها)
class CircleBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final String? tooltip;
  final bool filled;
  const CircleBtn(this.icon,
      {super.key, this.onTap, this.tooltip, this.filled = false});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final n = NeoTheme.of(context);
    final dark = _dark(context);
    final w = Pressable(
      onTap: onTap,
      child: Container(
        width: 46,
        height: 46,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: filled ? cs.primary : n.card2,
          border: Border.all(color: filled ? cs.primary : n.brd),
          boxShadow: dark || n.isPaper
              ? null
              : [
                  BoxShadow(
                      color: (filled ? cs.primary : const Color(0xFF6B7AB8))
                          .withOpacity(filled ? .4 : .12),
                      blurRadius: 14,
                      offset: const Offset(0, 6))
                ],
        ),
        child:
            Icon(icon, size: 21, color: filled ? cs.onPrimary : cs.onSurface),
      ),
    );
    return tooltip == null ? w : Tooltip(message: tooltip!, child: w);
  }
}

/// دکمه کوچک فلش گوشه کارت (↖ در راست‌به‌چپ)
class ArrowDot extends StatelessWidget {
  final Color? color;
  final bool solid;
  const ArrowDot({super.key, this.color, this.solid = false});

  @override
  Widget build(BuildContext context) {
    final c = color ?? Theme.of(context).colorScheme.primary;
    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: solid ? c : NeoTheme.of(context).inp,
        boxShadow: solid
            ? [
                BoxShadow(
                    color: c.withOpacity(.4),
                    blurRadius: 10,
                    offset: const Offset(0, 4))
              ]
            : null,
      ),
      child: Icon(Icons.north_west, size: 16, color: solid ? Colors.white : c),
    );
  }
}

/// کاشی پاستلی: گرادیان رنگی از بالا به سفید، نشان آیکون، عنوان، زیرعنوان، فلش
class PastelTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String? subtitle;
  final Widget? value; // مثلاً عدد بزرگ
  final VoidCallback? onTap;
  const PastelTile(
      {super.key,
      required this.icon,
      required this.color,
      required this.title,
      this.subtitle,
      this.value,
      this.onTap});

  @override
  Widget build(BuildContext context) {
    final dark = _dark(context);
    final n = NeoTheme.of(context);
    final cs = Theme.of(context).colorScheme;
    final base = dark ? const Color(0xFF151C36) : Colors.white;
    return Pressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(_r(context, 24)),
          color: n.isPaper ? n.card : null,
          gradient: n.isPaper
              ? null
              : LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color.lerp(base, color, dark ? .28 : .20)!
                        .withOpacity(n.customBg ? .8 : 1),
                    base.withOpacity(dark ? .75 : .85),
                  ],
                ),
          border: Border.all(color: n.brd),
          boxShadow: dark || n.isPaper
              ? null
              : [
                  BoxShadow(
                      color: color.withOpacity(.12),
                      blurRadius: 20,
                      offset: const Offset(0, 8))
                ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              IconBadge(icon, color, size: 42),
              const Spacer(),
              ArrowDot(color: color),
            ]),
            const Spacer(),
            if (value != null) value!,
            Text(title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style:
                    const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            if (subtitle != null)
              Text(subtitle!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant)),
          ],
        ),
      ),
    );
  }
}

/// نوار پیشرفت با بخش باقی‌مانده راه‌راه و دایره درصد روی سر نوار
class StripedProgress extends StatelessWidget {
  final double value; // ۰ تا ۱
  final Color? color;
  final String? label; // متن داخل دایره
  const StripedProgress(
      {super.key, required this.value, this.color, this.label});

  @override
  Widget build(BuildContext context) {
    final c = color ?? Theme.of(context).colorScheme.primary;
    final v = value.clamp(0.0, 1.0);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: v),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (context, t, _) => SizedBox(
        height: 34,
        child: CustomPaint(
          painter: _StripePainter(t, c, _dark(context)),
          child: LayoutBuilder(builder: (context, box) {
            final x = (box.maxWidth - 34) * t;
            return Stack(children: [
              if (label != null)
                PositionedDirectional(
                  start: x,
                  top: 0,
                  child: Container(
                    width: 34,
                    height: 34,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: c,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                    child: FittedBox(
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: Text(label!,
                            style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700)),
                      ),
                    ),
                  ),
                ),
            ]);
          }),
        ),
      ),
    );
  }
}

class _StripePainter extends CustomPainter {
  final double v;
  final Color c;
  final bool dark;
  _StripePainter(this.v, this.c, this.dark);

  @override
  void paint(Canvas canvas, Size s) {
    // راست‌به‌چپ: پر شدن از راست
    const h = 18.0;
    final y = (s.height - h) / 2;
    final full =
        RRect.fromLTRBR(0, y, s.width, y + h, const Radius.circular(h / 2));
    canvas.save();
    canvas.clipRRect(full);
    canvas.drawRRect(full, Paint()..color = c.withOpacity(dark ? .15 : .10));
    // راه‌راه
    final stripe = Paint()
      ..color = c.withOpacity(dark ? .25 : .18)
      ..strokeWidth = 4;
    for (double x = -h; x < s.width + h; x += 10) {
      canvas.drawLine(Offset(x, y + h), Offset(x + h, y), stripe);
    }
    final w = (s.width - 17) * v + 17;
    canvas.drawRRect(
        RRect.fromLTRBR(
            s.width - w, y, s.width, y + h, const Radius.circular(h / 2)),
        Paint()
          ..shader = LinearGradient(colors: [_lighten(c, .12), c])
              .createShader(Rect.fromLTWH(s.width - w, y, w, h)));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_StripePainter o) => o.v != v || o.c != c;
}

/// حلقه پیشرفت دایره‌ای با متن وسط
class Ring extends StatelessWidget {
  final double value;
  final Color color;
  final double size;
  final Widget? center;
  const Ring(
      {super.key,
      required this.value,
      required this.color,
      this.size = 64,
      this.center});

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: value.clamp(0.0, 1.0)),
        duration: const Duration(milliseconds: 900),
        curve: Curves.easeOutCubic,
        builder: (_, t, __) => SizedBox(
          width: size,
          height: size,
          child: CustomPaint(
            painter: _RingPainter(t, color),
            child: Center(child: center),
          ),
        ),
      );
}

class _RingPainter extends CustomPainter {
  final double v;
  final Color c;
  _RingPainter(this.v, this.c);

  @override
  void paint(Canvas canvas, Size s) {
    final st = s.width * .11;
    final rect = Offset(st / 2, st / 2) & Size(s.width - st, s.height - st);
    canvas.drawArc(
        rect,
        0,
        math.pi * 2,
        false,
        Paint()
          ..color = c.withOpacity(.15)
          ..style = PaintingStyle.stroke
          ..strokeWidth = st);
    canvas.drawArc(
        rect,
        -math.pi / 2,
        math.pi * 2 * v,
        false,
        Paint()
          ..color = c
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = st);
  }

  @override
  bool shouldRepaint(_RingPainter o) => o.v != v;
}

/// عنوان بخش با «همه» به شکل قرص کوچک
class GlassHeader extends StatelessWidget {
  final String text;
  final String? action;
  final VoidCallback? onAction;
  const GlassHeader(this.text, {super.key, this.action, this.onAction});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
        child: Row(children: [
          Expanded(
              child: Text(text,
                  style: const TextStyle(
                      fontSize: 17, fontWeight: FontWeight.w700))),
          if (action != null)
            GestureDetector(
              onTap: onAction,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primary.withOpacity(.10),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(action!,
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Theme.of(context).colorScheme.primary)),
              ),
            ),
        ]),
      );
}
