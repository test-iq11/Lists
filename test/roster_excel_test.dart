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

Uint8List _workbook() {
  const parts = {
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
    'xl/worksheets/data.xml':
        '<worksheet><sheetData><row r="2"><c r="A2" t="inlineStr"><is><t>قائمة الفصل</t></is></c></row><row r="4"><c r="C4" t="s"><v>0</v></c><c r="D4" t="s"><v>1</v></c></row><row r="5"><c r="C5" s="1"><v>7</v></c><c r="D5" t="s"><v>2</v></c></row><row r="8"><c r="C8" t="inlineStr"><is><t>0008</t></is></c><c r="D8" t="inlineStr"><is><t>سارة علي</t></is></c></row></sheetData></worksheet>',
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
    final bytes = _workbook();
    return FilePickerResult(
        [PlatformFile(name: 'الطلبة.xlsx', size: bytes.length, bytes: bytes)]);
  }
}

StudioList _list(String id, List<Map<String, dynamic>> students) => StudioList({
      'id': id,
      'title': id,
      'grade': 'الخامس الابتدائي',
      'students': students,
    });

void main() {
  test(
      'XLSX handles sparse rows, shared and inline text, sheets and formatted identifiers',
      () {
    final sheets = readExcelRoster(_workbook());
    expect(sheets.map((sheet) => sheet.title),
        ['الشعبة الأولى', 'الشعبة الثانية']);
    expect(sheets.first.columns, [0, 2, 3]);
    expect(sheets.first.suggestedMapping(), (name: 3, code: 2, start: 5));
    expect(sheets.first.names(nameColumn: 3, codeColumn: 2, firstRow: 5), [
      (name: 'أحمد سالم', code: '0007'),
      (name: 'سارة علي', code: '0008'),
    ]);
    expect(sheets.last.suggestedMapping(), (name: 0, code: null, start: 2));
    expect(
        sheets.last
            .names(nameColumn: 0, codeColumn: null, firstRow: 2)
            .single
            .name,
        'مريم حسن');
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
      (name: 'اسم مكرر', code: '0001'),
      (name: 'أحمد سالم', code: '0007'),
      (name: 'أحمد سالم', code: '0007'),
      (name: 'سارة علي', code: '0008'),
      (name: 'مريم حسن', code: ''),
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
    expect(
        RosterImport(list, [(name: 'مريم حسن', code: '')]).canImport, isFalse);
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
      'user previews a picked workbook before importing to the current list',
      (tester) async {
    tester.view.physicalSize = const Size(390, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    FilePicker.platform = _ExcelPicker();
    final logo = (await tester.runAsync(() async {
      final recorder = ui.PictureRecorder();
      ui.Canvas(recorder).drawColor(Colors.white, ui.BlendMode.src);
      final picture = recorder.endRecording();
      final image = await picture.toImage(16, 16);
      picture.dispose();
      return image;
    }))!;
    addTearDown(logo.dispose);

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
    await tester.pumpAndSettle();
    await tester.tap(find.text('استيراد Excel'));
    for (var i = 0;
        i < 100 && find.text('استيراد الأسماء').evaluate().isEmpty;
        i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump(const Duration(milliseconds: 30));
    }
    await tester.pumpAndSettle();
    expect(find.text('أحمد سالم'), findsOneWidget);
    expect(find.text('سارة علي'), findsOneWidget);
    expect(saved, isNull);
    await tester.tap(find.text('استيراد الأسماء'));
    await tester.pumpAndSettle();
    final lists = (saved!['lists'] as List)
        .cast<Map<String, dynamic>>()
        .map(StudioList.new)
        .toList();
    expect(lists.first.rows, [
      {'name': 'أحمد سالم', 'code': '0007'},
      {'name': 'سارة علي', 'code': '0008'},
    ]);
    expect(lists.last.rows.single['name'], 'طالب في قائمة أخرى');
  });
}
