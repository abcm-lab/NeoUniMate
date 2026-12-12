import 'package:flutter/material.dart';

import 'clips.dart';
import 'text_tools.dart';
import 'time_hub.dart' show HubTab;

/// متن و کلیپ‌بورد: ابزار متن | جیب کلیپ‌بورد
class TextHubScreen extends StatelessWidget {
  /// زبانه شروع: ۰ ابزار متن، ۱ کلیپ‌بورد
  final int initialTab;
  const TextHubScreen({super.key, this.initialTab = 0});

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 2,
        initialIndex: initialTab,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('متن و کلیپ‌بورد'),
            bottom: const TabBar(tabs: [
              Tab(text: 'ابزار متن'),
              Tab(text: 'کلیپ‌بورد'),
            ]),
          ),
          body: const TabBarView(children: [
            HubTab(
                info:
                    'متن را جای‌گذاری کن: تعداد کلمه و زمان خواندن را می‌بینی، ی/ک عربی و اعداد را درست کن، خطوط را مرتب کن یا کلمه‌ای را جایگزین کن؛ بعد «کپی نتیجه».',
                child: TextToolsBody()),
            HubTab(
                info:
                    'متن‌های پرکاربرد (شماره دانشجویی، ایمیل، لینک) را نگه دار. با یک لمس دوباره کپی می‌شوند؛ مهم‌ها را سنجاق کن.',
                child: ClipsBody()),
          ]),
        ),
      );
}
