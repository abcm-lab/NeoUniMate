import 'package:flutter/material.dart';

import '../utils/fa.dart';

/// ورود نرم: کمی از پایین بالا می‌آید و پررنگ می‌شود.
/// index باعث می‌شود آیتم‌ها پشت سر هم (پله‌ای) ظاهر شوند.
class FadeSlideIn extends StatefulWidget {
  final Widget child;
  final int index;
  const FadeSlideIn({super.key, required this.child, this.index = 0});

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn>
    with SingleTickerProviderStateMixin {
  late final c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 420));
  late final curve = CurvedAnimation(parent: c, curve: Curves.easeOutCubic);

  @override
  void initState() {
    super.initState();
    // حداکثر ۸ پله تأخیر تا صفحه کند به نظر نرسد
    Future.delayed(Duration(milliseconds: 45 * widget.index.clamp(0, 8)), () {
      if (mounted) c.forward();
    });
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
        opacity: curve,
        child: SlideTransition(
          position: Tween(begin: const Offset(0, .08), end: Offset.zero)
              .animate(curve),
          child: widget.child,
        ),
      );
}

/// همه بچه‌های یک لیست را پله‌ای وارد می‌کند
List<Widget> stagger(List<Widget> children) => [
      for (var i = 0; i < children.length; i++)
        FadeSlideIn(index: i, child: children[i]),
    ];

/// عددی که از صفر تا مقدارش شمرده می‌شود
class CountUp extends StatelessWidget {
  final double value;
  final int decimals;
  final TextStyle? style;
  const CountUp(this.value, {super.key, this.decimals = 0, this.style});

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: value),
        duration: const Duration(milliseconds: 900),
        curve: Curves.easeOutCubic,
        builder: (_, v, __) =>
            Text(faNum(v.toStringAsFixed(decimals)), style: style),
      );
}

/// فشرده شدن ملایم هنگام لمس (حس دکمه واقعی)
class Pressable extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  const Pressable(
      {super.key, required this.child, this.onTap, this.onLongPress});

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool down = false;

  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => down = true),
        onTapUp: (_) => setState(() => down = false),
        onTapCancel: () => setState(() => down = false),
        onTap: widget.onTap,
        onLongPress: widget.onLongPress,
        child: AnimatedScale(
          scale: down ? .96 : 1,
          duration: const Duration(milliseconds: 120),
          child: widget.child,
        ),
      );
}
