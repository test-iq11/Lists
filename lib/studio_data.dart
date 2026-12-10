import 'dart:math' as math;

import 'model.dart';

const _mathId = 'الخامس|الرياضيات';

String _studioId(Template template) => template.id == _mathId
    ? 'github-fifth-math'
    : 'template-' + Uri.encodeComponent(template.id);

List<Map<String, dynamic>> _columns(Template template) {
  return List.generate(template.cols, (index) {
    final cells = template.cells.where(
      (cell) => cell.x <= index && cell.x + cell.span > index,
    );
    final leaf = cells.lastOrNull;
    final label = leaf?.label ?? '';
    final key = switch (index) {
      0 => 'sequence',
      _ when index == template.nameCol => 'name',
      1 when template.nameCol == 2 => 'code',
      _ when label.replaceAll('ـ', '').contains('ملاحظ') => 'note-$index',
      _ => 'col-$index',
    };
    return {
      'key': key,
      'label': label,
      'width': template.id == _mathId && template.cols == 6
          ? [5.14706, 11.0294, 35.2941, 7.35294, 19.1176, 22.0588][index]
          : template.weights[index],
      'sourceIndex': index,
    };
  });
}

Map<String, dynamic> makeApprovedStudioDraft({
  required List<Template> templates,
  required Map<String, String> values,
  required Map<String, String> edits,
  required Map<String, String> rosters,
  required bool hasSavedDraft,
}) {
  final selectedTemplate = hasSavedDraft
      ? templates
          .where((template) =>
              template.grade == values['grade'] &&
              template.subject == values['subject'])
          .firstOrNull
      : templates.where((template) => template.id == _mathId).firstOrNull;
  final current = selectedTemplate ?? templates.first;
  final lists = <Map<String, dynamic>>[];

  for (final template in templates) {
    final isCurrent = current.id == template.id;
    final paperValues = Map<String, String>.of(values)
      ..['grade'] = template.grade
      ..['subject'] = template.subject
      ..['section'] = isCurrent ? values['section']?.trim() ?? '' : '';
    if (!isCurrent) {
      paperValues['names'] = rosters[rosterKey(paperValues)] ?? '';
      paperValues['teacher'] = '';
    }
    final originals = rosterRows(paperValues);
    final fallback = template.sourceRows > 0 ? template.sourceRows : 28;
    final total = math.max(
      originals.length,
      hasSavedDraft && isCurrent
          ? paperRowCount(paperValues, originals.length)
          : fallback,
    );
    final paper = PaperPage(
        template, paperValues, edits, false, 0, total, 0, 1, originals);
    final columns = _columns(template);
    final students = List.generate(total, (row) {
      final extra = <String, String>{};
      String code = '';
      for (var i = 1; i < columns.length; i++) {
        final key = columns[i]['key'] as String;
        if (key == 'name') continue;
        final value = paper.value(row, i);
        if (key == 'code') {
          code = value;
        } else if (value.isNotEmpty) {
          extra[key] = value;
        }
      }
      return <String, dynamic>{
        'name': paper.value(row, template.nameCol),
        'code': code,
        if (extra.isNotEmpty) 'values': extra,
      };
    });

    final style = paperDesignId(values, template);
    lists.add({
      'id': _studioId(template),
      'title': template.subject,
      'grade': template.grade + ' الابتدائي',
      'section': paperValues['section'] ?? '',
      'design': 'github',
      'pages': pageCount(values, template) ?? 'auto',
      'approved': false,
      'school': values['school'] ?? '',
      'director': values['director'] ?? '',
      'principal': values['principal'] ?? '',
      'teacher': paperValues['teacher'] ?? '',
      'year': values['year'] ?? '',
      'exam': values['exam'] ?? '',
      'round': values['round'] ?? '',
      'date': isCurrent && hasSavedDraft ? values['date'] ?? '' : '',
      'alignment': 'design',
      'density': 'standard',
      'margin': 6.5,
      'header': true,
      'metadata': true,
      'sign': true,
      'stats': true,
      if (style.isNotEmpty) 'paperStyle': style,
      'sourceTemplate': template.id == _mathId,
      'sourceTitle': template.subject,
      'sourceGradeLabel': template.grade + ' الابتدائي',
      'source': {
        'grade': template.sourceGrade,
        'subject': template.sourceSubject,
        'depth': template.h,
        'cells': [
          for (final cell in template.cells)
            {
              'x': cell.x,
              'y': cell.y,
              'span': cell.span,
              'rs': cell.rs,
              'label': cell.label,
              'dir': cell.dir,
            },
        ],
      },
      'sourceColumns': columns,
      'students': students,
    });
  }
  return {
    'selected': _studioId(current),
    'size': values['size'] ?? 'A4',
    'orientation': values['orientation'] ?? 'portrait',
    'copies': int.tryParse(en(values['printCopies'] ?? '1')) ?? 1,
    'lists': lists,
  };
}
