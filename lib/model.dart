import 'dart:math' as math;

String ar(Object? value) => (value ?? '')
    .toString()
    .replaceAllMapped(RegExp(r'[0-9]'), (m) => '٠١٢٣٤٥٦٧٨٩'[int.parse(m[0]!)]);
String en(String value) => value.replaceAllMapped(
    RegExp(r'[٠-٩]'), (m) => '٠١٢٣٤٥٦٧٨٩'.indexOf(m[0]!).toString());

enum PaperEdge { top, right, bottom, left }

class PaperMargins {
  const PaperMargins(
      {this.top = 0, this.right = 0, this.bottom = 0, this.left = 0});

  static const maxMillimeters = 40.0;
  final double top, right, bottom, left;

  factory PaperMargins.fromMap(Map? values) {
    double value(PaperEdge edge) {
      final number = double.tryParse(en('${values?[edge.name] ?? 0}'));
      return number == null || !number.isFinite
          ? 0
          : number.clamp(0, maxMillimeters);
    }

    return PaperMargins(
        top: value(PaperEdge.top),
        right: value(PaperEdge.right),
        bottom: value(PaperEdge.bottom),
        left: value(PaperEdge.left));
  }

  factory PaperMargins.fromPaper(Map<String, String> values) =>
      PaperMargins.fromMap({
        for (final edge in PaperEdge.values)
          edge.name: values['print-margin-${edge.name}'],
      });

  double operator [](PaperEdge edge) => switch (edge) {
        PaperEdge.top => top,
        PaperEdge.right => right,
        PaperEdge.bottom => bottom,
        PaperEdge.left => left,
      };

  bool get isZero => PaperEdge.values.every((edge) => this[edge] == 0);

  Map<String, double> toJson() =>
      {for (final edge in PaperEdge.values) edge.name: this[edge]};

  Map<String, String> toPaper() => {
        for (final edge in PaperEdge.values)
          'print-margin-${edge.name}': '${this[edge]}'
      };
}

const grades = ['الأول', 'الثاني', 'الثالث', 'الرابع', 'الخامس', 'السادس'];
const stats = ['المشتركون', 'الممتحنون', 'الناجحون', 'الراسبون', 'المكملون'];
const palette = {
  'inkSaver': 0xff777777,
  'mono': 0xff222222,
  'sage': 0xff39775e,
  'blue': 0xff386b9b,
  'lavender': 0xff785c9b,
  'sand': 0xffa07b35,
  'rose': 0xffa95c70,
  'custom': 0xff427d70
};
const paletteNames = {
  'inkSaver': 'اقتصادي للحبر',
  'mono': 'أبيض وأسود (رسمي)',
  'sage': 'أخضر هادئ',
  'blue': 'أزرق سماوي',
  'lavender': 'بنفسجي ناعم',
  'sand': 'ذهبي رملي',
  'rose': 'وردي هادئ',
  'custom': 'لون مخصص'
};
String norm(String s) =>
    const {
      'اول': 'الأول',
      'الاول': 'الأول',
      'سادس': 'السادس',
      'عربي': 'اللغة العربية',
      'الاسلامية': 'التربية الإسلامية',
      'اللغة الانكليزية': 'اللغة الإنجليزية',
      'رياضيات': 'الرياضيات',
      'علوم': 'العلوم',
      'اجتماعيات': 'الاجتماعيات',
      'تربية رياضية': 'التربية الرياضية'
    }[s] ??
    s;

class Cell {
  final String label, dir;
  final int x, y, span, rs;
  Cell(Map<String, dynamic> j)
      : label = j['label'] as String,
        dir = j['dir'] as String,
        x = j['x'] as int,
        y = j['y'] as int,
        span = j['span'] as int,
        rs = j['rs'] as int;
}

class Template {
  final String grade, subject, sourceGrade, sourceSubject;
  final int cols, h, sourceRows;
  final int? nameColumn;
  final List<Cell> cells;
  Template(Map<String, dynamic> j)
      : grade = norm(j['g'] as String),
        subject = norm(j['m'] as String),
        sourceGrade = j['sourceG'] as String,
        sourceSubject = j['sourceM'] as String,
        cols = j['cols'] as int,
        h = j['h'] as int,
        sourceRows = j['sourceRows'] as int,
        nameColumn = j['nameColumn'] as int?,
        cells = (j['cells'] as List)
            .map((e) => Cell(Map<String, dynamic>.from(e as Map)))
            .toList();
  String get id => '$grade|$subject';
  bool get general => subject == 'النتائج العامة';
  int get nameCol =>
      nameColumn ??
      cells
          .firstWhere(
              (c) =>
                  c.label.contains('اسم التلميذ') ||
                  c.label.contains('اسم الطالب'),
              orElse: () => cells[math.min(2, cells.length - 1)])
          .x;
  List<double> get weights => List<double>.generate(cols, (i) {
        final labels = cells
            .where((c) => i >= c.x && i < c.x + c.span && c.label.isNotEmpty)
            .map((c) => c.label)
            .toList();
        final last =
            labels.isEmpty ? '' : labels.last.replaceAll('ـ', '').trim();
        if (i == 0) return 0.57;
        if (i == nameCol) return cols > 11 ? 4.4 : 4.8;
        if (i == 1 && nameCol == 2) return 1.3;
        if (labels.join(' ').contains('ملاحظ')) return 2.65;
        if (RegExp(r'^(كتابة|كتابتا|كتابه)$').hasMatch(last)) return 2.25;
        return 1.0;
      });
}

Map<String, String> defaults() => {
      'grade': grades.first,
      'subject': 'التربية الإسلامية',
      'section': '',
      'exam': 'نصف السنة',
      'date': DateTime.now().toIso8601String().substring(0, 10),
      'year': '٢٠٢٦ / ٢٠٢٧',
      'round': 'الأول',
      'school': '',
      'director': '',
      'teacher': '',
      'principal': '',
      'count': '٢٨',
      'size': 'A4',
      'orientation': 'portrait',
      'names': '',
      'paperTheme': 'mono',
      'paperDesign': '',
      'paperPages': 'auto',
      'printCopies': '1',
      'paperColor': '#427d70',
      'colorHead': 'on',
      'colorFrame': 'on',
      'colorRows': 'off',
      'colorFoot': 'off',
      'colorStrength': '18',
      'pad': '4',
      'logoSize': '16',
      'headerFont': '13',
      'headingFont': '11',
      'cellFont': '11',
      'footerFont': '12',
      'lineWidth': '0.85',
      'frameWidth': '2',
      'rowMin': '16',
      'autoFit': 'on',
      'bodyAlign': 'center',
      'watermark': '',
      'waterOpacity': '12',
      'waterPosition': 'center',
      for (int i = 0; i < 5; i++) 'st$i': ''
    };
String listKey(Map<String, String> v) => [
      'grade',
      'section',
      'subject',
      'exam',
      'date',
      'year',
      'round'
    ].map((k) => v[k] ?? '').join('|');
String rosterKey(Map<String, String> v) =>
    '${v['year']}|${v['grade']}|${v['section']}';
String dayName(String d) {
  final date = DateTime.tryParse(d);
  return date == null
      ? ''
      : const [
          'الاثنين',
          'الثلاثاء',
          'الأربعاء',
          'الخميس',
          'الجمعة',
          'السبت',
          'الأحد'
        ][date.weekday - 1];
}

class PaperPage {
  final Template t;
  final Map<String, String> v, edits;
  final bool blank;
  final int start, end, index, pages;
  final List<String> names;
  final int? repeatEvery, rowsOnSheet;
  PaperPage(this.t, this.v, this.edits, this.blank, this.start, this.end,
      this.index, this.pages, this.names,
      {this.repeatEvery, this.rowsOnSheet});
  bool get showPageNumber => pages > 1 && repeatEvery == null;
  String field(String k) => blank &&
          (['section', 'date', 'teacher', 'names'].contains(k) ||
              k.startsWith('st'))
      ? ''
      : v[k] ?? '';
  String cellKey(int row, int col) => '${listKey(v)}|$row|$col';
  String value(int row, int col) {
    if (col == 0) return ar(row + 1);
    if (blank) return '';
    final sourceRow = repeatEvery == null ? row : row % repeatEvery!;
    final line = sourceRow < names.length ? names[sourceRow] : '';
    final split = line.indexOf('|');
    final fallback = col == t.nameCol
        ? (split < 0 ? line : line.substring(split + 1).trim())
        : col == t.nameCol - 1 && split >= 0
            ? line.substring(0, split).trim()
            : '';
    return ar(
        edits[cellKey(row, col)] ?? edits[cellKey(sourceRow, col)] ?? fallback);
  }

  String get dateText => field('date').isEmpty
      ? '.... / .... / ........'
      : '${ar(field('date').replaceAll('-', '/'))} ${dayName(field('date'))}';
  bool get hasSection => field('section').trim().isNotEmpty;
  String get school =>
      field('school').isEmpty ? '................' : field('school');
  String get teacher =>
      field('teacher').isEmpty ? '................' : field('teacher');
  String get signatureLabel =>
      (v['signatureRole'] ?? (t.general ? 'advisor' : 'teacher')) == 'advisor'
          ? 'مرشد الصف'
          : 'معلم المادة';
  String get principal =>
      field('principal').isEmpty ? '................' : field('principal');
  String get gradeText =>
      t.sourceGrade + (hasSection ? ' / ' + field('section').trim() : '');
  List<String> get statistics {
    final result = <String>[];
    for (int i = 0; i < stats.length; i++) {
      if (i == 4 && !t.general) continue;
      result.add(
          '${stats[i]} / ${field('st$i').isEmpty ? '.....' : ar(field('st$i'))}');
    }
    final a = double.tryParse(en(field('st1'))),
        b = double.tryParse(en(field('st2')));
    result.add(
        'نسبة النجاح / ${a != null && b != null && a > 0 ? ar((100 * b / a).toStringAsFixed(1)) + '٪' : '.....'}');
    return result;
  }
}

String paperDesignId(Map<String, String> values, Template template) =>
    values['design|' + template.id] ?? values['paperDesign'] ?? '';

int? pageCount(Map<String, String> values, Template template) {
  final text = values['batchPageOverride'] ??
      values['pages|' + template.id] ??
      values['paperPages'] ??
      'auto';
  final count = int.tryParse(en(text));
  return count?.clamp(1, 50).toInt();
}

String _insertedRowKey(Map<String, String> values) =>
    'rowGaps|' + listKey(values);

List<String> rosterRows(Map<String, String> values) {
  final names = (values['names'] ?? '')
      .split('\n')
      .map((line) => line.trim())
      .where((line) => line.isNotEmpty)
      .toList();
  for (final part in (values[_insertedRowKey(values)] ?? '').split(',')) {
    final at = int.tryParse(part);
    if (at != null && at >= 0 && at <= names.length) names.insert(at, '');
  }
  return names;
}

int paperRowCount(Map<String, String> values, int rosterLength) => math.max(
    (int.tryParse(en(values['count'] ?? '')) ?? 28).clamp(1, 200).toInt(),
    rosterLength);

Map<String, String> shiftCells(
  Map<String, String> edits,
  String prefix,
  int at, {
  required bool rows,
  bool remove = false,
  String? subject,
}) {
  final shifted = <String, String>{};
  for (final entry in edits.entries) {
    final key = entry.key;
    final end = key.lastIndexOf('|');
    final divider = key.lastIndexOf('|', end > 0 ? end - 1 : 0);
    if (!key.startsWith(prefix) ||
        divider < prefix.length - 1 ||
        end <= divider) {
      shifted[key] = entry.value;
      continue;
    }
    // Existing keys store the optional section between grade and subject.
    if (subject != null) {
      final parts = key.split('|');
      if (parts.length < 9 ||
          !parts.take(parts.length - 6).join('|').endsWith('|' + subject)) {
        shifted[key] = entry.value;
        continue;
      }
    }
    final row = int.tryParse(key.substring(divider + 1, end));
    final col = int.tryParse(key.substring(end + 1));
    if (row == null || col == null || (rows ? row : col) < at) {
      shifted[key] = entry.value;
      continue;
    }
    if (remove && (rows ? row : col) == at) continue;
    final delta = remove ? -1 : 1;
    final newRow = rows ? row + delta : row;
    final newCol = rows ? col : col + delta;
    shifted[key.substring(0, divider + 1) + '$newRow|$newCol'] = entry.value;
  }
  return shifted;
}

Map<String, String> insertBlankRow(
  Map<String, String> values,
  Map<String, String> edits,
  int at,
) {
  final total = paperRowCount(values, rosterRows(values).length);
  if (at < 0 || at > total || total >= 200) throw RangeError.value(at, 'at');
  final key = _insertedRowKey(values);
  values[key] =
      [if ((values[key] ?? '').isNotEmpty) values[key]!, at].join(',');
  values['count'] = ar(total + 1);
  return shiftCells(edits, listKey(values) + '|', at, rows: true);
}

List<PaperPage> makePages(
  Template t,
  Map<String, String> v,
  Map<String, String> edits, {
  bool blank = false,
  int? capacity,
}) {
  final names = blank ? <String>[] : rosterRows(v);
  final total = paperRowCount(v, names.length);
  final requested = pageCount(v, t);
  if (requested != null) {
    final count = total ~/ requested, remainder = total % requested;
    var start = 0;
    return List.generate(requested, (i) {
      final end = start + count + (i < remainder ? 1 : 0);
      final page = PaperPage(
          t, Map.of(v), Map.of(edits), blank, start, end, i, requested, names);
      start = end;
      return page;
    });
  }
  final cap = capacity ??
      ((v['orientation'] == 'landscape' ? 20 : 30) +
          (v['size'] == 'A3' ? 15 : 0));
  final pages = (total / cap).ceil();
  return List.generate(
      pages,
      (i) => PaperPage(t, Map.of(v), Map.of(edits), blank, i * cap,
          math.min(total, (i + 1) * cap), i, pages, names));
}

// Layout overrides are keyed by template, not by the selected grade of a batch.
String positionKey(String element, {String? template}) =>
    template == null ? 'pos|$element' : 'pos|$template|$element';
String? positionValue(
        Map<String, String> values, String template, String element) =>
    values[positionKey(element, template: template)] ??
    values[positionKey(element)];
void setPosition(
    Map<String, String> values, String template, String element, String offset,
    {required bool all}) {
  if (all) {
    values
        .removeWhere((k, _) => k.startsWith('pos|') && k.endsWith('|$element'));
    values[positionKey(element)] = offset;
  } else {
    values[positionKey(element, template: template)] = offset;
  }
}

double setting(Map<String, String> v, String key, double fallback, double low,
        double high) =>
    (double.tryParse(en(v[key] ?? '')) ?? fallback).clamp(low, high).toDouble();
