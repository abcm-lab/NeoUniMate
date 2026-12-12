// مدل‌های داده مرحله ۱: ترم، درس، جلسه هفتگی کلاس

class Term {
  final int? id;
  final String name; // مثلاً «ترم اول»
  final String? description; // مثلاً «کاردانی نرم‌افزار»
  final String? field; // رشته
  final String? degree; // مقطع
  final DateTime? startDate; // اختیاری
  final DateTime? endDate; // اختیاری
  final bool isActive; // ترم جاری
  final bool archived; // ترم تمام‌شده و بایگانی‌شده

  Term({
    this.id,
    required this.name,
    this.description,
    this.field,
    this.degree,
    this.startDate,
    this.endDate,
    this.isActive = false,
    this.archived = false,
  });

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'description': description,
        'field': field,
        'degree': degree,
        'start_date': startDate?.toIso8601String(),
        'end_date': endDate?.toIso8601String(),
        'is_active': isActive ? 1 : 0,
        'archived': archived ? 1 : 0,
      };

  factory Term.fromMap(Map<String, Object?> m) => Term(
        id: m['id'] as int?,
        name: m['name'] as String,
        description: m['description'] as String?,
        field: m['field'] as String?,
        degree: m['degree'] as String?,
        startDate: _date(m['start_date']),
        endDate: _date(m['end_date']),
        isActive: (m['is_active'] as int? ?? 0) == 1,
        archived: (m['archived'] as int? ?? 0) == 1,
      );
}

class Course {
  final int? id;
  final int termId;
  final String name;
  final String? code;
  final int units; // تعداد واحد
  final String? teacher;
  final String? teacherContact; // ایمیل / شماره / ...
  final String? book; // نام کتاب
  final int color; // رنگ کارت درس
  final double? grade; // نمره نهایی از ۲۰
  final int absences; // تعداد غیبت
  final int maxAbsences; // حد مجاز غیبت

  Course({
    this.id,
    required this.termId,
    required this.name,
    this.code,
    this.units = 0,
    this.teacher,
    this.teacherContact,
    this.book,
    this.color = 0xFF3F51B5,
    this.grade,
    this.absences = 0,
    this.maxAbsences = 3,
  });

  Map<String, Object?> toMap() => {
        'id': id,
        'term_id': termId,
        'name': name,
        'code': code,
        'units': units,
        'teacher': teacher,
        'teacher_contact': teacherContact,
        'book': book,
        'color': color,
        'grade': grade,
        'absences': absences,
        'max_absences': maxAbsences,
      };

  factory Course.fromMap(Map<String, Object?> m) => Course(
        id: m['id'] as int?,
        termId: m['term_id'] as int,
        name: m['name'] as String,
        code: m['code'] as String?,
        units: m['units'] as int? ?? 0,
        teacher: m['teacher'] as String?,
        teacherContact: m['teacher_contact'] as String?,
        book: m['book'] as String?,
        color: m['color'] as int? ?? 0xFF3F51B5,
        grade: (m['grade'] as num?)?.toDouble(),
        absences: m['absences'] as int? ?? 0,
        maxAbsences: m['max_absences'] as int? ?? 3,
      );

  Course copyWith({
    String? name,
    double? grade,
    bool clearGrade = false,
    int? absences,
    int? maxAbsences,
  }) =>
      Course(
        id: id,
        termId: termId,
        name: name ?? this.name,
        code: code,
        units: units,
        teacher: teacher,
        teacherContact: teacherContact,
        book: book,
        color: color,
        grade: clearGrade ? null : (grade ?? this.grade),
        absences: absences ?? this.absences,
        maxAbsences: maxAbsences ?? this.maxAbsences,
      );
}

/// یک جلسه ثابت در هفته (مثلاً دوشنبه ۸:۰۰ تا ۱۰:۰۰)
class ClassSession {
  final int? id;
  final int courseId;
  final int weekday; // ۰=شنبه ... ۶=جمعه
  final int startMin; // دقیقه از نیمه‌شب
  final int endMin;
  final int weekParity; // ۰=هر هفته، ۱=هفته‌های فرد، ۲=هفته‌های زوج (چرخشی)

  ClassSession({
    this.id,
    required this.courseId,
    required this.weekday,
    required this.startMin,
    required this.endMin,
    this.weekParity = 0,
  });

  Map<String, Object?> toMap() => {
        'id': id,
        'course_id': courseId,
        'weekday': weekday,
        'start_min': startMin,
        'end_min': endMin,
        'week_parity': weekParity,
      };

  factory ClassSession.fromMap(Map<String, Object?> m) => ClassSession(
        id: m['id'] as int?,
        courseId: m['course_id'] as int,
        weekday: m['weekday'] as int,
        startMin: m['start_min'] as int,
        endMin: m['end_min'] as int,
        weekParity: m['week_parity'] as int? ?? 0,
      );
}

/// جلسه + درسش، برای نمایش در برنامه و داشبورد
class SessionView {
  final ClassSession session;
  final Course course;
  SessionView(this.session, this.course);
}

DateTime? _date(Object? v) => v == null ? null : DateTime.tryParse(v as String);

/// تکلیف / پروژه با مهلت
class Assignment {
  final int? id;
  final int courseId;
  final String title;
  final String? details;
  final DateTime deadline;
  final int priority; // ۰=کم، ۱=متوسط، ۲=زیاد
  final bool done;

  Assignment({
    this.id,
    required this.courseId,
    required this.title,
    this.details,
    required this.deadline,
    this.priority = 1,
    this.done = false,
  });

  Map<String, Object?> toMap() => {
        'id': id,
        'course_id': courseId,
        'title': title,
        'details': details,
        'deadline': deadline.toIso8601String(),
        'priority': priority,
        'done': done ? 1 : 0,
      };

  factory Assignment.fromMap(Map<String, Object?> m) => Assignment(
        id: m['id'] as int?,
        courseId: m['course_id'] as int,
        title: m['title'] as String,
        details: m['details'] as String?,
        deadline: DateTime.parse(m['deadline'] as String),
        priority: m['priority'] as int? ?? 1,
        done: (m['done'] as int? ?? 0) == 1,
      );

  Assignment copyWith({bool? done}) => Assignment(
        id: id,
        courseId: courseId,
        title: title,
        details: details,
        deadline: deadline,
        priority: priority,
        done: done ?? this.done,
      );
}

/// امتحان (میان‌ترم، پایان‌ترم، کوییز، ...)
class Exam {
  final int? id;
  final int courseId;
  final String type;
  final DateTime date; // تاریخ و ساعت
  final String? topics; // مباحث
  final String? place;

  Exam({
    this.id,
    required this.courseId,
    required this.type,
    required this.date,
    this.topics,
    this.place,
  });

  Map<String, Object?> toMap() => {
        'id': id,
        'course_id': courseId,
        'type': type,
        'date': date.toIso8601String(),
        'topics': topics,
        'place': place,
      };

  factory Exam.fromMap(Map<String, Object?> m) => Exam(
        id: m['id'] as int?,
        courseId: m['course_id'] as int,
        type: m['type'] as String,
        date: DateTime.parse(m['date'] as String),
        topics: m['topics'] as String?,
        place: m['place'] as String?,
      );
}

/// یک مورد با درسش (برای فهرست‌ها)
class WithCourse<T> {
  final T item;
  final Course course;
  WithCourse(this.item, this.course);
}

/// یادداشت
class Note {
  final int? id;
  final String title;
  final String body;
  final String folder; // پوشه (خالی = بدون پوشه)
  final List<String> tags;
  final int color; // ۰ = بی‌رنگ، بقیه اندیس رنگ
  final bool pinned;
  final int? courseId; // اتصال اختیاری به درس
  final DateTime updated;

  Note({
    this.id,
    required this.title,
    required this.body,
    this.folder = '',
    this.tags = const [],
    this.color = 0,
    this.pinned = false,
    this.courseId,
    required this.updated,
  });

  Map<String, Object?> toMap() => {
        'id': id,
        'title': title,
        'body': body,
        'folder': folder,
        'tags': tags.join(','),
        'color': color,
        'pinned': pinned ? 1 : 0,
        'course_id': courseId,
        'updated': updated.toIso8601String(),
      };

  factory Note.fromMap(Map<String, Object?> m) => Note(
        id: m['id'] as int?,
        title: m['title'] as String? ?? '',
        body: m['body'] as String? ?? '',
        folder: m['folder'] as String? ?? '',
        tags: ((m['tags'] as String?) ?? '')
            .split(',')
            .where((t) => t.trim().isNotEmpty)
            .toList(),
        color: m['color'] as int? ?? 0,
        pinned: (m['pinned'] as int? ?? 0) == 1,
        courseId: m['course_id'] as int?,
        updated: DateTime.parse(m['updated'] as String),
      );

  Note copyWith({bool? pinned}) => Note(
        id: id,
        title: title,
        body: body,
        folder: folder,
        tags: tags,
        color: color,
        pinned: pinned ?? this.pinned,
        courseId: courseId,
        updated: updated,
      );
}

/// دسته فلش‌کارت
class Deck {
  final int? id;
  final String name;
  final int? courseId;
  final int total; // تعداد کارت‌ها (فقط هنگام خواندن)
  final int known; // تعداد کارت‌های بلد

  Deck(
      {this.id,
      required this.name,
      this.courseId,
      this.total = 0,
      this.known = 0});

  Map<String, Object?> toMap() =>
      {'id': id, 'name': name, 'course_id': courseId};

  factory Deck.fromMap(Map<String, Object?> m) => Deck(
        id: m['id'] as int?,
        name: m['name'] as String,
        courseId: m['course_id'] as int?,
        total: m['total'] as int? ?? 0,
        known: m['known'] as int? ?? 0,
      );
}

/// یک فلش‌کارت (رو و پشت)
class Flashcard {
  final int? id;
  final int deckId;
  final String front;
  final String back;
  final int box; // جعبه لایتنر ۰ تا ۴؛ ۴ یعنی بلدم

  Flashcard(
      {this.id,
      required this.deckId,
      required this.front,
      required this.back,
      this.box = 0});

  Map<String, Object?> toMap() =>
      {'id': id, 'deck_id': deckId, 'front': front, 'back': back, 'box': box};

  factory Flashcard.fromMap(Map<String, Object?> m) => Flashcard(
        id: m['id'] as int?,
        deckId: m['deck_id'] as int,
        front: m['front'] as String,
        back: m['back'] as String,
        box: m['box'] as int? ?? 0,
      );

  Flashcard withBox(int b) =>
      Flashcard(id: id, deckId: deckId, front: front, back: back, box: b);
}

/// یک جلسه در دفتر حضور و غیاب
class Attendance {
  final int? id;
  final int courseId;
  final DateTime date;
  final int status; // ۰=حاضر، ۱=غایب، ۲=تأخیر
  final String note;

  Attendance(
      {this.id,
      required this.courseId,
      required this.date,
      required this.status,
      this.note = ''});

  static const labels = ['حاضر', 'غایب', 'تأخیر'];

  Map<String, Object?> toMap() => {
        'id': id,
        'course_id': courseId,
        'date': date.toIso8601String(),
        'status': status,
        'note': note,
      };

  factory Attendance.fromMap(Map<String, Object?> m) => Attendance(
        id: m['id'] as int?,
        courseId: m['course_id'] as int,
        date: DateTime.parse(m['date'] as String),
        status: m['status'] as int,
        note: m['note'] as String? ?? '',
      );
}

/// لینک مربوط به درس (سامانه، گروه، درایو...)
class CourseLink {
  final int? id;
  final int courseId;
  final String title;
  final String url;

  CourseLink(
      {this.id,
      required this.courseId,
      required this.title,
      required this.url});

  Map<String, Object?> toMap() =>
      {'id': id, 'course_id': courseId, 'title': title, 'url': url};

  factory CourseLink.fromMap(Map<String, Object?> m) => CourseLink(
        id: m['id'] as int?,
        courseId: m['course_id'] as int,
        title: m['title'] as String,
        url: m['url'] as String,
      );
}

/// قطعه کد
class Snippet {
  final int? id;
  final String title;
  final String lang;
  final String code;
  final DateTime updated;

  Snippet(
      {this.id,
      required this.title,
      required this.lang,
      required this.code,
      required this.updated});

  Map<String, Object?> toMap() => {
        'id': id,
        'title': title,
        'lang': lang,
        'code': code,
        'updated': updated.toIso8601String(),
      };

  factory Snippet.fromMap(Map<String, Object?> m) => Snippet(
        id: m['id'] as int?,
        title: m['title'] as String,
        lang: m['lang'] as String,
        code: m['code'] as String,
        updated: DateTime.parse(m['updated'] as String),
      );
}

/// کار شخصی روزانه (جدا از تکالیف درس)
class Todo {
  /// قواعد تکرار هوشمند: '' بدون تکرار، daily هر روز،
  /// three سه روز در هفته (شنبه/دوشنبه/چهارشنبه)، weekend آخر هفته (پنجشنبه/جمعه)
  static const repeats = ['', 'daily', 'three', 'weekend'];
  static const repeatLabels = ['بدون تکرار', 'هر روز', '۳ روز در هفته', 'آخر هفته'];

  final int? id;
  final String title;
  final bool done;
  final DateTime day; // روزی که کار برای آن است
  final DateTime created;
  final int priority; // ۰=عادی، ۱=متوسط، ۲=بالا
  final int? parentId; // اگر زیرتسک باشد، شناسه کار اصلی
  final String repeat; // یکی از [repeats]

  Todo(
      {this.id,
      required this.title,
      this.done = false,
      required this.day,
      required this.created,
      this.priority = 0,
      this.parentId,
      this.repeat = ''});

  Todo copyWith(
          {bool? done,
          String? title,
          DateTime? day,
          int? priority,
          String? repeat}) =>
      Todo(
          id: id,
          title: title ?? this.title,
          done: done ?? this.done,
          day: day ?? this.day,
          created: created,
          priority: priority ?? this.priority,
          parentId: parentId,
          repeat: repeat ?? this.repeat);

  Map<String, Object?> toMap() => {
        'id': id,
        'title': title,
        'done': done ? 1 : 0,
        'day': day.toIso8601String(),
        'created': created.toIso8601String(),
        'priority': priority,
        'parent_id': parentId,
        'repeat': repeat,
      };

  factory Todo.fromMap(Map<String, Object?> m) => Todo(
        id: m['id'] as int?,
        title: m['title'] as String,
        done: (m['done'] as int) == 1,
        day: DateTime.parse(m['day'] as String),
        created: DateTime.parse(m['created'] as String),
        priority: m['priority'] as int? ?? 0,
        parentId: m['parent_id'] as int?,
        repeat: m['repeat'] as String? ?? '',
      );
}

/// متن ذخیره‌شده در جیب کلیپ‌بورد
class Clip {
  final int? id;
  final String text;
  final bool pinned;
  final DateTime created;

  Clip(
      {this.id,
      required this.text,
      this.pinned = false,
      required this.created});

  Map<String, Object?> toMap() => {
        'id': id,
        'text': text,
        'pinned': pinned ? 1 : 0,
        'created': created.toIso8601String(),
      };

  factory Clip.fromMap(Map<String, Object?> m) => Clip(
        id: m['id'] as int?,
        text: m['text'] as String,
        pinned: (m['pinned'] as int) == 1,
        created: DateTime.parse(m['created'] as String),
      );
}

/// فایل پیوست درس (خود فایل در پوشه برنامه کپی می‌شود)
class CourseFile {
  final int? id;
  final int courseId;
  final String name; // نام اصلی فایل
  final String path; // مسیر نسخه کپی‌شده
  final int size; // بایت
  final DateTime added;
  final String folder; // پوشه داخلی (خالی = ریشه)

  CourseFile(
      {this.id,
      required this.courseId,
      required this.name,
      required this.path,
      required this.size,
      required this.added,
      this.folder = ''});

  CourseFile copyWith({String? name, int? courseId, String? folder}) =>
      CourseFile(
          id: id,
          courseId: courseId ?? this.courseId,
          name: name ?? this.name,
          path: path,
          size: size,
          added: added,
          folder: folder ?? this.folder);

  String get ext {
    final i = name.lastIndexOf('.');
    return i < 0 ? '' : name.substring(i + 1).toLowerCase();
  }

  Map<String, Object?> toMap() => {
        'id': id,
        'course_id': courseId,
        'name': name,
        'path': path,
        'size': size,
        'added': added.toIso8601String(),
        'folder': folder,
      };

  factory CourseFile.fromMap(Map<String, Object?> m) => CourseFile(
        id: m['id'] as int?,
        courseId: m['course_id'] as int,
        name: m['name'] as String,
        path: m['path'] as String,
        size: m['size'] as int? ?? 0,
        added: DateTime.parse(m['added'] as String),
        folder: m['folder'] as String? ?? '',
      );
}

/// عادت (مثلاً «۳۰ دقیقه مطالعه»، «ورزش»)
class Habit {
  /// تکرار عادت: ۰ هر روز، ۱ سه روز در هفته، ۲ آخر هفته
  static const freqLabels = ['هر روز', '۳ روز در هفته', 'آخر هفته'];

  final int? id;
  final String name;
  final int color; // اندیس در palette
  final DateTime created;
  final int freq;

  Habit(
      {this.id,
      required this.name,
      this.color = 0,
      required this.created,
      this.freq = 0});

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'color': color,
        'created': created.toIso8601String(),
        'freq': freq,
      };

  factory Habit.fromMap(Map<String, Object?> m) => Habit(
        id: m['id'] as int?,
        name: m['name'] as String,
        color: m['color'] as int? ?? 0,
        created: DateTime.parse(m['created'] as String),
        freq: m['freq'] as int? ?? 0,
      );
}

/// کلید روز به شکل 2026-12-06 (برای ثبت عادت‌ها)
String dayKey(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// دخل و خرج
class Expense {
  final int? id;
  final String title;
  final int amount; // تومان
  final bool income; // true = درآمد، false = هزینه
  final String category;
  final DateTime date;

  Expense(
      {this.id,
      required this.title,
      required this.amount,
      this.income = false,
      this.category = 'سایر',
      required this.date});

  Map<String, Object?> toMap() => {
        'id': id,
        'title': title,
        'amount': amount,
        'income': income ? 1 : 0,
        'category': category,
        'date': date.toIso8601String(),
      };

  factory Expense.fromMap(Map<String, Object?> m) => Expense(
        id: m['id'] as int?,
        title: m['title'] as String,
        amount: m['amount'] as int,
        income: (m['income'] as int? ?? 0) == 1,
        category: m['category'] as String? ?? 'سایر',
        date: DateTime.parse(m['date'] as String),
      );
}


/// یک نمره ثبت‌شده برای درس (کوییز، میان‌ترم، عملی، کلاسی، پایانی، ...)
class GradeEntry {
  static const kinds = [
    'کوییز',
    'کلاسی',
    'میان‌ترم',
    'عملی',
    'پروژه',
    'تکلیف',
    'پایان‌ترم',
    'سایر',
  ];

  final int? id;
  final int courseId;
  final String title;
  final String kind;
  final double score;
  final double maxScore;
  final double weight; // ضریب در محاسبه نمره
  final DateTime date;

  GradeEntry({
    this.id,
    required this.courseId,
    this.title = '',
    required this.kind,
    required this.score,
    this.maxScore = 20,
    this.weight = 1,
    required this.date,
  });

  /// نمره تبدیل‌شده به مقیاس ۲۰
  double get on20 => maxScore <= 0 ? 0 : score / maxScore * 20;

  Map<String, Object?> toMap() => {
        'id': id,
        'course_id': courseId,
        'title': title,
        'kind': kind,
        'score': score,
        'max_score': maxScore,
        'weight': weight,
        'date': date.toIso8601String(),
      };

  factory GradeEntry.fromMap(Map<String, Object?> m) => GradeEntry(
        id: m['id'] as int?,
        courseId: m['course_id'] as int,
        title: m['title'] as String? ?? '',
        kind: m['kind'] as String? ?? 'سایر',
        score: (m['score'] as num).toDouble(),
        maxScore: (m['max_score'] as num?)?.toDouble() ?? 20,
        weight: (m['weight'] as num?)?.toDouble() ?? 1,
        date: DateTime.parse(m['date'] as String),
      );
}

/// میانگین وزنی نمره‌های یک درس (از ۲۰)؛ اگر نمره‌ای نباشد null
double? gradeAverage(List<GradeEntry> g) {
  final w = g.fold<double>(0, (s, e) => s + e.weight);
  if (g.isEmpty || w <= 0) return null;
  return g.fold<double>(0, (s, e) => s + e.on20 * e.weight) / w;
}


/// هزینه ثابت ماهانه (خوابگاه، اینترنت، اشتراک...) با یادآور
class FixedCost {
  final int? id;
  final String title;
  final int amount; // تومان
  final int day; // روز ماه شمسی (۱ تا ۳۰)
  final String category;
  final bool remind; // یادآور صبح همان روز
  final String paidMonth; // مثلاً 1405-09 یعنی این ماه پرداخت شده

  FixedCost(
      {this.id,
      required this.title,
      required this.amount,
      this.day = 1,
      this.category = 'قبض',
      this.remind = true,
      this.paidMonth = ''});

  FixedCost copyWith({String? paidMonth}) => FixedCost(
      id: id,
      title: title,
      amount: amount,
      day: day,
      category: category,
      remind: remind,
      paidMonth: paidMonth ?? this.paidMonth);

  Map<String, Object?> toMap() => {
        'id': id,
        'title': title,
        'amount': amount,
        'day': day,
        'category': category,
        'remind': remind ? 1 : 0,
        'paid_month': paidMonth,
      };

  factory FixedCost.fromMap(Map<String, Object?> m) => FixedCost(
        id: m['id'] as int?,
        title: m['title'] as String,
        amount: m['amount'] as int,
        day: m['day'] as int? ?? 1,
        category: m['category'] as String? ?? 'قبض',
        remind: (m['remind'] as int? ?? 1) == 1,
        paidMonth: m['paid_month'] as String? ?? '',
      );
}

/// هدف پس‌انداز (مثلاً «لپ‌تاپ»)
class SavingsGoal {
  final int? id;
  final String title;
  final int target;
  final int saved;
  final DateTime created;

  SavingsGoal(
      {this.id,
      required this.title,
      required this.target,
      this.saved = 0,
      required this.created});

  SavingsGoal copyWith({int? saved}) => SavingsGoal(
      id: id,
      title: title,
      target: target,
      saved: saved ?? this.saved,
      created: created);

  Map<String, Object?> toMap() => {
        'id': id,
        'title': title,
        'target': target,
        'saved': saved,
        'created': created.toIso8601String(),
      };

  factory SavingsGoal.fromMap(Map<String, Object?> m) => SavingsGoal(
        id: m['id'] as int?,
        title: m['title'] as String,
        target: m['target'] as int,
        saved: m['saved'] as int? ?? 0,
        created: DateTime.parse(m['created'] as String),
      );
}
