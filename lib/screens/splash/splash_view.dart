import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../settings.dart';
import '../../theme/app_theme.dart';

/// انیمیشن ورود NeoUniMate (ماک‌آپ v8، بند ۱)
/// تصویر پس‌زمینه فقط «صحنه» است؛ لوگو، واژه‌نگاره NEOUNIMATE و شعار
/// جدا جدا با یکی از پنج سبک می‌آیند: مداری، پرتو نوری، مونتاژ سه‌بعدی،
/// گشودگی و ذرات نور. همه حرکت‌ها فقط transform و opacity هستند
/// (برای روان بودن روی Galaxy A02s) و با یک لمس رد می‌شوند.
class SplashView extends StatefulWidget {
  final String style;
  final VoidCallback onDone;

  /// در حالت «پخش دوباره» از تنظیمات، ردیف انتخاب سبک پایین صفحه دیده می‌شود
  final bool chooser;
  const SplashView(
      {super.key,
      required this.style,
      required this.onDone,
      this.chooser = false});

  @override
  State<SplashView> createState() => _SplashViewState();
}

class _SplashViewState extends State<SplashView>
    with SingleTickerProviderStateMixin {
  late String style = widget.style;
  late final AnimationController c = AnimationController(vsync: this);
  bool _done = false;

  static const _bgAsset = AssetImage('assets/brand/splash_bg.jpg');
  static const _logoAsset = AssetImage('assets/brand/logo_mark.png');

  @override
  void initState() {
    super.initState();
    c.addStatusListener((s) {
      if (s == AnimationStatus.completed && !widget.chooser) {
        // کمی مکث روی صحنه کامل، بعد خروج
        Future.delayed(const Duration(milliseconds: 180), _finish);
      }
    });
    _play();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    precacheImage(_bgAsset, context);
    precacheImage(_logoAsset, context);
  }

  void _play() {
    // ذرات و مونتاژ کمی طولانی‌ترند؛ همه زیر ۲٫۲ ثانیه
    c.duration = Duration(
        milliseconds: switch (style) {
      'particles' => 2200,
      'assemble' => 2100,
      _ => 1900,
    });
    c.forward(from: 0);
  }

  void _finish() {
    if (_done || !mounted) return;
    _done = true;
    widget.onDone();
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  /// مقدار ۰ تا ۱ یک بازه از زمان کل، با منحنی
  double iv(double a, double b, [Curve curve = Curves.easeOutCubic]) =>
      curve.transform(((c.value - a) / (b - a)).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) {
    final n = NeoTheme.of(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      // لمس = رد کردن (در حالت انتخاب سبک: بستن)
      onTap: _finish,
      child: Material(
        color: const Color(0xFF04081C),
        child: AnimatedBuilder(
          animation: c,
          builder: (context, _) => LayoutBuilder(builder: (context, box) {
            final size = box.biggest;
            return Stack(fit: StackFit.expand, children: [
              _background(),
              // جلوه‌های تمام‌صفحه: پرتو و ذرات
              CustomPaint(
                  painter: _FxPainter(style: style, t: c.value, sz: size)),
              _center(n),
              if (style == 'unfold')
                CustomPaint(
                    painter: _IrisPainter(
                        p: iv(0, .62, Curves.easeInOutCubic), color: n.ac)),
              if (widget.chooser) _picker(n),
            ]);
          }),
        ),
      ),
    );
  }

  /// تصویر صحنه: از کمی بزرگ‌تر به اندازه، با محو شدن
  Widget _background() {
    final p = iv(0, 1, const Cubic(.2, .7, .3, 1));
    return Opacity(
      opacity: iv(0, .45),
      child: Transform.scale(
        scale: 1.14 - .11 * p,
        child: const Image(
            image: _bgAsset, fit: BoxFit.cover, gaplessPlayback: true),
      ),
    );
  }

  Widget _center(NeoTheme n) {
    // هاله رنگی پشت لوگو
    final glow = Opacity(
      opacity: (iv(.25, .7) * .9).clamp(0.0, 1.0),
      child: Container(
        width: 300,
        height: 300,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
              colors: [n.ac.withOpacity(.35), n.ac.withOpacity(0)]),
        ),
      ),
    );
    return Center(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        SizedBox(
          width: 220,
          height: 170,
          child: Stack(alignment: Alignment.center, children: [
            Positioned(left: -40, right: -40, top: -65, bottom: -65, child: glow),
            if (style == 'orbit')
              CustomPaint(
                  size: const Size(220, 170),
                  painter: _OrbitPainter(
                      t: c.value, o: iv(.1, .5), ac: n.ac, ac2: n.ac2)),
            _logo(),
          ]),
        ),
        const SizedBox(height: 18),
        _word(n),
        const SizedBox(height: 12),
        _tag(),
      ]),
    );
  }

  Widget _logoImage() =>
      const Image(image: _logoAsset, width: 170, gaplessPlayback: true);

  /// لوگو با حرکت مخصوص هر سبک
  Widget _logo() {
    switch (style) {
      case 'beam':
        final p = iv(.15, .9, Curves.easeOutBack);
        final flash = math.sin(iv(.15, .75) * math.pi); // برق لحظه فرود
        return Opacity(
          opacity: iv(.15, .45),
          child: Transform.translate(
            offset: Offset(0, -44 * (1 - p)),
            child: Transform.scale(
              scale: .82 + .18 * p,
              child: Stack(alignment: Alignment.center, children: [
                Opacity(
                  opacity: (flash * .8).clamp(0.0, 1.0),
                  child: Container(
                    width: 150,
                    height: 150,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(colors: [
                        Color(0xCCE6F4FF),
                        Color(0x00E6F4FF),
                      ]),
                    ),
                  ),
                ),
                _logoImage(),
              ]),
            ),
          ),
        );
      case 'assemble':
        final p = iv(.08, .62);
        return Opacity(
          opacity: iv(.08, .35),
          child: Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, .0014)
              ..rotateX((1 - p) * 55 * math.pi / 180)
              ..scale(.72 + .28 * p),
            child: _logoImage(),
          ),
        );
      case 'unfold':
        final p = iv(.2, .8, Curves.easeOutBack);
        return Opacity(
          opacity: iv(.2, .5),
          child: Transform.scale(scale: .55 + .45 * p, child: _logoImage()),
        );
      case 'particles':
        final p = iv(.42, .85, Curves.easeOutBack);
        return Opacity(
          opacity: iv(.42, .7),
          child: Transform.scale(scale: .6 + .4 * p, child: _logoImage()),
        );
      default: // orbit
        final p = iv(0, .7, const Cubic(.2, .85, .3, 1));
        return Opacity(
          opacity: iv(0, .3),
          child: Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, .0014)
              ..rotateY((1 - p) * 95 * math.pi / 180)
              ..scale(.7 + .3 * p),
            child: _logoImage(),
          ),
        );
    }
  }

  /// زمان شروع/پایان واژه‌نگاره و شعار در هر سبک
  (double, double) get _wordSpan => switch (style) {
        'beam' => (.6, .92),
        'unfold' => (.66, .94),
        'particles' => (.78, .98),
        _ => (.52, .88),
      };

  Widget _word(NeoTheme n) {
    const base = TextStyle(
        fontFamily: 'Vazirmatn',
        fontSize: 32,
        fontWeight: FontWeight.w700,
        letterSpacing: 6,
        height: 1,
        color: Colors.white);
    // «UNIMATE» با گرادیان رنگ تم
    Widget grad(Widget w) => ShaderMask(
          blendMode: BlendMode.srcIn,
          shaderCallback: (r) =>
              LinearGradient(colors: [n.ac2, n.ac]).createShader(r),
          child: w,
        );
    if (style == 'assemble') {
      // هر حرف جدا از عمق برمی‌گردد (پله‌ای)
      const letters = 'NEOUNIMATE';
      return Directionality(
        textDirection: TextDirection.ltr,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          for (var i = 0; i < letters.length; i++)
            Builder(builder: (_) {
              final s = .34 + i * .04;
              final p = iv(s, s + .24);
              final ch = Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2.5),
                child: Text(letters[i], style: base.copyWith(letterSpacing: 0)),
              );
              return Opacity(
                opacity: p,
                child: Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.identity()
                    ..setEntry(3, 2, .002)
                    ..translate(0.0, 18 * (1 - p))
                    ..rotateX((1 - p) * 85 * math.pi / 180),
                  child: i < 3 ? ch : grad(ch),
                ),
              );
            }),
        ]),
      );
    }
    final (a, b) = _wordSpan;
    final p = iv(a, b);
    final word = Directionality(
      textDirection: TextDirection.ltr,
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        const Text('NEO', style: base),
        grad(const Text('UNIMATE', style: base)),
      ]),
    );
    if (style == 'orbit') {
      return Opacity(
          opacity: p,
          child: Transform.translate(
              offset: Offset(0, 14 * (1 - p)), child: word));
    }
    // پرتو / گشودگی / ذرات: «درخشش»؛ از باز به جمع (جایگزین فاصله حروف)
    return Opacity(
      opacity: p,
      child: Transform.scale(scaleX: 1.3 - .3 * p, scaleY: 1, child: word),
    );
  }

  Widget _tag() {
    final (a, b) = _wordSpan;
    final p = iv(style == 'assemble' ? .82 : a + .1, math.min(1, b + .08));
    return Opacity(
      opacity: p,
      child: Transform.translate(
        offset: Offset(0, 12 * (1 - p)),
        child: const Directionality(
          textDirection: TextDirection.ltr,
          child: Text.rich(
            TextSpan(children: [
              TextSpan(text: 'YOUR WORLD, '),
              TextSpan(
                  text: 'UNIFIED.',
                  style: TextStyle(
                      color: Color(0xFFDCEBFF), fontWeight: FontWeight.w700)),
            ]),
            style: TextStyle(
                fontFamily: 'Vazirmatn',
                fontSize: 11.5,
                letterSpacing: 4,
                color: Color(0xFF9FC0F5)),
          ),
        ),
      ),
    );
  }

  /// ردیف انتخاب سبک (فقط در پخش دوباره از تنظیمات)
  Widget _picker(NeoTheme n) => Positioned(
        left: 12,
        right: 12,
        bottom: 24 + MediaQuery.of(context).padding.bottom,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final s in splashStyles)
                GestureDetector(
                  onTap: () {
                    setState(() => style = s);
                    appSettings.setSplashStyle(s);
                    _play();
                  },
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(99),
                      gradient: s == style
                          ? LinearGradient(colors: [n.ac, n.ac2])
                          : null,
                      color: s == style ? null : Colors.white.withOpacity(.08),
                      border: Border.all(
                          color: s == style
                              ? Colors.transparent
                              : Colors.white.withOpacity(.2)),
                    ),
                    child: Text(splashStyleNames[s]!,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w700)),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            TextButton.icon(
              onPressed: _play,
              icon: const Icon(Icons.replay, color: Colors.white),
              label: const Text('پخش دوباره',
                  style: TextStyle(color: Colors.white)),
            ),
            TextButton.icon(
              onPressed: _finish,
              icon: const Icon(Icons.close, color: Colors.white70),
              label:
                  const Text('بستن', style: TextStyle(color: Colors.white70)),
            ),
          ]),
        ]),
      );
}

/// ذرات نور و پرتو (تمام‌صفحه، یک painter سبک)
class _FxPainter extends CustomPainter {
  final String style;
  final double t;
  final Size sz;
  _FxPainter({required this.style, required this.t, required this.sz});

  static const _count = 26;

  double _iv(double a, double b) => ((t - a) / (b - a)).clamp(0.0, 1.0);

  @override
  void paint(Canvas canvas, Size s) {
    if (style == 'beam') _beam(canvas, s);
    final dot = Paint()..color = const Color(0xFFBFE0FF);
    // مرکز تقریبی لوگو (برای همگرایی ذرات)
    final center = Offset(s.width / 2, s.height / 2 - 50);
    for (var i = 0; i < _count; i++) {
      // همان پخش ماک‌آپ: x=(i*137)%100 و y=(i*73)%100
      final home = Offset(
          s.width * ((i * 137) % 100) / 100, s.height * ((i * 73) % 100) / 100);
      final d = (i % 6) * .055; // تأخیر هر ذره
      double o = 0, r = 1.6;
      var pos = home;
      switch (style) {
        case 'particles':
          // از پراکنده به لوگو جمع می‌شوند
          final p = Curves.easeInOutCubic.transform(_iv(d, d + .55));
          pos = Offset.lerp(home, center, p)!;
          o = p < .9 ? math.min(1, p * 3) : (1 - p) * 10;
          r = 2.4 - p;
        case 'assemble':
          final p = _iv(d + .1, d + .55);
          o = p < .55 ? p / .55 : 1 - .75 * ((p - .55) / .45);
          r = 1.6 * (p < .55 ? p / .55 * 1.6 : 1.6 - .6 * ((p - .55) / .45));
        case 'orbit':
          // آرام بالا می‌روند
          final p = _iv(d, d + .8);
          pos = home.translate(0, 10 - 26 * p);
          o = math.sin(p * math.pi) * .85;
        default: // چشمک
          final p = _iv(d + .1, d + .7);
          o = math.sin(p * math.pi) * .9;
          r = 1.6 * (1 + .5 * math.sin(p * math.pi));
      }
      if (o <= 0.01) continue;
      dot.color = const Color(0xFFBFE0FF).withOpacity(o.clamp(0.0, 1.0));
      canvas.drawCircle(pos, r, dot);
    }
  }

  /// نوار نور مورب که از بالا پایین می‌آید
  void _beam(Canvas canvas, Size s) {
    final p = Curves.easeOut.transform(_iv(.08, .7));
    final o = math.sin(p * math.pi);
    if (o <= 0.01) return;
    canvas.save();
    canvas.translate(s.width / 2, s.height / 2 - s.height * .9 * (1 - p));
    canvas.rotate((8 * (1 - p) - 25) * math.pi / 180);
    final rect = Rect.fromCenter(
        center: Offset.zero, width: s.width * 2.4, height: s.height * .35);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            const Color(0x00BEE4FF),
            const Color(0xFFBEE4FF).withOpacity(.45 * o),
            const Color(0x00BEE4FF),
          ],
        ).createShader(rect),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_FxPainter o) => o.t != t || o.style != style;
}

/// دو مدار بیضی دور لوگو در سبک «مداری»
class _OrbitPainter extends CustomPainter {
  final double t, o;
  final Color ac, ac2;
  _OrbitPainter(
      {required this.t, required this.o, required this.ac, required this.ac2});

  @override
  void paint(Canvas canvas, Size s) {
    if (o <= 0) return;
    final c = s.center(Offset.zero);
    void ring(double w, double h, double ang, Color col) {
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(ang);
      canvas.drawOval(
          Rect.fromCenter(center: Offset.zero, width: w, height: h),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4
            ..color = col.withOpacity(.45 * o));
      // ماهواره کوچک روی مدار
      final a = ang * 3;
      canvas.drawCircle(Offset(w / 2 * math.cos(a), h / 2 * math.sin(a)), 3,
          Paint()..color = col.withOpacity(o));
      canvas.restore();
    }

    ring(s.width * 1.15, s.height * .55, -.35 + t * math.pi * .9, ac2);
    ring(s.width * .95, s.height * .8, .5 - t * math.pi * .6,
        const Color(0xFF8B5CF6));
  }

  @override
  bool shouldRepaint(_OrbitPainter o2) => o2.t != t;
}

/// پوشش «گشودگی»: صفحه تیره با سوراخ دایره‌ای که باز می‌شود
class _IrisPainter extends CustomPainter {
  final double p;
  final Color color;
  _IrisPainter({required this.p, required this.color});

  @override
  void paint(Canvas canvas, Size s) {
    if (p >= 1) return;
    final c = Offset(s.width / 2, s.height / 2 - 50);
    final maxR = math.sqrt(s.width * s.width + s.height * s.height);
    final r = maxR * p;
    final path = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & s)
      ..addOval(Rect.fromCircle(center: c, radius: r));
    canvas.drawPath(path, Paint()..color = const Color(0xFF04081C));
    // لبه نورانی دهانه
    canvas.drawCircle(
        c,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = color.withOpacity(.8 * (1 - p)));
  }

  @override
  bool shouldRepaint(_IrisPainter o) => o.p != p;
}
