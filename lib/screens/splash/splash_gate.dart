import 'package:flutter/material.dart';

import '../../settings.dart';
import 'splash_view.dart';

/// اسپلش هنگام باز شدن برنامه، بالای همه چیز (قبل از قفل و خانه).
/// برنامه زیرش همزمان ساخته می‌شود، پس چیزی معطل نمی‌ماند؛
/// بعد از پایان (حداکثر ~۲ ثانیه) یا لمس، با محو شدن کنار می‌رود.
class SplashGate extends StatefulWidget {
  final Widget child;
  const SplashGate({super.key, required this.child});

  @override
  State<SplashGate> createState() => _SplashGateState();
}

class _SplashGateState extends State<SplashGate> {
  bool showing = true; // هنوز روی صفحه است؟
  bool fading = false; // در حال محو شدن

  void _done() {
    if (fading) return;
    setState(() => fading = true);
    Future.delayed(const Duration(milliseconds: 320), () {
      if (mounted) setState(() => showing = false);
    });
  }

  @override
  Widget build(BuildContext context) => Stack(children: [
        widget.child,
        if (showing)
          Positioned.fill(
            child: IgnorePointer(
              ignoring: fading,
              child: AnimatedOpacity(
                opacity: fading ? 0 : 1,
                duration: const Duration(milliseconds: 300),
                child: SplashView(
                    style: appSettings.splashStyle, onDone: _done),
              ),
            ),
          ),
      ]);
}

/// پخش دوباره اسپلش از تنظیمات (با ردیف انتخاب سبک)
Future<void> replaySplash(BuildContext context) => Navigator.of(context).push(
      PageRouteBuilder(
        opaque: true,
        transitionDuration: const Duration(milliseconds: 250),
        reverseTransitionDuration: const Duration(milliseconds: 250),
        pageBuilder: (ctx, _, __) => SplashView(
          style: appSettings.splashStyle,
          chooser: true,
          onDone: () => Navigator.of(ctx).pop(),
        ),
        transitionsBuilder: (_, a, __, child) =>
            FadeTransition(opacity: a, child: child),
      ),
    );
