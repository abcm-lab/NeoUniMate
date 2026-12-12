import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';

import '../utils/fa.dart';
import '../widgets/glass.dart';
import 'dev_tools.dart' show copyText;

/// ابزار شبکه: اطلاعات و آزمایش اتصال، محاسبه‌گر زیرشبکه، آموزش کوتاه
class NetworkScreen extends StatelessWidget {
  const NetworkScreen({super.key});

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 3,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('ابزار شبکه'),
            bottom: const TabBar(isScrollable: true, tabs: [
              Tab(icon: Icon(Icons.wifi), text: 'اطلاعات'),
              Tab(icon: Icon(Icons.lan_outlined), text: 'Subnet / CIDR'),
              Tab(icon: Icon(Icons.school_outlined), text: 'آموزش و عیب‌یابی'),
            ]),
          ),
          body: const TabBarView(children: [
            _InfoTab(),
            _SubnetTab(),
            _LearnTab(),
          ]),
        ),
      );
}

Widget _info(String t, int color) => Glass(
      tint: palette[color],
      padding: const EdgeInsets.all(12),
      child: Text(t, style: const TextStyle(fontSize: 13)),
    );

/// متن چپ‌به‌راست با فونت ثابت (برای IP و اعداد)
Widget _ltr(String t, {double size = 14, FontWeight? w, Color? color}) =>
    Text(t,
        textDirection: TextDirection.ltr,
        style: TextStyle(
            fontFamily: 'monospace', fontSize: size, fontWeight: w, color: color));

// ======================= اطلاعات =======================
class _InfoTab extends StatefulWidget {
  const _InfoTab();

  @override
  State<_InfoTab> createState() => _InfoTabState();
}

class _InfoTabState extends State<_InfoTab> {
  List<NetworkInterface> ifaces = [];
  bool loopback = false, linkLocal = false;

  String? conn; // نتیجه آزمایش اتصال
  bool connBusy = false;
  String? publicIp;
  bool ipBusy = false;

  // تست سرعت: فقط با لمس دکمه، یک فایل کوچک دانلود و زمان‌گیری می‌شود
  String? speedOut;
  bool speedBusy = false;
  double? speedMbps;

  final dnsCtl = TextEditingController(text: 'google.com');
  String? dnsOut;
  bool dnsBusy = false;

  final hostCtl = TextEditingController(text: 'github.com');
  final portCtl = TextEditingController(text: '443');
  String? tcpOut;
  bool tcpBusy = false;

  @override
  void initState() {
    super.initState();
    _loadIfaces();
  }

  @override
  void dispose() {
    dnsCtl.dispose();
    hostCtl.dispose();
    portCtl.dispose();
    super.dispose();
  }

  Future<void> _loadIfaces() async {
    try {
      final l = await NetworkInterface.list(
          includeLoopback: loopback,
          includeLinkLocal: linkLocal,
          type: InternetAddressType.any);
      if (mounted) setState(() => ifaces = l);
    } catch (_) {
      if (mounted) setState(() => ifaces = []);
    }
  }

  /// حدس نوع شبکه از روی نام رابط
  String _kind(String name) {
    final n = name.toLowerCase();
    if (n.startsWith('wlan') || n.startsWith('wifi')) return 'وای‌فای';
    if (n.startsWith('rmnet') || n.startsWith('ccmni') || n.startsWith('pdp')) {
      return 'داده همراه';
    }
    if (n.startsWith('tun') || n.startsWith('ppp') || n.startsWith('wg')) {
      return 'VPN';
    }
    if (n.startsWith('swlan') || n.startsWith('ap')) return 'هات‌اسپات';
    if (n.startsWith('lo')) return 'Loopback (خود گوشی)';
    if (n.startsWith('eth')) return 'اترنت';
    return 'رابط دیگر';
  }

  /// زمان اتصال TCP به میلی‌ثانیه (یا null)
  Future<int?> _ping(String host, int port) async {
    final sw = Stopwatch()..start();
    try {
      final s =
          await Socket.connect(host, port, timeout: const Duration(seconds: 4));
      s.destroy();
      return sw.elapsedMilliseconds;
    } catch (_) {
      return null;
    }
  }

  Future<void> _checkConn() async {
    setState(() => connBusy = true);
    final ms = await _ping('1.1.1.1', 53);
    if (!mounted) return;
    setState(() {
      connBusy = false;
      conn = ms == null
          ? 'وصل نیست (به 1.1.1.1 نرسید)'
          : 'وصل است · تأخیر ${faNum(ms)} میلی‌ثانیه';
    });
  }

  Future<void> _getPublicIp() async {
    setState(() => ipBusy = true);
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 5);
    String out;
    try {
      final req = await client
          .getUrl(Uri.parse('https://api.ipify.org'))
          .timeout(const Duration(seconds: 5));
      final res = await req.close().timeout(const Duration(seconds: 5));
      final body = await res
          .transform(utf8.decoder)
          .join()
          .timeout(const Duration(seconds: 5));
      out = res.statusCode == 200 ? body.trim() : 'خطا (${res.statusCode})';
    } on TimeoutException {
      out = 'پاسخی نیامد (۵ ثانیه)';
    } catch (_) {
      out = 'دریافت نشد؛ اینترنت را بررسی کن';
    } finally {
      client.close(force: true);
    }
    if (mounted) {
      setState(() {
        ipBusy = false;
        publicIp = out;
      });
    }
  }

  /// دانلود حداکثر ۵ مگابایت از CDN کلودفلر (حداکثر ۱۵ ثانیه) و محاسبه سرعت
  Future<void> _speedTest() async {
    setState(() {
      speedBusy = true;
      speedOut = 'در حال دانلود…';
      speedMbps = null;
    });
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 6);
    var bytes = 0;
    int? firstByteMs;
    final sw = Stopwatch()..start();
    String out;
    try {
      final req = await client
          .getUrl(Uri.parse('https://speed.cloudflare.com/__down?bytes=5000000'));
      final res = await req.close().timeout(const Duration(seconds: 8));
      firstByteMs = sw.elapsedMilliseconds;
      if (res.statusCode != 200) throw HttpException('${res.statusCode}');
      final t0 = sw.elapsedMilliseconds;
      await for (final chunk in res.timeout(const Duration(seconds: 6))) {
        bytes += chunk.length;
        if (sw.elapsedMilliseconds - t0 > 15000) break; // سقف زمان
      }
      final secs = (sw.elapsedMilliseconds - t0) / 1000;
      final mbps = secs <= 0 ? 0.0 : bytes * 8 / secs / 1e6;
      speedMbps = mbps;
      out = '${faNum(mbps.toStringAsFixed(1))} مگابیت بر ثانیه · '
          '${faNum((bytes / 1e6).toStringAsFixed(1))} MB در ${faNum(secs.toStringAsFixed(1))} ثانیه · '
          'پاسخ اول ${faNum(firstByteMs)} ms';
    } on TimeoutException {
      out = bytes > 0 ? 'اتصال وسط کار قطع شد' : 'پاسخی نیامد؛ اینترنت را بررسی کن';
    } catch (_) {
      out = 'تست انجام نشد؛ اینترنت را بررسی کن';
    } finally {
      client.close(force: true);
    }
    if (mounted) {
      setState(() {
        speedBusy = false;
        speedOut = out;
      });
    }
  }

  Future<void> _dns() async {
    final h = dnsCtl.text.trim();
    if (h.isEmpty) return;
    setState(() => dnsBusy = true);
    String out;
    final sw = Stopwatch()..start();
    try {
      final l = await InternetAddress.lookup(h)
          .timeout(const Duration(seconds: 5));
      out = l.isEmpty
          ? 'آدرسی پیدا نشد'
          : '${l.map((a) => a.address).toSet().join('\n')}\n(${sw.elapsedMilliseconds} ms)';
    } on TimeoutException {
      out = 'پاسخی نیامد (۵ ثانیه)';
    } catch (_) {
      out = 'نام پیدا نشد یا اینترنت قطع است';
    }
    if (mounted) {
      setState(() {
        dnsBusy = false;
        dnsOut = out;
      });
    }
  }

  Future<void> _tcp() async {
    final h = hostCtl.text.trim();
    final p = int.tryParse(portCtl.text.trim());
    if (h.isEmpty || p == null || p < 1 || p > 65535) {
      setState(() => tcpOut = 'میزبان یا پورت نامعتبر است (پورت ۱ تا ۶۵۵۳۵)');
      return;
    }
    setState(() => tcpBusy = true);
    // سه بار آزمایش و گزارش کمینه/میانگین
    final times = <int>[];
    for (var k = 0; k < 3; k++) {
      final ms = await _ping(h, p);
      if (ms != null) times.add(ms);
    }
    if (!mounted) return;
    setState(() {
      tcpBusy = false;
      if (times.isEmpty) {
        tcpOut = 'وصل نشد (پورت بسته است یا میزبان در دسترس نیست)';
      } else {
        final avg = times.reduce((a, b) => a + b) ~/ times.length;
        final mn = times.reduce((a, b) => a < b ? a : b);
        tcpOut =
            'باز است · کمترین ${faNum(mn)} ms · میانگین ${faNum(avg)} ms (${faNum(times.length)} از ۳)';
      }
    });
  }

  Widget _busyBtn(String t, bool busy, VoidCallback f) => FilledButton(
        onPressed: busy ? null : f,
        child: busy
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2))
            : Text(t),
      );

  @override
  Widget build(BuildContext context) {
    final ok = conn != null && conn!.startsWith('وصل است');
    return RefreshIndicator(
      onRefresh: _loadIfaces,
      child: ListView(padding: const EdgeInsets.all(16), children: [
        _info(
            'وضعیت اینترنت، IP عمومی، تست سرعت، آدرس‌های IPv4/IPv6 گوشی، DNS و آزمایش پورت. لمس هر آدرس = کپی.',
            1),
        const SizedBox(height: 14),
        Glass(
          child: Row(children: [
            IconBadge(
                conn == null
                    ? Icons.wifi_find
                    : ok
                        ? Icons.wifi
                        : Icons.wifi_off,
                conn == null
                    ? palette[1]
                    : ok
                        ? palette[2]
                        : palette[8],
                size: 52),
            const SizedBox(width: 14),
            Expanded(
                child: Text(conn ?? 'اتصال اینترنت را آزمایش کن',
                    style: const TextStyle(fontWeight: FontWeight.w700))),
            _busyBtn('آزمایش', connBusy, _checkConn),
          ]),
        ),
        const SizedBox(height: 12),
        Glass(
          child: Row(children: [
            IconBadge(Icons.public, palette[5], size: 52),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('IP عمومی',
                        style: TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    if (publicIp != null)
                      InkWell(
                          onTap: () => copyText(context, publicIp!),
                          child: _ltr(publicIp!)),
                  ]),
            ),
            _busyBtn('دریافت', ipBusy, _getPublicIp),
          ]),
        ),
        const SizedBox(height: 12),
        Glass(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              IconBadge(Icons.speed, palette[3], size: 52),
              const SizedBox(width: 14),
              const Expanded(
                child: Text('تست سرعت دانلود',
                    style: TextStyle(fontWeight: FontWeight.w700)),
              ),
              _busyBtn('شروع', speedBusy, _speedTest),
            ]),
            if (speedBusy) ...[
              const SizedBox(height: 10),
              const LinearProgressIndicator(),
            ],
            if (speedOut != null) ...[
              const SizedBox(height: 10),
              Text(speedOut!, style: const TextStyle(fontSize: 13)),
            ],
            if (speedMbps != null) ...[
              const SizedBox(height: 8),
              // نوار نسبی تا ۵۰ مگابیت
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                    minHeight: 8,
                    value: (speedMbps! / 50).clamp(0.02, 1.0),
                    color: palette[3]),
              ),
            ],
            const SizedBox(height: 6),
            Text('حداکثر ۵ مگابایت از CDN کلودفلر؛ فقط با لمس «شروع».',
                style: Theme.of(context).textTheme.bodySmall),
          ]),
        ),
        GlassHeader('آدرس‌های گوشی',
            action: 'تازه‌سازی', onAction: _loadIfaces),
        Wrap(spacing: 8, children: [
          FilterChip(
            label: const Text('Loopback'),
            selected: loopback,
            onSelected: (v) {
              loopback = v;
              _loadIfaces();
            },
          ),
          FilterChip(
            label: const Text('Link-local'),
            selected: linkLocal,
            onSelected: (v) {
              linkLocal = v;
              _loadIfaces();
            },
          ),
        ]),
        const SizedBox(height: 10),
        if (ifaces.isEmpty)
          const Padding(
              padding: EdgeInsets.all(12),
              child: Text('شبکه‌ای پیدا نشد (وای‌فای یا داده خاموش است؟)')),
        for (final i in ifaces)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Glass(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Expanded(
                        child: Text(_kind(i.name),
                            style:
                                const TextStyle(fontWeight: FontWeight.w700)),
                      ),
                      _ltr(i.name, size: 12),
                    ]),
                    const SizedBox(height: 6),
                    for (final a in i.addresses)
                      InkWell(
                        onTap: () => copyText(context, a.address),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(children: [
                            Text(
                                a.type == InternetAddressType.IPv4
                                    ? 'IPv4'
                                    : 'IPv6',
                                style: Theme.of(context).textTheme.bodySmall),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(a.address,
                                  textDirection: TextDirection.ltr,
                                  textAlign: TextAlign.end,
                                  style:
                                      const TextStyle(fontFamily: 'monospace')),
                            ),
                            const SizedBox(width: 6),
                            const Icon(Icons.copy, size: 14),
                          ]),
                        ),
                      ),
                  ]),
            ),
          ),
        const GlassHeader('جست‌وجوی DNS'),
        Glass(
          child: Column(children: [
            Row(children: [
              Expanded(
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: TextField(
                    controller: dnsCtl,
                    keyboardType: TextInputType.url,
                    decoration: const InputDecoration(labelText: 'نام دامنه'),
                    onSubmitted: (_) => _dns(),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              _busyBtn('جست‌وجو', dnsBusy, _dns),
            ]),
            if (dnsOut != null) ...[
              const SizedBox(height: 10),
              SizedBox(
                  width: double.infinity,
                  child: Directionality(
                      textDirection: TextDirection.ltr,
                      child: SelectableText(dnsOut!,
                          style: const TextStyle(fontFamily: 'monospace')))),
            ],
          ]),
        ),
        const GlassHeader('آزمایش پورت (TCP)'),
        Glass(
          child: Column(children: [
            Directionality(
              textDirection: TextDirection.ltr,
              child: Row(children: [
                Expanded(
                  flex: 3,
                  child: TextField(
                    controller: hostCtl,
                    keyboardType: TextInputType.url,
                    decoration: const InputDecoration(labelText: 'میزبان'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: portCtl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'پورت'),
                  ),
                ),
              ]),
            ),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: Text(tcpOut ?? 'مثلاً github.com و 443')),
              const SizedBox(width: 10),
              _busyBtn('آزمایش', tcpBusy, _tcp),
            ]),
          ]),
        ),
        const SizedBox(height: 16),
      ]),
    );
  }
}

// ======================= محاسبات زیرشبکه =======================
// SUBNET-BEGIN
/// خواندن IPv4 به عدد ۳۲ بیتی (یا null)
int? _parseIp(String s) {
  final p = s.trim().split('.');
  if (p.length != 4) return null;
  var v = 0;
  for (final x in p) {
    if (x.isEmpty || x.length > 3) return null;
    final n = int.tryParse(x);
    if (n == null || n < 0 || n > 255) return null;
    v = (v << 8) | n;
  }
  return v;
}

String _ipStr(int v) =>
    [24, 16, 8, 0].map((s) => (v >> s) & 255).join('.');

/// ماسک از روی طول پیشوند
int _maskOf(int p) => p == 0 ? 0 : (0xFFFFFFFF << (32 - p)) & 0xFFFFFFFF;

/// طول پیشوند از روی ماسک (اگر ماسک پیوسته نباشد null)
int? _prefixOfMask(int m) {
  for (var p = 0; p <= 32; p++) {
    if (_maskOf(p) == m) return p;
  }
  return null;
}

class _Subnet {
  final int ip, prefix;
  const _Subnet(this.ip, this.prefix);

  int get mask => _maskOf(prefix);
  int get wildcard => ~mask & 0xFFFFFFFF;
  int get network => ip & mask;
  int get broadcast => network | wildcard;
  int get total => 1 << (32 - prefix);

  /// تعداد میزبان قابل استفاده (/۳۱ = ۲ طبق RFC 3021، /۳۲ = ۱)
  int get hosts => prefix >= 31 ? total : total - 2;
  int get first => prefix >= 31 ? network : network + 1;
  int get last => prefix >= 31 ? broadcast : broadcast - 1;

  String get ipClass {
    final a = ip >> 24;
    if (a < 128) return 'A';
    if (a < 192) return 'B';
    if (a < 224) return 'C';
    if (a < 240) return 'D (چندپخشی)';
    return 'E (رزرو)';
  }

  /// نوع آدرس: خصوصی/عمومی/...
  String get scope {
    final a = ip >> 24, b = (ip >> 16) & 255;
    if (a == 10) return 'خصوصی (10.0.0.0/8)';
    if (a == 172 && b >= 16 && b <= 31) return 'خصوصی (172.16.0.0/12)';
    if (a == 192 && b == 168) return 'خصوصی (192.168.0.0/16)';
    if (a == 127) return 'Loopback (خود دستگاه)';
    if (a == 169 && b == 254) return 'Link-local (بدون DHCP)';
    if (a == 100 && b >= 64 && b <= 127) return 'CGNAT اپراتور (100.64.0.0/10)';
    if (a == 0) return 'ویژه («این شبکه»)';
    if (a >= 224 && a < 240) return 'چندپخشی (Multicast)';
    if (a >= 240) return 'رزرو شده';
    return 'عمومی (اینترنت)';
  }

  /// تقسیم به n زیرشبکه مساوی (n گرد به بالا تا توان ۲)
  List<_Subnet>? split(int n) {
    var bits = 0;
    while ((1 << bits) < n) {
      bits++;
    }
    final np = prefix + bits;
    if (np > 32) return null;
    final size = 1 << (32 - np);
    return [
      for (var k = 0; k < (1 << bits); k++) _Subnet(network + k * size, np)
    ];
  }
}

/// خواندن «IP/n» یا «IP/ماسک» یا «IP ماسک»؛ خروجی: (زیرشبکه، خطا)
(_Subnet?, String?) _parseCidr(String input) {
  final t = input.trim();
  if (t.isEmpty) return (null, null);
  final parts = t.split(RegExp(r'\s*/\s*|\s+'));
  final ip = _parseIp(parts[0]);
  if (ip == null) return (null, 'آدرس IP نامعتبر است (مثل 192.168.1.10)');
  if (parts.length == 1) return (null, 'پیشوند را هم بنویس (مثل /24)');
  if (parts.length > 2) return (null, 'قالب: IP/n یا IP ماسک');
  final m = parts[1];
  int? p;
  if (m.contains('.')) {
    final mv = _parseIp(m);
    if (mv == null) return (null, 'ماسک نامعتبر است');
    p = _prefixOfMask(mv);
    if (p == null) return (null, 'ماسک پیوسته نیست (یک‌ها باید پشت هم باشند)');
  } else {
    p = int.tryParse(m);
    if (p == null || p < 0 || p > 32) {
      return (null, 'طول پیشوند باید بین ۰ تا ۳۲ باشد');
    }
  }
  return (_Subnet(ip, p), null);
}
// SUBNET-END

class _SubnetTab extends StatefulWidget {
  const _SubnetTab();

  @override
  State<_SubnetTab> createState() => _SubnetTabState();
}

class _SubnetTabState extends State<_SubnetTab> {
  final ctl = TextEditingController(text: '192.168.1.10/26');
  final nCtl = TextEditingController(text: '4');

  @override
  void dispose() {
    ctl.dispose();
    nCtl.dispose();
    super.dispose();
  }

  /// نمایش دودویی؛ بیت‌های شبکه رنگی و بیت‌های میزبان کم‌رنگ
  Widget _binary(int v, int prefix, Color net, Color host) {
    final bits = v.toRadixString(2).padLeft(32, '0');
    final spans = <TextSpan>[];
    for (var k = 0; k < 32; k++) {
      if (k > 0 && k % 8 == 0) spans.add(const TextSpan(text: '.'));
      spans.add(TextSpan(
          text: bits[k],
          style: TextStyle(
              color: k < prefix ? net : host,
              fontWeight: k < prefix ? FontWeight.w800 : FontWeight.w400)));
    }
    return Directionality(
      textDirection: TextDirection.ltr,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text.rich(TextSpan(
            style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
            children: spans)),
      ),
    );
  }

  Widget _row(String k, String v) => InkWell(
        onTap: () => copyText(context, v),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(children: [
            Expanded(child: Text(k)),
            _ltr(v, w: FontWeight.w600),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final (sn, err) = _parseCidr(ctl.text);
    final cs = Theme.of(context).colorScheme;
    final n = int.tryParse(nCtl.text.trim());
    String? splitErr;
    List<_Subnet>? subs;
    if (sn != null && nCtl.text.trim().isNotEmpty) {
      if (n == null || n < 2 || n > 64) {
        splitErr = 'تعداد باید بین ۲ تا ۶۴ باشد';
      } else {
        subs = sn.split(n);
        if (subs == null) splitErr = 'این شبکه به این تعداد تقسیم نمی‌شود';
      }
    }
    return ListView(padding: const EdgeInsets.all(16), children: [
      _info(
          'آدرس را به شکل IP/n یا IP ماسک بنویس (مثل 192.168.1.10/26 یا 10.0.0.5 255.255.255.0). لمس هر سطر = کپی.',
          3),
      const SizedBox(height: 14),
      Directionality(
        textDirection: TextDirection.ltr,
        child: TextField(
          controller: ctl,
          style: const TextStyle(fontFamily: 'monospace', fontSize: 17),
          decoration: InputDecoration(
              labelText: 'IP / CIDR', errorText: err, errorMaxLines: 2),
          onChanged: (_) => setState(() {}),
        ),
      ),
      if (sn != null) ...[
        const SizedBox(height: 14),
        Glass(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Column(children: [
            _row('آدرس شبکه', '${_ipStr(sn.network)}/${sn.prefix}'),
            _row('آدرس پخش (Broadcast)', _ipStr(sn.broadcast)),
            _row('اولین میزبان', _ipStr(sn.first)),
            _row('آخرین میزبان', _ipStr(sn.last)),
            _row('تعداد میزبان قابل استفاده', '${sn.hosts}'),
            _row('کل آدرس‌ها', '${sn.total}'),
            _row('ماسک زیرشبکه', _ipStr(sn.mask)),
            _row('Wildcard', _ipStr(sn.wildcard)),
            _row('کلاس', sn.ipClass),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(children: [
                const Expanded(child: Text('نوع آدرس')),
                Text(sn.scope,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
              ]),
            ),
          ]),
        ),
        const GlassHeader('نمای دودویی'),
        Glass(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final e in [
              ('IP', sn.ip),
              ('ماسک', sn.mask),
              ('شبکه', sn.network),
              ('پخش', sn.broadcast),
            ]) ...[
              Text(e.$1, style: Theme.of(context).textTheme.bodySmall),
              _binary(e.$2, sn.prefix, palette[0], cs.onSurfaceVariant),
              const SizedBox(height: 6),
            ],
            Text(
                'پررنگ = ${faNum(sn.prefix)} بیت شبکه · کم‌رنگ = ${faNum(32 - sn.prefix)} بیت میزبان',
                style: const TextStyle(fontSize: 12)),
          ]),
        ),
        const GlassHeader('تقسیم به زیرشبکه‌های کوچک‌تر'),
        Directionality(
          textDirection: TextDirection.ltr,
          child: TextField(
            controller: nCtl,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
                labelText: 'تعداد زیرشبکه (۲ تا ۶۴)', errorText: splitErr),
            onChanged: (_) => setState(() {}),
          ),
        ),
        if (subs != null) ...[
          const SizedBox(height: 10),
          Text(
              '${faNum(subs.length)} زیرشبکه /${faNum(subs.first.prefix)} · هرکدام ${faNum(subs.first.hosts)} میزبان',
              style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Glass(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Column(children: [
                for (final (k, s) in subs.indexed)
                  InkWell(
                    onTap: () => copyText(
                        context, '${_ipStr(s.network)}/${s.prefix}'),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(children: [
                        SizedBox(
                            width: 28,
                            child: Text('${k + 1}',
                                style: TextStyle(color: palette[k % 10]))),
                        Expanded(
                          child: Text('${_ipStr(s.network)}/${s.prefix}',
                              style: const TextStyle(
                                  fontFamily: 'monospace',
                                  fontWeight: FontWeight.w600)),
                        ),
                        Text('${_ipStr(s.first)} – ${_ipStr(s.last)}',
                            style: const TextStyle(
                                fontFamily: 'monospace', fontSize: 11)),
                      ]),
                    ),
                  ),
              ]),
            ),
          ),
        ],
      ],
      const SizedBox(height: 12),
      Glass(
        padding: EdgeInsets.zero,
        child: ExpansionTile(
          shape: const Border(),
          title: const Text('جدول CIDR ⇄ ماسک'),
          children: [
            Directionality(
              textDirection: TextDirection.ltr,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                child: Column(children: [
                  for (var p = 8; p <= 32; p++)
                    InkWell(
                      onTap: () {
                        final ip = sn?.ip ?? _parseIp('192.168.1.0')!;
                        ctl.text = '${_ipStr(ip)}/$p';
                        setState(() {});
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(children: [
                          SizedBox(
                              width: 44,
                              child: Text('/$p',
                                  style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: sn?.prefix == p
                                          ? palette[0]
                                          : null))),
                          Expanded(
                              child: Text(_ipStr(_maskOf(p)),
                                  style: const TextStyle(
                                      fontFamily: 'monospace'))),
                          Text('${_Subnet(0, p).hosts} hosts',
                              style: const TextStyle(fontSize: 12)),
                        ]),
                      ),
                    ),
                ]),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
    ]);
  }
}

// ======================= آموزش کوتاه =======================
class _LearnTab extends StatelessWidget {
  const _LearnTab();

  static const _osi = [
    ('۷', 'کاربرد (Application)', 'HTTP، DNS، SMTP'),
    ('۶', 'نمایش (Presentation)', 'رمزگذاری، فشرده‌سازی، TLS'),
    ('۵', 'نشست (Session)', 'برقراری و نگه‌داری نشست'),
    ('۴', 'انتقال (Transport)', 'TCP، UDP · پورت‌ها'),
    ('۳', 'شبکه (Network)', 'IP، ICMP · مسیریاب'),
    ('۲', 'پیوند داده (Data Link)', 'Ethernet، Wi‑Fi · MAC · سوئیچ'),
    ('۱', 'فیزیکی (Physical)', 'کابل، فیبر، امواج رادیویی'),
  ];

  static const _tcpip = [
    ('کاربرد', 'لایه‌های ۵ تا ۷ مدل OSI'),
    ('انتقال', 'لایه ۴ (TCP / UDP)'),
    ('اینترنت', 'لایه ۳ (IP)'),
    ('دسترسی به شبکه', 'لایه‌های ۱ و ۲'),
  ];

  static const _ports = [
    ('20/21', 'FTP', 'انتقال فایل'),
    ('22', 'SSH', 'ورود امن از راه دور'),
    ('23', 'Telnet', 'ورود ناامن (قدیمی)'),
    ('25', 'SMTP', 'ارسال ایمیل'),
    ('53', 'DNS', 'تبدیل نام به IP'),
    ('67/68', 'DHCP', 'گرفتن IP خودکار'),
    ('80', 'HTTP', 'وب'),
    ('110', 'POP3', 'دریافت ایمیل'),
    ('143', 'IMAP', 'دریافت ایمیل'),
    ('443', 'HTTPS', 'وب امن'),
    ('3306', 'MySQL', 'پایگاه داده'),
    ('123', 'NTP', 'همگام‌سازی ساعت (UDP)'),
    ('5432', 'PostgreSQL', 'پایگاه داده'),
    ('3389', 'RDP', 'دسکتاپ از راه دور'),
    ('8080', 'HTTP-alt', 'وب آزمایشی / پراکسی'),
  ];

  // عیب‌یابی گام‌به‌گام؛ ابزار هر گام در تب «اطلاعات» همین صفحه است
  static const _tips = [
    ('اول اتصال پایه', 'دکمه «آزمایش» اتصال را بزن. اگر وصل نبود، وای‌فای/داده و حالت هواپیما را بررسی کن.'),
    ('IP شروع‌شده با 169.254', 'یعنی از مودم IP نگرفته‌ای (DHCP). وای‌فای را قطع و وصل کن یا مودم را ری‌استارت کن.'),
    ('وصل است ولی سایت باز نمی‌شود', 'جست‌وجوی DNS را امتحان کن؛ اگر نام پیدا نشد مشکل از DNS است.'),
    ('یک سرویس خاص کار نمی‌کند', 'با «آزمایش پورت» ببین پورت آن (مثلاً 443) باز است یا نه.'),
    ('سرعت کم', 'تست سرعت را در دو مکان یا دو زمان بگیر؛ VPN و برنامه‌های در حال دانلود را ببند.'),
    ('بعد از روشن کردن VPN', 'رابط tun در فهرست آدرس‌ها ظاهر می‌شود و IP عمومی عوض می‌شود.'),
  ];

  Widget _card(String title, Widget child) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Glass(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title,
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            child,
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final small = Theme.of(context).textTheme.bodySmall;
    return ListView(padding: const EdgeInsets.all(16), children: [
      _info('مفاهیم پایه شبکه، پورت‌های رایج و گام‌های عیب‌یابی.', 7),
      const SizedBox(height: 14),
      _card(
          'مدل OSI (هفت لایه)',
          Column(children: [
            for (final l in _osi)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(children: [
                  CircleAvatar(
                      radius: 13,
                      backgroundColor: palette[_osi.indexOf(l) % 10]
                          .withOpacity(.18),
                      child: Text(l.$1, style: const TextStyle(fontSize: 12))),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(l.$2,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700)),
                          Text(l.$3, style: small),
                        ]),
                  ),
                ]),
              ),
            const SizedBox(height: 4),
            const Text('رمز حفظ (از پایین): Please Do Not Throw Sausage Pizza Away',
                style: TextStyle(fontSize: 12)),
          ])),
      _card(
          'مدل TCP/IP (چهار لایه)',
          Column(children: [
            for (final l in _tcpip)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(children: [
                  Expanded(
                      child: Text(l.$1,
                          style: const TextStyle(fontWeight: FontWeight.w700))),
                  Text(l.$2, style: small),
                ]),
              ),
          ])),
      _card(
          'پورت‌های رایج',
          Column(children: [
            for (final p in _ports)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(children: [
                  SizedBox(width: 64, child: _ltr(p.$1, w: FontWeight.w700)),
                  SizedBox(width: 64, child: _ltr(p.$2, size: 13)),
                  Expanded(child: Text(p.$3, style: small)),
                ]),
              ),
          ])),
      _card(
          'عیب‌یابی سریع',
          Column(children: [
            for (var k = 0; k < _tips.length; k++)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CircleAvatar(
                          radius: 11,
                          backgroundColor: palette[2].withOpacity(.18),
                          child: Text(faNum(k + 1),
                              style: const TextStyle(fontSize: 11))),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(_tips[k].$1,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700)),
                              Text(_tips[k].$2, style: small),
                            ]),
                      ),
                    ]),
              ),
          ])),
      _card(
          'TCP در برابر UDP',
          const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('TCP: اتصال‌گرا (دست‌دادن سه‌مرحله‌ای)، تضمین رسیدن و ترتیب، کنترل ازدحام؛ کندتر. مثال: وب، ایمیل، SSH.'),
            SizedBox(height: 8),
            Text('UDP: بدون اتصال، بدون تضمین رسیدن و ترتیب؛ سبک و سریع. مثال: DNS، تماس صوتی/تصویری، بازی آنلاین، پخش زنده.'),
          ])),
      _card(
          'بازه‌های IP خصوصی و ویژه',
          Column(children: [
            for (final r in const [
              ('10.0.0.0/8', 'خصوصی (شبکه‌های بزرگ)'),
              ('172.16.0.0/12', 'خصوصی (متوسط)'),
              ('192.168.0.0/16', 'خصوصی (خانه و مودم)'),
              ('127.0.0.0/8', 'Loopback'),
              ('169.254.0.0/16', 'Link-local (وقتی DHCP جواب ندهد)'),
              ('100.64.0.0/10', 'CGNAT اپراتورها'),
            ])
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(children: [
                  Expanded(child: Text(r.$2, style: small)),
                  _ltr(r.$1, w: FontWeight.w600),
                ]),
              ),
            const SizedBox(height: 6),
            const Text(
                'آدرس خصوصی در اینترنت مسیریابی نمی‌شود؛ مودم با NAT آن را به IP عمومی تبدیل می‌کند.',
                style: TextStyle(fontSize: 12)),
          ])),
    ]);
  }
}
