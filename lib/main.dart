import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'db/app_db.dart';
import 'screens/home_shell.dart';
import 'screens/splash/splash_gate.dart';
import 'screens/welcome_screen.dart';
import 'services/backup.dart';
import 'services/reminders.dart';
import 'settings.dart';
import 'theme/app_theme.dart';
import 'widgets/lock_gate.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await appSettings.load(); // تم و رنگ ذخیره‌شده
  // یادآورها؛ اگر مشکلی پیش بیاید برنامه باز هم اجرا می‌شود
  try {
    await Reminders.instance.init();
    Reminders.instance.refreshSoon();
  } catch (_) {}
  final seen = await AppDb.instance.getSetting('welcome_seen') == '1';
  runApp(UniMateApp(showWelcome: !seen));
  // پشتیبان خودکار (روزانه/هفتگی) بعد از باز شدن، بدون معطل کردن کاربر
  Future.delayed(const Duration(seconds: 8),
      () => Backup.autoBackupIfDue(appSettings.autoBackup));
}

class UniMateApp extends StatelessWidget {
  final bool showWelcome;
  const UniMateApp({super.key, this.showWelcome = false});

  @override
  Widget build(BuildContext context) {
    // با هر تغییر تنظیمات، کل ظاهر به‌روز می‌شود
    return ListenableBuilder(
      listenable: appSettings,
      builder: (context, _) {
        // تم از «پایه» (تاریک/روشن/کاغذی) + رنگ تم + عکس شخصی ساخته می‌شود
        final s = appSettings;
        final theme = buildNeoTheme(s.themeBase, s.accent,
            customBg: s.bgImagePath != null);
        return MaterialApp(
          title: 'NeoUniMate',
          debugShowCheckedModeBanner: false,
          // فارسی و راست‌به‌چپ
          locale: const Locale('fa', 'IR'),
          supportedLocales: const [Locale('fa', 'IR'), Locale('en', 'US')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          themeMode: s.themeMode,
          theme: theme,
          darkTheme: theme,
          // ترتیب: اسپلش ← قفل ← برنامه
          builder: (context, child) =>
              SplashGate(child: LockGate(child: child ?? const SizedBox())),
          home: showWelcome ? const WelcomeScreen() : const HomeShell(),
        );
      },
    );
  }
}
