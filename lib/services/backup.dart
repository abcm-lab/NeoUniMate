import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';
import 'package:sqflite/sqflite.dart' show getDatabasesPath;

import '../db/app_db.dart';

/// پشتیبان‌گیری و بازگردانی.
/// JSON = فقط اطلاعات؛ ZIP = اطلاعات + همه فایل‌ها و جزوه‌های درس‌ها
class Backup {
  // ترتیب مهم است: اول جدول‌های والد، بعد فرزندها
  static const tables = [
    'settings',
    'terms',
    'courses',
    'class_sessions',
    'assignments',
    'exams',
    'notes',
    'decks',
    'flashcards',
    'study_sessions',
    'attendance',
    'course_links',
    'snippets',
    'todos',
    'clips',
    'course_files',
    'habits',
    'habit_logs',
    'expenses',
    'grade_entries',
    'note_audio',
    'mindmaps',
    // v0.12
    'card_reviews',
    'day_quality',
    'fixed_costs',
    'savings_goals',
  ];

  /// جدول‌هایی که ستون path به فایلی در پوشه برنامه اشاره می‌کند
  static const fileTables = ['course_files', 'note_audio'];

  /// پوشه فایل‌های پیوست درس‌ها
  static Future<Directory> filesDir() async {
    final d =
        Directory(p.join(p.dirname(await getDatabasesPath()), 'unimate_files'));
    if (!await d.exists()) await d.create(recursive: true);
    return d;
  }

  static Future<Map<String, Object?>> _collect() async {
    final db = await AppDb.instance.db;
    final data = <String, Object?>{
      'app': 'UniMate',
      'format': 2,
      'created': DateTime.now().toIso8601String(),
    };
    for (final t in tables) {
      data[t] = await db.query(t);
    }
    return data;
  }

  static int _count(Map<String, Object?> data) =>
      tables.fold(0, (n, t) => n + ((data[t] as List?)?.length ?? 0));

  static String _name(String ext) {
    final d = DateTime.now();
    return 'neounimate-backup-${d.year}${_two(d.month)}${_two(d.day)}-${_two(d.hour)}${_two(d.minute)}.$ext';
  }

  /// فقط اطلاعات (فایل کوچک JSON)
  static Future<int> export() async {
    final data = await _collect();
    final bytes = Uint8List.fromList(utf8.encode(jsonEncode(data)));
    final name = _name('json');
    await Share.shareXFiles(
      [XFile.fromData(bytes, name: name, mimeType: 'application/json')],
      fileNameOverrides: [name],
      subject: 'پشتیبان NeoUniMate',
    );
    return _count(data);
  }

  /// پشتیبان کامل: data.json + پوشه files/
  static Future<int> exportZip() async {
    final (bytes, count) = await buildZip();
    final name = _name('zip');
    await Share.shareXFiles(
      [XFile.fromData(bytes, name: name, mimeType: 'application/zip')],
      fileNameOverrides: [name],
      subject: 'پشتیبان کامل NeoUniMate',
    );
    return count;
  }

  /// ساخت بایت‌های فایل ZIP پشتیبان (برای اشتراک یا پشتیبان خودکار)
  static Future<(Uint8List, int)> buildZip() async {
    final data = await _collect();
    final archive = Archive();
    for (final t in fileTables) {
      final rows = <Map<String, Object?>>[];
      for (final r in (data[t] as List).cast<Map<String, Object?>>()) {
        final f = File(r['path'] as String);
        if (!await f.exists()) continue; // فایل پاک شده؛ ردیفش هم نمی‌آید
        final inZip = 'files/${p.basename(f.path)}';
        archive.addFile(ArchiveFile.bytes(inZip, await f.readAsBytes()));
        rows.add({...r, 'path': inZip});
      }
      data[t] = rows;
    }
    archive
        .addFile(ArchiveFile.bytes('data.json', utf8.encode(jsonEncode(data))));
    final bytes = Uint8List.fromList(ZipEncoder().encodeBytes(archive));
    return (bytes, _count(data));
  }

  // ---------- پشتیبان خودکار ----------
  /// پوشه پشتیبان‌های خودکار (داخل حافظه برنامه)
  static Future<Directory> autoDir() async {
    final d = Directory(
        p.join(p.dirname(await getDatabasesPath()), 'auto_backups'));
    if (!await d.exists()) await d.create(recursive: true);
    return d;
  }

  /// فهرست پشتیبان‌های خودکار، جدیدترین اول
  static Future<List<File>> autoList() async {
    final d = await autoDir();
    final l = d.listSync().whereType<File>().where((f) => f.path.endsWith('.zip')).toList()
      ..sort((a, b) => b.path.compareTo(a.path));
    return l;
  }

  /// اگر وقتش رسیده باشد (روزانه/هفتگی) یک پشتیبان می‌سازد؛ ۳ تای آخر نگه داشته می‌شود
  static Future<void> autoBackupIfDue(int mode) async {
    if (mode == 0) return;
    try {
      final db = AppDb.instance;
      final last = DateTime.tryParse(await db.getSetting('auto_backup_last') ?? '');
      final gap = mode == 1 ? const Duration(days: 1) : const Duration(days: 7);
      if (last != null && DateTime.now().difference(last) < gap) return;
      final (bytes, count) = await buildZip();
      if (count == 0) return; // هنوز اطلاعاتی نیست
      final d = await autoDir();
      await File(p.join(d.path, _name('zip'))).writeAsBytes(bytes, flush: true);
      await db.setSetting('auto_backup_last', DateTime.now().toIso8601String());
      final all = await autoList();
      for (final f in all.skip(3)) {
        await f.delete();
      }
    } catch (_) {
      // پشتیبان خودکار نباید برنامه را از کار بیندازد
    }
  }

  /// اشتراک‌گذاری یک فایل پشتیبان خودکار (برای ذخیره بیرون از گوشی)
  static Future<void> shareAuto(File f) => Share.shareXFiles(
      [XFile(f.path, mimeType: 'application/zip')],
      subject: 'پشتیبان NeoUniMate');

  /// انتخاب فایل (JSON یا ZIP) و جایگزینی همه اطلاعات.
  /// خروجی: تعداد رکوردها، یا null اگر انصراف
  static Future<int?> import() async {
    final r =
        await FilePicker.platform.pickFiles(type: FileType.any, withData: true);
    final bytes = r?.files.single.bytes;
    if (bytes == null) return null;
    return importBytes(bytes);
  }

  /// بازگردانی از بایت‌های یک فایل پشتیبان (JSON یا ZIP)
  static Future<int> importBytes(Uint8List bytes) async {
    const bad = FormatException('این فایل پشتیبان NeoUniMate نیست');

    Map<String, dynamic> data;
    Archive? zip;
    try {
      if (bytes.length > 4 && bytes[0] == 0x50 && bytes[1] == 0x4B) {
        // فایل ZIP (با PK شروع می‌شود)
        zip = ZipDecoder().decodeBytes(bytes);
        final j = zip.findFile('data.json')?.readBytes();
        if (j == null) throw bad;
        data = jsonDecode(utf8.decode(j)) as Map<String, dynamic>;
      } else {
        data = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
      }
    } catch (_) {
      throw bad;
    }
    if (data['app'] != 'UniMate') throw bad;

    // فایل‌های داخل ZIP به پوشه برنامه منتقل و مسیرها درست می‌شوند
    if (zip != null) {
      final dir = await filesDir();
      for (final e in dir.listSync(recursive: true)) {
        if (e is File) await e.delete();
      }
      for (final t in fileTables) {
        final rows = (data[t] as List? ?? []);
        final fixed = <Map<String, Object?>>[];
        for (final row in rows) {
          final m = Map<String, Object?>.from(row as Map);
          final content = zip.findFile(m['path'] as String)?.readBytes();
          if (content == null) continue;
          final dest = p.join(dir.path, p.basename(m['path'] as String));
          await File(dest).writeAsBytes(content, flush: true);
          m['path'] = dest;
          fixed.add(m);
        }
        data[t] = fixed;
      }
    }

    final db = await AppDb.instance.db;
    var count = 0;
    await db.transaction((txn) async {
      // پاک کردن از فرزند به والد
      for (final t in tables.reversed) {
        await txn.delete(t);
      }
      for (final t in tables) {
        final rows = data[t];
        if (rows is! List) continue; // پشتیبان نسخه قدیمی‌تر
        for (final row in rows) {
          await txn.insert(t, Map<String, Object?>.from(row as Map));
          count++;
        }
      }
    });
    AppDb.onChanged?.call(); // یادآورها دوباره تنظیم شوند
    return count;
  }

  static String _two(int n) => n.toString().padLeft(2, '0');
}

/// ارسال یک متن (یادداشت، کد) به برنامه‌های دیگر
Future<void> shareText(String text, {String? subject}) =>
    Share.share(text, subject: subject);
