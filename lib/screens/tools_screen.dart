import 'package:flutter/material.dart';

import '../settings.dart';
import '../widgets/anim.dart';
import '../widgets/glass.dart';
import '../tools/calc_hub.dart';
import '../tools/coding_hub.dart';
import '../tools/computer_tools.dart';
import '../tools/daily_hub.dart';
import '../tools/expenses.dart';
import '../tools/file_manager.dart';
import '../tools/flashcards.dart';
import '../tools/lottery.dart';
import '../tools/mindmap.dart';
import '../tools/network.dart';
import '../scanner/scanner_screen.dart';
import 'help_screen.dart';
import '../tools/study_stats.dart';
import '../tools/text_hub.dart';
import '../tools/time_hub.dart';
import 'tab_settings.dart';

/// یک ابزار: شناسه ثابت (برای «اخیر»)، آیکون، نام، توضیح کوتاه، صفحه
class AppTool {
  final String id;
  final IconData icon;
  final String title;
  final String desc;
  final Widget Function() page;
  const AppTool(this.id, this.icon, this.title, this.desc, this.page);
}

/// باز کردن ابزار و ثبت آن در «ابزارهای اخیر»
Future<void> openTool(BuildContext context, AppTool t) {
  appSettings.touchTool(t.id);
  return Navigator.push(context, MaterialPageRoute(builder: (_) => t.page()));
}

/// تب «ابزارها»: گروه‌بندی‌شده با توضیح هر ابزار
class ToolsScreen extends StatelessWidget {
  final bool inTab; // داخل نوار پایین (بدون دکمه برگشت)
  const ToolsScreen({super.key, this.inTab = false});

  static final groups = <(String, List<AppTool>)>[
    (
      'درس و مطالعه',
      [
        AppTool('time', Icons.timer_outlined, 'زمان‌سنج',
            'پومودورو، تایمر معکوس و کرنومتر در یک جا', () => const TimeHubScreen()),
        AppTool('cards', Icons.style_outlined, 'فلش‌کارت',
            'حفظ کردن با جعبه لایتنر یا مرور عادی', () => const DecksScreen()),
        AppTool('mindmap', Icons.account_tree_outlined, 'نقشه ذهنی',
            'خلاصه درس به شکل شاخه‌ای', () => const MindMapListScreen()),
        AppTool('stats', Icons.bar_chart_rounded, 'آمار مطالعه',
            'دقیقه‌های مطالعه هر روز و هر درس', () => const StudyStatsScreen()),
        AppTool('files', Icons.folder_copy_outlined, 'مدیریت فایل',
            'همه جزوه‌ها و فایل‌ها با پوشه و جابه‌جایی', () => const FileManagerScreen()),
      ]
    ),
    (
      'روزمره',
      [
        AppTool('daily', Icons.checklist_rounded, 'کارها و عادت‌ها',
            'لیست کار هر روز و تیک عادت‌ها', () => const DailyHubScreen()),
        AppTool('money', Icons.account_balance_wallet_outlined, 'دخل و خرج',
            'هزینه و درآمد ماه با بودجه و نمودار', () => const ExpensesScreen()),
        AppTool('calc', Icons.calculate_outlined, 'ماشین‌حساب',
            'ماشین‌حساب علمی و تبدیل واحد', () => const CalcHubScreen()),
        AppTool('text', Icons.text_fields_rounded, 'متن و کلیپ‌بورد',
            'مرتب کردن متن و نگه‌داشتن متن‌های پرکاربرد', () => const TextHubScreen()),
        AppTool('scan', Icons.document_scanner_outlined, 'اسکنر',
            'اسکن سند، متن‌خوان فارسی (OCR) و QR', () => const ScannerScreen()),
        AppTool('help', Icons.help_outline_rounded, 'راهنما',
            'راهنمای سریع بخش‌ها و پرسش و پاسخ', () => const HelpScreen()),
        AppTool('lottery', Icons.casino_outlined, 'قرعه‌کشی',
            'انتخاب تصادفی نام، گروه‌بندی، سکه و تاس', () => const LotteryScreen()),
      ]
    ),
    (
      'کامپیوتر و کدنویسی',
      [
        AppTool('code', Icons.code_rounded, 'کدنویسی',
            'ویرایشگر، پیش‌نمایش HTML، JSON، Regex و مرجع', () => const CodingHubScreen()),
        AppTool('computer', Icons.memory_rounded, 'جعبه‌ابزار کامپیوتر',
            'تبدیل مبنا، هش، رنگ و جدول درستی', () => const ComputerToolsScreen()),
        AppTool('net', Icons.lan_outlined, 'شبکه',
            'اطلاعات اتصال، ماشین‌حساب Subnet و آموزش', () => const NetworkScreen()),
      ]
    ),
  ];

  static Iterable<AppTool> get all => groups.expand((g) => g.$2);

  static AppTool? byId(String id) =>
      all.where((t) => t.id == id).firstOrNull;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appSettings,
      builder: (context, _) {
        final compact = appSettings.toolsCompact;
        final cs = Theme.of(context).colorScheme;
        var colorIndex = 0;
        return Scaffold(
          appBar: AppBar(
            title: const Text('ابزارها'),
            automaticallyImplyLeading: !inTab,
            actions: [
              IconButton(
                tooltip: 'تنظیمات این بخش',
                icon: const Icon(Icons.tune),
                onPressed: () => showTabSettings(context, 'tools'),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
            children: [
              for (final g in groups) ...[
                GlassHeader(g.$1),
                GridView.count(
                  crossAxisCount: compact ? 3 : 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: compact ? 1.0 : 1.25,
                  children: [
                    for (final t in g.$2)
                      FadeSlideIn(
                        child: _ToolTile(
                          tool: t,
                          color: palette[colorIndex++ % palette.length],
                          compact: compact,
                          onTap: () => openTool(context, t),
                        ),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 16),
              Text(
                'تقویم ماهانه و ابزار تاریخ به تب «برنامه»، '
                'شمارش امتحان به «خانه» و نمره‌ها به صفحه هر درس منتقل شدند.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ToolTile extends StatelessWidget {
  final AppTool tool;
  final Color color;
  final bool compact;
  final VoidCallback onTap;
  const _ToolTile(
      {required this.tool,
      required this.color,
      required this.compact,
      required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Glass(
      tint: color,
      padding: const EdgeInsets.all(14),
      onTap: onTap,
      child: Column(
        crossAxisAlignment:
            compact ? CrossAxisAlignment.center : CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconBadge(tool.icon, color, size: compact ? 42 : 46),
          const SizedBox(height: 10),
          Text(tool.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: compact ? TextAlign.center : TextAlign.start,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
          if (!compact) ...[
            const SizedBox(height: 4),
            Text(tool.desc,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 12, height: 1.4, color: cs.onSurfaceVariant)),
          ],
        ],
      ),
    );
  }
}
