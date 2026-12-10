import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:archive/archive.dart';
import 'package:exam_lists/exports.dart';
import 'package:exam_lists/model.dart';
import 'package:exam_lists/paper.dart';
import 'package:exam_lists/studio_data.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final source =
      (jsonDecode(File('assets/templates.json').readAsStringSync()) as List)
          .cast<Map<String, dynamic>>()
          .map(Template.new)
          .toList();

  Map<String, dynamic> draft() => makeApprovedStudioDraft(
        templates: source,
        values: defaults(),
        edits: {},
        rosters: {},
        hasSavedDraft: false,
      );

  test(
      'legacy sheet choices become complete copies without shortening the list',
      () {
    final values = draft();
    final list = StudioList((values['lists'] as List)
        .cast<Map<String, dynamic>>()
        .firstWhere((item) => item['id'] == values['selected']));
    list.data['pages'] = 2;
    migrateStudioPrintSettings(values);
    expect(list.requestedPages, isNull);
    expect(list.copies, 2);
    const margins = PaperMargins();
    final pages = studioPrintPages([list], 'A4', 'portrait', margins);
    expect(pages, hasLength(2));
    expect(pages.first, same(pages.last));
    expect(pages.first.end - pages.first.start, 29);
    expect(pages.first.t.cols, 6);
    list.data['pages'] = 2;
    migrateStudioPrintSettings(values);
    final split = studioPrintPages([list], 'A4', 'portrait', margins);
    expect(split, hasLength(4));
    expect(split[0], same(split[2]));
    expect(split[1], same(split[3]));
  });

  test('page layout and Word use printable dimensions with all four margins',
      () {
    final values = draft();
    final list = StudioList((values['lists'] as List)
        .cast<Map<String, dynamic>>()
        .firstWhere((item) => item['id'] == values['selected']));
    final full = list.pages('A4', 'portrait').single;
    expect(pdfFormat(full.v).availableWidth / PdfPageFormat.mm,
        closeTo(210, .001));
    expect(pdfFormat(full.v).availableHeight / PdfPageFormat.mm,
        closeTo(297, .001));
    const margins = PaperMargins(top: 5, right: 8, bottom: 11, left: 12);
    final page = list.pages('A4', 'portrait', margins: margins).single;
    expect(paperSize(page.v).width / mm, closeTo(190, .001));
    expect(paperSize(page.v).height / mm, closeTo(281, .001));
    final payload = ZipDecoder().decodeBytes(makeDocx([page]));
    final document =
        utf8.decode(payload.findFile('word/document.xml')!.content);
    expect(
        document,
        contains(
            '<w:pgMar w:top="283" w:bottom="624" w:left="680" w:right="454"'));
    expect(document, contains('اسم التلميذ'));
    expect(document, contains('<w:tbl>'));
  });

  test(
      'a full grade prints in one compact PDF and shares page images between copies',
      () async {
    final values = draft();
    final lists = studioListsForGrade(
        (values['lists'] as List)
            .cast<Map<String, dynamic>>()
            .map(StudioList.new),
        'الخامس');
    expect(lists.length, greaterThanOrEqualTo(8));
    for (final list in lists) {
      list.data['printCopies'] = 2;
    }
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawColor(const ui.Color(0xffffffff), ui.BlendMode.src);
    final picture = recorder.endRecording();
    final logo = await picture.toImage(16, 16);
    picture.dispose();
    addTearDown(logo.dispose);
    final pages =
        studioPrintPages(lists, 'A4', 'portrait', const PaperMargins());
    final distinct = pages.toSet().length;
    expect(pages.length, distinct * 2);
    final pdf = await makePdf(pages, logo, (_, done) {});
    final output = latin1.decode(pdf);
    expect(
        RegExp(r'/Type\s*/Page\b').allMatches(output), hasLength(pages.length));
    expect(RegExp(r'/Filter\s*/DCTDecode').allMatches(output),
        hasLength(distinct));
    expect(pdf.length, lessThan(4 * 1024 * 1024));
  });
}
