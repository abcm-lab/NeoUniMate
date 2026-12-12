import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/models.dart';

/// پایگاه داده محلی (SQLite) — همه اطلاعات فقط روی گوشی ذخیره می‌شود.
class AppDb {
  /// بعد از تغییر درس/کلاس/تکلیف/امتحان صدا زده می‌شود (برای یادآورها)
  static void Function()? onChanged;

  AppDb._();
  static final AppDb instance = AppDb._();
  Database? _db;

  Future<Database> get db async => _db ??= await _open();

  Future<Database> _open() async {
    final path = p.join(await getDatabasesPath(), 'unimate.db');
    return openDatabase(
      path,
      version: 11,
      onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
      onCreate: (db, v) async {
        await db.execute('''
          CREATE TABLE terms(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            description TEXT,
            field TEXT,
            degree TEXT,
            start_date TEXT,
            end_date TEXT,
            is_active INTEGER NOT NULL DEFAULT 0
          )''');
        await db.execute('''
          CREATE TABLE courses(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            term_id INTEGER NOT NULL REFERENCES terms(id) ON DELETE CASCADE,
            name TEXT NOT NULL,
            code TEXT,
            units INTEGER NOT NULL DEFAULT 0,
            teacher TEXT,
            teacher_contact TEXT,
            book TEXT,
            color INTEGER NOT NULL,
            grade REAL,
            absences INTEGER NOT NULL DEFAULT 0,
            max_absences INTEGER NOT NULL DEFAULT 3
          )''');
        await db.execute('''
          CREATE TABLE class_sessions(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            course_id INTEGER NOT NULL REFERENCES courses(id) ON DELETE CASCADE,
            weekday INTEGER NOT NULL,
            start_min INTEGER NOT NULL,
            end_min INTEGER NOT NULL,
            week_parity INTEGER NOT NULL DEFAULT 0
          )''');
        await _createV2(db);
        await _createV3(db);
        await _createV4(db);
        await _createV5(db);
        await _createV6(db);
        await _createV7(db);
        await _createV8(db);
        await _createV9(db);
        await _createV10(db);
        await _createV11(db);
      },
      onUpgrade: (db, oldV, newV) async {
        if (oldV < 2) {
          await db.execute('ALTER TABLE courses ADD COLUMN grade REAL');
          await db.execute(
              'ALTER TABLE courses ADD COLUMN absences INTEGER NOT NULL DEFAULT 0');
          await db.execute(
              'ALTER TABLE courses ADD COLUMN max_absences INTEGER NOT NULL DEFAULT 3');
          await _createV2(db);
        }
        if (oldV < 3) await _createV3(db);
        if (oldV < 4) await _createV4(db);
        if (oldV < 5) await _createV5(db);
        if (oldV < 6) await _createV6(db);
        if (oldV < 7) await _createV7(db);
        if (oldV < 8) await _createV8(db);
        if (oldV < 9) await _createV9(db);
        if (oldV < 10) await _createV10(db);
        if (oldV < 11) await _createV11(db);
      },
    );
  }

  /// مرحله ۱۱ (NeoUniMate 0.12) — فقط افزودنی:
  /// آستانه هشدار غیبت هر درس، سطل یادداشت، اولویت/زیرتسک/تکرار کارها،
  /// تکرار عادت، کیفیت روز، گزارش مرور لایتنر، هزینه ثابت و هدف پس‌انداز
  Future<void> _createV11(Database db) async {
    // اگر ستونی از قبل باشد (مثلاً ارتقای نیمه‌کاره) خطا نادیده گرفته می‌شود
    Future<void> add(String table, String col) async {
      try {
        await db.execute('ALTER TABLE $table ADD COLUMN $col');
      } catch (_) {}
    }

    await add('courses', 'abs_warn INTEGER');
    await add('notes', 'deleted TEXT');
    await add('todos', 'priority INTEGER NOT NULL DEFAULT 0');
    await add('todos', 'parent_id INTEGER');
    await add('todos', "repeat TEXT NOT NULL DEFAULT ''");
    await add('habits', 'freq INTEGER NOT NULL DEFAULT 0');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS card_reviews(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        card_id INTEGER NOT NULL,
        day TEXT NOT NULL,
        correct INTEGER NOT NULL
      )''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS day_quality(
        day TEXT PRIMARY KEY,
        q INTEGER NOT NULL
      )''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS fixed_costs(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        amount INTEGER NOT NULL,
        day INTEGER NOT NULL DEFAULT 1,
        category TEXT NOT NULL DEFAULT 'قبض',
        remind INTEGER NOT NULL DEFAULT 1,
        paid_month TEXT NOT NULL DEFAULT ''
      )''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS savings_goals(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        target INTEGER NOT NULL,
        saved INTEGER NOT NULL DEFAULT 0,
        created TEXT NOT NULL
      )''');
  }

  /// مرحله ۱۰ (NeoUniMate 0.11): نمره‌های چندتایی، معدل هدف درس،
  /// صدای یادداشت، نقشه ذهنی، زمان مرور لایتنر، پوشه فایل، نوع یادداشت
  Future<void> _createV10(Database db) async {
    await db.execute('ALTER TABLE courses ADD COLUMN target REAL');
    await db.execute('ALTER TABLE flashcards ADD COLUMN due TEXT');
    await db.execute(
        "ALTER TABLE course_files ADD COLUMN folder TEXT NOT NULL DEFAULT ''");
    await db.execute(
        "ALTER TABLE notes ADD COLUMN kind TEXT NOT NULL DEFAULT ''");
    await db.execute('''
      CREATE TABLE grade_entries(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        course_id INTEGER NOT NULL REFERENCES courses(id) ON DELETE CASCADE,
        title TEXT NOT NULL DEFAULT '',
        kind TEXT NOT NULL,
        score REAL NOT NULL,
        max_score REAL NOT NULL DEFAULT 20,
        weight REAL NOT NULL DEFAULT 1,
        date TEXT NOT NULL
      )''');
    await db.execute('''
      CREATE TABLE note_audio(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        note_id INTEGER NOT NULL REFERENCES notes(id) ON DELETE CASCADE,
        path TEXT NOT NULL,
        seconds INTEGER NOT NULL DEFAULT 0,
        created TEXT NOT NULL
      )''');
    await db.execute('''
      CREATE TABLE mindmaps(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        course_id INTEGER REFERENCES courses(id) ON DELETE SET NULL,
        data TEXT NOT NULL,
        updated TEXT NOT NULL
      )''');
  }

  /// مرحله ۹: بایگانی ترم، عادت‌ها، دخل و خرج
  Future<void> _createV9(Database db) async {
    await db.execute(
        'ALTER TABLE terms ADD COLUMN archived INTEGER NOT NULL DEFAULT 0');
    await db.execute('''
      CREATE TABLE habits(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        color INTEGER NOT NULL DEFAULT 0,
        created TEXT NOT NULL
      )''');
    await db.execute('''
      CREATE TABLE habit_logs(
        habit_id INTEGER NOT NULL REFERENCES habits(id) ON DELETE CASCADE,
        day TEXT NOT NULL,
        PRIMARY KEY(habit_id, day)
      )''');
    await db.execute('''
      CREATE TABLE expenses(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        amount INTEGER NOT NULL,
        income INTEGER NOT NULL DEFAULT 0,
        category TEXT NOT NULL DEFAULT 'سایر',
        date TEXT NOT NULL
      )''');
  }

  /// جدول مرحله ۸: فایل‌های پیوست درس
  Future<void> _createV8(Database db) async {
    await db.execute('''
      CREATE TABLE course_files(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        course_id INTEGER NOT NULL REFERENCES courses(id) ON DELETE CASCADE,
        name TEXT NOT NULL,
        path TEXT NOT NULL,
        size INTEGER NOT NULL DEFAULT 0,
        added TEXT NOT NULL
      )''');
  }

  /// جدول‌های مرحله ۷: کارهای روزانه، جیب کلیپ‌بورد
  Future<void> _createV7(Database db) async {
    await db.execute('''
      CREATE TABLE todos(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        done INTEGER NOT NULL DEFAULT 0,
        day TEXT NOT NULL,
        created TEXT NOT NULL
      )''');
    await db.execute('''
      CREATE TABLE clips(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        text TEXT NOT NULL,
        pinned INTEGER NOT NULL DEFAULT 0,
        created TEXT NOT NULL
      )''');
  }

  /// جدول‌های مرحله ۶: حضور و غیاب، لینک درس، قطعه کد
  Future<void> _createV6(Database db) async {
    await db.execute('''
      CREATE TABLE attendance(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        course_id INTEGER NOT NULL REFERENCES courses(id) ON DELETE CASCADE,
        date TEXT NOT NULL,
        status INTEGER NOT NULL,
        note TEXT NOT NULL DEFAULT ''
      )''');
    await db.execute('''
      CREATE TABLE course_links(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        course_id INTEGER NOT NULL REFERENCES courses(id) ON DELETE CASCADE,
        title TEXT NOT NULL,
        url TEXT NOT NULL
      )''');
    await db.execute('''
      CREATE TABLE snippets(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        lang TEXT NOT NULL,
        code TEXT NOT NULL,
        updated TEXT NOT NULL
      )''');
  }

  /// جدول مرحله ۵: جلسه‌های مطالعه (از پومودورو)
  Future<void> _createV5(Database db) async {
    await db.execute('''
      CREATE TABLE study_sessions(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        start TEXT NOT NULL,
        minutes INTEGER NOT NULL,
        course_id INTEGER REFERENCES courses(id) ON DELETE SET NULL
      )''');
  }

  /// جدول‌های مرحله ۴: فلش‌کارت
  Future<void> _createV4(Database db) async {
    await db.execute('''
      CREATE TABLE decks(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        course_id INTEGER REFERENCES courses(id) ON DELETE SET NULL
      )''');
    await db.execute('''
      CREATE TABLE flashcards(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        deck_id INTEGER NOT NULL REFERENCES decks(id) ON DELETE CASCADE,
        front TEXT NOT NULL,
        back TEXT NOT NULL,
        box INTEGER NOT NULL DEFAULT 0
      )''');
  }

  /// جدول‌های مرحله ۳: تنظیمات و یادداشت‌ها
  Future<void> _createV3(Database db) async {
    await db.execute('CREATE TABLE settings(key TEXT PRIMARY KEY, value TEXT)');
    await db.execute('''
      CREATE TABLE notes(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL DEFAULT '',
        body TEXT NOT NULL DEFAULT '',
        folder TEXT NOT NULL DEFAULT '',
        tags TEXT NOT NULL DEFAULT '',
        color INTEGER NOT NULL DEFAULT 0,
        pinned INTEGER NOT NULL DEFAULT 0,
        course_id INTEGER REFERENCES courses(id) ON DELETE SET NULL,
        updated TEXT NOT NULL
      )''');
  }

  /// جدول‌های مرحله ۲: تکالیف و امتحان‌ها
  Future<void> _createV2(Database db) async {
    await db.execute('''
      CREATE TABLE assignments(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        course_id INTEGER NOT NULL REFERENCES courses(id) ON DELETE CASCADE,
        title TEXT NOT NULL,
        details TEXT,
        deadline TEXT NOT NULL,
        priority INTEGER NOT NULL DEFAULT 1,
        done INTEGER NOT NULL DEFAULT 0
      )''');
    await db.execute('''
      CREATE TABLE exams(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        course_id INTEGER NOT NULL REFERENCES courses(id) ON DELETE CASCADE,
        type TEXT NOT NULL,
        date TEXT NOT NULL,
        topics TEXT,
        place TEXT
      )''');
  }

  // ---------- ترم ----------
  Future<List<Term>> terms() async {
    final rows = await (await db).query('terms', orderBy: 'id DESC');
    return rows.map(Term.fromMap).toList();
  }

  Future<Term?> activeTerm() async {
    final rows =
        await (await db).query('terms', where: 'is_active = 1', limit: 1);
    return rows.isEmpty ? null : Term.fromMap(rows.first);
  }

  Future<int> saveTerm(Term t) async {
    final r = await _saveTerm(t);
    onChanged?.call();
    return r;
  }

  Future<int> _saveTerm(Term t) async {
    final d = await db;
    final map = t.toMap()..remove('id');
    if (t.id == null) return d.insert('terms', map);
    await d.update('terms', map, where: 'id = ?', whereArgs: [t.id]);
    return t.id!;
  }

  /// فقط یک ترم می‌تواند «جاری» باشد
  Future<void> setActiveTerm(int id) async {
    await _setActiveTerm(id);
    onChanged?.call();
  }

  Future<void> _setActiveTerm(int id) async {
    final d = await db;
    await d.transaction((tx) async {
      await tx.update('terms', {'is_active': 0});
      await tx.update('terms', {'is_active': 1},
          where: 'id = ?', whereArgs: [id]);
    });
  }

  Future<void> deleteTerm(int id) async {
    await _deleteTerm(id);
    onChanged?.call();
  }

  Future<void> _deleteTerm(int id) async =>
      (await db).delete('terms', where: 'id = ?', whereArgs: [id]);

  // ---------- درس ----------
  Future<List<Course>> courses(int termId) async {
    final rows = await (await db).query('courses',
        where: 'term_id = ?', whereArgs: [termId], orderBy: 'name');
    return rows.map(Course.fromMap).toList();
  }

  Future<int> saveCourse(Course c) async {
    final r = await _saveCourse(c);
    onChanged?.call();
    return r;
  }

  Future<int> _saveCourse(Course c) async {
    final d = await db;
    final map = c.toMap()..remove('id');
    if (c.id == null) return d.insert('courses', map);
    await d.update('courses', map, where: 'id = ?', whereArgs: [c.id]);
    return c.id!;
  }

  Future<void> deleteCourse(int id) async {
    await _deleteCourse(id);
    onChanged?.call();
  }

  Future<void> _deleteCourse(int id) async =>
      (await db).delete('courses', where: 'id = ?', whereArgs: [id]);

  // ---------- جلسات کلاس ----------
  Future<List<ClassSession>> sessionsOf(int courseId) async {
    final rows = await (await db).query('class_sessions',
        where: 'course_id = ?',
        whereArgs: [courseId],
        orderBy: 'weekday, start_min');
    return rows.map(ClassSession.fromMap).toList();
  }

  Future<int> saveSession(ClassSession s) async {
    final r = await _saveSession(s);
    onChanged?.call();
    return r;
  }

  Future<int> _saveSession(ClassSession s) async {
    final d = await db;
    final map = s.toMap()..remove('id');
    if (s.id == null) return d.insert('class_sessions', map);
    await d.update('class_sessions', map, where: 'id = ?', whereArgs: [s.id]);
    return s.id!;
  }

  Future<void> deleteSession(int id) async {
    await _deleteSession(id);
    onChanged?.call();
  }

  Future<void> _deleteSession(int id) async =>
      (await db).delete('class_sessions', where: 'id = ?', whereArgs: [id]);

  /// همه جلسات ترم (با درسشان) — برای برنامه هفتگی و داشبورد
  Future<List<SessionView>> sessionsOfTerm(int termId) async {
    final rows = await (await db).rawQuery('''
      SELECT s.*, c.term_id, c.name, c.code, c.units, c.teacher,
             c.teacher_contact, c.book, c.color
      FROM class_sessions s
      JOIN courses c ON c.id = s.course_id
      WHERE c.term_id = ?
      ORDER BY s.weekday, s.start_min''', [termId]);
    return rows.map((r) {
      final session = ClassSession.fromMap(r);
      final course = Course.fromMap({...r, 'id': r['course_id']});
      return SessionView(session, course);
    }).toList();
  }

  // ---------- تکالیف ----------
  Future<List<WithCourse<Assignment>>> assignmentsOfTerm(int termId,
      {bool includeDone = true}) async {
    final rows = await (await db).rawQuery('''
      SELECT a.*, c.id AS c_id, c.term_id, c.name, c.color, c.units
      FROM assignments a JOIN courses c ON c.id = a.course_id
      WHERE c.term_id = ? ${includeDone ? '' : 'AND a.done = 0'}
      ORDER BY a.done, a.deadline''', [termId]);
    return rows
        .map((r) => WithCourse(
            Assignment.fromMap(r), Course.fromMap({...r, 'id': r['c_id']})))
        .toList();
  }

  Future<List<Assignment>> assignmentsOf(int courseId) async {
    final rows = await (await db).query('assignments',
        where: 'course_id = ?',
        whereArgs: [courseId],
        orderBy: 'done, deadline');
    return rows.map(Assignment.fromMap).toList();
  }

  Future<int> saveAssignment(Assignment a) async {
    final r = await _saveAssignment(a);
    onChanged?.call();
    return r;
  }

  Future<int> _saveAssignment(Assignment a) async {
    final d = await db;
    final map = a.toMap()..remove('id');
    if (a.id == null) return d.insert('assignments', map);
    await d.update('assignments', map, where: 'id = ?', whereArgs: [a.id]);
    return a.id!;
  }

  Future<void> deleteAssignment(int id) async {
    await _deleteAssignment(id);
    onChanged?.call();
  }

  Future<void> _deleteAssignment(int id) async =>
      (await db).delete('assignments', where: 'id = ?', whereArgs: [id]);

  // ---------- امتحان‌ها ----------
  Future<List<WithCourse<Exam>>> examsOfTerm(int termId,
      {bool onlyUpcoming = false}) async {
    final now =
        DateTime.now().subtract(const Duration(hours: 3)).toIso8601String();
    final rows = await (await db).rawQuery('''
      SELECT e.*, c.id AS c_id, c.term_id, c.name, c.color, c.units
      FROM exams e JOIN courses c ON c.id = e.course_id
      WHERE c.term_id = ? ${onlyUpcoming ? 'AND e.date >= ?' : ''}
      ORDER BY e.date''', [termId, if (onlyUpcoming) now]);
    return rows
        .map((r) => WithCourse(
            Exam.fromMap(r), Course.fromMap({...r, 'id': r['c_id']})))
        .toList();
  }

  Future<List<Exam>> examsOf(int courseId) async {
    final rows = await (await db).query('exams',
        where: 'course_id = ?', whereArgs: [courseId], orderBy: 'date');
    return rows.map(Exam.fromMap).toList();
  }

  Future<int> saveExam(Exam e) async {
    final r = await _saveExam(e);
    onChanged?.call();
    return r;
  }

  Future<int> _saveExam(Exam e) async {
    final d = await db;
    final map = e.toMap()..remove('id');
    if (e.id == null) return d.insert('exams', map);
    await d.update('exams', map, where: 'id = ?', whereArgs: [e.id]);
    return e.id!;
  }

  Future<void> deleteExam(int id) async {
    await _deleteExam(id);
    onChanged?.call();
  }

  Future<void> _deleteExam(int id) async =>
      (await db).delete('exams', where: 'id = ?', whereArgs: [id]);

  // ---------- تنظیمات ----------
  Future<String?> getSetting(String key) async {
    final r =
        await (await db).query('settings', where: 'key = ?', whereArgs: [key]);
    return r.isEmpty ? null : r.first['value'] as String?;
  }

  Future<void> setSetting(String key, String value) async =>
      (await db).insert('settings', {'key': key, 'value': value},
          conflictAlgorithm: ConflictAlgorithm.replace);

  // ---------- یادداشت‌ها ----------
  /// جستجو در عنوان، متن و برچسب‌ها؛ سنجاق‌شده‌ها اول
  /// [trash] = true یعنی فقط یادداشت‌های داخل سطل
  Future<List<Note>> notes(
      {String query = '', String? folder, bool trash = false}) async {
    final where = <String>[trash ? 'deleted IS NOT NULL' : 'deleted IS NULL'];
    final args = <Object?>[];
    if (query.trim().isNotEmpty) {
      where.add('(title LIKE ? OR body LIKE ? OR tags LIKE ?)');
      final q = '%${query.trim()}%';
      args.addAll([q, q, q]);
    }
    if (folder != null) {
      where.add('folder = ?');
      args.add(folder);
    }
    final rows = await (await db).query('notes',
        where: where.join(' AND '),
        whereArgs: args,
        orderBy: 'pinned DESC, updated DESC');
    return rows.map(Note.fromMap).toList();
  }

  Future<List<String>> noteFolders() async {
    final rows = await (await db).rawQuery(
        "SELECT DISTINCT folder FROM notes WHERE folder <> '' AND deleted IS NULL ORDER BY folder");
    return rows.map((r) => r['folder'] as String).toList();
  }

  Future<int> noteCount() async =>
      Sqflite.firstIntValue(
          await (await db).rawQuery('SELECT COUNT(*) FROM notes WHERE deleted IS NULL')) ??
      0;

  Future<int> saveNote(Note n) async {
    final d = await db;
    final map = n.toMap()..remove('id');
    if (n.id == null) return d.insert('notes', map);
    await d.update('notes', map, where: 'id = ?', whereArgs: [n.id]);
    return n.id!;
  }

  Future<void> deleteNote(int id) async =>
      (await db).delete('notes', where: 'id = ?', whereArgs: [id]);

  /// سطل یادداشت: انتقال به سطل (true) یا برگرداندن (false)
  Future<void> trashNote(int id, bool toTrash) async =>
      (await db).update('notes',
          {'deleted': toTrash ? DateTime.now().toIso8601String() : null},
          where: 'id = ?', whereArgs: [id]);

  /// یادداشت‌های بیش از [days] روز در سطل (برای پاک‌سازی خودکار)
  Future<List<int>> oldTrash(int days) async {
    final r = await (await db).query('notes',
        columns: ['id'],
        where: 'deleted IS NOT NULL AND deleted < ?',
        whereArgs: [
          DateTime.now().subtract(Duration(days: days)).toIso8601String()
        ]);
    return r.map((e) => e['id'] as int).toList();
  }

  // ---------- همه درس‌های نمره‌دار (برای معدل کل) ----------
  Future<List<Course>> allCourses() async {
    final rows = await (await db).query('courses');
    return rows.map(Course.fromMap).toList();
  }

  // ---------- فلش‌کارت ----------
  Future<List<Deck>> decks() async {
    // «بلد» = کارت در آخرین جعبه (تعداد جعبه از تنظیمات لایتنر)
    final boxes = int.tryParse(await getSetting('leitner.boxes') ?? '') ?? 5;
    final rows = await (await db).rawQuery('''
      SELECT d.*, COUNT(f.id) AS total,
             SUM(CASE WHEN f.box >= ? THEN 1 ELSE 0 END) AS known
      FROM decks d LEFT JOIN flashcards f ON f.deck_id = d.id
      GROUP BY d.id ORDER BY d.name''', [boxes - 1]);
    return rows.map(Deck.fromMap).toList();
  }

  Future<int> saveDeck(Deck d) async {
    final x = await db;
    final map = d.toMap()..remove('id');
    if (d.id == null) return x.insert('decks', map);
    await x.update('decks', map, where: 'id = ?', whereArgs: [d.id]);
    return d.id!;
  }

  Future<void> deleteDeck(int id) async {
    final x = await db;
    await x.delete('flashcards', where: 'deck_id = ?', whereArgs: [id]);
    await x.delete('decks', where: 'id = ?', whereArgs: [id]);
  }

  Future<List<Flashcard>> cards(int deckId) async {
    final rows = await (await db).query('flashcards',
        where: 'deck_id = ?', whereArgs: [deckId], orderBy: 'box, id');
    return rows.map(Flashcard.fromMap).toList();
  }

  Future<int> saveCard(Flashcard c) async {
    final x = await db;
    final map = c.toMap()..remove('id');
    if (c.id == null) return x.insert('flashcards', map);
    await x.update('flashcards', map, where: 'id = ?', whereArgs: [c.id]);
    return c.id!;
  }

  Future<void> deleteCard(int id) async =>
      (await db).delete('flashcards', where: 'id = ?', whereArgs: [id]);

  // ---------- مطالعه ----------
  Future<void> addStudy(DateTime start, int minutes, int? courseId) async =>
      (await db).insert('study_sessions', {
        'start': start.toIso8601String(),
        'minutes': minutes,
        'course_id': courseId,
      });

  /// دقیقه‌های مطالعه هر روز از [from] به مدت [days] روز
  Future<List<int>> studyPerDay(DateTime from, int days) async {
    final f = DateTime(from.year, from.month, from.day);
    final rows = await (await db).query('study_sessions',
        where: 'start >= ?', whereArgs: [f.toIso8601String()]);
    final out = List.filled(days, 0);
    for (final r in rows) {
      final d = DateTime.parse(r['start'] as String);
      final i = DateTime(d.year, d.month, d.day).difference(f).inDays;
      if (i >= 0 && i < days) out[i] += r['minutes'] as int;
    }
    return out;
  }

  // ---------- جستجوی سراسری ----------
  Future<Map<String, List<Map<String, Object?>>>> searchAll(String q) async {
    final x = await db;
    final like = '%$q%';
    return {
      'course': await x.rawQuery(
          'SELECT id, name AS title, teacher AS sub FROM courses '
          'WHERE name LIKE ? OR teacher LIKE ? LIMIT 20',
          [like, like]),
      'assignment': await x.rawQuery(
          'SELECT a.id, a.title, c.name AS sub, a.course_id FROM assignments a '
          'JOIN courses c ON c.id = a.course_id '
          'WHERE a.title LIKE ? OR a.details LIKE ? LIMIT 20',
          [like, like]),
      'exam': await x.rawQuery(
          "SELECT e.id, e.type || ' ' || c.name AS title, e.topics AS sub, e.course_id "
          'FROM exams e JOIN courses c ON c.id = e.course_id '
          'WHERE c.name LIKE ? OR e.topics LIKE ? OR e.type LIKE ? LIMIT 20',
          [like, like, like]),
      'note': await x.rawQuery(
          'SELECT id, title, body AS sub FROM notes WHERE deleted IS NULL '
          'AND (title LIKE ? OR body LIKE ? OR tags LIKE ?) LIMIT 20',
          [like, like, like]),
      'file': await x.rawQuery(
          'SELECT f.id, f.name AS title, c.name AS sub, f.course_id FROM course_files f '
          'JOIN courses c ON c.id = f.course_id WHERE f.name LIKE ? LIMIT 20',
          [like]),
      'card': await x.rawQuery(
          'SELECT f.id, f.front AS title, d.name AS sub FROM flashcards f '
          'JOIN decks d ON d.id = f.deck_id WHERE f.front LIKE ? OR f.back LIKE ? LIMIT 20',
          [like, like]),
      'todo': await x.rawQuery(
          'SELECT id, title, day AS sub FROM todos WHERE title LIKE ? LIMIT 20',
          [like]),
    };
  }

  Future<Course?> courseById(int id) async {
    final r =
        await (await db).query('courses', where: 'id = ?', whereArgs: [id]);
    return r.isEmpty ? null : Course.fromMap(r.first);
  }

  Future<Note?> noteById(int id) async {
    final r = await (await db).query('notes', where: 'id = ?', whereArgs: [id]);
    return r.isEmpty ? null : Note.fromMap(r.first);
  }

  // ---------- حضور و غیاب ----------
  Future<List<Attendance>> attendanceOf(int courseId) async {
    final r = await (await db).query('attendance',
        where: 'course_id = ?', whereArgs: [courseId], orderBy: 'date DESC');
    return r.map(Attendance.fromMap).toList();
  }

  /// ثبت جلسه؛ غیبت‌ها با شمارنده غیبت درس هماهنگ می‌شوند
  Future<void> saveAttendance(Attendance a) async {
    final x = await db;
    final map = a.toMap()..remove('id');
    if (a.id == null) {
      await x.insert('attendance', map);
    } else {
      await x.update('attendance', map, where: 'id = ?', whereArgs: [a.id]);
    }
    await _syncAbsences(a.courseId);
  }

  Future<void> deleteAttendance(Attendance a) async {
    await (await db).delete('attendance', where: 'id = ?', whereArgs: [a.id]);
    await _syncAbsences(a.courseId);
  }

  Future<void> _syncAbsences(int courseId) async {
    final x = await db;
    final r = await x.rawQuery(
        'SELECT COUNT(*) AS n FROM attendance WHERE course_id = ? AND status = 1',
        [courseId]);
    await x.update('courses', {'absences': r.first['n'] as int},
        where: 'id = ?', whereArgs: [courseId]);
  }

  Future<bool> hasAttendanceLog(int courseId) async {
    final r = await (await db).rawQuery(
        'SELECT COUNT(*) AS n FROM attendance WHERE course_id = ?', [courseId]);
    return (r.first['n'] as int) > 0;
  }

  // ---------- لینک‌های درس ----------
  Future<List<CourseLink>> linksOf(int courseId) async {
    final r = await (await db).query('course_links',
        where: 'course_id = ?', whereArgs: [courseId], orderBy: 'id');
    return r.map(CourseLink.fromMap).toList();
  }

  Future<void> saveLink(CourseLink l) async {
    final x = await db;
    final map = l.toMap()..remove('id');
    if (l.id == null) {
      await x.insert('course_links', map);
    } else {
      await x.update('course_links', map, where: 'id = ?', whereArgs: [l.id]);
    }
  }

  Future<void> deleteLink(int id) async =>
      (await db).delete('course_links', where: 'id = ?', whereArgs: [id]);

  // ---------- قطعه کد ----------
  Future<List<Snippet>> snippets() async {
    final r = await (await db).query('snippets', orderBy: 'updated DESC');
    return r.map(Snippet.fromMap).toList();
  }

  Future<int> saveSnippet(Snippet sn) async {
    final x = await db;
    final map = sn.toMap()..remove('id');
    if (sn.id == null) return x.insert('snippets', map);
    await x.update('snippets', map, where: 'id = ?', whereArgs: [sn.id]);
    return sn.id!;
  }

  Future<void> deleteSnippet(int id) async =>
      (await db).delete('snippets', where: 'id = ?', whereArgs: [id]);

  // ---------- همه موارد دارای تاریخ (برای تقویم ماهانه) ----------
  Future<List<Map<String, Object?>>> datedItems(
      DateTime from, DateTime to) async {
    final x = await db;
    final f = from.toIso8601String(), t = to.toIso8601String();
    final a = await x.rawQuery(
        "SELECT 'a' AS kind, a.title, a.deadline AS at, a.done, c.name AS course, c.color "
        'FROM assignments a JOIN courses c ON c.id = a.course_id '
        'WHERE a.deadline >= ? AND a.deadline < ?',
        [f, t]);
    final e = await x.rawQuery(
        "SELECT 'e' AS kind, e.type AS title, e.date AS at, 0 AS done, c.name AS course, c.color "
        'FROM exams e JOIN courses c ON c.id = e.course_id '
        'WHERE e.date >= ? AND e.date < ?',
        [f, t]);
    return [...a, ...e];
  }

  // ---------- کارهای روزانه ----------
  /// کارهای یک روز + کارهای انجام‌نشده روزهای قبل (عقب‌افتاده)
  Future<List<Todo>> todosFor(DateTime day) async {
    final start = DateTime(day.year, day.month, day.day);
    final end = start.add(const Duration(days: 1));
    final r = await (await db).query('todos',
        where: 'parent_id IS NULL AND '
            '((day >= ? AND day < ?) OR (day < ? AND done = 0))',
        whereArgs: [
          start.toIso8601String(),
          end.toIso8601String(),
          start.toIso8601String()
        ],
        orderBy: 'done, day, id');
    return r.map(Todo.fromMap).toList();
  }

  Future<void> saveTodo(Todo t) async {
    final x = await db;
    final map = t.toMap()..remove('id');
    if (t.id == null) {
      await x.insert('todos', map);
    } else {
      await x.update('todos', map, where: 'id = ?', whereArgs: [t.id]);
    }
    // تکرار هوشمند: کار تکراری که تیک خورد، نسخه روز بعدی‌اش ساخته می‌شود
    if (t.done && t.repeat.isNotEmpty && t.parentId == null) {
      final next = nextRepeatDay(t.repeat, t.day);
      if (next != null && !await todoExists(t.title, next)) {
        await x.insert(
            'todos',
            Todo(
                    title: t.title,
                    day: next,
                    created: DateTime.now(),
                    priority: t.priority,
                    repeat: t.repeat)
                .toMap()
              ..remove('id'));
      }
    }
  }

  /// روز بعدی یک کار تکراری بعد از [from]
  static DateTime? nextRepeatDay(String rule, DateTime from) {
    // روز هفته دارت: دوشنبه=۱ ... شنبه=۶، یکشنبه=۷
    bool ok(DateTime d) => switch (rule) {
          'daily' => true,
          'three' => d.weekday == DateTime.saturday ||
              d.weekday == DateTime.monday ||
              d.weekday == DateTime.wednesday,
          'weekend' =>
            d.weekday == DateTime.thursday || d.weekday == DateTime.friday,
          _ => false,
        };
    var d = DateTime(from.year, from.month, from.day);
    for (var i = 0; i < 8; i++) {
      d = d.add(const Duration(days: 1));
      if (ok(d)) return d;
    }
    return null;
  }

  /// حذف کار همراه با زیرتسک‌هایش
  Future<void> deleteTodo(int id) async {
    final x = await db;
    await x.delete('todos', where: 'parent_id = ?', whereArgs: [id]);
    await x.delete('todos', where: 'id = ?', whereArgs: [id]);
  }

  /// زیرتسک‌های چند کار: parentId → فهرست
  Future<Map<int, List<Todo>>> subtasksOf(List<int> parents) async {
    if (parents.isEmpty) return {};
    final r = await (await db).query('todos',
        where: 'parent_id IN (${List.filled(parents.length, '?').join(',')})',
        whereArgs: parents,
        orderBy: 'id');
    final out = <int, List<Todo>>{};
    for (final t in r.map(Todo.fromMap)) {
      out.putIfAbsent(t.parentId!, () => []).add(t);
    }
    return out;
  }

  /// آیا برای این روز نسخه‌ای از کار تکراری ساخته شده؟
  Future<bool> todoExists(String title, DateTime day) async {
    final s = DateTime(day.year, day.month, day.day);
    final r = await (await db).query('todos',
        columns: ['id'],
        where: 'title = ? AND parent_id IS NULL AND day >= ? AND day < ?',
        whereArgs: [
          title,
          s.toIso8601String(),
          s.add(const Duration(days: 1)).toIso8601String()
        ]);
    return r.isNotEmpty;
  }

  /// تعداد کارهای انجام‌شده/کل در هر روز از [from] به مدت [days]
  Future<List<(int, int)>> todoStats(DateTime from, int days) async {
    final f = DateTime(from.year, from.month, from.day);
    final r = await (await db).query('todos',
        columns: ['day', 'done'],
        where: 'parent_id IS NULL AND day >= ? AND day < ?',
        whereArgs: [
          f.toIso8601String(),
          f.add(Duration(days: days)).toIso8601String()
        ]);
    final out = List.generate(days, (_) => (0, 0));
    for (final m in r) {
      final d = DateTime.parse(m['day'] as String);
      final i = DateTime(d.year, d.month, d.day).difference(f).inDays;
      if (i < 0 || i >= days) continue;
      out[i] = (out[i].$1 + ((m['done'] as int) == 1 ? 1 : 0), out[i].$2 + 1);
    }
    return out;
  }

  // ---------- کیفیت روز (v11) ----------
  /// ۰=عالی، ۱=خوب، ۲=نه‌چندان، ۳=خسته
  Future<Map<String, int>> dayQualities(DateTime from, DateTime to) async {
    final r = await (await db).query('day_quality',
        where: 'day >= ? AND day <= ?', whereArgs: [dayKey(from), dayKey(to)]);
    return {for (final m in r) m['day'] as String: m['q'] as int};
  }

  Future<void> setDayQuality(DateTime day, int? q) async {
    final x = await db;
    if (q == null) {
      await x.delete('day_quality', where: 'day = ?', whereArgs: [dayKey(day)]);
    } else {
      await x.insert('day_quality', {'day': dayKey(day), 'q': q},
          conflictAlgorithm: ConflictAlgorithm.replace);
    }
  }

  // ---------- جیب کلیپ‌بورد ----------
  Future<List<Clip>> clips() async {
    final r =
        await (await db).query('clips', orderBy: 'pinned DESC, created DESC');
    return r.map(Clip.fromMap).toList();
  }

  Future<void> saveClip(Clip c) async {
    final x = await db;
    final map = c.toMap()..remove('id');
    if (c.id == null) {
      await x.insert('clips', map);
    } else {
      await x.update('clips', map, where: 'id = ?', whereArgs: [c.id]);
    }
  }

  Future<void> deleteClip(int id) async =>
      (await db).delete('clips', where: 'id = ?', whereArgs: [id]);

  // ---------- فایل‌های درس ----------
  Future<List<CourseFile>> filesOf(int courseId) async {
    final r = await (await db).query('course_files',
        where: 'course_id = ?', whereArgs: [courseId], orderBy: 'added DESC');
    return r.map(CourseFile.fromMap).toList();
  }

  Future<void> addFile(CourseFile f) async =>
      (await db).insert('course_files', f.toMap()..remove('id'));

  /// تغییر نام، انتقال به درس دیگر یا پوشه دیگر
  Future<void> updateFile(CourseFile f) async => (await db).update(
      'course_files', f.toMap()..remove('id'),
      where: 'id = ?', whereArgs: [f.id]);

  Future<void> deleteFileRow(int id) async =>
      (await db).delete('course_files', where: 'id = ?', whereArgs: [id]);

  // ---------- آمار مطالعه به تفکیک درس ----------
  /// خروجی: نام درس (یا «بدون درس») → دقیقه
  Future<List<(String, int, int?)>> studyByCourse(DateTime from) async {
    final r = await (await db).rawQuery('''
      SELECT c.name AS name, c.color AS color, SUM(s.minutes) AS m
      FROM study_sessions s LEFT JOIN courses c ON c.id = s.course_id
      WHERE s.start >= ? GROUP BY s.course_id ORDER BY m DESC''',
        [from.toIso8601String()]);
    return r
        .map((e) => (
              (e['name'] as String?) ?? 'بدون درس',
              (e['m'] as int?) ?? 0,
              e['color'] as int?
            ))
        .toList();
  }

  // ---------- بایگانی ترم ----------
  Future<void> setArchived(int termId, bool v) async {
    await (await db).update('terms', {'archived': v ? 1 : 0},
        where: 'id = ?', whereArgs: [termId]);
  }

  // ---------- همه فایل‌ها (مدیر فایل) ----------
  Future<List<(CourseFile, String)>> allFiles() async {
    final r = await (await db).rawQuery('''
      SELECT f.*, c.name AS course_name FROM course_files f
      JOIN courses c ON c.id = f.course_id ORDER BY f.added DESC''');
    return r
        .map((m) => (CourseFile.fromMap(m), m['course_name'] as String))
        .toList();
  }

  // ---------- عادت‌ها ----------
  Future<List<Habit>> habits() async {
    final r = await (await db).query('habits', orderBy: 'id');
    return r.map(Habit.fromMap).toList();
  }

  Future<void> saveHabit(Habit h) async {
    final x = await db;
    final map = h.toMap()..remove('id');
    if (h.id == null) {
      await x.insert('habits', map);
    } else {
      await x.update('habits', map, where: 'id = ?', whereArgs: [h.id]);
    }
  }

  Future<void> deleteHabit(int id) async {
    final x = await db;
    await x.delete('habit_logs', where: 'habit_id = ?', whereArgs: [id]);
    await x.delete('habits', where: 'id = ?', whereArgs: [id]);
  }

  /// روزهای انجام‌شده هر عادت (کلید روز)
  Future<Map<int, Set<String>>> habitLogs() async {
    final r = await (await db).query('habit_logs');
    final out = <int, Set<String>>{};
    for (final m in r) {
      out.putIfAbsent(m['habit_id'] as int, () => {}).add(m['day'] as String);
    }
    return out;
  }

  Future<void> toggleHabit(int habitId, String day, bool done) async {
    final x = await db;
    if (done) {
      await x.insert('habit_logs', {'habit_id': habitId, 'day': day},
          conflictAlgorithm: ConflictAlgorithm.ignore);
    } else {
      await x.delete('habit_logs',
          where: 'habit_id = ? AND day = ?', whereArgs: [habitId, day]);
    }
  }

  // ---------- دخل و خرج ----------
  Future<List<Expense>> expenses(DateTime from, DateTime to) async {
    final r = await (await db).query('expenses',
        where: 'date >= ? AND date < ?',
        whereArgs: [from.toIso8601String(), to.toIso8601String()],
        orderBy: 'date DESC, id DESC');
    return r.map(Expense.fromMap).toList();
  }

  Future<void> saveExpense(Expense e) async {
    final x = await db;
    final map = e.toMap()..remove('id');
    if (e.id == null) {
      await x.insert('expenses', map);
    } else {
      await x.update('expenses', map, where: 'id = ?', whereArgs: [e.id]);
    }
  }

  Future<void> deleteExpense(int id) async =>
      (await db).delete('expenses', where: 'id = ?', whereArgs: [id]);

  // ---------- نمره‌های چندتایی (v10) ----------
  Future<List<GradeEntry>> gradesOf(int courseId) async {
    final rows = await (await db).query('grade_entries',
        where: 'course_id = ?', whereArgs: [courseId], orderBy: 'date');
    return rows.map(GradeEntry.fromMap).toList();
  }

  Future<List<GradeEntry>> gradesOfTerm(int termId) async {
    final rows = await (await db).rawQuery(
        'SELECT g.* FROM grade_entries g JOIN courses c ON c.id = g.course_id '
        'WHERE c.term_id = ? ORDER BY g.date',
        [termId]);
    return rows.map(GradeEntry.fromMap).toList();
  }

  Future<void> saveGrade(GradeEntry g) async {
    final d = await db;
    final m = g.toMap();
    if (g.id == null) {
      m.remove('id');
      await d.insert('grade_entries', m);
    } else {
      await d.update('grade_entries', m, where: 'id = ?', whereArgs: [g.id]);
    }
  }

  Future<void> deleteGrade(int id) async =>
      (await db).delete('grade_entries', where: 'id = ?', whereArgs: [id]);

  Future<void> setCourseTarget(int courseId, double? target) async =>
      (await db).update('courses', {'target': target},
          where: 'id = ?', whereArgs: [courseId]);

  Future<double?> courseTarget(int courseId) async {
    final r = await (await db).query('courses',
        columns: ['target'], where: 'id = ?', whereArgs: [courseId]);
    return r.isEmpty ? null : (r.first['target'] as num?)?.toDouble();
  }

  /// تعداد غیبت‌ها از دفتر حضور و غیاب
  Future<int> absenceCount(int courseId) async {
    final r = await (await db).rawQuery(
        'SELECT COUNT(*) AS n FROM attendance WHERE course_id = ? AND status = 1',
        [courseId]);
    return (r.first['n'] as int?) ?? 0;
  }

  // ---------- آستانه هشدار غیبت (v11) ----------
  /// null = از تنظیم کلی آکادمی استفاده شود
  Future<int?> absWarn(int courseId) async {
    final r = await (await db).query('courses',
        columns: ['abs_warn'], where: 'id = ?', whereArgs: [courseId]);
    return r.isEmpty ? null : r.first['abs_warn'] as int?;
  }

  Future<void> setAbsWarn(int courseId, int? v) async =>
      (await db).update('courses', {'abs_warn': v},
          where: 'id = ?', whereArgs: [courseId]);

  // ---------- گزارش مرور لایتنر (v11) ----------
  Future<void> logReview(int cardId, bool correct) async =>
      (await db).insert('card_reviews', {
        'card_id': cardId,
        'day': dayKey(DateTime.now()),
        'correct': correct ? 1 : 0,
      });

  /// مرور هر روز از [from] به مدت [days]: (درست، کل)
  Future<List<(int, int)>> reviewsPerDay(DateTime from, int days) async {
    final f = DateTime(from.year, from.month, from.day);
    final r = await (await db).rawQuery(
        'SELECT day, SUM(correct) AS ok, COUNT(*) AS n FROM card_reviews '
        'WHERE day >= ? GROUP BY day',
        [dayKey(f)]);
    final out = List.generate(days, (_) => (0, 0));
    for (final m in r) {
      final p = (m['day'] as String).split('-').map(int.parse).toList();
      final i = DateTime(p[0], p[1], p[2]).difference(f).inDays;
      if (i >= 0 && i < days) {
        out[i] = ((m['ok'] as int?) ?? 0, (m['n'] as int?) ?? 0);
      }
    }
    return out;
  }

  /// همه روزهایی که مروری انجام شده (برای روزهای پیاپی)
  Future<Set<String>> reviewDays() async {
    final r = await (await db)
        .rawQuery('SELECT DISTINCT day FROM card_reviews ORDER BY day DESC LIMIT 400');
    return r.map((m) => m['day'] as String).toSet();
  }

  /// تعداد کارت‌های هر جعبه (همه دسته‌ها) و تعداد موعد امروز
  Future<(Map<int, int>, int)> boxCounts() async {
    final x = await db;
    final r = await x
        .rawQuery('SELECT box, COUNT(*) AS n FROM flashcards GROUP BY box');
    final n = DateTime.now();
    final end = DateTime(n.year, n.month, n.day, 23, 59, 59).toIso8601String();
    final due = Sqflite.firstIntValue(await x.rawQuery(
            'SELECT COUNT(*) FROM flashcards WHERE due IS NULL OR due <= ?',
            [end])) ??
        0;
    return ({for (final m in r) m['box'] as int: m['n'] as int}, due);
  }

  /// وقتی تعداد جعبه کم شود، کارت‌های جعبه‌های حذف‌شده به آخرین جعبه می‌روند
  Future<void> clampBoxes(int last) async => (await db)
      .update('flashcards', {'box': last}, where: 'box > ?', whereArgs: [last]);

  // ---------- هزینه‌های ثابت ماه (v11) ----------
  Future<List<FixedCost>> fixedCosts() async {
    final r = await (await db).query('fixed_costs', orderBy: 'day, id');
    return r.map(FixedCost.fromMap).toList();
  }

  Future<void> saveFixedCost(FixedCost f) async {
    final x = await db;
    final map = f.toMap()..remove('id');
    if (f.id == null) {
      await x.insert('fixed_costs', map);
    } else {
      await x.update('fixed_costs', map, where: 'id = ?', whereArgs: [f.id]);
    }
    onChanged?.call(); // یادآورها دوباره تنظیم شوند
  }

  Future<void> deleteFixedCost(int id) async {
    await (await db).delete('fixed_costs', where: 'id = ?', whereArgs: [id]);
    onChanged?.call();
  }

  // ---------- هدف پس‌انداز (v11) ----------
  Future<List<SavingsGoal>> savingsGoals() async {
    final r = await (await db).query('savings_goals', orderBy: 'id');
    return r.map(SavingsGoal.fromMap).toList();
  }

  Future<void> saveSavingsGoal(SavingsGoal g) async {
    final x = await db;
    final map = g.toMap()..remove('id');
    if (g.id == null) {
      await x.insert('savings_goals', map);
    } else {
      await x.update('savings_goals', map, where: 'id = ?', whereArgs: [g.id]);
    }
  }

  Future<void> deleteSavingsGoal(int id) async =>
      (await db).delete('savings_goals', where: 'id = ?', whereArgs: [id]);
}
