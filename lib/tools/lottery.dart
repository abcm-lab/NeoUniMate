import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../db/app_db.dart';
import '../utils/fa.dart';
import '../widgets/anim.dart';
import '../widgets/glass.dart';

/// تولید عدد تصادفی امن (غیرقابل پیش‌بینی)
final _rng = Random.secure();

/// درهم‌ریختن فهرست با Random.secure
List<T> _shuffled<T>(List<T> l) => [...l]..shuffle(_rng);

/// قرعه‌کشی و انتخاب تصادفی
class LotteryScreen extends StatefulWidget {
  const LotteryScreen({super.key});

  @override
  State<LotteryScreen> createState() => _LotteryScreenState();
}

class _LotteryScreenState extends State<LotteryScreen> {
  // فهرست اسامی بین تب «برنده» و «گروه‌بندی» مشترک است
  final names = TextEditingController();
  bool showInfo = true;

  @override
  void initState() {
    super.initState();
    AppDb.instance.getSetting('lottery_last').then((v) {
      if (v != null && mounted && names.text.isEmpty) {
        setState(() => names.text = v);
      }
    });
  }

  @override
  void dispose() {
    names.dispose();
    super.dispose();
  }

  List<String> get list => names.text
      .split('\n')
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toList();

  /// ذخیره آخرین فهرست
  Future<void> save() =>
      AppDb.instance.setSetting('lottery_last', names.text.trim());

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 4,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('قرعه‌کشی و انتخاب تصادفی'),
            actions: [
              IconButton(
                  tooltip: 'راهنما',
                  icon: Icon(showInfo ? Icons.info : Icons.info_outline),
                  onPressed: () => setState(() => showInfo = !showInfo)),
            ],
            bottom: const TabBar(isScrollable: true, tabs: [
              Tab(icon: Icon(Icons.emoji_events_outlined), text: 'برنده'),
              Tab(icon: Icon(Icons.groups_outlined), text: 'گروه‌بندی'),
              Tab(icon: Icon(Icons.pin_outlined), text: 'عدد تصادفی'),
              Tab(icon: Icon(Icons.casino_outlined), text: 'سکه و تاس'),
            ]),
          ),
          body: TabBarView(children: [
            _WinnersTab(parent: this),
            _GroupsTab(parent: this),
            _NumbersTab(showInfo: showInfo),
            _CoinDiceTab(showInfo: showInfo),
          ]),
        ),
      );
}

/// کارت توضیح کوتاه
class _Info extends StatelessWidget {
  final String text;
  const _Info(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Glass(
          tint: palette[6],
          padding: const EdgeInsets.all(14),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.info_outline, color: palette[6], size: 20),
            const SizedBox(width: 10),
            Expanded(child: Text(text, style: const TextStyle(height: 1.6))),
          ]),
        ),
      );
}

/// ورودی اسامی (هر خط یک نام)
class _NamesField extends StatelessWidget {
  final _LotteryScreenState parent;
  final VoidCallback onChanged;
  const _NamesField({required this.parent, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final n = parent.list.length;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      TextField(
        controller: parent.names,
        minLines: 4,
        maxLines: 8,
        onChanged: (_) => onChanged(),
        decoration: InputDecoration(
          labelText: 'اسامی (هر خط یک نام)',
          alignLabelWithHint: true,
          hintText: 'علی\nسارا\nمریم\nرضا',
          suffixIcon: IconButton(
            tooltip: 'پاک کردن',
            icon: const Icon(Icons.clear_all),
            onPressed: () {
              parent.names.clear();
              onChanged();
            },
          ),
        ),
      ),
      const SizedBox(height: 6),
      Text('${faNum(n)} نام',
          style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 12)),
    ]);
  }
}

/// انتخاب عدد با دکمه‌های + و −
class _Stepper extends StatelessWidget {
  final String label;
  final int value, min, max;
  final ValueChanged<int> onChanged;
  const _Stepper(
      {required this.label,
      required this.value,
      required this.min,
      required this.max,
      required this.onChanged});

  @override
  Widget build(BuildContext context) => Glass(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Row(children: [
          Expanded(
              child: Text(label,
                  style: const TextStyle(fontWeight: FontWeight.w600))),
          CircleBtn(Icons.remove,
              onTap: value > min ? () => onChanged(value - 1) : null),
          SizedBox(
            width: 44,
            child: Text(faNum(value),
                textAlign: TextAlign.center,
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          ),
          CircleBtn(Icons.add,
              onTap: value < max ? () => onChanged(value + 1) : null),
        ]),
      );
}

// ---------- برنده‌ها ----------

class _WinnersTab extends StatefulWidget {
  final _LotteryScreenState parent;
  const _WinnersTab({required this.parent});

  @override
  State<_WinnersTab> createState() => _WinnersTabState();
}

class _WinnersTabState extends State<_WinnersTab>
    with AutomaticKeepAliveClientMixin {
  int count = 1;
  List<String> winners = [];
  String? rolling; // نامی که هنگام چرخش نمایش داده می‌شود
  Timer? timer;
  int round = 0; // برای اجرای دوباره انیمیشن

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  void _draw() {
    final l = widget.parent.list;
    if (l.isEmpty) return;
    FocusScope.of(context).unfocus();
    widget.parent.save();
    final n = min(count, l.length);
    final result = _shuffled(l).take(n).toList(); // بدون تکرار
    timer?.cancel();
    var ticks = 0;
    setState(() => winners = []);
    // چرخش کوتاه نام‌ها، بعد نمایش برنده‌ها
    timer = Timer.periodic(const Duration(milliseconds: 80), (t) {
      ticks++;
      if (!mounted) return t.cancel();
      if (ticks > 14) {
        t.cancel();
        HapticFeedback.mediumImpact();
        setState(() {
          rolling = null;
          winners = result;
          round++;
        });
      } else {
        setState(() => rolling = l[_rng.nextInt(l.length)]);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final p = widget.parent;
    final total = p.list.length;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (p.showInfo)
          const _Info('اسامی را بنویس، تعداد برنده را انتخاب کن و «قرعه‌کشی» را بزن. '
              'هیچ نامی دو بار انتخاب نمی‌شود.'),
        _NamesField(parent: p, onChanged: () => setState(() {})),
        const SizedBox(height: 12),
        _Stepper(
            label: 'تعداد برنده',
            value: count,
            min: 1,
            max: max(1, total),
            onChanged: (v) => setState(() => count = v)),
        const SizedBox(height: 16),
        FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          onPressed: total == 0 || rolling != null ? null : _draw,
          icon: const Icon(Icons.emoji_events),
          label: const Text('قرعه‌کشی'),
        ),
        const SizedBox(height: 16),
        if (rolling != null)
          Glass(
            tint: palette[6],
            child: Center(
              child: Text(rolling!,
                  style: const TextStyle(
                      fontSize: 26, fontWeight: FontWeight.w800)),
            ),
          ),
        if (winners.isNotEmpty) ...[
          GlassHeader('برنده‌ها',
              action: 'کپی',
              onAction: () {
                Clipboard.setData(ClipboardData(
                    text: [
                  for (var i = 0; i < winners.length; i++)
                    '${faNum(i + 1)}. ${winners[i]}'
                ].join('\n')));
                ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('کپی شد')));
              }),
          ...List.generate(
            winners.length,
            (i) => FadeSlideIn(
              key: ValueKey('$round-$i'),
              index: i,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Glass(
                  tint: palette[i % palette.length],
                  child: Row(children: [
                    IconBadge(
                        i == 0 ? Icons.emoji_events : Icons.star_outline,
                        palette[i % palette.length]),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(winners[i],
                          style: const TextStyle(
                              fontSize: 18, fontWeight: FontWeight.w700)),
                    ),
                    Text('نفر ${faNum(i + 1)}'),
                  ]),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

// ---------- گروه‌بندی ----------

class _GroupsTab extends StatefulWidget {
  final _LotteryScreenState parent;
  const _GroupsTab({required this.parent});

  @override
  State<_GroupsTab> createState() => _GroupsTabState();
}

class _GroupsTabState extends State<_GroupsTab>
    with AutomaticKeepAliveClientMixin {
  int k = 2;
  List<List<String>> groups = [];
  int round = 0;

  @override
  bool get wantKeepAlive => true;

  void _split() {
    final l = widget.parent.list;
    if (l.isEmpty) return;
    FocusScope.of(context).unfocus();
    widget.parent.save();
    final n = min(k, l.length);
    final g = List.generate(n, (_) => <String>[]);
    final s = _shuffled(l);
    // پخش نوبتی تا اندازه گروه‌ها نزدیک هم باشد
    for (var i = 0; i < s.length; i++) {
      g[i % n].add(s[i]);
    }
    setState(() {
      groups = g;
      round++;
    });
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final p = widget.parent;
    final total = p.list.length;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (p.showInfo)
          const _Info('اسامی را بنویس و تعداد گروه را انتخاب کن؛ '
              'افراد به‌طور تصادفی و تقریباً مساوی پخش می‌شوند.'),
        _NamesField(parent: p, onChanged: () => setState(() {})),
        const SizedBox(height: 12),
        _Stepper(
            label: 'تعداد گروه',
            value: k,
            min: 2,
            max: max(2, total),
            onChanged: (v) => setState(() => k = v)),
        const SizedBox(height: 16),
        FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          onPressed: total < 2 ? null : _split,
          icon: const Icon(Icons.shuffle),
          label: const Text('گروه‌بندی'),
        ),
        if (groups.isNotEmpty) ...[
          GlassHeader('گروه‌ها',
              action: 'کپی',
              onAction: () {
                Clipboard.setData(ClipboardData(
                    text: [
                  for (var i = 0; i < groups.length; i++)
                    'گروه ${faNum(i + 1)}: ${groups[i].join('، ')}'
                ].join('\n')));
                ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('کپی شد')));
              }),
          ...List.generate(groups.length, (i) {
            final c = palette[i % palette.length];
            return FadeSlideIn(
              key: ValueKey('$round-$i'),
              index: i,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Glass(
                  tint: c,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        IconBadge(Icons.groups, c, size: 38),
                        const SizedBox(width: 10),
                        Text('گروه ${faNum(i + 1)}',
                            style: const TextStyle(
                                fontWeight: FontWeight.w700, fontSize: 16)),
                        const Spacer(),
                        Text('${faNum(groups[i].length)} نفر'),
                      ]),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: groups[i]
                            .map((n) => Chip(
                                label: Text(n),
                                backgroundColor: c.withOpacity(.12),
                                side: BorderSide.none))
                            .toList(),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ],
      ],
    );
  }
}

// ---------- عدد تصادفی ----------

class _NumbersTab extends StatefulWidget {
  final bool showInfo;
  const _NumbersTab({required this.showInfo});

  @override
  State<_NumbersTab> createState() => _NumbersTabState();
}

class _NumbersTabState extends State<_NumbersTab>
    with AutomaticKeepAliveClientMixin {
  final minC = TextEditingController(text: '1');
  final maxC = TextEditingController(text: '100');
  int count = 1;
  bool unique = true;
  List<int> result = [];
  String? error;
  int round = 0;

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    minC.dispose();
    maxC.dispose();
    super.dispose();
  }

  /// تبدیل ارقام فارسی به انگلیسی و خواندن عدد
  int? _parse(String s) {
    const fa = '۰۱۲۳۴۵۶۷۸۹', ar = '٠١٢٣٤٥٦٧٨٩';
    final b = StringBuffer();
    for (final ch in s.trim().split('')) {
      final i = fa.indexOf(ch), j = ar.indexOf(ch);
      b.write(i >= 0 ? '$i' : j >= 0 ? '$j' : ch);
    }
    return int.tryParse(b.toString());
  }

  void _generate() {
    FocusScope.of(context).unfocus();
    final a = _parse(minC.text), b = _parse(maxC.text);
    if (a == null || b == null) {
      return setState(() => error = 'کمینه و بیشینه را درست وارد کن');
    }
    final lo = min(a, b), hi = max(a, b);
    final range = hi - lo + 1;
    if (range > 1 << 31) {
      return setState(() => error = 'بازه خیلی بزرگ است');
    }
    if (unique && count > range) {
      return setState(() =>
          error = 'در این بازه فقط ${faNum(range)} عدد غیرتکراری هست');
    }
    final out = <int>[];
    if (unique) {
      final seen = <int>{};
      while (out.length < count) {
        final x = lo + _rng.nextInt(range);
        if (seen.add(x)) out.add(x);
      }
    } else {
      for (var i = 0; i < count; i++) {
        out.add(lo + _rng.nextInt(range));
      }
    }
    HapticFeedback.lightImpact();
    setState(() {
      error = null;
      result = out;
      round++;
    });
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (widget.showInfo)
          const _Info('بازه و تعداد را بده؛ با «غیرتکراری» هر عدد فقط یک بار می‌آید. '
              'مثلاً برای انتخاب شماره سؤال یا نوبت ارائه.'),
        Row(children: [
          Expanded(
            child: TextField(
              controller: minC,
              keyboardType: TextInputType.number,
              textAlign: TextAlign.center,
              decoration: const InputDecoration(labelText: 'از'),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: TextField(
              controller: maxC,
              keyboardType: TextInputType.number,
              textAlign: TextAlign.center,
              decoration: const InputDecoration(labelText: 'تا'),
            ),
          ),
        ]),
        const SizedBox(height: 12),
        _Stepper(
            label: 'تعداد',
            value: count,
            min: 1,
            max: 50,
            onChanged: (v) => setState(() => count = v)),
        const SizedBox(height: 12),
        Glass(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: SwitchListTile(
            title: const Text('غیرتکراری'),
            value: unique,
            onChanged: (v) => setState(() => unique = v),
          ),
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          onPressed: _generate,
          icon: const Icon(Icons.casino),
          label: const Text('بساز'),
        ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(error!,
                textAlign: TextAlign.center,
                style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ),
        if (result.isNotEmpty) ...[
          GlassHeader('نتیجه',
              action: 'کپی',
              onAction: () {
                Clipboard.setData(ClipboardData(text: result.join(', ')));
                ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('کپی شد')));
              }),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            alignment: WrapAlignment.center,
            children: List.generate(
              result.length,
              (i) => FadeSlideIn(
                key: ValueKey('$round-$i'),
                index: min(i, 10),
                child: Container(
                  constraints: const BoxConstraints(minWidth: 56),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: palette[i % palette.length].withOpacity(.15),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Text(faNum(result[i]),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontSize: result.length == 1 ? 40 : 20,
                          fontWeight: FontWeight.w800,
                          color: palette[i % palette.length])),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

// ---------- سکه و تاس ----------

class _CoinDiceTab extends StatefulWidget {
  final bool showInfo;
  const _CoinDiceTab({required this.showInfo});

  @override
  State<_CoinDiceTab> createState() => _CoinDiceTabState();
}

class _CoinDiceTabState extends State<_CoinDiceTab>
    with AutomaticKeepAliveClientMixin {
  bool? heads; // null = هنوز پرتاب نشده
  int flips = 0; // برای انیمیشن چرخش سکه
  int diceN = 1;
  List<int> dice = [];
  int rolls = 0;
  final history = <String>[];

  static const _faces = ['⚀', '⚁', '⚂', '⚃', '⚄', '⚅'];

  @override
  bool get wantKeepAlive => true;

  void _flip() {
    HapticFeedback.lightImpact();
    final h = _rng.nextBool();
    setState(() {
      heads = h;
      flips++;
      _log(h ? 'سکه: شیر' : 'سکه: خط');
    });
  }

  void _roll() {
    HapticFeedback.lightImpact();
    final d = List.generate(diceN, (_) => _rng.nextInt(6) + 1);
    setState(() {
      dice = d;
      rolls++;
      _log('تاس: ${d.map(faNum).join(' + ')}'
          '${d.length > 1 ? ' = ${faNum(d.reduce((a, b) => a + b))}' : ''}');
    });
  }

  void _log(String s) {
    history.insert(0, s);
    if (history.length > 8) history.removeLast();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final cs = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (widget.showInfo)
          const _Info('برای تصمیم‌های دوتایی سکه بینداز، یا با ۱ تا ۳ تاس بازی کن.'),
        // سکه
        Glass(
          child: Column(children: [
            const Text('سکه',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            const SizedBox(height: 12),
            GestureDetector(
              onTap: _flip,
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: flips * pi * 4),
                duration: const Duration(milliseconds: 700),
                curve: Curves.easeOutCubic,
                builder: (_, a, __) => Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.identity()
                    ..setEntry(3, 2, .002)
                    ..rotateX(a),
                  child: Container(
                    width: 120,
                    height: 120,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const LinearGradient(
                          colors: [Color(0xFFFCD34D), Color(0xFFF59E0B)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight),
                      boxShadow: [
                        BoxShadow(
                            color: palette[6].withOpacity(.35),
                            blurRadius: 18,
                            offset: const Offset(0, 6))
                      ],
                    ),
                    child: Text(
                        heads == null
                            ? '؟'
                            : heads!
                                ? 'شیر'
                                : 'خط',
                        style: const TextStyle(
                            fontSize: 30,
                            fontWeight: FontWeight.w900,
                            color: Color(0xFF78350F))),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.tonalIcon(
                onPressed: _flip,
                icon: const Icon(Icons.flip),
                label: const Text('پرتاب سکه')),
          ]),
        ),
        const SizedBox(height: 16),
        // تاس
        Glass(
          child: Column(children: [
            const Text('تاس',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            const SizedBox(height: 8),
            SegmentedButton<int>(
              segments: [
                for (var i = 1; i <= 3; i++)
                  ButtonSegment(value: i, label: Text('${faNum(i)} تاس')),
              ],
              selected: {diceN},
              onSelectionChanged: (s) => setState(() {
                diceN = s.first;
                dice = [];
              }),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 90,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: dice.isEmpty
                    ? [Icon(Icons.casino_outlined, size: 64, color: cs.outline)]
                    : List.generate(
                        dice.length,
                        (i) => TweenAnimationBuilder<double>(
                          key: ValueKey('$rolls-$i'),
                          tween: Tween(begin: -pi, end: 0),
                          duration: Duration(milliseconds: 450 + i * 120),
                          curve: Curves.easeOutBack,
                          builder: (_, a, child) =>
                              Transform.rotate(angle: a, child: child),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Text(_faces[dice[i] - 1],
                                style: TextStyle(
                                    fontSize: 72,
                                    height: 1.1,
                                    color: palette[i % palette.length])),
                          ),
                        ),
                      ),
              ),
            ),
            if (dice.length > 1)
              Text('جمع: ${faNum(dice.reduce((a, b) => a + b))}',
                  style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            FilledButton.tonalIcon(
                onPressed: _roll,
                icon: const Icon(Icons.casino),
                label: const Text('انداختن تاس')),
          ]),
        ),
        if (history.isNotEmpty) ...[
          GlassHeader('آخرین نتیجه‌ها',
              action: 'پاک کردن',
              onAction: () => setState(history.clear)),
          Glass(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: history
                  .map((h) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Text(h,
                            style: TextStyle(color: cs.onSurfaceVariant)),
                      ))
                  .toList(),
            ),
          ),
        ],
      ],
    );
  }
}
