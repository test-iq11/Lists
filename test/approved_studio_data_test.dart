import 'dart:convert';
import 'dart:io';

import 'package:exam_lists/model.dart';
import 'package:exam_lists/studio_data.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final templates =
      (jsonDecode(File('assets/templates.json').readAsStringSync()) as List)
          .cast<Map<String, dynamic>>()
          .map(Template.new)
          .toList();
  final math = templates.firstWhere((item) => item.id == 'الخامس|الرياضيات');

  test('the approved screen starts on its original paper with all 51 templates',
      () {
    final state = makeApprovedStudioDraft(
      templates: templates,
      values: defaults(),
      edits: {},
      rosters: {},
      hasSavedDraft: false,
    );
    expect(state['selected'], 'github-fifth-math');
    final lists = (state['lists'] as List).cast<Map<String, dynamic>>();
    expect(lists, hasLength(51));
    final original =
        lists.singleWhere((list) => list['id'] == 'github-fifth-math');
    expect(original['students'], hasLength(29));
    expect(original['section'], isEmpty);
    expect(original['sourceColumns'], hasLength(6));
    expect((original['source'] as Map)['cells'], hasLength(math.cells.length));
  });

  test('existing list settings, optional section, names and cell edits migrate',
      () {
    final values = defaults()
      ..addAll({
        'grade': math.grade,
        'subject': math.subject,
        'section': 'ب',
        'names': '٢١٠١ | أحمد',
        'pages|' + math.id: '2',
        'design|' + math.id: 'style-21',
        'printCopies': '3',
      });
    final key = listKey(values);
    final draft = makeApprovedStudioDraft(
      templates: templates,
      values: values,
      edits: {'$key|0|3': '95'},
      rosters: {},
      hasSavedDraft: true,
    );
    final lists = (draft['lists'] as List).cast<Map<String, dynamic>>();
    final list = lists.singleWhere((item) => item['id'] == 'github-fifth-math');
    expect(draft['copies'], 3);
    expect(list['section'], 'ب');
    expect(list['pages'], 2);
    expect(list['paperStyle'], 'style-21');
    final row = (list['students'] as List).first as Map;
    expect(row['name'], 'أحمد');
    expect(row['code'], '٢١٠١');
    expect((row['values'] as Map)['col-3'], '٩٥');
  });
}
