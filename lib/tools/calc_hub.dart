import 'package:flutter/material.dart';

import 'calculator.dart';
import 'converter.dart';
import 'time_hub.dart' show HubTab;

/// ماشین‌حساب و تبدیل واحد در یک صفحه
class CalcHubScreen extends StatelessWidget {
  /// زبانه شروع: ۰ ماشین‌حساب، ۱ تبدیل واحد
  final int initialTab;
  const CalcHubScreen({super.key, this.initialTab = 0});

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 2,
        initialIndex: initialTab,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('ماشین‌حساب و تبدیل واحد'),
            bottom: const TabBar(tabs: [
              Tab(text: 'ماشین‌حساب'),
              Tab(text: 'تبدیل واحد'),
            ]),
          ),
          body: const TabBarView(children: [
            HubTab(
                info:
                    'با پرانتز و درصد حساب کن. نتیجه زنده زیر عبارت می‌آید؛ تاریخچه را با 🕘 ببین و با لمس دوباره استفاده کن.',
                child: CalculatorBody()),
            HubTab(
                info:
                    'دسته را انتخاب کن، عدد را بنویس و واحدها را برگزین. دکمه ⇄ جای دو واحد را عوض می‌کند.',
                child: ConverterBody()),
          ]),
        ),
      );
}
