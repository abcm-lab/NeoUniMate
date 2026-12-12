import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/reminders.dart';
import '../utils/fa.dart';
import '../widgets/glass.dart';
import 'pomodoro.dart';
import 'stopwatch.dart';

/// زمان‌سنج: پومودورو | تایمر معکوس | کرنومتر در یک صفحه
class TimeHubScreen extends StatelessWidget {
  /// زبانه شروع: ۰ پومودورو، ۱ تایمر، ۲ کرنومتر
  final int initialTab;
  const TimeHubScreen({super.key, this.initialTab = 0});

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 3,
        initialIndex: initialTab,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('زمان‌سنج'),
            bottom: const TabBar(tabs: [
              Tab(text: 'پومودورو'),
              Tab(text: 'تایمر معکوس'),
              Tab(text: 'کرنومتر'),
            ]),
          ),
          body: const TabBarView(children: [
            HubTab(
                info:
                    'تمرکز ۲۵ دقیقه‌ای و استراحت کوتاه. درس را انتخاب کن تا زمان مطالعه‌ات در آمار ذخیره شود.',
                child: PomodoroBody()),
            HubTab(
                info:
                    'یک زمان آماده انتخاب کن یا ساعت/دقیقه/ثانیه دلخواه بگذار. آخر کار، حتی با برنامه بسته، اعلان می‌آید.',
                child: CountdownBody()),
            HubTab(
                info:
                    'شروع را بزن و هر دور را ثبت کن. اختلاف هر دور با دور قبل نمایش داده می‌شود و می‌توانی همه را کپی کنی.',
                child: StopwatchBody()),
          ]),
        ),
      );
}

/// زبانه با توضیح کوتاه بالای آن (قابل بستن)
class HubTab extends StatelessWidget {
  final String info;
  final Widget child;
  const HubTab({super.key, required this.info, required this.child});

  @override
  Widget build(BuildContext context) => Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: ToolInfo(info),
        ),
        Expanded(child: child),
      ]);
}

/// کادر توضیح ۱–۲ خطی؛ با لمس جمع یا باز می‌شود
class ToolInfo extends StatefulWidget {
  final String text;
  const ToolInfo(this.text, {super.key});

  @override
  State<ToolInfo> createState() => _ToolInfoState();
}

class _ToolInfoState extends State<ToolInfo> {
  bool open = true;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Glass(
      radius: 20,
      tint: cs.primary,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      onTap: () => setState(() => open = !open),
      child: AnimatedSize(
        duration: const Duration(milliseconds: 200),
        alignment: Alignment.topCenter,
        child: Row(children: [
          Icon(Icons.info_outline, size: 18, color: cs.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(open ? widget.text : 'راهنما',
                maxLines: open ? 3 : 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12.5, height: 1.5)),
          ),
          Icon(open ? Icons.expand_less : Icons.expand_more,
              size: 18, color: cs.onSurfaceVariant),
        ]),
      ),
    );
  }
}

/// تایمر معکوس با حلقه بزرگ و اعلان پایان
class CountdownBody extends StatefulWidget {
  const CountdownBody({super.key});

  @override
  State<CountdownBody> createState() => _CountdownBodyState();
}

class _CountdownBodyState extends State<CountdownBody>
    with AutomaticKeepAliveClientMixin {
  int total = 5 * 60; // ثانیه
  DateTime? endAt; // زمان پایان (اگر در حال اجرا)
  int? pausedLeft; // ثانیه‌های باقی‌مانده هنگام توقف
  Timer? _tick;
  final label = TextEditingController();

  @override
  bool get wantKeepAlive => true;

  int get left {
    if (endAt != null) {
      return max(
          0, endAt!.difference(DateTime.now()).inMilliseconds ~/ 1000 + 1);
    }
    return pausedLeft ?? total;
  }

  void _start() {
    endAt = DateTime.now().add(Duration(seconds: pausedLeft ?? total));
    pausedLeft = null;
    // اعلان پایان حتی اگر برنامه بسته شود
    Reminders.instance.scheduleTimer(endAt!, label.text.trim());
    _tick?.cancel();
    _tick = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (!mounted) return;
      if (endAt != null && DateTime.now().isAfter(endAt!)) {
        _tick?.cancel();
        endAt = null;
        pausedLeft = null;
        HapticFeedback.vibrate();
        SystemSound.play(SystemSoundType.alert);
        showDialog(
            context: context,
            builder: (_) => AlertDialog(
                  title: const Text('⏰ زمان تمام شد'),
                  content: Text(label.text.trim().isEmpty
                      ? 'تایمر به پایان رسید'
                      : label.text.trim()),
                ));
      }
      setState(() {});
    });
    setState(() {});
  }

  void _pause() {
    pausedLeft = left;
    endAt = null;
    _tick?.cancel();
    Reminders.instance.cancelTimer();
    setState(() {});
  }

  void _reset() {
    endAt = null;
    pausedLeft = null;
    _tick?.cancel();
    Reminders.instance.cancelTimer();
    setState(() {});
  }

  @override
  void dispose() {
    _tick?.cancel();
    label.dispose();
    super.dispose();
  }

  String _fmt(int s) {
    final h = s ~/ 3600, m = (s % 3600) ~/ 60, x = s % 60;
    String two(int v) => v.toString().padLeft(2, '0');
    return faNum(h > 0 ? '$h:${two(m)}:${two(x)}' : '${two(m)}:${two(x)}');
  }

  /// انتخاب‌گر ساعت/دقیقه/ثانیه
  Widget _picker(String title, int value, int maxV, void Function(int) set) {
    return Expanded(
      child: Column(children: [
        Text(title, style: const TextStyle(fontSize: 12)),
        const SizedBox(height: 4),
        DropdownButtonFormField<int>(
          value: value,
          isExpanded: true,
          menuMaxHeight: 300,
          decoration: const InputDecoration(
              isDense: true,
              contentPadding:
                  EdgeInsets.symmetric(horizontal: 10, vertical: 10)),
          items: List.generate(
              maxV + 1,
              (i) => DropdownMenuItem(
                  value: i,
                  child: Text(faNum(i.toString().padLeft(2, '0')),
                      textAlign: TextAlign.center))),
          onChanged: (v) => setState(() => set(v!)),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final running = endAt != null;
    final idle = !running && pausedLeft == null;
    final cs = Theme.of(context).colorScheme;
    final h = total ~/ 3600, m = (total % 3600) ~/ 60, s = total % 60;
    return ListView(padding: const EdgeInsets.all(16), children: [
      Center(
        child: Ring(
          value: total == 0 ? 0 : left / total,
          color: cs.primary,
          size: 220,
          center: Column(mainAxisSize: MainAxisSize.min, children: [
            Directionality(
              textDirection: TextDirection.ltr,
              child: Text(_fmt(left),
                  style: const TextStyle(
                      fontSize: 42,
                      fontWeight: FontWeight.w800,
                      fontFeatures: [FontFeature.tabularFigures()])),
            ),
            if (label.text.trim().isNotEmpty && !idle)
              Text(label.text.trim(),
                  style: TextStyle(color: cs.onSurfaceVariant)),
          ]),
        ),
      ),
      const SizedBox(height: 20),
      if (idle) ...[
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [1, 5, 10, 25, 45]
              .map((x) => ChoiceChip(
                    label: Text('${faNum(x)} دقیقه'),
                    selected: total == x * 60,
                    onSelected: (_) => setState(() => total = x * 60),
                  ))
              .toList(),
        ),
        const SizedBox(height: 16),
        Glass(
          child: Column(children: [
            const Text('زمان دلخواه',
                style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            // ترتیب ساعت:دقیقه:ثانیه از چپ به راست
            Directionality(
              textDirection: TextDirection.ltr,
              child: Row(children: [
                _picker('ساعت', h, 23, (v) => total = v * 3600 + m * 60 + s),
                const SizedBox(width: 8),
                _picker('دقیقه', m, 59, (v) => total = h * 3600 + v * 60 + s),
                const SizedBox(width: 8),
                _picker('ثانیه', s, 59, (v) => total = h * 3600 + m * 60 + v),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: 12),
        TextField(
            controller: label,
            decoration: const InputDecoration(
                labelText: 'برچسب (اختیاری)',
                hintText: 'مثلاً پایان آزمون تمرینی')),
      ],
      const SizedBox(height: 16),
      Row(children: [
        Expanded(
          flex: 2,
          child: FilledButton.icon(
            onPressed: total == 0 ? null : (running ? _pause : _start),
            icon: Icon(running ? Icons.pause : Icons.play_arrow),
            label: Text(running ? 'توقف' : (idle ? 'شروع' : 'ادامه')),
          ),
        ),
        if (!idle) ...[
          const SizedBox(width: 12),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: _reset,
              icon: const Icon(Icons.restart_alt),
              label: const Text('از نو'),
            ),
          ),
        ],
      ]),
    ]);
  }
}
