import 'dart:convert';
import 'dart:math' as math;

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../settings.dart';
import '../theme/app_theme.dart';
import 'aurora.dart';
import '../utils/fa.dart';

/// هش رمز (خود رمز هیچ‌جا ذخیره نمی‌شود)
String hashPin(String pin) =>
    sha256.convert(utf8.encode('unimate:$pin')).toString();

/// اگر قفل روشن باشد، هنگام باز شدن برنامه و برگشتن بعد از
/// بیش از یک دقیقه، صفحه رمز نمایش داده می‌شود.
/// نسخه ۰.۱۲: بعد از رمز درست، صفحه قفل با بزرگ‌نمایی محو می‌شود
/// و برنامه زیرش با یک «ورود» نرم جا می‌افتد.
class LockGate extends StatefulWidget {
  final Widget child;
  const LockGate({super.key, required this.child});

  @override
  State<LockGate> createState() => _LockGateState();
}

class _LockGateState extends State<LockGate> with WidgetsBindingObserver {
  late bool locked = appSettings.lockOn;
  bool unlocking = false; // در حال انیمیشن خروج از قفل
  DateTime? _leftAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.paused) {
      _leftAt = DateTime.now();
    } else if (s == AppLifecycleState.resumed) {
      // یک دقیقه فرصت تا انتخاب فایل یا ارسال، قفل نزند
      if (appSettings.lockOn &&
          _leftAt != null &&
          DateTime.now().difference(_leftAt!) > const Duration(minutes: 1)) {
        setState(() {
          locked = true;
          unlocking = false;
        });
      }
      _leftAt = null;
    }
  }

  void _unlock() {
    setState(() => unlocking = true);
    Future.delayed(const Duration(milliseconds: 460), () {
      if (mounted) {
        setState(() {
          locked = false;
          unlocking = false;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final showLock = locked && appSettings.lockOn;
    return Stack(children: [
      // برنامه زیر قفل کمی بزرگ‌تر است و هنگام باز شدن سر جایش می‌نشیند
      AnimatedScale(
        scale: showLock && !unlocking ? 1.04 : 1,
        duration: const Duration(milliseconds: 460),
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
      if (showLock)
        Positioned.fill(
          child: IgnorePointer(
            ignoring: unlocking,
            child: AnimatedOpacity(
              opacity: unlocking ? 0 : 1,
              duration: const Duration(milliseconds: 420),
              child: AnimatedScale(
                scale: unlocking ? .94 : 1,
                duration: const Duration(milliseconds: 420),
                curve: const Cubic(.3, .7, .2, 1),
                child: PinPad(
                  title: 'برای ورود رمز ۴ رقمی را بزن',
                  check: (pin) => hashPin(pin) == appSettings.lockHash,
                  onDone: (_) => _unlock(),
                ),
              ),
            ),
          ),
        ),
    ]);
  }
}

/// صفحه ورود رمز ۴ رقمی (ماک‌آپ v8، بند ۲)
/// رمز غلط: لرزش کل صفحه + ویبره + نقطه‌های قرمز که خودکار پاک می‌شوند.
/// رمز درست: دکمه‌ها و نقطه‌ها سبز، موج تأیید، سپس ورود.
class PinPad extends StatefulWidget {
  final String title;
  final bool Function(String pin)?
      check; // null = هر رمزی قبول (برای تعریف رمز)
  final void Function(String pin) onDone;
  final VoidCallback? onCancel;
  const PinPad(
      {super.key,
      required this.title,
      this.check,
      required this.onDone,
      this.onCancel});

  @override
  State<PinPad> createState() => _PinPadState();
}

class _PinPadState extends State<PinPad> with TickerProviderStateMixin {
  static const _green = Color(0xFF10B981);
  static const _red = Color(0xFFEF4444);

  String pin = '';
  bool error = false; // نقطه‌ها قرمز
  bool wrongMsg = false; // پیام «رمز اشتباه»
  bool ok = false; // رمز درست؛ همه سبز
  bool busy = false; // در حین انیمیشن، کلیدها کار نکنند

  late final shake = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 560));
  late final wave = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 700));

  @override
  void dispose() {
    shake.dispose();
    wave.dispose();
    super.dispose();
  }

  void _press(String d) {
    if (pin.length >= 4 || busy) return;
    HapticFeedback.selectionClick();
    setState(() {
      pin += d;
      error = false;
      wrongMsg = false;
    });
    if (pin.length == 4) _submit(pin);
  }

  void _submit(String p) {
    busy = true;
    if (widget.check == null || widget.check!(p)) {
      // درست: سبز + موج، بعد ورود
      HapticFeedback.mediumImpact();
      setState(() => ok = true);
      wave.forward(from: 0);
      Future.delayed(
          Duration(milliseconds: widget.check == null ? 260 : 620), () {
        if (!mounted) return;
        widget.onDone(p);
        // اگر صفحه بسته نشد (مثلاً تعریف رمز)، دوباره آماده شود
        Future.delayed(const Duration(milliseconds: 500), () {
          if (mounted) {
            setState(() {
              ok = false;
              pin = '';
              busy = false;
            });
          }
        });
      });
    } else {
      // غلط: ویبره واقعی + لرزش + قرمز، سپس پاک شدن خودکار
      HapticFeedback.vibrate();
      HapticFeedback.heavyImpact();
      setState(() {
        error = true;
        wrongMsg = true;
      });
      shake.forward(from: 0);
      Future.delayed(const Duration(milliseconds: 650), () {
        if (mounted) {
          setState(() {
            pin = '';
            error = false;
            busy = false;
          });
        }
      });
    }
  }

  void _back() {
    if (pin.isEmpty || busy) return;
    HapticFeedback.selectionClick();
    setState(() => pin = pin.substring(0, pin.length - 1));
  }

  @override
  Widget build(BuildContext context) {
    final n = NeoTheme.of(context);
    final cs = Theme.of(context).colorScheme;
    final kr = BorderRadius.circular(n.isPaper ? 8 : 18);

    Widget key(String label, {VoidCallback? onTap, IconData? icon}) {
      final ghost = icon != null;
      final green = ok && !ghost;
      return Padding(
        padding: const EdgeInsets.all(4.5),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: kr,
            onTap: onTap ?? () => _press(label),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              width: 78,
              height: 56,
              decoration: BoxDecoration(
                borderRadius: kr,
                color: green ? null : (ghost ? n.inp : n.card),
                gradient: green
                    ? const LinearGradient(
                        colors: [_green, Color(0xFF34D399)])
                    : null,
                border: Border.all(color: green ? Colors.transparent : n.brd),
              ),
              alignment: Alignment.center,
              child: ghost
                  ? Icon(icon, size: 20, color: cs.onSurface)
                  : Text(faNum(label),
                      style: TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w700,
                          color: green ? Colors.white : cs.onSurface)),
            ),
          ),
        ),
      );
    }

    Widget dot(int i) {
      final on = i < pin.length;
      final c = error
          ? _red
          : ok
              ? _green
              : n.ac;
      return AnimatedScale(
        // نقطه تازه یک «پاپ» کوچک دارد
        scale: on && i == pin.length - 1 && !error && !ok ? 1.25 : 1,
        duration: const Duration(milliseconds: 160),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          margin: const EdgeInsets.symmetric(horizontal: 6.5),
          width: 13,
          height: 13,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: on || error ? c : n.inp,
            border: Border.all(color: on || error ? c : n.brd2, width: 1.5),
            boxShadow: on && !n.isPaper
                ? [BoxShadow(color: c.withOpacity(.6), blurRadius: 10)]
                : null,
          ),
        ),
      );
    }

    final content = Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      // لوگوی اصلی برنامه
      Image.asset('assets/brand/logo_mark.png', width: 92),
      const SizedBox(height: 10),
      const Text('NeoUniMate',
          style: TextStyle(
              fontSize: 18, fontWeight: FontWeight.w700, letterSpacing: 1)),
      const SizedBox(height: 4),
      Text(widget.title,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, color: n.tx2)),
      const SizedBox(height: 18),
      Directionality(
        textDirection: TextDirection.ltr,
        child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(4, dot)),
      ),
      const SizedBox(height: 8),
      SizedBox(
        height: 22,
        child: AnimatedOpacity(
          opacity: wrongMsg ? 1 : 0,
          duration: const Duration(milliseconds: 200),
          child: const Text('رمز اشتباه است',
              style: TextStyle(color: _red, fontSize: 12.5)),
        ),
      ),
      const SizedBox(height: 8),
      // اعداد از چپ به راست مثل صفحه‌کلید تلفن
      Directionality(
        textDirection: TextDirection.ltr,
        child: Column(children: [
          for (final row in const [
            ['1', '2', '3'],
            ['4', '5', '6'],
            ['7', '8', '9'],
          ])
            Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: row.map((d) => key(d)).toList()),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            widget.onCancel != null
                ? key('', icon: Icons.close, onTap: widget.onCancel)
                : const SizedBox(width: 87),
            key('0'),
            key('', icon: Icons.backspace_outlined, onTap: _back),
          ]),
        ]),
      ),
    ]);

    return Material(
      type: MaterialType.transparency,
      child: AuroraBackground(
        child: Stack(children: [
          // موج تأیید سبز از مرکز
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: wave,
                builder: (_, __) => CustomPaint(
                    painter: _WavePainter(wave.value, _green)),
              ),
            ),
          ),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                child: AnimatedBuilder(
                  animation: shake,
                  // لرزش کل صفحه: رفت‌وبرگشت میراشونده
                  builder: (_, child) => Transform.translate(
                    offset: Offset(
                        math.sin(shake.value * math.pi * 6) *
                            9 *
                            (1 - shake.value),
                        0),
                    child: child,
                  ),
                  child: content,
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

/// حلقه سبز که از مرکز صفحه باز می‌شود (رمز درست)
class _WavePainter extends CustomPainter {
  final double t;
  final Color c;
  _WavePainter(this.t, this.c);

  @override
  void paint(Canvas canvas, Size s) {
    if (t <= 0 || t >= 1) return;
    final center = Offset(s.width / 2, s.height * .36);
    final maxR = s.longestSide * .8;
    for (final k in [0.0, .18]) {
      final p = ((t - k) / (1 - k)).clamp(0.0, 1.0);
      if (p <= 0) continue;
      canvas.drawCircle(
          center,
          maxR * Curves.easeOutCubic.transform(p),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3 + 10 * (1 - p)
            ..color = c.withOpacity(.55 * (1 - p)));
    }
  }

  @override
  bool shouldRepaint(_WavePainter o) => o.t != t;
}

/// تعریف یا حذف رمز از تنظیمات
Future<void> setupLock(BuildContext context) async {
  if (appSettings.lockOn) {
    final ok = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (ctx) => PinPad(
          title: 'برای خاموش کردن، رمز فعلی را بزن',
          check: (p) => hashPin(p) == appSettings.lockHash,
          onDone: (_) => Navigator.pop(ctx, true),
          onCancel: () => Navigator.pop(ctx, false),
        ),
      ),
    );
    if (ok == true) appSettings.setLockHash('');
    return;
  }
  final first = await Navigator.push<String>(
    context,
    MaterialPageRoute(
      builder: (ctx) => PinPad(
        title: 'یک رمز ۴ رقمی انتخاب کن',
        onDone: (p) => Navigator.pop(ctx, p),
        onCancel: () => Navigator.pop(ctx),
      ),
    ),
  );
  if (first == null || !context.mounted) return;
  final second = await Navigator.push<bool>(
    context,
    MaterialPageRoute(
      builder: (ctx) => PinPad(
        title: 'رمز را دوباره بزن',
        check: (p) => p == first,
        onDone: (_) => Navigator.pop(ctx, true),
        onCancel: () => Navigator.pop(ctx, false),
      ),
    ),
  );
  if (second == true) appSettings.setLockHash(hashPin(first));
}
