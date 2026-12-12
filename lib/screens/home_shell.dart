import 'dart:ui';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'courses_screen.dart';
import 'dashboard_screen.dart';
import 'notes_screen.dart';
import 'schedule_screen.dart';
import 'tools_screen.dart';

/// قاب اصلی برنامه با نوار پایین شناور (ماک‌آپ v8):
/// برنامه، آکادمی، خانه (دایره برجسته وسط)، یادداشت، ابزارها
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  static const home = 2; // خانه وسط نوار است
  int index = home;

  static const _items = [
    (Icons.calendar_month_outlined, Icons.calendar_month, 'برنامه'),
    (Icons.school_outlined, Icons.school_rounded, 'آکادمی'),
    (Icons.home_outlined, Icons.home_rounded, 'خانه'),
    (Icons.sticky_note_2_outlined, Icons.sticky_note_2, 'یادداشت'),
    (Icons.grid_view_outlined, Icons.grid_view_rounded, 'ابزارها'),
  ];

  void _go(int i) => setState(() => index = i);

  @override
  Widget build(BuildContext context) {
    // هر بار تب عوض شود، صفحه از نو ساخته و داده‌ها تازه خوانده می‌شوند
    final pages = <Widget>[
      const ScheduleScreen(),
      const CoursesScreen(),
      DashboardScreen(onNavigate: _go),
      const NotesScreen(),
      const ToolsScreen(inTab: true),
    ];
    return PopScope(
      // دکمه برگشت در تب‌های دیگر، اول به خانه برمی‌گردد
      canPop: index == home,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _go(home);
      },
      child: Scaffold(
        body: SizedBox.expand(
          child: Stack(children: [
            // صفحه‌ها با پس‌زمینه شفاف تا لکه‌های رنگی دیده شوند
            Positioned.fill(
              bottom: 88 + MediaQuery.of(context).padding.bottom,
              child: SafeArea(
                bottom: false,
                child: Theme(
                  data: Theme.of(context)
                      .copyWith(scaffoldBackgroundColor: Colors.transparent),
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 260),
                    switchInCurve: Curves.easeOutCubic,
                    transitionBuilder: (child, anim) => FadeTransition(
                      opacity: anim,
                      child: ScaleTransition(
                          scale: Tween(begin: .98, end: 1.0).animate(anim),
                          child: child),
                    ),
                    child:
                        KeyedSubtree(key: ValueKey(index), child: pages[index]),
                  ),
                ),
              ),
            ),
            // نوار پایین: شیشه‌ای مات (یا صلب در پایه کاغذی) + دایره خانه برجسته
            Positioned(
              left: 14,
              right: 14,
              bottom: 10 + MediaQuery.of(context).padding.bottom,
              height: 90,
              child: _NavBar(index: index, items: _items, onTap: _go),
            ),
          ]),
        ),
      ),
    );
  }
}


/// نوار پایین؛ جدا شد تا خواناتر باشد
class _NavBar extends StatelessWidget {
  final int index;
  final List<(IconData, IconData, String)> items;
  final ValueChanged<int> onTap;
  const _NavBar(
      {required this.index, required this.items, required this.onTap});

  static const home = 2;

  @override
  Widget build(BuildContext context) {
    final n = NeoTheme.of(context);
    final br = BorderRadius.circular(n.isPaper ? 14 : 30);
    final bar = Container(
      height: 72,
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: n.nav,
        borderRadius: br,
        border: Border.all(color: n.brd),
        boxShadow: softShadow(context),
      ),
      child: Row(
        children: List.generate(items.length, (i) {
          // جای خالی زیر دایره خانه
          if (i == home) return const SizedBox(width: 76);
          final sel = i == index;
          final it = items[i];
          return Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onTap(i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                height: 58,
                margin: const EdgeInsets.symmetric(horizontal: 2),
                decoration: BoxDecoration(
                  color: sel ? n.acSoft : Colors.transparent,
                  borderRadius: BorderRadius.circular(n.isPaper ? 9 : 18),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(sel ? it.$2 : it.$1,
                        size: 22, color: sel ? n.ac : n.tx3),
                    const SizedBox(height: 3),
                    Text(it.$3,
                        maxLines: 1,
                        overflow: TextOverflow.fade,
                        softWrap: false,
                        style: TextStyle(
                            fontSize: 11,
                            color: sel ? n.ac : n.tx3,
                            fontWeight:
                                sel ? FontWeight.w700 : FontWeight.w500)),
                  ],
                ),
              ),
            ),
          );
        }),
      ),
    );
    final sel = index == home;
    return Stack(clipBehavior: Clip.none, children: [
      Positioned(
        left: 0,
        right: 0,
        bottom: 0,
        // شیشه‌ای: مات واقعی فقط برای همین نوار کوچک؛ کاغذی: بدون blur
        child: n.isPaper
            ? bar
            : ClipRRect(
                borderRadius: br,
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                  child: bar,
                ),
              ),
      ),
      // دایره خانه، کمی بالاتر از نوار
      Positioned(
        top: 0,
        left: 0,
        right: 0,
        child: Center(
          child: GestureDetector(
            onTap: () => onTap(home),
            child: AnimatedScale(
              scale: sel ? 1.06 : 1,
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOutBack,
              child: Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                      begin: Alignment.topRight,
                      end: Alignment.bottomLeft,
                      colors: n.isPaper
                          ? [n.ac, n.ac]
                          : [n.ac, n.ac2, const Color(0xFFA855F7)],
                      stops: n.isPaper ? null : const [0, .7, 1]),
                  border: Border.all(
                      color: n.isPaper ? n.card : n.bg.withOpacity(.6),
                      width: 4),
                  boxShadow: [
                    BoxShadow(
                        color: n.ac.withOpacity(sel ? .5 : .3),
                        blurRadius: sel ? 18 : 10,
                        offset: const Offset(0, 6))
                  ],
                ),
                child: Icon(sel ? items[home].$2 : items[home].$1,
                    color: Colors.white, size: 28),
              ),
            ),
          ),
        ),
      ),
    ]);
  }
}
