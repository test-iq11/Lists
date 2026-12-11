import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:archive/archive.dart';
import 'package:exam_lists/approved_studio.dart';
import 'package:exam_lists/roster_excel.dart';
import 'package:exam_lists/roster_import.dart';
import 'package:exam_lists/studio_data.dart';
import 'package:exam_lists/studio_trash.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Uint8List _workbook(
    {bool withGrades = false,
    bool withGender = false,
    bool withUnspecified = false}) {
  final parts = {
    '_rels/.rels':
        '<Relationships><Relationship Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/></Relationships>',
    'xl/workbook.xml':
        '<workbook xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"><sheets><sheet name="الشعبة الأولى" r:id="a"/><sheet name="الشعبة الثانية" r:id="b"/></sheets></workbook>',
    'xl/_rels/workbook.xml.rels':
        '<Relationships><Relationship Id="a" Type="/worksheet" Target="worksheets/data.xml"/><Relationship Id="b" Type="/worksheet" Target="/xl/worksheets/other.xml"/><Relationship Id="s" Type="/sharedStrings" Target="sharedStrings.xml"/><Relationship Id="f" Type="/styles" Target="styles.xml"/></Relationships>',
    'xl/sharedStrings.xml':
        '<sst><si><t>رقم القيد</t></si><si><t>اسم التلميذ</t></si><si><r><t>أحمد</t></r><r><t xml:space="preserve"> سالم</t></r></si></sst>',
    'xl/styles.xml':
        '<styleSheet><numFmts><numFmt numFmtId="164" formatCode="0000"/></numFmts><cellXfs><xf numFmtId="0"/><xf numFmtId="164"/></cellXfs></styleSheet>',
    'xl/worksheets/data.xml': '<worksheet><sheetData><row r="2"><c r="A2" t="inlineStr"><is><t>قائمة الفصل</t></is></c></row>'
        '<row r="4"><c r="C4" t="s"><v>0</v></c><c r="D4" t="s"><v>1</v></c>'
        '${withGrades ? '<c r="F4" t="inlineStr"><is><t>الصف الدراسي</t></is></c><c r="H4" t="inlineStr"><is><t>الشعبة</t></is></c>' : ''}'
        '${withGender ? '<c r="I4" t="inlineStr"><is><t>الجنس</t></is></c>' : ''}</row>'
        '<row r="5"><c r="C5" s="1"><v>7</v></c><c r="D5" t="s"><v>2</v></c>'
        '${withGrades ? '<c r="F5" t="inlineStr"><is><t>الصف الخامس الابتدائي</t></is></c>' : ''}'
        '${withGender ? '<c r="I5"><v>2</v></c>' : ''}</row>'
        '<row r="8"><c r="C8" t="inlineStr"><is><t>0008</t></is></c><c r="D8" t="inlineStr"><is><t>سارة علي</t></is></c>'
        '${withGrades ? '<c r="F8"><v>4</v></c><c r="H8" t="inlineStr"><is><t>ب</t></is></c>' : ''}'
        '${withGender ? '<c r="I8"><v>1</v></c>' : ''}</row>'
        '${withGrades ? '<row r="9"><c r="D9" t="inlineStr"><is><t>ليلى يوسف</t></is></c><c r="F9" t="inlineStr"><is><t>۵</t></is></c></row><row r="10"><c r="D10" t="inlineStr"><is><t>اسم بلا صف</t></is></c></row>' : ''}'
        '${withUnspecified ? '<row r="11"><c r="D11" t="inlineStr"><is><t>نور خليل</t></is></c></row>' : ''}'
        '</sheetData></worksheet>',
    'xl/worksheets/other.xml':
        '<worksheet><sheetData><row r="1"><c r="A1" t="inlineStr"><is><t>الاسم</t></is></c></row><row r="2"><c r="A2" t="inlineStr"><is><t>مريم حسن</t></is></c></row></sheetData></worksheet>',
  };
  final archive = Archive();
  for (final entry in parts.entries) {
    archive.addFile(ArchiveFile.string(entry.key, entry.value));
  }
  return Uint8List.fromList(ZipEncoder().encode(archive));
}

class _ExcelPicker extends FilePicker {
  _ExcelPicker({this.withGrades = false, this.withUnspecified = false});

  final bool withGrades;
  final bool withUnspecified;

  @override
  Future<FilePickerResult?> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    bool allowCompression = true,
    int compressionQuality = 30,
    bool allowMultiple = false,
    bool withData = false,
    bool withReadStream = false,
    bool lockParentWindow = false,
    bool readSequential = false,
  }) async {
    expect(allowedExtensions, ['xlsx']);
    expect(withData, isTrue);
    final bytes =
        _workbook(withGrades: withGrades, withUnspecified: withUnspecified);
    return FilePickerResult(
        [PlatformFile(name: 'الطلبة.xlsx', size: bytes.length, bytes: bytes)]);
  }
}

StudentName _student(String name,
        [String code = '', String gender = '', int row = 0]) =>
    (name: name, code: code, gender: gender, row: row);

StudioList _list(String id, List<Map<String, dynamic>> students,
        {String grade = 'الخامس الابتدائي', String? title}) =>
    StudioList({
      'id': id,
      'title': title ?? id,
      'grade': grade,
      'students': students,
    });

Future<void> _openPreview(WidgetTester tester) async {
  await tester.pumpAndSettle();
  await tester.tap(find.text('استيراد Excel'));
  for (var i = 0;
      i < 100 && find.text('استيراد الأسماء').evaluate().isEmpty;
      i++) {
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await tester.pump(const Duration(milliseconds: 30));
  }
  await tester.pumpAndSettle();
}

Future<ui.Image> _setUpPreview(WidgetTester tester, FilePicker picker) async {
  tester.view.physicalSize = const Size(390, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  FilePicker.platform = picker;
  final logo = (await tester.runAsync(() async {
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawColor(Colors.white, ui.BlendMode.src);
    final picture = recorder.endRecording();
    final image = await picture.toImage(16, 16);
    picture.dispose();
    return image;
  }))!;
  addTearDown(logo.dispose);
  return logo;
}

void main() {
  test(
      'XLSX handles sparse rows, shared and inline text, sheets and formatted identifiers',
      () {
    final sheets = readExcelRoster(_workbook());
    expect(sheets.map((sheet) => sheet.title),
        ['الشعبة الأولى', 'الشعبة الثانية']);
    expect(sheets.first.columns, [0, 2, 3]);
    expect(sheets.first.suggestedMapping(),
        (name: 3, code: 2, grade: null, gender: null, start: 5));
    expect(
        sheets.first
            .namesByGrade(
                nameColumn: 3,
                codeColumn: 2,
                gradeColumn: null,
                firstRow: 5)['']!
            .students,
        [
          _student('أحمد سالم', '0007', '', 5),
          _student('سارة علي', '0008', '', 8),
        ]);
    expect(sheets.last.suggestedMapping(),
        (name: 0, code: null, grade: null, gender: null, start: 2));
    expect(
        sheets.last
            .namesByGrade(
                nameColumn: 0,
                codeColumn: null,
                gradeColumn: null,
                firstRow: 2)['']!
            .students
            .single
            .name,
        'مريم حسن');
  });

  test('detects the grade column and groups written and numeric grade values',
      () {
    final sheet = readExcelRoster(_workbook(withGrades: true)).first;
    expect(sheet.suggestedMapping(),
        (name: 3, code: 2, grade: 5, gender: null, start: 5));
    final groups = sheet.namesByGrade(
        nameColumn: 3, codeColumn: 2, gradeColumn: 5, firstRow: 5);
    expect(groups['الخامس']!.students.map((student) => student.name),
        ['أحمد سالم', 'ليلى يوسف']);
    expect(groups['الرابع']!.students.single.name, 'سارة علي');
    expect(groups['']!.students.single.name, 'اسم بلا صف');
    expect(excelGradeKey('الصف الرابع المتوسط'), 'الرابع المتوسط');
  });

  test('detects explicit gender and lets the user define numeric codes', () {
    final sheet = readExcelRoster(_workbook(withGender: true)).first;
    expect(sheet.suggestedMapping().gender, 8);
    final students = sheet
        .namesByGrade(
            nameColumn: 3,
            codeColumn: 2,
            gradeColumn: null,
            genderColumn: 8,
            firstRow: 5)['']!
        .students;
    expect(students.map((student) => student.gender), ['2', '1']);
    expect(excelGender('١'), RosterGender.unspecified);
    expect(excelGender('أنثى'), RosterGender.female);
    expect(excelGender('M'), RosterGender.male);
    final genders = {
      for (final student in students)
        student: excelGender(
            student.gender, {'1': RosterGender.male, '2': RosterGender.female}),
    };
    expect(sortRosterNames(students, genders).map((student) => student.name),
        ['سارة علي', 'أحمد سالم']);
  });

  test('sorts Arabic names alphabetically within each suggested group', () {
    final students = [
      _student('محمد جاسم'),
      _student('سَارة بدر'),
      _student('نور هاشم'),
      _student('أحمد عباس'),
      _student('آلاء كريم'),
      _student('إبراهيم علي'),
    ];
    final genders = {
      for (final student in students)
        student: suggestRosterGender(student.name),
    };
    expect(genders[_student('نور هاشم')], RosterGender.unspecified);
    final list = _list('الرياضيات', [{}]);
    RosterImport(list, students, genders: genders).apply(list);
    expect(list.rows.map((row) => row['name']), [
      'إبراهيم علي',
      'أحمد عباس',
      'محمد جاسم',
      'آلاء كريم',
      'سَارة بدر',
      'نور هاشم',
    ]);
  });

  test('import protects populated rows, links known IDs and skips duplicates',
      () {
    final list = _list('الرياضيات', [
      {
        'name': 'الاسم السابق',
        'code': '٠٠٠١',
        'values': {'score': '88'}
      },
      {
        'values': {'score': '91'}
      },
      {
        'code': '٠٠٠٧',
        'values': {'score': '97'}
      },
      {},
    ]);
    final roster = RosterImport(list, [
      _student('اسم مكرر', '0001'),
      _student('سارة علي', '0008'),
      _student('أحمد سالم', '0007'),
      _student('أحمد سالم', '0007'),
      _student('مريم حسن'),
    ]);
    expect(roster.skipped, 2);
    expect(roster.canImport, isTrue);
    roster.apply(list);
    expect(list.rows.map((row) => row['name']),
        ['الاسم السابق', null, 'أحمد سالم', 'سارة علي', 'مريم حسن']);
    expect(list.rows[2], {
      'name': 'أحمد سالم',
      'code': '٠٠٠٧',
      'values': {'score': '97'}
    });
    expect(list.rows[1], {
      'values': {'score': '91'}
    });
    expect(RosterImport(list, [_student('مريم حسن')]).canImport, isFalse);
  });

  test('trash restores the original data and order after a reload', () {
    final draft = <String, dynamic>{};
    final active = [
      _list('قبل', [{}]),
      _list('الرياضيات', [
        {
          'name': 'علي',
          'values': {'score': '98'}
        }
      ]),
      _list('بعد', [{}])
    ];
    final trash = StudioTrash(draft, active);
    expect(trash.move(active[1]), isTrue);
    expect(active.map((list) => list.id), ['قبل', 'بعد']);
    final reloaded = StudioTrash(
        jsonDecode(jsonEncode(draft)) as Map<String, dynamic>, active);
    expect(reloaded.restore('الرياضيات'), isTrue);
    expect(active.map((list) => list.id), ['قبل', 'الرياضيات', 'بعد']);
    expect(active[1].rows.single, {
      'name': 'علي',
      'values': {'score': '98'}
    });
    expect(reloaded.restore('الرياضيات'), isFalse);
  });

  testWidgets(
      'user reviews a shared name before importing a workbook without a gender column',
      (tester) async {
    final logo =
        await _setUpPreview(tester, _ExcelPicker(withUnspecified: true));

    final current = _list('الرياضيات', [{}]);
    final other = _list('اللغة العربية', [
      {'name': 'طالب في قائمة أخرى'}
    ]);
    Map<String, dynamic>? saved;
    await tester.pumpWidget(MaterialApp(
      builder: (_, child) =>
          Directionality(textDirection: TextDirection.rtl, child: child!),
      home: ApprovedStudio(
        draft: {
          'selected': current.id,
          'printSettingsVersion': 2,
          'lists': [current.data, other.data]
        },
        logo: logo,
        onSave: (draft) async {
          saved = draft;
        },
      ),
    ));
    await _openPreview(tester);
    expect(find.text('أحمد سالم'), findsOneWidget);
    expect(find.text('سارة علي'), findsOneWidget);
    expect(saved, isNull);
    final review = find.text('مراجعة تصنيف الأسماء');
    await tester.ensureVisible(review);
    await tester.tap(review);
    await tester.pumpAndSettle();
    expect(find.text('نور خليل').hitTestable(), findsOneWidget);
    await tester.tap(find.text('غير محدد'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ذكر'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('اعتماد التصنيف'));
    await tester.pumpAndSettle();
    expect(saved, isNull);
    await tester.tap(find.text('استيراد الأسماء'));
    await tester.pumpAndSettle();
    final lists = (saved!['lists'] as List)
        .cast<Map<String, dynamic>>()
        .map(StudioList.new)
        .toList();
    expect(lists.first.rows, [
      {'name': 'أحمد سالم', 'code': '0007'},
      {'name': 'نور خليل'},
      {'name': 'سارة علي', 'code': '0008'},
    ]);
    expect(lists.last.rows.single['name'], 'طالب في قائمة أخرى');
  });

  testWidgets('routes each grade to its own list and waits for unmapped rows',
      (tester) async {
    final logo = await _setUpPreview(tester, _ExcelPicker(withGrades: true));
    final fifth = _list('fifth', [{}], title: 'الرياضيات');
    final fourth = _list('fourth', [{}], grade: 'الرابع', title: 'الرياضيات');
    final other = _list(
        'other',
        [
          {'name': 'طالب سابق'}
        ],
        grade: 'الرابع',
        title: 'العلوم');
    final writes = <Map<String, dynamic>>[];
    await tester.pumpWidget(MaterialApp(
      builder: (_, child) =>
          Directionality(textDirection: TextDirection.rtl, child: child!),
      home: ApprovedStudio(
        draft: {
          'selected': fifth.id,
          'printSettingsVersion': 2,
          'lists': [fifth.data, fourth.data, other.data]
        },
        logo: logo,
        onSave: (draft) async => writes.add(draft),
      ),
    ));

    await _openPreview(tester);
    expect(find.text('الخامس · الرياضيات'), findsOneWidget);
    expect(find.text('الرابع · الرياضيات'), findsOneWidget);
    expect(writes, isEmpty);
    final confirm = find.widgetWithText(FilledButton, 'استيراد الأسماء');
    expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
    final missingGrade = find.text('صف غير مذكور · ١ اسمًا');
    await tester.ensureVisible(missingGrade);
    final choose = find.text('اختر').last;
    await tester.ensureVisible(choose);
    await tester.tap(choose);
    await tester.pumpAndSettle();
    await tester.tap(find.text('تجاوز هذه المجموعة'));
    await tester.pumpAndSettle();
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    final lists = (writes.single['lists'] as List)
        .cast<Map<String, dynamic>>()
        .map(StudioList.new)
        .toList();
    expect(lists[0].rows.map((row) => row['name']), ['أحمد سالم', 'ليلى يوسف']);
    expect(lists[1].rows.single, {'name': 'سارة علي', 'code': '0008'});
    expect(lists[2].rows.single, {'name': 'طالب سابق'});
  });
}
