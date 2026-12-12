import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart' show getDatabasesPath;

import '../services/backup.dart';
import '../services/reminders.dart';
import '../settings.dart';
import '../theme/app_theme.dart';
import '../utils/fa.dart';
import '../widgets/glass.dart';
import '../widgets/lock_gate.dart';
import 'dash_customize.dart';
import 'help_screen.dart';
import 'splash/splash_gate.dart';
import 'terms_screen.dart';

/// تنظیمات — معماری جدید نسخه ۰.۱۲ (ماک‌آپ v8، بند ۱۹):
/// ۱ اطلاعات شخصی، ۲ ظاهر و تم (۳ پایه × ۸ رنگ + پس‌زمینه شخصی + اسپلش)،
/// ۳ امنیت و حریم خصوصی، ۴ یادآورها، ۵ دانشگاه، ۶ پشتیبان، ۷ راهنما، ۸ درباره.
/// هر بخش یک ردیف با چرخ‌دنده است که با لمس، پنلش همان‌جا باز می‌شود.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  String? open; // بخش باز (فقط یکی در هر لحظه، تا صفحه شلوغ نشود)

  void _toggle(String id) => setState(() => open = open == id ? null : id);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('تنظیمات')),
      body: ListenableBuilder(
        listenable: appSettings,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
          children: [
            _section('info', Icons.person_outline, const [
              Color(0xFF3B82F6),
              Color(0xFF22D3EE)
            ], 'اطلاعات شخصی من', 'نام، رشته، تماس‌ها', () => _infoPanel(context)),
            _section('theme', Icons.palette_outlined, const [
              Color(0xFF8B5CF6),
              Color(0xFFA855F7)
            ], 'ظاهر و تم', '۳ پایه × ۸ رنگ + پس‌زمینه شخصی',
                () => _themePanel(context)),
            _section('security', Icons.shield_outlined, const [
              Color(0xFFEF4444),
              Color(0xFFF87171)
            ], 'امنیت و حریم خصوصی', 'قفل برنامه، مجوزها، گزارش داده',
                () => _securityPanel(context)),
            _section('reminders', Icons.notifications_active_outlined, const [
              Color(0xFFEC4899),
              Color(0xFFF472B6)
            ], 'یادآورها', 'کلاس، تکلیف و امتحان', () => _remindersPanel(context)),
            _section('uni', Icons.school_outlined, const [
              Color(0xFF10B981),
              Color(0xFF34D399)
            ], 'دانشگاه', 'ترم‌ها و ترم جاری', null,
                onTap: () => Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const TermsScreen()))),
            _section('backup', Icons.cloud_upload_outlined, const [
              Color(0xFFF97316),
              Color(0xFFFB923C)
            ], 'پشتیبان', 'خروجی، بازگردانی، پشتیبان خودکار',
                () => _backupPanel(context)),
            _section('help', Icons.help_outline, const [
              Color(0xFF06B6D4),
              Color(0xFF67E8F9)
            ], 'راهنما', 'راهنمای سریع و پرسش و پاسخ', null,
                onTap: () => Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const HelpScreen()))),
            _section('about', Icons.info_outline, const [
              Color(0xFFF59E0B),
              Color(0xFFFBBF24)
            ], 'درباره NeoUniMate', 'نسخه ۰.۱۲.۰', () => _aboutPanel(context)),
          ],
        ),
      ),
    );
  }

  /// ردیف یک بخش + پنل بازشونده زیرش
  Widget _section(String id, IconData icon, List<Color> grad, String title,
      String sub, Widget Function()? panel,
      {VoidCallback? onTap}) {
    final n = NeoTheme.of(context);
    final isOpen = open == id && panel != null;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Glass(
        padding: EdgeInsets.zero,
        child: Column(children: [
          InkWell(
            onTap: onTap ?? () => _toggle(id),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              child: Row(children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(n.isPaper ? 8 : 13),
                    gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: n.isPaper ? [grad[0], grad[0]] : grad),
                  ),
                  child: Icon(icon, color: Colors.white, size: 21),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title,
                            style: const TextStyle(
                                fontSize: 15, fontWeight: FontWeight.w700)),
                        Text(sub,
                            style: TextStyle(fontSize: 12, color: n.tx3)),
                      ]),
                ),
                // چرخ‌دنده (نه خورشید) برای باز کردن تنظیمات همان بخش
                panel == null
                    ? Icon(Icons.chevron_left, color: n.tx3)
                    : AnimatedRotation(
                        turns: isOpen ? .25 : 0,
                        duration: const Duration(milliseconds: 300),
                        child: Icon(Icons.settings_outlined,
                            color: isOpen ? n.ac : n.tx3),
                      ),
              ]),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: isOpen
                ? Column(children: [
                    Divider(height: 1, color: n.brd),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                      child: panel(),
                    ),
                  ])
                : const SizedBox(width: double.infinity),
          ),
        ]),
      ),
    );
  }

  // ───────── ۱ اطلاعات شخصی ─────────
  Widget _infoPanel(BuildContext context) {
    final n = NeoTheme.of(context);
    final pr = appSettings.profile;
    final name = pr['name'] ?? '';
    final sub = [pr['major'], pr['uni']]
        .where((e) => e != null && e.isNotEmpty)
        .join(' · ');
    return Column(children: [
      Row(children: [
        Image.asset('assets/brand/logo_mark.png', width: 52),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name.isEmpty ? 'دانشجوی NeoUniMate' : name,
                style:
                    const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            Text(sub.isEmpty ? 'اطلاعاتت را کامل کن' : sub,
                style: TextStyle(fontSize: 12, color: n.tx3)),
          ]),
        ),
      ]),
      const SizedBox(height: 6),
      for (final e in AppSettings.profileFields.entries)
        _field(e.value, pr[e.key] ?? '', () => _editField(e.key, e.value),
            ltr: e.key == 'phone' || e.key == 'email'),
      const SizedBox(height: 6),
      Text('فقط روی همین گوشی ذخیره می‌شود.',
          style: TextStyle(fontSize: 11.5, color: n.tx3)),
    ]);
  }

  Widget _field(String label, String value, VoidCallback onTap,
      {bool ltr = false}) {
    final n = NeoTheme.of(context);
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 4),
        decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: n.brd))),
        child: Row(children: [
          Text(label, style: TextStyle(fontSize: 12.5, color: n.tx3)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value.isEmpty ? 'افزودن' : (ltr ? value : faNum(value)),
              textAlign: TextAlign.end,
              textDirection: ltr && value.isNotEmpty ? TextDirection.ltr : null,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: value.isEmpty ? n.ac : null),
            ),
          ),
          const SizedBox(width: 6),
          Icon(Icons.edit_outlined, size: 16, color: n.tx3),
        ]),
      ),
    );
  }

  Future<void> _editField(String key, String label) async {
    final c = TextEditingController(text: appSettings.profile[key] ?? '');
    final ltr = key == 'phone' || key == 'email';
    final v = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(label),
        content: TextField(
          controller: c,
          autofocus: true,
          textDirection: ltr ? TextDirection.ltr : null,
          keyboardType: switch (key) {
            'phone' => TextInputType.phone,
            'email' => TextInputType.emailAddress,
            'birth' => TextInputType.number,
            _ => TextInputType.text,
          },
          maxLines: key == 'address' ? 3 : 1,
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('انصراف')),
          FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(80, 44)),
              onPressed: () => Navigator.pop(ctx, c.text),
              child: const Text('ذخیره')),
        ],
      ),
    );
    c.dispose();
    if (v != null) appSettings.setProfile(key, v);
  }

  // ───────── ۲ ظاهر و تم ─────────
  Widget _themePanel(BuildContext context) {
    final n = NeoTheme.of(context);
    final s = appSettings;
    Widget label(String t) => Padding(
          padding: const EdgeInsets.fromLTRB(2, 14, 2, 8),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(t,
                style:
                    const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
          ),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      label('پایه تم'),
      Row(children: [
        for (final b in themeBases) ...[
          Expanded(child: _baseCard(b, s.themeBase == b)),
          if (b != themeBases.last) const SizedBox(width: 8),
        ]
      ]),
      const SizedBox(height: 6),
      Text(
          'کاغذی: سطح صلب، بدون شیشه و مات، حاشیه خطی و کنتراست بالا برای خواندن.',
          style: TextStyle(fontSize: 11.5, color: n.tx3)),
      label('رنگ تم'),
      Wrap(
        spacing: 10,
        runSpacing: 10,
        children: List.generate(8, (i) {
          final pair = s.isPaper ? paperAccentPairs[i] : accentPairs[i];
          final sel = s.accent == i;
          return Tooltip(
            message: accentNames[i],
            child: GestureDetector(
              onTap: () => s.setAccent(i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [pair.$2, pair.$1]),
                  border: Border.all(
                      color: sel ? Theme.of(context).colorScheme.onSurface : n.brd,
                      width: sel ? 2.5 : 1),
                  boxShadow: sel && !n.isPaper
                      ? [
                          BoxShadow(
                              color: pair.$1.withOpacity(.5), blurRadius: 10)
                        ]
                      : null,
                ),
                child: sel
                    ? const Icon(Icons.check, color: Colors.white, size: 18)
                    : null,
              ),
            ),
          );
        }),
      ),
      label('پس‌زمینه شخصی'),
      Text(
          'هر عکسی از گوشی، پس‌زمینه کل برنامه می‌شود و کارت‌ها رویش مات می‌مانند.',
          style: TextStyle(fontSize: 11.5, color: n.tx3)),
      const SizedBox(height: 10),
      Row(children: [
        Expanded(
          child: FilledButton.icon(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
            onPressed: _pickBg,
            icon: const Icon(Icons.image_outlined, size: 20),
            label: Text(s.bgImagePath == null ? 'انتخاب از گوشی' : 'عوض کردن'),
          ),
        ),
        if (s.bgImagePath != null) ...[
          const SizedBox(width: 8),
          Expanded(
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
              onPressed: _removeBg,
              icon: const Icon(Icons.hide_image_outlined, size: 20),
              label: const Text('حذف'),
            ),
          ),
        ],
      ]),
      if (s.bgImagePath != null) ...[
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(n.isPaper ? 8 : 15),
          child: SizedBox(
            height: 120,
            child: Stack(fit: StackFit.expand, children: [
              Image(
                image: ResizeImage(FileImage(File(s.bgImagePath!)), width: 720),
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const SizedBox(),
              ),
              ColoredBox(
                  color: (n.isDark ? const Color(0xFF060A18) : n.bg)
                      .withOpacity(s.bgDim)),
              Center(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                      color: n.card,
                      borderRadius: BorderRadius.circular(n.isPaper ? 6 : 12),
                      border: Border.all(color: n.brd)),
                  child: const Text('نمونه کارت',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                ),
              ),
            ]),
          ),
        ),
        const SizedBox(height: 6),
        Row(children: [
          Text('شدت پوشش', style: TextStyle(fontSize: 12.5, color: n.tx2)),
          Expanded(
            child: Slider(
              value: s.bgDim,
              max: .85,
              divisions: 17,
              // هنگام کشیدن فقط نمایش؛ ذخیره بعد از رها کردن
              onChanged: (v) => s.setBgDim(v, save: false),
              onChangeEnd: (v) => s.setBgDim(v),
            ),
          ),
          Text(faNum('${(s.bgDim * 100).round()}٪'),
              style: const TextStyle(fontSize: 12.5)),
        ]),
      ],
      label('انیمیشن ورود'),
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final st in splashStyles)
            ChoiceChip(
              label: Text(splashStyleNames[st]!),
              selected: s.splashStyle == st,
              selectedColor: n.acSoft,
              onSelected: (_) => s.setSplashStyle(st),
            ),
        ],
      ),
      const SizedBox(height: 8),
      OutlinedButton.icon(
        style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
        onPressed: () => replaySplash(context),
        icon: const Icon(Icons.replay),
        label: const Text('پخش دوباره'),
      ),
      label('صفحه خانه'),
      _row(Icons.dashboard_customize_outlined, 'شخصی‌سازی خانه',
          'ترتیب و نمایش بخش‌های داشبورد',
          () => Navigator.push(context,
              MaterialPageRoute(builder: (_) => const DashCustomizeScreen()))),
    ]);
  }

  /// کارت پیش‌نمایش هر پایه
  Widget _baseCard(String b, bool sel) {
    final n = NeoTheme.of(context);
    final (Color bg, Color card, Color line) = switch (b) {
      'light' => (
          const Color(0xFFE7ECF6),
          Colors.white.withOpacity(.85),
          const Color(0xFF60A5FA)
        ),
      'paper' => (AppColors.paperBg, Colors.white, const Color(0xFFC9C5B6)),
      _ => (
          const Color(0xFF0A0F1F),
          const Color(0xFF1E284A),
          const Color(0xFF3B82F6)
        ),
    };
    return GestureDetector(
      onTap: () => appSettings.setThemeBase(b),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(n.isPaper ? 8 : 16),
          color: sel ? n.acSoft : Colors.transparent,
          border: Border.all(color: sel ? n.ac : n.brd, width: sel ? 2 : 1),
        ),
        child: Column(children: [
          // مینیاتور: پس‌زمینه + دو کارت کوچک
          Container(
            height: 62,
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(b == 'paper' ? 4 : 11),
              border: Border.all(color: line.withOpacity(.4)),
            ),
            child: Column(children: [
              for (final w in [1.0, .7]) ...[
                FractionallySizedBox(
                  widthFactor: w,
                  child: Container(
                    height: 18,
                    decoration: BoxDecoration(
                      color: card,
                      borderRadius:
                          BorderRadius.circular(b == 'paper' ? 2 : 6),
                      border: b == 'paper'
                          ? Border.all(color: const Color(0xFFE3E0D6))
                          : null,
                    ),
                  ),
                ),
                if (w == 1.0) const SizedBox(height: 6),
              ],
            ]),
          ),
          const SizedBox(height: 6),
          Text(themeBaseNames[b]!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: sel ? FontWeight.w700 : FontWeight.w500,
                  color: sel ? n.ac : null)),
        ]),
      ),
    );
  }

  /// انتخاب عکس و کپی آن در پوشه داخلی برنامه (تا با پاک شدن گالری از دست نرود)
  Future<void> _pickBg() async {
    try {
      final r = await FilePicker.platform.pickFiles(type: FileType.image);
      final src = r?.files.single.path;
      if (src == null) return;
      final dir = Directory(
          p.join(p.dirname(await getDatabasesPath()), 'appearance'));
      await dir.create(recursive: true);
      final ext = p.extension(src).toLowerCase();
      final dest = p.join(dir.path,
          'bg_${DateTime.now().millisecondsSinceEpoch}${ext.isEmpty ? '.jpg' : ext}');
      await File(src).copy(dest);
      final old = appSettings.bgImagePath;
      appSettings.setBgImage(dest);
      if (old != null && old != dest) {
        try {
          await File(old).delete();
        } catch (_) {}
      }
    } catch (e) {
      if (mounted) _snack(context, 'عکس انتخاب نشد: $e');
    }
  }

  Future<void> _removeBg() async {
    final old = appSettings.bgImagePath;
    appSettings.setBgImage(null);
    if (old != null) {
      try {
        await File(old).delete();
      } catch (_) {}
    }
  }

  // ───────── ۳ امنیت و حریم خصوصی ─────────
  Widget _securityPanel(BuildContext context) {
    final n = NeoTheme.of(context);
    final s = appSettings;
    final lockOn = s.lockOn;
    final backupOn = s.autoBackup > 0;
    // امتیاز ساده و شفاف: پایه آفلاین ۶۰ + قفل ۲۵ + پشتیبان خودکار ۱۵
    final score = 60 + (lockOn ? 25 : 0) + (backupOn ? 15 : 0);
    const ok = Color(0xFF10B981);
    const warn = Color(0xFFF59E0B);
    // پنج ستون: (آیکون، عنوان، یک‌خط راهنما، وضعیت خوب؟)
    final pillars = [
      (Icons.phone_android, 'فقط روی گوشی', 'همه اطلاعات داخل خود گوشی است.', true),
      (Icons.block, 'بدون ردیاب و تبلیغ', 'هیچ آمار و تبلیغی جمع نمی‌شود.', true),
      (
        Icons.lock_outline,
        'قفل برنامه',
        lockOn ? 'روشن است؛ بعد از ۱ دقیقه بیرون بودن قفل می‌شود.' : 'خاموش؛ روشنش کن تا امتیاز بالا برود.',
        lockOn
      ),
      (
        Icons.backup_outlined,
        'پشتیبان',
        backupOn ? 'پشتیبان خودکار فعال است.' : 'پشتیبان خودکار خاموش است.',
        backupOn
      ),
      (Icons.verified_user_outlined, 'مجوزهای حداقلی', 'فقط وقتی لازم است اجازه می‌خواهد.', true),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      // قفل برنامه (از بخش قبلی به اینجا منتقل شد)
      SwitchListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 4),
        secondary: IconBadge(Icons.lock_outline, palette[0], size: 38),
        title: const Text('قفل برنامه'),
        subtitle: const Text(
            'رمز ۴ رقمی؛ اگر فراموش شود فقط با پاک کردن اطلاعات برنامه باز می‌شود'),
        value: lockOn,
        onChanged: (_) => setupLock(context),
      ),
      const SizedBox(height: 6),
      // پنل جمع‌وجور حریم خصوصی
      Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: n.inp,
          borderRadius: BorderRadius.circular(n.isPaper ? 8 : 16),
          border: Border.all(color: n.brd),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Ring(
              value: score / 100,
              color: score >= 85 ? ok : n.ac,
              size: 64,
              center: Text(faNum(score),
                  style: const TextStyle(
                      fontSize: 17, fontWeight: FontWeight.w800)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('امتیاز حریم خصوصی',
                        style: TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w700)),
                    Text(
                        score == 100
                            ? 'عالی؛ همه چیز امن است.'
                            : 'از ۱۰۰ — با قفل و پشتیبان خودکار کامل می‌شود.',
                        style: TextStyle(fontSize: 11.5, color: n.tx3)),
                  ]),
            ),
          ]),
          const SizedBox(height: 8),
          for (final pl in pillars)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(children: [
                Icon(pl.$1, size: 18, color: pl.$4 ? ok : warn),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(pl.$2,
                            style: const TextStyle(
                                fontSize: 13, fontWeight: FontWeight.w700)),
                        Text(pl.$3,
                            style: TextStyle(fontSize: 11.5, color: n.tx3)),
                      ]),
                ),
                Icon(pl.$4 ? Icons.check_circle : Icons.error_outline,
                    size: 18, color: pl.$4 ? ok : warn),
              ]),
            ),
          Divider(height: 18, color: n.brd),
          const Text('مجوزها',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          _perm(Icons.photo_camera_outlined, 'دوربین',
              'اسکن سند و QR؛ فقط وقتی اسکنر باز است', 'کم‌مصرف'),
          _perm(Icons.mic_none, 'میکروفن', 'ضبط صدا برای یادداشت؛ فقط هنگام ضبط',
              'اختیاری'),
          _perm(Icons.folder_open_outlined, 'حافظه',
              'انتخاب فایل و ذخیره پشتیبان؛ فقط با انتخاب تو', 'اختیاری'),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: ok.withOpacity(.12),
              borderRadius: BorderRadius.circular(n.isPaper ? 6 : 12),
            ),
            child: Row(children: [
              Icon(Icons.cloud_off_outlined, size: 18, color: ok),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                    'صفر خروج داده: هیچ اطلاعاتی از گوشی بیرون نمی‌رود؛ مگر فایلی که خودت بفرستی.',
                    style: TextStyle(fontSize: 12)),
              ),
            ]),
          ),
        ]),
      ),
    ]);
  }

  Widget _perm(IconData icon, String title, String help, String badge) {
    final n = NeoTheme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(children: [
        Icon(icon, size: 18, color: n.tx2),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title,
                style:
                    const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
            Text(help, style: TextStyle(fontSize: 11.5, color: n.tx3)),
          ]),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: n.acSoft,
            borderRadius: BorderRadius.circular(99),
          ),
          child: Text(badge,
              style: TextStyle(
                  fontSize: 11, fontWeight: FontWeight.w700, color: n.ac)),
        ),
      ]),
    );
  }

  // ───────── ۴ یادآورها ─────────
  Widget _remindersPanel(BuildContext context) => Column(children: [
        SwitchListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 4),
          secondary: IconBadge(Icons.notifications_active_outlined, palette[4],
              size: 38),
          title: const Text('یادآورها روشن باشند'),
          value: appSettings.remindersOn,
          onChanged: (v) async {
            if (v) await Reminders.instance.askPermission();
            appSettings.setReminders(on: v);
          },
        ),
        if (appSettings.remindersOn) ...[
          _choice(
              Icons.assignment_outlined,
              'تکلیف',
              appSettings.assignHours,
              const {
                3: '۳ ساعت قبل',
                12: '۱۲ ساعت قبل',
                24: '۱ روز قبل',
                48: '۲ روز قبل'
              },
              (v) => appSettings.setReminders(assign: v)),
          _choice(
              Icons.quiz_outlined,
              'امتحان',
              appSettings.examHours,
              const {24: '۱ روز قبل', 48: '۲ روز قبل', 72: '۳ روز قبل'},
              (v) => appSettings.setReminders(exam: v)),
          _choice(
              Icons.class_outlined,
              'کلاس',
              appSettings.classMinutes,
              const {
                0: 'خاموش',
                10: '۱۰ دقیقه قبل',
                15: '۱۵ دقیقه قبل',
                30: '۳۰ دقیقه قبل'
              },
              (v) => appSettings.setReminders(cls: v)),
          _row(Icons.send_outlined, 'ارسال اعلان آزمایشی', null,
              () => Reminders.instance.test()),
        ],
      ]);

  // ───────── ۶ پشتیبان (همان امکانات قبلی) ─────────
  Widget _backupPanel(BuildContext context) => Column(children: [
        _row(Icons.cloud_upload_outlined, 'پشتیبان اطلاعات (JSON)',
            'فایل را در تلگرام یا حافظه گوشی نگه دار', () async {
          try {
            await Backup.export();
          } catch (e) {
            if (context.mounted) _snack(context, 'خطا در پشتیبان‌گیری: $e');
          }
        }),
        _row(Icons.folder_zip_outlined, 'پشتیبان کامل (ZIP)',
            'اطلاعات + همه فایل‌ها و جزوه‌های درس‌ها', () async {
          _snack(context, 'در حال ساخت فایل...');
          try {
            await Backup.exportZip();
          } catch (e) {
            if (context.mounted) _snack(context, 'خطا در پشتیبان‌گیری: $e');
          }
        }),
        _row(Icons.settings_backup_restore, 'بازگردانی از فایل',
            'فایل JSON یا ZIP؛ اطلاعات فعلی جایگزین می‌شود', () async {
          final ok = await confirmDelete(context,
              'همه اطلاعات فعلی پاک و با فایل پشتیبان جایگزین می‌شود. ادامه می‌دهی؟');
          if (!ok) return;
          try {
            final n = await Backup.import();
            if (n == null) return;
            await appSettings.load();
            if (context.mounted) {
              _snack(context, 'بازگردانی شد: ${faNum(n)} مورد');
            }
          } on FormatException catch (e) {
            if (context.mounted) _snack(context, e.message);
          } catch (e) {
            if (context.mounted) _snack(context, 'خطا: $e');
          }
        }),
        _choice(Icons.autorenew, 'پشتیبان خودکار', appSettings.autoBackup,
            const {0: 'خاموش', 1: 'روزانه', 2: 'هفتگی'}, (v) {
          appSettings.setPref('auto_backup', v);
          Backup.autoBackupIfDue(v);
        }),
        _row(
            Icons.history,
            'پشتیبان‌های خودکار',
            '۳ نسخه آخر داخل برنامه. برای امنیت، گاهی یکی را بفرست به تلگرام یا Drive.',
            () => _autoBackups(context)),
      ]);

  // ───────── ۸ درباره ─────────
  Widget _aboutPanel(BuildContext context) {
    final n = NeoTheme.of(context);
    return Column(children: [
      const SizedBox(height: 6),
      Image.asset('assets/brand/logo_mark.png', width: 96),
      const SizedBox(height: 8),
      Directionality(
        textDirection: TextDirection.ltr,
        child: Text.rich(TextSpan(children: [
          const TextSpan(text: 'NEO'),
          TextSpan(text: 'UNIMATE', style: TextStyle(color: n.ac)),
        ]), style: const TextStyle(
            fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: 2)),
      ),
      Text('دنیای تو، یک‌پارچه — نسخه ۰.۱۲.۰',
          style: TextStyle(fontSize: 12, color: n.tx3)),
      const SizedBox(height: 10),
      const Text(
          'بدون ردیاب و تبلیغ؛ همه اطلاعات فقط روی همین گوشی است.\nYour World, Unified.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12.5)),
    ]);
  }

  // ───────── کمکی‌ها ─────────
  Widget _row(IconData icon, String title, String? sub, VoidCallback onTap) =>
      ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 4),
        leading:
            IconBadge(icon, palette[icon.codePoint % palette.length], size: 38),
        title: Text(title),
        subtitle: sub == null ? null : Text(sub),
        onTap: onTap,
      );

  Widget _choice(IconData icon, String label, int value,
          Map<int, String> options, ValueChanged<int> onChanged) =>
      ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 4),
        leading:
            IconBadge(icon, palette[icon.codePoint % palette.length], size: 38),
        title: Text(label),
        trailing: DropdownButton<int>(
          value: options.containsKey(value) ? value : options.keys.first,
          underline: const SizedBox(),
          borderRadius: BorderRadius.circular(16),
          items: options.entries
              .map((e) => DropdownMenuItem(value: e.key, child: Text(e.value)))
              .toList(),
          onChanged: (v) => onChanged(v!),
        ),
      );
}

/// فهرست پشتیبان‌های خودکار: اشتراک یا بازگردانی
Future<void> _autoBackups(BuildContext context) async {
  final list = await Backup.autoList();
  if (!context.mounted) return;
  await showModalBottomSheet(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: list.isEmpty
          ? const Padding(
              padding: EdgeInsets.all(24),
              child: Text('هنوز پشتیبان خودکاری ساخته نشده.'))
          : ListView(shrinkWrap: true, children: [
              for (final f in list)
                ListTile(
                  leading: const Icon(Icons.folder_zip_outlined),
                  title: Text(faNum(f.uri.pathSegments.last
                      .replaceAll('neounimate-backup-', '')
                      .replaceAll('.zip', ''))),
                  subtitle: Text(
                      '${faNum((f.lengthSync() / 1024).round())} کیلوبایت'),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    IconButton(
                      tooltip: 'ارسال',
                      icon: const Icon(Icons.share_outlined),
                      onPressed: () => Backup.shareAuto(f),
                    ),
                    IconButton(
                      tooltip: 'بازگردانی',
                      icon: const Icon(Icons.settings_backup_restore),
                      onPressed: () async {
                        final ok = await confirmDelete(ctx,
                            'اطلاعات فعلی با این پشتیبان جایگزین شود؟');
                        if (!ok) return;
                        try {
                          final n =
                              await Backup.importBytes(await f.readAsBytes());
                          await appSettings.load();
                          if (ctx.mounted) {
                            Navigator.pop(ctx);
                            _snack(context, 'بازگردانی شد: ${faNum(n)} مورد');
                          }
                        } catch (e) {
                          if (ctx.mounted) _snack(ctx, 'خطا: $e');
                        }
                      },
                    ),
                  ]),
                ),
            ]),
    ),
  );
}

void _snack(BuildContext context, String msg) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
