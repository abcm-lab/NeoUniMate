// داده‌های «مرجع سریع» کدنویسی (فقط داده، بدون رابط کاربری)

/// یک مورد مرجع: عنوان، نحو (syntax)، توضیح فارسی و مثال کوتاه
class RefEntry {
  final String title;
  final String syntax;
  final String desc;
  final String example;
  const RefEntry(this.title, this.syntax, this.desc, this.example);
}

/// یک زبان/موضوع مرجع
class RefSection {
  final String name;
  final List<RefEntry> items;
  const RefSection(this.name, this.items);
}

const _python = RefSection('Python', [
  RefEntry('چاپ', 'print(value, end="\\n")', 'نمایش مقدار در خروجی.', 'print("Hi", 5)'),
  RefEntry('ورودی', 'input(prompt)', 'خواندن یک خط متن از کاربر (همیشه رشته).', 'n = int(input("n: "))'),
  RefEntry('متغیر و نوع', 'x = 5; type(x)', 'متغیر نیاز به اعلان نوع ندارد.', 'type(3.5)  # float'),
  RefEntry('شرط', 'if c:\n    ...\nelif d:\n    ...\nelse:\n    ...', 'اجرای شرطی؛ تورفتگی مهم است.', 'if x > 0:\n    print("+")'),
  RefEntry('حلقه for', 'for i in range(start, stop, step):', 'تکرار روی دنباله یا بازه.', 'for i in range(3):\n    print(i)'),
  RefEntry('حلقه while', 'while cond:', 'تکرار تا وقتی شرط درست است.', 'while n > 0:\n    n -= 1'),
  RefEntry('تابع', 'def name(a, b=0):\n    return a + b', 'تعریف تابع با پارامتر پیش‌فرض.', 'def sq(x): return x * x'),
  RefEntry('لیست', 'a = [1, 2]; a.append(3)', 'آرایه پویا و قابل تغییر.', 'a[-1]  # آخرین عضو'),
  RefEntry('برش (slice)', 'a[start:stop:step]', 'گرفتن بخشی از لیست یا رشته.', '"hello"[::-1]  # olleh'),
  RefEntry('دیکشنری', 'd = {"k": v}; d.get("k")', 'نگاشت کلید به مقدار.', 'for k, v in d.items(): ...'),
  RefEntry('مجموعه', 's = {1, 2}; s.add(3)', 'مجموعه بدون تکرار.', 'set([1, 1, 2])  # {1, 2}'),
  RefEntry('تاپل', 't = (1, 2)', 'لیست غیرقابل تغییر.', 'x, y = t'),
  RefEntry('List comprehension', '[expr for x in it if cond]', 'ساخت لیست در یک خط.', '[i*i for i in range(5)]'),
  RefEntry('f-string', 'f"{var:.2f}"', 'قالب‌بندی رشته با متغیرها.', 'f"سن: {age}"'),
  RefEntry('lambda', 'lambda args: expr', 'تابع کوچک بی‌نام.', 'sorted(a, key=lambda x: -x)'),
  RefEntry('try/except', 'try:\n    ...\nexcept E as e:\n    ...', 'مدیریت خطا.', 'try: int("x")\nexcept ValueError: pass'),
  RefEntry('کلاس', 'class A:\n    def __init__(self, x):\n        self.x = x', 'تعریف کلاس و سازنده.', 'a = A(3); a.x'),
  RefEntry('فایل', 'with open(p, "r", encoding="utf-8") as f:', 'خواندن/نوشتن فایل با بستن خودکار.', 'text = f.read()'),
  RefEntry('import', 'import math\nfrom os import path', 'وارد کردن ماژول.', 'math.sqrt(16)'),
  RefEntry('enumerate / zip', 'enumerate(it), zip(a, b)', 'شمارنده همراه عضو / جفت کردن دو لیست.', 'for i, v in enumerate(a): ...'),
]);

const _js = RefSection('JavaScript', [
  RefEntry('متغیر', 'let x = 1; const y = 2;', 'let قابل تغییر، const ثابت. var قدیمی است.', 'const PI = 3.14;'),
  RefEntry('چاپ در کنسول', 'console.log(v)', 'نمایش مقدار برای اشکال‌زدایی.', 'console.log("hi", x);'),
  RefEntry('شرط', 'if (c) {...} else {...}', 'اجرای شرطی.', 'if (x > 0) alert("+");'),
  RefEntry('عملگر سه‌تایی', 'c ? a : b', 'شرط کوتاه در یک عبارت.', 'const s = n % 2 ? "فرد" : "زوج";'),
  RefEntry('حلقه for', 'for (let i = 0; i < n; i++) {}', 'حلقه کلاسیک.', 'for (const v of arr) {}'),
  RefEntry('تابع', 'function f(a, b = 0) { return a + b; }', 'تعریف تابع.', 'f(2, 3) // 5'),
  RefEntry('تابع پیکانی', 'const f = (x) => x * 2;', 'نحو کوتاه تابع.', '[1,2].map(x => x * 2)'),
  RefEntry('آرایه', 'arr.push(v); arr.length', 'لیست مقادیر.', 'arr.includes(3)'),
  RefEntry('map/filter/reduce', 'arr.map(f).filter(g).reduce(h, init)', 'پردازش تابعی آرایه.', '[1,2,3].reduce((s,x)=>s+x, 0)'),
  RefEntry('شیء', 'const o = { k: v };', 'مجموعه کلید و مقدار.', 'o.k; o["k"]'),
  RefEntry('Destructuring', 'const {a, b} = o; const [x, y] = arr;', 'بیرون کشیدن مقادیر.', 'const [first] = arr;'),
  RefEntry('Spread', '[...a, ...b], {...o}', 'باز کردن آرایه/شیء.', 'const c = {...o, x: 1};'),
  RefEntry('Template string', '`text \${expr}`', 'رشته با جای‌گذاری.', '`سلام \${name}`'),
  RefEntry('مقایسه', 'a === b', 'مقایسه سخت‌گیرانه (نوع و مقدار). از == پرهیز کنید.', '"1" === 1 // false'),
  RefEntry('DOM', 'document.querySelector(sel)', 'گرفتن یک عنصر صفحه.', 'el.textContent = "Hi";'),
  RefEntry('رویداد', 'el.addEventListener("click", fn)', 'واکنش به کلیک و ...', 'btn.onclick = () => alert(1);'),
  RefEntry('JSON', 'JSON.stringify(o); JSON.parse(s)', 'تبدیل شیء به متن و برعکس.', 'JSON.parse("[1,2]")'),
  RefEntry('Promise / async', 'async function f() { await p; }', 'کار ناهمگام.', 'const r = await fetch(url);'),
  RefEntry('try/catch', 'try {...} catch (e) {...}', 'مدیریت خطا.', 'try { JSON.parse(s) } catch(e) {}'),
  RefEntry('کلاس', 'class A { constructor(x) { this.x = x; } }', 'تعریف کلاس.', 'new A(5).x'),
  RefEntry('setTimeout', 'setTimeout(fn, ms)', 'اجرای تابع پس از تأخیر.', 'setTimeout(() => log(1), 1000);'),
]);

const _html = RefSection('HTML', [
  RefEntry('اسکلت صفحه', '<!DOCTYPE html>\n<html><head></head><body></body></html>', 'ساختار پایه هر صفحه.', '<html lang="fa" dir="rtl">'),
  RefEntry('meta', '<meta charset="utf-8">\n<meta name="viewport" content="width=device-width, initial-scale=1">', 'کدگذاری و نمایش درست در موبایل.', ''),
  RefEntry('عنوان‌ها', '<h1>...</h1> تا <h6>', 'سرتیترها از بزرگ به کوچک.', '<h2>فصل ۱</h2>'),
  RefEntry('پاراگراف', '<p>متن</p>', 'یک بند متن.', '<p>سلام <b>دنیا</b></p>'),
  RefEntry('پیوند', '<a href="url" target="_blank">متن</a>', 'لینک به صفحه دیگر.', '<a href="#top">بالا</a>'),
  RefEntry('تصویر', '<img src="a.png" alt="توضیح">', 'نمایش عکس؛ alt برای دسترس‌پذیری.', '<img src="logo.png" width="64">'),
  RefEntry('فهرست', '<ul><li>...</li></ul>\n<ol><li>...</li></ol>', 'فهرست نقطه‌ای / شماره‌دار.', '<ol><li>اول</li></ol>'),
  RefEntry('جدول', '<table><tr><th>..</th></tr><tr><td>..</td></tr></table>', 'داده جدولی.', '<td colspan="2">'),
  RefEntry('فرم', '<form action="/" method="post">...</form>', 'ارسال داده.', '<form onsubmit="return false">'),
  RefEntry('input', '<input type="text|number|email|checkbox" name="n">', 'فیلد ورودی.', '<input type="email" required>'),
  RefEntry('دکمه', '<button type="button">متن</button>', 'دکمه قابل کلیک.', '<button onclick="f()">برو</button>'),
  RefEntry('div و span', '<div>بلوکی</div> <span>درون‌خطی</span>', 'ظرف‌های عمومی.', '<span class="red">!</span>'),
  RefEntry('معنایی', '<header> <nav> <main> <section> <footer>', 'تگ‌های معنادار برای ساختار.', '<main>...</main>'),
  RefEntry('class و id', 'class="a b" id="unique"', 'نام برای CSS و JS.', '<div id="box" class="card">'),
  RefEntry('script و style', '<script src="a.js"></script>\n<link rel="stylesheet" href="a.css">', 'افزودن JS و CSS.', '<style>p{color:red}</style>'),
  RefEntry('کامنت', '<!-- توضیح -->', 'یادداشتی که نمایش داده نمی‌شود.', ''),
]);

const _css = RefSection('CSS', [
  RefEntry('انتخابگرها', 'p, .cls, #id, a:hover, ul > li', 'انتخاب عنصر، کلاس، شناسه، حالت، فرزند.', '.card p { margin: 0; }'),
  RefEntry('رنگ', 'color: #333; background: rgb(0 0 0 / .5);', 'رنگ متن و پس‌زمینه.', 'color: tomato;'),
  RefEntry('مدل جعبه', 'margin, border, padding, width', 'فاصله بیرون، حاشیه، فاصله درون.', 'padding: 8px 16px;'),
  RefEntry('box-sizing', '* { box-sizing: border-box; }', 'عرض شامل padding و border شود.', ''),
  RefEntry('فونت', 'font: 700 16px/1.5 sans-serif;', 'وزن، اندازه، ارتفاع خط، خانواده.', 'font-size: 1.2rem;'),
  RefEntry('Flexbox', 'display: flex; justify-content; align-items; gap;', 'چیدمان یک‌بعدی ردیف/ستون.', 'display:flex; gap:8px;'),
  RefEntry('Grid', 'display: grid; grid-template-columns: repeat(3, 1fr);', 'چیدمان دوبعدی.', 'grid-gap: 12px;'),
  RefEntry('position', 'position: relative | absolute | fixed | sticky;', 'نحوه قرارگیری عنصر.', 'position:absolute; top:0;'),
  RefEntry('display', 'display: block | inline | inline-block | none;', 'نوع نمایش؛ none یعنی پنهان.', ''),
  RefEntry('واحدها', 'px, %, em, rem, vw, vh', 'rem نسبت به فونت ریشه، vw درصد عرض صفحه.', 'width: 50vw;'),
  RefEntry('گوشه گرد و سایه', 'border-radius: 12px; box-shadow: 0 4px 12px #0003;', 'زیبایی کارت‌ها.', ''),
  RefEntry('transition', 'transition: all .3s ease;', 'تغییر نرم ویژگی‌ها.', 'a:hover { opacity: .7; }'),
  RefEntry('Media query', '@media (max-width: 600px) { ... }', 'طراحی واکنش‌گرا برای موبایل.', ''),
  RefEntry('متغیر CSS', ':root { --main: #66f; } color: var(--main);', 'مقدار قابل استفاده مجدد.', ''),
  RefEntry('متن', 'text-align; line-height; direction: rtl;', 'تراز و جهت متن.', 'text-align: center;'),
  RefEntry('overflow', 'overflow: auto | hidden | scroll;', 'رفتار محتوای بیش از اندازه.', ''),
]);

const _sql = RefSection('SQL', [
  RefEntry('SELECT', 'SELECT col1, col2 FROM t;', 'خواندن ستون‌ها از جدول.', 'SELECT * FROM students;'),
  RefEntry('WHERE', 'SELECT * FROM t WHERE cond;', 'فیلتر ردیف‌ها.', 'WHERE age >= 18 AND city = \'تهران\''),
  RefEntry('ORDER BY', 'ORDER BY col ASC|DESC', 'مرتب‌سازی.', 'ORDER BY score DESC'),
  RefEntry('LIMIT', 'LIMIT n OFFSET m', 'محدود کردن تعداد نتیجه.', 'LIMIT 10'),
  RefEntry('INSERT', 'INSERT INTO t (a, b) VALUES (1, 2);', 'افزودن ردیف.', ''),
  RefEntry('UPDATE', 'UPDATE t SET a = 1 WHERE id = 5;', 'ویرایش ردیف‌ها. WHERE را فراموش نکنید!', ''),
  RefEntry('DELETE', 'DELETE FROM t WHERE id = 5;', 'حذف ردیف‌ها.', ''),
  RefEntry('CREATE TABLE', 'CREATE TABLE t (id INTEGER PRIMARY KEY, name TEXT NOT NULL);', 'ساخت جدول.', ''),
  RefEntry('ALTER / DROP', 'ALTER TABLE t ADD COLUMN c INT;\nDROP TABLE t;', 'تغییر یا حذف جدول.', ''),
  RefEntry('توابع تجمعی', 'COUNT(*), SUM(x), AVG(x), MIN, MAX', 'محاسبه روی گروهی از ردیف‌ها.', 'SELECT AVG(grade) FROM g;'),
  RefEntry('GROUP BY', 'SELECT c, COUNT(*) FROM t GROUP BY c;', 'گروه‌بندی بر اساس ستون.', ''),
  RefEntry('HAVING', 'GROUP BY c HAVING COUNT(*) > 1', 'فیلتر روی گروه‌ها.', ''),
  RefEntry('INNER JOIN', 'SELECT * FROM a JOIN b ON a.id = b.a_id;', 'ردیف‌های مشترک دو جدول.', ''),
  RefEntry('LEFT JOIN', 'FROM a LEFT JOIN b ON ...', 'همه ردیف‌های a حتی بدون جفت.', ''),
  RefEntry('LIKE', 'WHERE name LIKE \'%علی%\'', 'جستجوی الگو؛ % یعنی هر چیزی.', ''),
  RefEntry('IN / BETWEEN', 'WHERE x IN (1,2) / BETWEEN 1 AND 9', 'عضویت در لیست / بازه.', ''),
  RefEntry('DISTINCT', 'SELECT DISTINCT city FROM t;', 'حذف مقادیر تکراری.', ''),
  RefEntry('NULL', 'WHERE x IS NULL', 'مقدار خالی با = مقایسه نمی‌شود.', 'COALESCE(x, 0)'),
  RefEntry('INDEX', 'CREATE INDEX idx ON t(col);', 'افزایش سرعت جستجو.', ''),
]);

const _c = RefSection('C', [
  RefEntry('برنامه پایه', '#include <stdio.h>\nint main(void) {\n  return 0;\n}', 'نقطه شروع هر برنامه C.', ''),
  RefEntry('printf', 'printf("%d %f %s %c\\n", i, f, s, c);', 'چاپ با قالب.', 'printf("%.2f", 3.14159);'),
  RefEntry('scanf', 'scanf("%d", &x);', 'خواندن ورودی؛ & آدرس متغیر است.', ''),
  RefEntry('انواع', 'int, float, double, char, long, unsigned', 'انواع پایه داده.', 'sizeof(int)'),
  RefEntry('شرط', 'if (c) {...} else if (d) {...} else {...}', 'اجرای شرطی.', ''),
  RefEntry('switch', 'switch (x) { case 1: ...; break; default: ...; }', 'انتخاب چندگانه؛ break فراموش نشود.', ''),
  RefEntry('for / while', 'for (int i = 0; i < n; i++) {}\nwhile (c) {}', 'حلقه‌ها.', 'do { } while (c);'),
  RefEntry('تابع', 'int add(int a, int b) { return a + b; }', 'تعریف تابع با نوع بازگشتی.', ''),
  RefEntry('آرایه', 'int a[5] = {1, 2, 3};', 'اندازه ثابت؛ اندیس از ۰.', 'a[0] = 9;'),
  RefEntry('رشته', 'char s[20] = "hi"; strlen(s); strcpy(d, s);', 'آرایه char با پایان \\0. نیاز به string.h.', ''),
  RefEntry('اشاره‌گر', 'int *p = &x; *p = 5;', 'p آدرس x را نگه می‌دارد؛ *p مقدار آن.', ''),
  RefEntry('malloc/free', 'int *a = malloc(n * sizeof(int)); free(a);', 'حافظه پویا (stdlib.h). حتماً free کنید.', ''),
  RefEntry('struct', 'struct P { int x, y; };\nstruct P p = {1, 2};', 'گروه‌بندی چند متغیر.', 'p.x; ptr->x;'),
  RefEntry('typedef', 'typedef struct P Point;', 'نام مستعار برای نوع.', ''),
  RefEntry('#define', '#define MAX 100', 'ثابت یا ماکرو پیش‌پردازنده.', ''),
  RefEntry('فایل', 'FILE *f = fopen("a.txt", "r"); fclose(f);', 'باز و بسته کردن فایل.', 'fprintf(f, "%d", x);'),
]);

const _git = RefSection('Git', [
  RefEntry('init', 'git init', 'ساخت مخزن جدید در پوشه فعلی.', ''),
  RefEntry('clone', 'git clone <url>', 'کپی کردن یک مخزن.', ''),
  RefEntry('status', 'git status', 'دیدن فایل‌های تغییرکرده.', ''),
  RefEntry('add', 'git add <file> | git add .', 'افزودن تغییرات به stage.', ''),
  RefEntry('commit', 'git commit -m "پیام"', 'ثبت تغییرات.', 'git commit --amend'),
  RefEntry('log', 'git log --oneline --graph', 'تاریخچه کامیت‌ها.', ''),
  RefEntry('diff', 'git diff [--staged]', 'تفاوت‌ها.', ''),
  RefEntry('branch', 'git branch <name>; git branch -d <name>', 'ساخت/حذف شاخه.', ''),
  RefEntry('switch / checkout', 'git switch <b> | git switch -c <new>', 'رفتن به شاخه / ساخت و رفتن.', ''),
  RefEntry('merge', 'git merge <branch>', 'ادغام شاخه در شاخه فعلی.', ''),
  RefEntry('remote', 'git remote add origin <url>', 'افزودن مخزن دور.', ''),
  RefEntry('push', 'git push -u origin main', 'ارسال کامیت‌ها.', ''),
  RefEntry('pull', 'git pull', 'دریافت و ادغام تغییرات.', ''),
  RefEntry('stash', 'git stash; git stash pop', 'کنار گذاشتن موقت تغییرات.', ''),
  RefEntry('restore', 'git restore <file>', 'دور ریختن تغییرات فایل.', 'git restore --staged f'),
  RefEntry('reset', 'git reset --soft HEAD~1', 'برگرداندن آخرین کامیت (تغییرات می‌ماند).', ''),
  RefEntry('.gitignore', 'build/\n*.log', 'فایل‌هایی که نباید ثبت شوند.', ''),
]);

const _linux = RefSection('Linux', [
  RefEntry('ls', 'ls -la', 'فهرست فایل‌ها همراه مخفی‌ها و جزئیات.', ''),
  RefEntry('cd / pwd', 'cd <dir>; cd ..; pwd', 'تغییر پوشه / نمایش مسیر فعلی.', ''),
  RefEntry('mkdir', 'mkdir -p a/b', 'ساخت پوشه (با والدها).', ''),
  RefEntry('cp / mv', 'cp -r src dst; mv a b', 'کپی / جابه‌جایی یا تغییر نام.', ''),
  RefEntry('rm', 'rm file; rm -r dir', 'حذف؛ با احتیاط!', ''),
  RefEntry('cat / less', 'cat f; less f', 'نمایش محتوای فایل.', ''),
  RefEntry('head / tail', 'head -n 5 f; tail -f log', 'ابتدا/انتهای فایل؛ -f دنبال کردن.', ''),
  RefEntry('grep', 'grep -rn "text" .', 'جستجوی متن در فایل‌ها.', ''),
  RefEntry('find', 'find . -name "*.py"', 'پیدا کردن فایل.', ''),
  RefEntry('chmod', 'chmod +x run.sh; chmod 644 f', 'تغییر دسترسی.', ''),
  RefEntry('sudo', 'sudo <cmd>', 'اجرا با دسترسی مدیر.', ''),
  RefEntry('apt', 'sudo apt update && sudo apt install <pkg>', 'نصب بسته (دبیان/اوبونتو).', ''),
  RefEntry('ps / kill', 'ps aux; kill -9 <pid>', 'فرایندها / پایان دادن.', 'top'),
  RefEntry('df / du', 'df -h; du -sh *', 'فضای دیسک / حجم پوشه‌ها.', ''),
  RefEntry('پایپ و تغییر مسیر', 'cmd1 | cmd2; cmd > out; cmd >> out', 'ارسال خروجی به دستور/فایل.', 'ls | wc -l'),
  RefEntry('tar', 'tar -czf a.tar.gz dir; tar -xzf a.tar.gz', 'فشرده‌سازی / باز کردن.', ''),
  RefEntry('ssh', 'ssh user@host', 'اتصال به سرور.', ''),
  RefEntry('man', 'man <cmd>', 'راهنمای دستور.', 'ls --help'),
]);

const _bigO = RefSection('Big-O', [
  RefEntry('O(1)', 'ثابت', 'زمان به اندازه ورودی بستگی ندارد.', 'a[i]، درج در hash'),
  RefEntry('O(log n)', 'لگاریتمی', 'هر مرحله مسئله نصف می‌شود.', 'جستجوی دودویی'),
  RefEntry('O(n)', 'خطی', 'یک بار پیمایش همه عناصر.', 'جستجوی خطی، جمع آرایه'),
  RefEntry('O(n log n)', 'خطی‌لگاریتمی', 'بهترین مرتب‌سازی‌های مقایسه‌ای.', 'Merge sort، Heap sort'),
  RefEntry('O(n²)', 'درجه دو', 'دو حلقه تودرتو.', 'Bubble/Insertion sort'),
  RefEntry('O(2ⁿ)', 'نمایی', 'بررسی همه زیرمجموعه‌ها.', 'فیبوناچی بازگشتی ساده'),
  RefEntry('O(n!)', 'فاکتوریل', 'بررسی همه جایگشت‌ها.', 'TSP با جستجوی کامل'),
  RefEntry('Quick sort', 'میانگین O(n log n)، بدترین O(n²)', 'سریع در عمل، درجا.', ''),
  RefEntry('آرایه', 'دسترسی O(1)، درج/حذف O(n)', 'حافظه پیوسته.', ''),
  RefEntry('لیست پیوندی', 'دسترسی O(n)، درج در سر O(1)', 'گره‌های متصل.', ''),
  RefEntry('Hash table', 'میانگین O(1)، بدترین O(n)', 'دیکشنری/Map.', ''),
  RefEntry('درخت دودویی متوازن', 'جستجو/درج O(log n)', 'مثل AVL، Red-Black.', ''),
  RefEntry('Heap', 'درج O(log n)، کمینه O(1)', 'صف اولویت.', ''),
  RefEntry('BFS / DFS', 'O(V + E)', 'پیمایش گراف.', ''),
  RefEntry('Dijkstra', 'O((V + E) log V)', 'کوتاه‌ترین مسیر با وزن مثبت.', ''),
  RefEntry('حافظه', 'Space complexity', 'حافظه اضافه مصرفی؛ بازگشت هم پشته مصرف می‌کند.', ''),
]);

const _asciiNames = [
  'NUL', 'SOH', 'STX', 'ETX', 'EOT', 'ENQ', 'ACK', 'BEL', 'BS', 'TAB', 'LF',
  'VT', 'FF', 'CR', 'SO', 'SI', 'DLE', 'DC1', 'DC2', 'DC3', 'DC4', 'NAK',
  'SYN', 'ETB', 'CAN', 'EM', 'SUB', 'ESC', 'FS', 'GS', 'RS', 'US',
];

/// جدول اسکی ۰ تا ۱۲۷ (ساخته‌شده در زمان اجرا)
RefSection _ascii() {
  final items = <RefEntry>[];
  for (var i = 0; i < 128; i++) {
    final ch = i < 32
        ? _asciiNames[i]
        : i == 32
            ? 'Space'
            : i == 127
                ? 'DEL'
                : String.fromCharCode(i);
    final hex = i.toRadixString(16).toUpperCase().padLeft(2, '0');
    final oct = i.toRadixString(8).padLeft(3, '0');
    final bin = i.toRadixString(2).padLeft(7, '0');
    items.add(RefEntry('$i  →  $ch', 'dec $i | hex 0x$hex | oct $oct | bin $bin',
        i < 32 || i == 127 ? 'نویسه کنترلی (غیرقابل چاپ)' : 'نویسه قابل چاپ', ''));
  }
  return RefSection('ASCII', items);
}

/// همه بخش‌های مرجع
final List<RefSection> codingRef = [
  _python,
  _js,
  _html,
  _css,
  _sql,
  _c,
  _git,
  _linux,
  _bigO,
  _ascii(),
];

// ======================= درسنامه =======================
// درس‌های کوتاه برای مرور؛ هر فصل یک تمرین دارد که با یک لمس
// در «محیط کد» باز می‌شود. برنامه پایتون/SQL/JS را اجرا نمی‌کند؛
// فقط HTML/CSS/JS داخل پیش‌نمایش HTML اجرا می‌شود.

/// یک فصل درسنامه: عنوان، نکته‌ها، مثال و تمرین (نام فایل + کد شروع)
class LessonChapter {
  final String title;
  final List<String> points;
  final String example;
  final String exercise; // صورت تمرین
  final String file; // نام فایل تمرین در محیط کد
  final String starter; // کد شروع تمرین
  const LessonChapter(this.title, this.points, this.example, this.exercise,
      this.file, this.starter);
}

class LessonBook {
  final String name;
  final String desc;
  final List<LessonChapter> chapters;
  const LessonBook(this.name, this.desc, this.chapters);
}

const lessonBooks = <LessonBook>[
  LessonBook('HTML و CSS', 'ساختار و ظاهر صفحه وب', [
    LessonChapter(
      'ساختار صفحه HTML',
      [
        'هر صفحه با <!DOCTYPE html> شروع می‌شود و دو بخش head و body دارد.',
        'تگ‌ها معمولاً جفت‌اند: <p>متن</p>. بعضی تکی‌اند مثل <img> و <br>.',
        'عنوان‌ها h1 تا h6، پاراگراف p، لینک a با href و عکس img با src و alt.',
        'برای صفحه فارسی روی html یا body بنویس dir="rtl".',
      ],
      '<h1>سلام</h1>\n<p>این یک <a href="#">لینک</a> است.</p>',
      'یک صفحه با عنوان، یک پاراگراف معرفی و یک فهرست ul با سه مورد بساز.',
      'html1_structure.html',
      '<!DOCTYPE html>\n<html dir="rtl">\n<head>\n  <meta charset="utf-8">\n  <title>تمرین ۱</title>\n</head>\n<body>\n  <!-- عنوان، پاراگراف و فهرست را اینجا بنویس -->\n\n</body>\n</html>\n',
    ),
    LessonChapter(
      'انتخابگر و رنگ در CSS',
      [
        'قاعده CSS: انتخابگر { ویژگی: مقدار; }',
        'انتخابگر تگ (p)، کلاس (.box) و شناسه (#main). کلاس را می‌شود روی چند عنصر گذاشت.',
        'رنگ‌ها با نام (red)، hex (#3b82f6) یا rgb(…) نوشته می‌شوند.',
        'اگر دو قاعده با هم تداخل کنند، قاعده خاص‌تر یا بعدی برنده است.',
      ],
      '.box {\n  color: white;\n  background: #6366f1;\n  padding: 12px;\n}',
      'به سه پاراگراف کلاس متفاوت بده و هر کدام را رنگ و فاصله داخلی جدا بده.',
      'css1_selectors.html',
      '<!DOCTYPE html>\n<html dir="rtl">\n<head>\n<meta charset="utf-8">\n<style>\n  /* قاعده‌ها را اینجا بنویس */\n\n</style>\n</head>\n<body>\n  <p class="a">اول</p>\n  <p class="b">دوم</p>\n  <p class="c">سوم</p>\n</body>\n</html>\n',
    ),
    LessonChapter(
      'جعبه و Flexbox',
      [
        'هر عنصر یک جعبه است: content، padding، border و margin.',
        'box-sizing: border-box باعث می‌شود width شامل padding و border هم باشد.',
        'display: flex روی والد، فرزندان را در یک ردیف می‌چیند.',
        'justify-content چینش افقی و align-items چینش عمودی را تعیین می‌کند؛ gap فاصله بین فرزندان است.',
      ],
      '.row {\n  display: flex;\n  justify-content: center;\n  align-items: center;\n  gap: 8px;\n}',
      'سه کارت را با flex در یک ردیف و وسط صفحه بچین.',
      'css2_flex.html',
      '<!DOCTYPE html>\n<html dir="rtl">\n<head>\n<meta charset="utf-8">\n<style>\n  .row { /* flex را اینجا بنویس */ }\n  .card { padding: 16px; border: 1px solid #ccc; border-radius: 12px; }\n</style>\n</head>\n<body>\n  <div class="row">\n    <div class="card">۱</div>\n    <div class="card">۲</div>\n    <div class="card">۳</div>\n  </div>\n</body>\n</html>\n',
    ),
  ]),
  LessonBook('JavaScript پایه', 'متغیر، شرط، حلقه، تابع و DOM', [
    LessonChapter(
      'متغیر و نوع داده',
      [
        'let برای متغیری که عوض می‌شود و const برای مقدار ثابت؛ var قدیمی است.',
        'نوع‌های پایه: number، string، boolean، null، undefined. آرایه [] و شیء {}.',
        'برای مقایسه از === استفاده کن (نوع را هم مقایسه می‌کند).',
        'رشته قالبی: `سلام \${name}`',
      ],
      'const name = "سارا";\nlet age = 20;\nconsole.log(`\${name} \${age} ساله است`);',
      'دو عدد را در متغیر بریز و مجموع و میانگین‌شان را در صفحه نشان بده.',
      'js1_vars.html',
      '<!DOCTYPE html>\n<html dir="rtl">\n<head><meta charset="utf-8"></head>\n<body>\n  <p id="out"></p>\n  <script>\n    const a = 12;\n    const b = 18;\n    // مجموع و میانگین را حساب کن و در out بنویس\n    document.getElementById("out").textContent = "";\n  </script>\n</body>\n</html>\n',
    ),
    LessonChapter(
      'شرط، حلقه و تابع',
      [
        'if (شرط) { … } else { … }',
        'for (let i = 0; i < n; i++) { … } و for (const x of arr) { … }',
        'تابع: function f(x) { return x * 2; } یا const f = (x) => x * 2;',
        'متدهای آرایه: push، map، filter، reduce.',
      ],
      'const nums = [3, 8, 12];\nconst big = nums.filter((n) => n > 5);\nconsole.log(big); // [8, 12]',
      'تابعی بنویس که نمره‌ها را بگیرد و تعداد قبولی‌ها (۱۰ و بالاتر) را برگرداند.',
      'js2_functions.html',
      '<!DOCTYPE html>\n<html dir="rtl">\n<head><meta charset="utf-8"></head>\n<body>\n  <p id="out"></p>\n  <script>\n    function passed(grades) {\n      // اینجا را کامل کن\n      return 0;\n    }\n    document.getElementById("out").textContent =\n      "قبولی‌ها: " + passed([12, 9.5, 17, 10]);\n  </script>\n</body>\n</html>\n',
    ),
    LessonChapter(
      'کار با صفحه (DOM) و رویداد',
      [
        'document.querySelector("#id") یا ".class" یک عنصر را برمی‌گرداند.',
        'textContent متن عنصر را عوض می‌کند و classList.toggle کلاس را.',
        'addEventListener("click", تابع) به رویداد واکنش نشان می‌دهد.',
      ],
      'btn.addEventListener("click", () => {\n  out.textContent = "زده شد!";\n});',
      'یک شمارنده بساز: هر بار که دکمه زده شد، عدد یکی زیاد شود.',
      'js3_dom.html',
      '<!DOCTYPE html>\n<html dir="rtl">\n<head><meta charset="utf-8"></head>\n<body>\n  <button id="btn">بزن</button>\n  <p id="out">0</p>\n  <script>\n    let count = 0;\n    // رویداد کلیک را اینجا اضافه کن\n  </script>\n</body>\n</html>\n',
    ),
  ]),
  LessonBook('Python پایه', 'نحو پایه برای مرور (اجرا روی رایانه)', [
    LessonChapter(
      'متغیر، ورودی و خروجی',
      [
        'متغیر نوع اعلام نمی‌کند: x = 5، name = "Ali"',
        'input() همیشه رشته برمی‌گرداند؛ برای عدد int(...) یا float(...) بزن.',
        'f-string: print(f"{name} {age}")',
        'تورفتگی (معمولاً ۴ فاصله) بخشی از نحو پایتون است.',
      ],
      'name = input("نام: ")\nage = int(input("سن: "))\nprint(f"{name}، {age + 1} ساله می‌شوی")',
      'برنامه‌ای بنویس که دو عدد بگیرد و مجموع، تفاضل و حاصل‌ضرب را چاپ کند.',
      'py1_io.py',
      '# تمرین ۱: ورودی و خروجی\na = int(input())\nb = int(input())\n# مجموع، تفاضل و حاصل‌ضرب را چاپ کن\n',
    ),
    LessonChapter(
      'شرط و حلقه',
      [
        'if / elif / else و بعد از هر شرط دونقطه :',
        'for i in range(5): از ۰ تا ۴ می‌شمارد.',
        'while شرط: تا وقتی شرط درست است تکرار می‌شود؛ break و continue هم هست.',
      ],
      'for n in range(1, 6):\n    if n % 2 == 0:\n        print(n, "زوج")\n    else:\n        print(n, "فرد")',
      'اعداد ۱ تا ۱۰۰ را چاپ کن؛ به جای مضرب‌های ۳ بنویس Fizz و به جای مضرب‌های ۵ بنویس Buzz.',
      'py2_loops.py',
      '# تمرین ۲: FizzBuzz\nfor n in range(1, 101):\n    pass  # اینجا را کامل کن\n',
    ),
    LessonChapter(
      'لیست، دیکشنری و تابع',
      [
        'لیست: nums = [1, 2, 3]؛ append اضافه می‌کند و len طول را می‌دهد.',
        'دیکشنری: d = {"ali": 17}؛ d["ali"] مقدار را می‌دهد.',
        'تابع: def avg(xs): return sum(xs) / len(xs)',
        'list comprehension: [x * x for x in nums if x > 1]',
      ],
      'grades = {"ریاضی": 17, "فیزیک": 14}\nfor k, v in grades.items():\n    print(k, v)',
      'تابعی بنویس که دیکشنری نمره‌ها را بگیرد و نام درس با بیشترین نمره را برگرداند.',
      'py3_functions.py',
      '# تمرین ۳\ndef best(grades):\n    # اینجا را کامل کن\n    return None\n\nprint(best({"ریاضی": 17, "فیزیک": 14, "شیمی": 18}))\n',
    ),
  ]),
  LessonBook('SQL', 'پرس‌وجو روی جدول‌ها (اجرا در DBMS)', [
    LessonChapter(
      'SELECT و WHERE',
      [
        'SELECT ستون‌ها FROM جدول؛ * یعنی همه ستون‌ها.',
        'WHERE ردیف‌ها را فیلتر می‌کند: =، <>، >، BETWEEN، LIKE، IN.',
        'ORDER BY ستون ASC/DESC مرتب می‌کند و LIMIT تعداد را محدود.',
        'رشته‌ها داخل تک‌کوتیشن: WHERE name = \'Ali\'',
      ],
      "SELECT name, grade\nFROM students\nWHERE grade >= 15\nORDER BY grade DESC;",
      'نام دانشجوهایی را که نامشان با «م» شروع می‌شود، به ترتیب حروف بگیر.',
      'sql1_select.sql',
      "-- تمرین ۱\n-- جدول: students(id, name, grade, major)\nSELECT \n",
    ),
    LessonChapter(
      'GROUP BY و توابع تجمعی',
      [
        'COUNT، SUM، AVG، MIN و MAX روی چند ردیف یک مقدار می‌دهند.',
        'GROUP BY ردیف‌ها را دسته‌بندی می‌کند؛ هر ستون غیرتجمعی در SELECT باید در GROUP BY باشد.',
        'HAVING شرط روی گروه‌هاست (WHERE روی ردیف‌ها قبل از گروه‌بندی).',
      ],
      'SELECT major, AVG(grade) AS avg_grade\nFROM students\nGROUP BY major\nHAVING COUNT(*) >= 5;',
      'میانگین نمره هر رشته را حساب کن و فقط رشته‌های با میانگین بالای ۱۴ را نشان بده.',
      'sql2_group.sql',
      "-- تمرین ۲\n-- جدول: students(id, name, grade, major)\nSELECT \n",
    ),
    LessonChapter(
      'JOIN',
      [
        'INNER JOIN فقط ردیف‌هایی را می‌دهد که در هر دو جدول جفت دارند.',
        'LEFT JOIN همه ردیف‌های جدول چپ را می‌دهد؛ جای خالی راست NULL می‌شود.',
        'شرط اتصال با ON: ON e.student_id = s.id',
      ],
      'SELECT s.name, c.title\nFROM enrollments e\nJOIN students s ON e.student_id = s.id\nJOIN courses c ON e.course_id = c.id;',
      'دانشجوهایی را پیدا کن که در هیچ درسی ثبت‌نام نکرده‌اند (راهنما: LEFT JOIN و IS NULL).',
      'sql3_join.sql',
      "-- تمرین ۳\n-- students(id, name) · enrollments(student_id, course_id)\nSELECT \n",
    ),
  ]),
];
