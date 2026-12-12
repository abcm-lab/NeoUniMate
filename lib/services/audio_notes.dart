import 'dart:async';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:record/record.dart';

import '../db/app_db.dart';
import '../utils/fa.dart';
import 'backup.dart';

/// یک فایل صوتی پیوست یادداشت
class AudioClip {
  final int id;
  final int noteId;
  final String path;
  final int seconds;
  final DateTime created;
  AudioClip(
      {required this.id,
      required this.noteId,
      required this.path,
      required this.seconds,
      required this.created});

  factory AudioClip.fromMap(Map<String, Object?> m) => AudioClip(
        id: m['id'] as int,
        noteId: m['note_id'] as int,
        path: m['path'] as String,
        seconds: m['seconds'] as int? ?? 0,
        created:
            DateTime.tryParse(m['created'] as String? ?? '') ?? DateTime.now(),
      );
}

/// کار با جدول note_audio (SQL خام)
class AudioNotes {
  static Future<List<AudioClip>> of(int noteId) async {
    final db = await AppDb.instance.db;
    final rows = await db.rawQuery(
        'SELECT * FROM note_audio WHERE note_id = ? ORDER BY created DESC',
        [noteId]);
    return rows.map(AudioClip.fromMap).toList();
  }

  /// تعداد صوت‌های هر یادداشت (برای نشان روی کارت)
  static Future<Map<int, int>> counts() async {
    final db = await AppDb.instance.db;
    final rows = await db.rawQuery(
        'SELECT note_id, COUNT(*) AS n FROM note_audio GROUP BY note_id');
    return {for (final r in rows) r['note_id'] as int: r['n'] as int};
  }

  static Future<int> add(int noteId, String path, int seconds) async {
    final db = await AppDb.instance.db;
    return db.rawInsert(
        'INSERT INTO note_audio(note_id, path, seconds, created) VALUES(?,?,?,?)',
        [noteId, path, seconds, DateTime.now().toIso8601String()]);
  }

  /// حذف فایل و ردیف
  static Future<void> delete(AudioClip c) async {
    final f = File(c.path);
    if (await f.exists()) await f.delete();
    final db = await AppDb.instance.db;
    await db.rawDelete('DELETE FROM note_audio WHERE id = ?', [c.id]);
  }

  /// پیش از حذف یک یادداشت صدا زده شود
  static Future<void> deleteAllFor(int noteId) async {
    for (final c in await of(noteId)) {
      await delete(c);
    }
  }

  /// مسیر فایل تازه در پوشه برنامه (تا در پشتیبان ZIP بیاید)
  static Future<String> newPath() async {
    final dir = await Backup.filesDir();
    return p.join(
        dir.path, 'voice_${DateTime.now().millisecondsSinceEpoch}.m4a');
  }
}

/// «۰۳:۱۵»
String _mmss(int s) => faNum(
    '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}');

/// بخش صوت‌های یک یادداشت: ضبط، پخش، جابه‌جایی، حذف.
/// [ensureSaved] پیش از ضبط یادداشت را ذخیره و شناسه‌اش را برمی‌گرداند.
class NoteAudioSection extends StatefulWidget {
  final int? noteId;
  final Future<int?> Function() ensureSaved;
  const NoteAudioSection(
      {super.key, required this.noteId, required this.ensureSaved});

  @override
  State<NoteAudioSection> createState() => NoteAudioSectionState();
}

class NoteAudioSectionState extends State<NoteAudioSection> {
  final _rec = AudioRecorder();
  final _player = AudioPlayer();
  final _subs = <StreamSubscription>[];
  List<AudioClip> clips = [];
  int? _noteId;
  bool recording = false;
  int recSeconds = 0;
  Timer? _timer;
  String? _recPath;

  int? playingId; // فایلی که الان بارگذاری شده
  bool playing = false;
  Duration pos = Duration.zero, dur = Duration.zero;

  @override
  void initState() {
    super.initState();
    _noteId = widget.noteId;
    _load();
    _subs.add(_player.onPositionChanged.listen((d) {
      if (mounted) setState(() => pos = d);
    }));
    _subs.add(_player.onDurationChanged.listen((d) {
      if (mounted) setState(() => dur = d);
    }));
    _subs.add(_player.onPlayerComplete.listen((_) {
      if (mounted) {
        setState(() {
          playing = false;
          pos = Duration.zero;
        });
      }
    }));
  }

  Future<void> _load() async {
    if (_noteId == null) return;
    final c = await AudioNotes.of(_noteId!);
    if (mounted) setState(() => clips = c);
  }

  void _msg(String s) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));
  }

  /// شروع/پایان ضبط (از دکمه نوار بالا هم صدا زده می‌شود)
  Future<void> toggleRecord() async {
    if (recording) {
      await _stop();
      return;
    }
    if (!await _rec.hasPermission()) {
      _msg('برای ضبط صدا، اجازه دسترسی به میکروفون لازم است. '
          'از تنظیمات گوشی ← برنامه‌ها ← UniMate ← مجوزها، میکروفون را روشن کن.');
      return;
    }
    // اول یادداشت ذخیره شود تا صدا به آن وصل شود
    final id = await widget.ensureSaved();
    if (id == null) {
      _msg('ذخیره یادداشت نشد');
      return;
    }
    _noteId = id;
    await _player.stop();
    final path = await AudioNotes.newPath();
    try {
      await _rec.start(const RecordConfig(encoder: AudioEncoder.aacLc),
          path: path);
    } catch (e) {
      _msg('ضبط شروع نشد: $e');
      return;
    }
    _recPath = path;
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => recSeconds++);
    });
    if (mounted) {
      setState(() {
        recording = true;
        recSeconds = 0;
        playing = false;
      });
    }
  }

  Future<void> _stop() async {
    _timer?.cancel();
    final path = await _rec.stop() ?? _recPath;
    final secs = recSeconds;
    if (mounted) setState(() => recording = false);
    if (path != null && _noteId != null && await File(path).exists()) {
      await AudioNotes.add(_noteId!, path, secs);
      await _load();
    }
  }

  Future<void> _playPause(AudioClip c) async {
    if (recording) return;
    if (playingId == c.id) {
      if (playing) {
        await _player.pause();
        setState(() => playing = false);
      } else {
        await _player.resume();
        setState(() => playing = true);
      }
      return;
    }
    if (!await File(c.path).exists()) {
      _msg('فایل صوتی پیدا نشد');
      return;
    }
    await _player.stop();
    setState(() {
      playingId = c.id;
      pos = Duration.zero;
      dur = Duration(seconds: c.seconds);
      playing = true;
    });
    await _player.play(DeviceFileSource(c.path));
  }

  Future<void> _delete(AudioClip c) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('این صدا حذف شود؟'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('انصراف')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('حذف')),
        ],
      ),
    );
    if (ok != true) return;
    if (playingId == c.id) {
      await _player.stop();
      playingId = null;
      playing = false;
    }
    await AudioNotes.delete(c);
    await _load();
  }

  @override
  void dispose() {
    _timer?.cancel();
    for (final s in _subs) {
      s.cancel();
    }
    // اگر هنوز در حال ضبط است، متوقف و ذخیره شود
    if (recording) {
      final id = _noteId;
      final secs = recSeconds;
      final fallback = _recPath;
      _rec.stop().then((path) async {
        final pth = path ?? fallback;
        if (id != null && pth != null && await File(pth).exists()) {
          await AudioNotes.add(id, pth, secs);
        }
      }).whenComplete(_rec.dispose);
    } else {
      _rec.dispose();
    }
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    if (clips.isEmpty && !recording) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SizedBox(height: 8),
      if (recording)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
              color: Colors.red.withOpacity(.12),
              borderRadius: BorderRadius.circular(20)),
          child: Row(children: [
            const Icon(Icons.fiber_manual_record, color: Colors.red),
            const SizedBox(width: 8),
            Expanded(child: Text('در حال ضبط… ${_mmss(recSeconds)}')),
            FilledButton.tonalIcon(
                onPressed: toggleRecord,
                icon: const Icon(Icons.stop),
                label: const Text('پایان')),
          ]),
        ),
      for (final c in clips)
        Container(
          margin: const EdgeInsets.only(top: 8),
          padding: const EdgeInsets.fromLTRB(4, 4, 8, 4),
          decoration: BoxDecoration(
              color: cs.primaryContainer.withOpacity(.45),
              borderRadius: BorderRadius.circular(20)),
          child: Row(children: [
            IconButton(
              icon: Icon(playingId == c.id && playing
                  ? Icons.pause_circle
                  : Icons.play_circle),
              iconSize: 34,
              color: cs.primary,
              onPressed: () => _playPause(c),
            ),
            Expanded(
              child: playingId == c.id
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                          Slider(
                            value:
                                pos.inMilliseconds.clamp(0, _max(c)).toDouble(),
                            max: _max(c).toDouble(),
                            onChanged: (v) =>
                                _player.seek(Duration(milliseconds: v.toInt())),
                          ),
                          Text(
                              '${_mmss(pos.inSeconds)} / ${_mmss(_max(c) ~/ 1000)}',
                              style: const TextStyle(fontSize: 12)),
                        ])
                  : Text(
                      'صدای ${jalaliWithTime(c.created)} • ${_mmss(c.seconds)}',
                      style: const TextStyle(fontSize: 13)),
            ),
            IconButton(
                tooltip: 'حذف صدا',
                icon: const Icon(Icons.delete_outline, size: 20),
                onPressed: () => _delete(c)),
          ]),
        ),
    ]);
  }

  int _max(AudioClip c) {
    final m = dur.inMilliseconds > 0 ? dur.inMilliseconds : c.seconds * 1000;
    return m <= 0 ? 1 : m;
  }
}
