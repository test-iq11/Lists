import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:exam_lists/list_edits.dart';
import 'package:exam_lists/model.dart';
import 'package:exam_lists/paper.dart';
import 'package:exam_lists/paper_designs.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final source =
      (jsonDecode(File('assets/templates.json').readAsStringSync()) as List)
          .cast<Map<String, dynamic>>()
          .firstWhere((raw) => raw['g'] == 'الخامس' && raw['m'] == 'رياضيات');
  final template = Template(source);

  Map<String, String> paperValues() => defaults()
    ..addAll({
      'grade': template.grade,
      'subject': template.subject,
      'count': '29',
    });

  test('metadata starts on the same RTL line and section is optional', () {
    final values = paperValues();
    values['section'] = '   ';
    final page = makePages(template, values, {}).first;
    final layout = PaperLayout(page);
    expect(page.hasSection, isFalse);
    expect(layout.elements.containsKey('section'), isFalse);
    expect(page.gradeText, template.sourceGrade);
    final right = layout.elements['grade']!.right;
    expect(layout.elements['subject']!.right, right);
    expect(layout.elements['date']!.right, right);
    expect(
        right, lessThan(layout.pad + (layout.size.width - 2 * layout.pad) / 3));

    values['section'] = ' ب ';
    final withSection = makePages(template, values, {}).first;
    final sectionLayout = PaperLayout(withSection);
    expect(sectionLayout.elements['section']!.right, right);
    expect(withSection.gradeText.endsWith(' / ب'), isTrue);
    expect(
        PaperLayout(makePages(template, values, {}, blank: true).first)
            .elements
            .containsKey('section'),
        isFalse);
  });

  test('per-list paper count balances rows and takes precedence over defaults',
      () {
    final values = paperValues()..['paperPages'] = '3';
    values['pages|' + template.id] = '2';
    final pages = fittedPages(template, values, {});
    expect(pages.map((page) => page.end - page.start), [15, 14]);
    expect(pages.last.end, 29);
    values['pages|' + template.id] = '1';
    expect(fittedPages(template, values, {}).single.end, 29);

    values['pages|' + template.id] = '35';
    final forced = fittedPages(template, values, {});
    expect(forced, hasLength(35));
    expect(forced.last.start, forced.last.end);
    expect(PaperLayout(forced.last).rowHeight.isFinite, isTrue);
  });

  test(
      'inserted rows and columns retain existing names, grades, and header groups',
      () {
    final values = paperValues()..['names'] = '21 | علي\n22 | مريم';
    final key = listKey(values);
    final updated = insertBlankRow(values, {'$key|1|3': '89'}, 1);
    final page = makePages(template, values, updated).first;
    expect(page.value(0, 2), 'علي');
    expect(page.value(1, 2), '');
    expect(page.value(2, 2), 'مريم');
    expect(page.value(2, 3), '٨٩');
    expect(page.end, 30);

    final changed = Template(insertTemplateColumn(source, 4, 'المراجعة'));
    expect(changed.cols, template.cols + 1);
    final group = changed.cells.singleWhere((cell) => cell.label == 'الدرجة');
    expect(group.span, 3);
    final inserted =
        changed.cells.singleWhere((cell) => cell.label == 'المراجعة');
    expect((inserted.x, inserted.y), (4, 1));
    expect(
        shiftCells({'$key|0|4': 'جيد'}, template.grade + '|', 4,
            rows: false, subject: template.subject)['$key|0|5'],
        'جيد');
  });

  test('all 30 design assets load and produce distinct native paper renders',
      () async {
    await PaperDesignCatalog.load();
    expect(PaperDesignCatalog.all, hasLength(30));
    final bytes = await rootBundle.load('assets/logo.png');
    final codec = await ui.instantiateImageCodec(
        bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes));
    final logo = (await codec.getNextFrame()).image;
    codec.dispose();
    final outputs = <String>{};
    try {
      for (final design in PaperDesignCatalog.all) {
        final values = paperValues()..['paperDesign'] = design.id;
        final page = makePages(template, values, {}).first;
        final recorder = ui.PictureRecorder();
        PaperPainter(page, logo)
            .paint(ui.Canvas(recorder), const ui.Size(165, 240));
        final picture = recorder.endRecording();
        final image = await picture.toImage(165, 240);
        picture.dispose();
        try {
          final data = await image.toByteData(format: ui.ImageByteFormat.png);
          expect(data, isNotNull);
          outputs.add(base64Encode(data!.buffer
              .asUint8List(data.offsetInBytes, data.lengthInBytes)));
        } finally {
          image.dispose();
        }
      }
    } finally {
      logo.dispose();
    }
    expect(outputs, hasLength(30));
  });
}
