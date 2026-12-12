import 'package:flutter/material.dart';

import '../db/app_db.dart';
import 'home_shell.dart';

/// صفحه اولین ورود با لوگو و شعار NeoUniMate (فقط بار اول)
class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen>
    with SingleTickerProviderStateMixin {
  // یک انیمیشن ورود کوتاه (بدون حلقه بی‌پایان، تا گوشی گرم نشود)
  late final anim = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1400))
    ..forward();

  @override
  void dispose() {
    anim.dispose();
    super.dispose();
  }

  Widget _fade(double from, Widget child) {
    final a = CurvedAnimation(
        parent: anim, curve: Interval(from, 1, curve: Curves.easeOutCubic));
    return FadeTransition(
      opacity: a,
      child: SlideTransition(
          position: Tween(begin: const Offset(0, .12), end: Offset.zero)
              .animate(a),
          child: child),
    );
  }

  @override
  Widget build(BuildContext context) {
    const neon = Color(0xFF38BDF8);
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0, -.35),
            radius: 1.2,
            colors: [Color(0xFF1E1B4B), Color(0xFF0B0B1E), Color(0xFF05050F)],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
            child: Column(
              children: [
                const Spacer(),
                _fade(
                  0,
                  Container(
                    width: 150,
                    height: 150,
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0B0B1E),
                      borderRadius: BorderRadius.circular(40),
                      border: Border.all(color: neon.withOpacity(.6), width: 2),
                      boxShadow: [
                        BoxShadow(
                            color: neon.withOpacity(.35),
                            blurRadius: 40,
                            spreadRadius: 2),
                        BoxShadow(
                            color: const Color(0xFF8B5CF6).withOpacity(.25),
                            blurRadius: 60,
                            offset: const Offset(0, 20)),
                      ],
                    ),
                    child: Image.asset('assets/brand/mark.png',
                        fit: BoxFit.contain),
                  ),
                ),
                const SizedBox(height: 36),
                _fade(
                  .25,
                  ShaderMask(
                    shaderCallback: (r) => const LinearGradient(colors: [
                      Colors.white,
                      Colors.white,
                      neon,
                      Colors.white,
                    ], stops: [0, .6, .72, .85]).createShader(r),
                    child: const Text('NEOUNIMATE',
                        textDirection: TextDirection.ltr,
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 34,
                            letterSpacing: 3,
                            fontWeight: FontWeight.w700)),
                  ),
                ),
                const SizedBox(height: 8),
                _fade(
                  .35,
                  const Text('YOUR WORLD, UNIFIED.',
                      textDirection: TextDirection.ltr,
                      style: TextStyle(
                          color: neon, fontSize: 13, letterSpacing: 4)),
                ),
                const SizedBox(height: 32),
                _fade(
                  .5,
                  const Text('دنیای دانشگاهت، یکجا و مرتب',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 24,
                          height: 1.5,
                          fontWeight: FontWeight.w700)),
                ),
                const SizedBox(height: 12),
                _fade(
                  .6,
                  const Text(
                      'کلاس‌ها، درس‌ها و نمره‌ها، یادداشت و جزوه، و ابزارهای مطالعه؛ '
                      'همه روی گوشی خودت، بدون اینترنت و بدون تبلیغ.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white70, height: 1.7)),
                ),
                const Spacer(),
                _fade(
                  .7,
                  SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                            colors: [Color(0xFF38BDF8), Color(0xFF8B5CF6)]),
                        borderRadius: BorderRadius.circular(18),
                        boxShadow: [
                          BoxShadow(
                              color: neon.withOpacity(.4), blurRadius: 18)
                        ],
                      ),
                      child: TextButton(
                        style: TextButton.styleFrom(
                            foregroundColor: Colors.white,
                            textStyle: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                fontFamily: 'Vazirmatn')),
                        onPressed: () async {
                          await AppDb.instance.setSetting('welcome_seen', '1');
                          if (!context.mounted) return;
                          Navigator.pushReplacement(
                              context,
                              MaterialPageRoute(
                                  builder: (_) => const HomeShell()));
                        },
                        child: const Text('شروع کنیم'),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
