import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../utils/fa.dart';
import '../widgets/glass.dart';

/// کرنومتر با ثبت دور (صفحه مستقل)
class StopwatchScreen extends StatelessWidget {
  const StopwatchScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('کرنومتر')),
      body: const StopwatchBody());
}

/// بدنه کرنومتر بدون Scaffold: دورها + اختلاف با دور قبل + کپی
class StopwatchBody extends StatefulWidget {
  const StopwatchBody({super.key});

  @override
  State<StopwatchBody> createState() => _StopwatchBodyState();
}

class _StopwatchBodyState extends State<StopwatchBody>
    with AutomaticKeepAliveClientMixin {
  final sw = Stopwatch();
  final laps = <Duration>[]; // زمان کل در لحظه ثبت هر دور (جدیدترین اول)
  Timer? t;

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    t?.cancel();
    super.dispose();
  }

  void _toggle() {
    if (sw.isRunning) {
      sw.stop();
      t?.cancel();
    } else {
      sw.start();
      // هر ۱۰۰ میلی‌ثانیه کافی است (سبک برای گوشی)
      t = Timer.periodic(
          const Duration(milliseconds: 100), (_) => setState(() {}));
    }
    setState(() {});
  }

  void _reset() => setState(() {
        sw.reset();
        laps.clear();
      });

  /// زمان هر دور = زمان کل این دور − زمان کل دور قبل
  Duration _split(int i) =>
      laps[i] - (i + 1 < laps.length ? laps[i + 1] : Duration.zero);

  String _fmt(Duration d, {bool sign = false}) {
    final neg = d.isNegative;
    final a = d.abs();
    final h = a.inHours;
    final m = (a.inMinutes % 60).toString().padLeft(2, '0');
    final s = (a.inSeconds % 60).toString().padLeft(2, '0');
    final cs = ((a.inMilliseconds % 1000) ~/ 10).toString().padLeft(2, '0');
    final txt = h > 0 ? '$h:$m:$s.$cs' : '$m:$s.$cs';
    return sign ? '${neg ? '−' : '+'}$txt' : txt;
  }

  Future<void> _copy() async {
    final b = StringBuffer();
    for (var i = laps.length - 1; i >= 0; i--) {
      b.writeln(
          'دور ${laps.length - i}: ${_fmt(_split(i))}  (کل ${_fmt(laps[i])})');
    }
    b.write('مجموع: ${_fmt(sw.elapsed)}');
    await Clipboard.setData(ClipboardData(text: b.toString()));
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('دورها کپی شد')));
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final cs = Theme.of(context).colorScheme;
    // سریع‌ترین و کندترین دور
    int? fast, slow;
    if (laps.length > 1) {
      fast = 0;
      slow = 0;
      for (var i = 1; i < laps.length; i++) {
        if (_split(i) < _split(fast!)) fast = i;
        if (_split(i) > _split(slow!)) slow = i;
      }
    }
    return Column(children: [
      const SizedBox(height: 16),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Glass(
          padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 8),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Center(
              child: FittedBox(
                child: Text(faNum(_fmt(sw.elapsed)),
                    style: const TextStyle(
                        fontSize: 52,
                        fontWeight: FontWeight.w800,
                        fontFeatures: [FontFeature.tabularFigures()])),
              ),
            ),
          ),
        ),
      ),
      const SizedBox(height: 16),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: sw.isRunning
                  ? () => setState(() => laps.insert(0, sw.elapsed))
                  : (sw.elapsedMilliseconds == 0 ? null : _reset),
              icon: Icon(sw.isRunning ? Icons.flag_outlined : Icons.restart_alt),
              label: Text(sw.isRunning ? 'ثبت دور' : 'صفر کردن'),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: FilledButton.icon(
                onPressed: _toggle,
                icon: Icon(sw.isRunning ? Icons.pause : Icons.play_arrow),
                label: Text(sw.isRunning
                    ? 'توقف'
                    : (sw.elapsedMilliseconds == 0 ? 'شروع' : 'ادامه'))),
          ),
          if (laps.isNotEmpty) ...[
            const SizedBox(width: 8),
            CircleBtn(Icons.copy, tooltip: 'کپی دورها', onTap: _copy),
          ],
        ]),
      ),
      const SizedBox(height: 12),
      Expanded(
        child: laps.isEmpty
            ? Center(
                child: Text('در حال اجرا «ثبت دور» را بزن تا دورها اینجا بیایند',
                    style: TextStyle(color: cs.onSurfaceVariant)))
            : ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                itemCount: laps.length,
                itemBuilder: (_, i) {
                  final split = _split(i);
                  // اختلاف با دور قبلی (منفی = سریع‌تر)
                  final diff =
                      i + 1 < laps.length ? split - _split(i + 1) : null;
                  final color = i == fast
                      ? Colors.green
                      : i == slow
                          ? Colors.red
                          : null;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Glass(
                      radius: 18,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                      child: Row(children: [
                        SizedBox(
                          width: 64,
                          child: Text('دور ${faNum(laps.length - i)}',
                              style: TextStyle(
                                  fontWeight: FontWeight.w700, color: color)),
                        ),
                        Expanded(
                          child: Text(faNum(_fmt(split)),
                              textDirection: TextDirection.ltr,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  color: color)),
                        ),
                        Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(faNum(_fmt(laps[i])),
                                  textDirection: TextDirection.ltr,
                                  style: TextStyle(
                                      fontSize: 12,
                                      color: cs.onSurfaceVariant)),
                              if (diff != null)
                                Text(faNum(_fmt(diff, sign: true)),
                                    textDirection: TextDirection.ltr,
                                    style: TextStyle(
                                        fontSize: 12,
                                        color: diff.isNegative
                                            ? Colors.green
                                            : Colors.orange)),
                            ]),
                      ]),
                    ),
                  );
                },
              ),
      ),
    ]);
  }
}
