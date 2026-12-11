import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

import 'model.dart';
import 'roster_given_names.dart';

class ExcelRosterRow {
  const ExcelRosterRow(this.number, this.cells);
  final int number;
  final Map<int, String> cells;
}

typedef StudentName = ({String name, String code, String gender, int row});

enum RosterGender { male, female, unspecified }

String _digits(String text) => en(text).replaceAllMapped(
    RegExp(r'[۰-۹]'), (match) => '۰۱۲۳۴۵۶۷۸۹'.indexOf(match[0]!).toString());

String _heading(String text) => text
    .toLowerCase()
    .replaceAll(RegExp(r'[\u0640\u064b-\u065f\u0670]'), '')
    .replaceAll(RegExp(r'[أإآٱ]'), 'ا')
    .replaceAll('ة', 'ه')
    .replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), ' ')
    .trim();

bool _isNameHeader(String value) => const {
      'الاسم',
      'اسم',
      'الاسماء',
      'اسماء',
      'اسماء الطلبه',
      'اسماء الطالبات',
      'اسم التلميذ',
      'اسم التلميذه',
      'اسم التلاميذ',
      'اسم الطالب',
      'اسم الطالبه',
      'اسم الطلبه',
      'اسماء الطلاب',
      'اسماء التلاميذ',
      'اسم الطالب الكامل',
      'اسم التلميذ الكامل',
      'الاسم الكامل',
      'الاسم الثلاثي',
      'الاسم الرباعي',
      'name',
      'full name',
      'student name',
      'student full name',
      'pupil name',
    }.contains(_heading(value));

bool _isCodeHeader(String value) => const {
      'رقم القيد',
      'رقم التسجيل',
      'رقم الطالب',
      'رقم التلميذ',
      'رقم السجل',
      'كود الطالب',
      'رقم الهويه',
      'registration number',
      'registration no',
      'student number',
      'student id',
      'id',
    }.contains(_heading(value));

bool _isGradeHeader(String value) => const {
      'الصف',
      'صف',
      'الصف الدراسي',
      'الصف الحالي',
      'الصف الدراسي الحالي',
      'صف الطالب',
      'الصف والشعبه',
      'grade',
      'grade level',
      'class',
      'class level',
      'school grade',
    }.contains(_heading(value));

bool _isGenderHeader(String value) => const {
      'الجنس',
      'جنس',
      'جنس الطالب',
      'جنس التلميذ',
      'النوع',
      'النوع الاجتماعي',
      'ذكر انثى',
      'gender',
      'student gender',
      'sex',
    }.contains(_heading(value));

String excelGenderCode(String value) {
  final digits = _digits(value).trim();
  return RegExp(r'^[+-]?[0-9]+$').hasMatch(digits) ? digits : _heading(digits);
}

RosterGender excelGender(String value,
    [Map<String, RosterGender> codes = const {}]) {
  final code = excelGenderCode(value);
  return codes[code] ??
      switch (code) {
        'ذكر' ||
        'الذكر' ||
        'ذكور' ||
        'الذكور' ||
        'بنين' ||
        'ولد' ||
        'male' ||
        'm' ||
        'boy' =>
          RosterGender.male,
        'انثى' ||
        'الانثى' ||
        'انثي' ||
        'اناث' ||
        'الاناث' ||
        'بنات' ||
        'بنت' ||
        'female' ||
        'f' ||
        'girl' =>
          RosterGender.female,
        _ => RosterGender.unspecified,
      };
}

String _alphabeticalName(String name) => _heading(name)
    .replaceAll('ى', 'ي')
    .replaceAll('ؤ', 'و')
    .replaceAll('ئ', 'ي')
    .replaceAll('ی', 'ي')
    .replaceAll('ک', 'ك');

RosterGender suggestRosterGender(String name) {
  final givenName = _alphabeticalName(name).split(' ').first;
  if (commonMaleGivenNames.contains(givenName)) return RosterGender.male;
  if (commonFemaleGivenNames.contains(givenName)) return RosterGender.female;
  return RosterGender.unspecified;
}

List<StudentName> sortRosterNames(
    Iterable<StudentName> students, Map<StudentName, RosterGender> genders) {
  final entries = [
    for (final (index, student) in students.indexed)
      (
        index: index,
        student: student,
        gender: (genders[student] ?? excelGender(student.gender)).index,
        name: _alphabeticalName(student.name),
      ),
  ];
  entries.sort((a, b) {
    final gender = a.gender.compareTo(b.gender);
    if (gender != 0) return gender;
    final name = a.name.compareTo(b.name);
    return name != 0 ? name : a.index.compareTo(b.index);
  });
  return entries.map((entry) => entry.student).toList();
}

String excelGradeKey(String value) {
  final heading = _heading(_digits(value));
  final grade = heading.replaceFirst(RegExp(r'^(?:الصف|صف|grade|class) '), '');
  final primary = grade
      .replaceFirst(RegExp(r' (?:(?:ال)?ابتدائي(?:ه)?|primary|grade)$'), '')
      .replaceFirst(RegExp(r'^ال'), '')
      .replaceFirst(RegExp(r'(?<=\d)(?:st|nd|rd|th)$'), '');
  final rank = int.tryParse(primary) ??
      switch (primary) {
        'اول' || 'اولى' || 'first' => 1,
        'ثاني' || 'ثانيه' || 'second' => 2,
        'ثالث' || 'ثالثه' || 'third' => 3,
        'رابع' || 'رابعه' || 'fourth' => 4,
        'خامس' || 'خامسه' || 'fifth' => 5,
        'سادس' || 'سادسه' || 'sixth' => 6,
        _ => 0,
      };
  return rank >= 1 && rank <= grades.length ? grades[rank - 1] : grade;
}

final _letters = RegExp(r'\p{L}', unicode: true);

class ExcelRosterSheet {
  const ExcelRosterSheet(this.title, this.rows);
  final String title;
  final List<ExcelRosterRow> rows;

  List<int> get columns =>
      rows.expand((row) => row.cells.keys).toSet().toList()..sort();

  ({int name, int? code, int? grade, int? gender, int start})
      suggestedMapping() {
    for (final row in rows.take(30)) {
      final name = row.cells.entries
          .where((cell) => _isNameHeader(cell.value))
          .firstOrNull;
      if (name != null) {
        final code = row.cells.entries
            .where((cell) => _isCodeHeader(cell.value))
            .firstOrNull;
        final grade = row.cells.entries
            .where(
                (cell) => cell.key != code?.key && _isGradeHeader(cell.value))
            .firstOrNull;
        final gender = row.cells.entries
            .where((cell) => _isGenderHeader(cell.value))
            .firstOrNull;
        return (
          name: name.key,
          code: code?.key,
          grade: grade?.key,
          gender: gender?.key,
          start: row.number + 1
        );
      }
    }
    final scores = <int, int>{};
    for (final row in rows.take(40)) {
      for (final cell in row.cells.entries) {
        if (_letters.hasMatch(cell.value))
          scores.update(cell.key, (value) => value + 1, ifAbsent: () => 1);
      }
    }
    final name = scores.keys.fold(
        columns.first,
        (best, column) =>
            (scores[column] ?? 0) > (scores[best] ?? 0) ? column : best);
    return (
      name: name,
      code: null,
      grade: null,
      gender: null,
      start: rows.first.number
    );
  }

  Map<String, ({String label, List<StudentName> students})> namesByGrade(
      {required int nameColumn,
      required int? codeColumn,
      required int? gradeColumn,
      int? genderColumn,
      required int firstRow}) {
    final groups = <String, ({String label, List<StudentName> students})>{};
    for (final row in rows) {
      if (row.number < firstRow) continue;
      final name = row.cells[nameColumn];
      if (name == null || !_letters.hasMatch(name) || _isNameHeader(name))
        continue;
      final grade = row.cells[gradeColumn] ?? '';
      final key = excelGradeKey(grade);
      final group = groups.putIfAbsent(
          key, () => (label: grades.contains(key) ? key : grade, students: []));
      group.students.add((
        name: name,
        code: row.cells[codeColumn] ?? '',
        gender: row.cells[genderColumn] ?? '',
        row: row.number,
      ));
    }
    return groups;
  }
}

int? _columnIndex(String value) {
  final match = RegExp(r'^([A-Za-z]{1,3})[0-9]+$').firstMatch(value);
  if (match == null) return null;
  var number = 0;
  for (final letter in match[1]!.toUpperCase().codeUnits) {
    number = number * 26 + letter - 64;
  }
  return number - 1;
}

Iterable<XmlElement> _elements(XmlNode node, String name) => node.descendants
    .whereType<XmlElement>()
    .where((item) => item.name.local == name);

String _cellText(XmlElement element) => _elements(element, 't')
    .where((item) => item.parentElement?.name.local != 'rPh')
    .map((item) => item.innerText)
    .join();

T? _at<T>(List<T> values, int index) =>
    index >= 0 && index < values.length ? values[index] : null;

class _RosterWorkbook {
  _RosterWorkbook(Uint8List bytes) : archive = ZipDecoder().decodeBytes(bytes);
  final Archive archive;
  int _readSize = 0;

  XmlDocument? document(String path) {
    final file = archive.findFile(path);
    if (file == null || !file.isFile) return null;
    _readSize += file.size;
    if (_readSize > 40 * 1024 * 1024)
      throw const FormatException('ملف Excel كبير جدًا');
    return XmlDocument.parse(utf8.decode(file.content));
  }

  String? _target(String origin, XmlElement relation) {
    final target = relation.getAttribute('Target');
    if (target == null || relation.getAttribute('TargetMode') == 'External')
      return null;
    final uri = Uri(path: '/$origin').resolve(target);
    if (uri.hasScheme || uri.hasAuthority || uri.hasQuery || uri.hasFragment)
      return null;
    return Uri.decodeComponent(uri.path).replaceFirst('/', '');
  }

  List<ExcelRosterSheet> sheets() {
    final package = document('_rels/.rels');
    final root = package == null
        ? null
        : _elements(package, 'Relationship')
            .where((item) =>
                item.getAttribute('Type')?.endsWith('/officeDocument') ?? false)
            .firstOrNull;
    final path = root == null ? 'xl/workbook.xml' : _target('', root);
    if (path == null) return [];
    final workbook = document(path);
    if (workbook == null) return [];
    final slash = path.lastIndexOf('/') + 1;
    final relations = document(
        path.substring(0, slash) + '_rels/' + path.substring(slash) + '.rels');
    if (relations == null) return [];
    final links = {
      for (final item in _elements(relations, 'Relationship'))
        item.getAttribute('Id'): item
    };
    XmlDocument? part(String suffix) {
      final relation = links.values
          .where((item) =>
              item.getAttribute('Type')?.endsWith('/$suffix') ?? false)
          .firstOrNull;
      final target = relation == null ? null : _target(path, relation);
      return target == null ? null : document(target);
    }

    final strings = part('sharedStrings');
    final shared = strings == null
        ? <String>[]
        : _elements(strings, 'si').map(_cellText).toList();
    final styles = part('styles');
    final formats = styles == null
        ? const <String?, String?>{}
        : {
            for (final item in _elements(styles, 'numFmt'))
              item.getAttribute('numFmtId'): item.getAttribute('formatCode'),
          };
    final xfs =
        styles == null ? null : _elements(styles, 'cellXfs').firstOrNull;
    final widths = xfs?.childElements.map((item) {
          final format = formats[item.getAttribute('numFmtId')];
          return format != null && RegExp(r'^0{2,30}$').hasMatch(format)
              ? format.length
              : 0;
        }).toList() ??
        [];

    final sheets = <ExcelRosterSheet>[];
    for (final sheet in _elements(workbook, 'sheet')) {
      final id = sheet.attributes
          .where((attr) => attr.name.local == 'id')
          .firstOrNull
          ?.value;
      final link = links[id];
      if (link == null ||
          link.getAttribute('Type')?.endsWith('/worksheet') != true) continue;
      final target = _target(path, link);
      final doc = target == null ? null : document(target);
      if (doc == null) continue;
      final rows = _rows(doc, shared, widths);
      if (rows.isNotEmpty)
        sheets
            .add(ExcelRosterSheet(sheet.getAttribute('name') ?? 'ورقة', rows));
    }
    return sheets;
  }

  List<ExcelRosterRow> _rows(
      XmlDocument document, List<String> shared, List<int> widths) {
    final rows = <ExcelRosterRow>[];
    var rowNumber = 0;
    for (final row in _elements(document, 'row')) {
      rowNumber = int.tryParse(row.getAttribute('r') ?? '') ?? rowNumber + 1;
      final values = <int, String>{};
      var column = 0;
      for (final cell
          in row.childElements.where((cell) => cell.name.local == 'c')) {
        column = _columnIndex(cell.getAttribute('r') ?? '') ?? column;
        final raw = cell.childElements
                .where((item) => item.name.local == 'v')
                .firstOrNull
                ?.innerText ??
            '';
        final type = cell.getAttribute('t');
        var text = switch (type) {
          's' => _at(shared, int.tryParse(raw) ?? -1) ?? '',
          'inlineStr' => _cellText(cell),
          'e' || 'b' => '',
          _ => raw,
        };
        if ((type == null || type == 'n') && text.isNotEmpty) {
          final style = int.tryParse(cell.getAttribute('s') ?? '') ?? 0;
          final width = _at(widths, style) ?? 0;
          final number = double.tryParse(text);
          if (number != null &&
              number.isFinite &&
              number >= 0 &&
              number < 1e16 &&
              number.truncateToDouble() == number) {
            text = number.toStringAsFixed(0).padLeft(width, '0');
          }
        }
        text = text.trim();
        if (text.isNotEmpty) values[column] = text;
        column++;
      }
      if (values.isNotEmpty) rows.add(ExcelRosterRow(rowNumber, values));
    }
    return rows;
  }
}

List<ExcelRosterSheet> readExcelRoster(Uint8List bytes) =>
    _RosterWorkbook(bytes).sheets();
