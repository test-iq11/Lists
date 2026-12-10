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

const studioMaxRows = 200;
const studioMaxCopies = 50;

int studioCopyCount(Object? value) =>
    (int.tryParse(en('$value')) ?? 1).clamp(1, studioMaxCopies);

void migrateStudioPrintSettings(Map<String, dynamic> draft) {
  if (draft['printSettingsVersion'] == 2) return;
  final legacyCopies = studioCopyCount(draft['copies']);
  for (final item in (draft['lists'] as List).cast<Map<String, dynamic>>()) {
    final oldPageCount = int.tryParse(en('${item['pages']}'));
    item['printCopies'] =
        legacyCopies > 1 ? legacyCopies : studioCopyCount(oldPageCount);
    item['pages'] = 'auto';
  }
  draft.remove('copies');
  draft['printSettingsVersion'] = 2;
}

class StudioList {
  StudioList(this.data);

  final Map<String, dynamic> data;

  String get id => text('id');
  String get title => text('title');
  String get grade =>
      norm(text('grade').replaceFirst(RegExp(r'\s+الابتدائي$'), ''));
  String get section => text('section').trim();
  bool get isPrimary =>
      norm(text('sourceTitle')) == 'النتائج العامة' ||
      norm(title) == 'النتائج العامة';
  String get style => text('paperStyle');
  int? get requestedPages => int.tryParse(text('pages'))?.clamp(1, 50);
  int get copies => studioCopyCount(data['printCopies']);
  String text(String key) => data[key]?.toString() ?? '';

  List<Map<String, dynamic>> get rows =>
      (data['students'] as List).cast<Map<String, dynamic>>();

  List<Map<String, dynamic>> get columns {
    final stored = data['customColumns'] ?? data['sourceColumns'];
    if (stored is List && stored.isNotEmpty) {
      return stored.cast<Map<String, dynamic>>();
    }
    if (data['sourceTemplate'] != true && text('design') != 'github') {
      final keys = switch (text('design')) {
        'grades' => [
            'sequence',
            'name',
            'written',
            'oral',
            'practical',
            'total',
            'note'
          ],
        'attendance' => [
            'sequence',
            'name',
            'code',
            'presence',
            'time',
            'signature'
          ],
        'compact' => ['sequence', 'name', 'code', 'score'],
        'formal' || '' => ['sequence', 'code', 'name', 'score', 'note'],
        _ => ['sequence', 'name', 'code', 'score', 'note'],
      };
      const definitions = {
        'sequence': ('ت', 8),
        'code': ('رقم القيد', 16),
        'name': ('اسم التلميذ', 40),
        'score': ('الدرجة', 13),
        'note': ('الملاحظات', 23),
        'written': ('تحريري', 14),
        'oral': ('شفهي', 13),
        'practical': ('عملي', 13),
        'total': ('المجموع', 13),
        'presence': ('الحضور', 13),
        'time': ('الوقت', 12),
        'signature': ('التوقيع', 20),
      };
      return [
        for (final key in keys)
          {
            'key': key,
            'label': definitions[key]!.$1,
            'width': definitions[key]!.$2
          }
      ];
    }
    return [
      {'key': 'sequence', 'label': 'ت', 'width': 6},
      {'key': 'code', 'label': 'رقم القيد', 'width': 13},
      {'key': 'name', 'label': 'اسم التلميذ', 'width': 40},
      {'key': 'numeric-grade', 'label': 'رقما', 'width': 9, 'group': 'الدرجة'},
      {
        'key': 'written-grade',
        'label': 'كتابة',
        'width': 21,
        'group': 'الدرجة'
      },
      {'key': 'note', 'label': 'الملاحظات', 'width': 24},
    ];
  }

  bool insertRows(int at, int amount) {
    if (at < 0 ||
        at > rows.length ||
        amount < 1 ||
        rows.length + amount > studioMaxRows) return false;
    rows.insertAll(at, List.generate(amount, (_) => <String, dynamic>{}));
    return true;
  }

  int get minimumRows {
    final last = rows.lastIndexWhere((row) =>
        (row['name']?.toString().trim().isNotEmpty ?? false) ||
        (row['code']?.toString().trim().isNotEmpty ?? false) ||
        (row['values'] as Map?)
                ?.values
                .any((value) => value.toString().trim().isNotEmpty) ==
            true);
    return math.max(1, last + 1);
  }

  bool resize(int total) {
    if (total < minimumRows || total > studioMaxRows) return false;
    if (total > rows.length)
      return insertRows(rows.length, total - rows.length);
    rows.removeRange(total, rows.length);
    return true;
  }

  String cellValue(int row, int column) {
    final key = columns[column]['key'];
    if (key == 'sequence') return ar(row + 1);
    final entry = rows[row];
    return (key == 'name' || key == 'code'
                ? entry[key]
                : (entry['values'] as Map?)?[key])
            ?.toString() ??
        '';
  }

  void setCell(int row, int column, String value) {
    final key = columns[column]['key'] as String;
    if (key == 'sequence') return;
    final entry = rows[row];
    if (key == 'name' || key == 'code') {
      entry[key] = value;
    } else {
      final updated = Map<String, dynamic>.from(entry['values'] as Map? ?? {});
      entry['values'] = updated..[key] = value;
    }
  }

  Template get template {
    final fields = columns;
    final source = data['source'] as Map?;
    final nameCol = fields.indexWhere((field) => field['key'] == 'name');
    final depth = source?['depth'] as int? ??
        (fields.any((field) => field['group'] != null) ? 2 : 1);
    final sourceCells = (source?['cells'] as List?)?.cast<Map>() ?? [];
    final matrix = List.generate(
        depth,
        (y) => List.generate(fields.length, (x) {
              final field = fields[x];
              final index = field['sourceIndex'] as int?;
              if (index != null) {
                final match = sourceCells
                    .where((cell) =>
                        index >= (cell['x'] as int) &&
                        index < (cell['x'] as int) + (cell['span'] as int) &&
                        y >= (cell['y'] as int) &&
                        y < (cell['y'] as int) + (cell['rs'] as int))
                    .firstOrNull;
                if (match != null) return (match, x, false);
              } else if (sourceCells.isNotEmpty) {
                final before = fields
                    .take(x)
                    .map((item) => item['sourceIndex'])
                    .whereType<int>()
                    .lastOrNull;
                final after = fields
                    .skip(x + 1)
                    .map((item) => item['sourceIndex'])
                    .whereType<int>()
                    .firstOrNull;
                if (before != null && after != null && before < after) {
                  final group = sourceCells
                      .where((cell) =>
                          before >= (cell['x'] as int) &&
                          after < (cell['x'] as int) + (cell['span'] as int) &&
                          y >= (cell['y'] as int) &&
                          y < (cell['y'] as int) + (cell['rs'] as int) &&
                          (cell['y'] as int) + (cell['rs'] as int) < depth)
                      .firstOrNull;
                  if (group != null) return (group, x, false);
                }
              }
              return (field, x, y == 0 && field['group'] != null);
            }));
    bool same((Map, int, bool) a, (Map, int, bool) b) => a.$3 && b.$3
        ? a.$1['group'] == b.$1['group']
        : a.$3 == b.$3 && identical(a.$1, b.$1);
    final occupied =
        List.generate(depth, (_) => List.filled(fields.length, false));
    final cells = <Map<String, dynamic>>[];
    for (var y = 0; y < depth; y++) {
      for (var x = 0; x < fields.length; x++) {
        if (occupied[y][x]) continue;
        final cell = matrix[y][x];
        final sourceCell = cell.$1.containsKey('x');
        var span = 1, height = 1;
        while (x + span < fields.length &&
            !occupied[y][x + span] &&
            same(cell, matrix[y][x + span])) {
          span++;
        }
        while (y + height < depth &&
            Iterable<int>.generate(span).every((dx) =>
                !occupied[y + height][x + dx] &&
                same(cell, matrix[y + height][x + dx]))) {
          height++;
        }
        for (var dy = 0; dy < height; dy++) {
          occupied[y + dy].fillRange(x, x + span, true);
        }
        cells.add({
          'x': x,
          'y': y,
          'span': span,
          'rs': height,
          'label': cell.$3
              ? cell.$1['group']
              : sourceCell && (span > 1 || y + height < depth)
                  ? cell.$1['label']
                  : fields[x]['label'],
          'dir': cell.$1['dir'] ?? '',
        });
      }
    }
    return Template({
      'g': grade,
      'm': title,
      'sourceG': text('grade'),
      'sourceM': title,
      'cols': fields.length,
      'h': depth,
      'cells': cells,
      'sourceRows': rows.length,
      'nameColumn': nameCol < 0 ? null : nameCol,
    });
  }

  Map<String, String> paperValues(
      Template template, String size, String orientation,
      {PaperMargins margins = const PaperMargins()}) {
    final fields = columns;
    final weights = fields
        .map((field) => (field['width'] as num?)?.toDouble() ?? 12)
        .toList();
    final maxWeight = weights.reduce(math.max);
    return defaults()
      ..addAll({
        for (final key in [
          'section',
          'school',
          'director',
          'principal',
          'date'
        ])
          key: text(key),
        for (final key in ['year', 'exam', 'round'])
          if (data.containsKey(key)) key: text(key),
        'grade': template.grade,
        'subject': title,
        'signatureRole': isPrimary ? 'advisor' : 'teacher',
        'teacher': isPrimary && data.containsKey('advisor')
            ? text('advisor')
            : text('teacher'),
        'size': size,
        'orientation': orientation,
        ...margins.toPaper(),
        'count': '${rows.length}',
        'paperPages': text('pages'),
        'paperDesign': style,
        'pad': text('margin'),
        'bodyAlign': text('alignment') == 'start' ? 'right' : text('alignment'),
        for (final key in ['header', 'metadata', 'sign', 'stats'])
          'show-$key': data[key] == false ? 'off' : 'on',
        for (final (index, weight) in weights.indexed)
          'width|${template.id}|$index':
              '${weight / math.max(maxWeight, 1) * 9}',
      });
  }

  List<PaperPage> pages(String size, String orientation,
      {PaperMargins margins = const PaperMargins()}) {
    final current = template;
    final values = paperValues(current, size, orientation, margins: margins);
    final prefix = listKey(values);
    final fields = columns;
    final edits = <String, String>{};
    for (final (row, entry) in rows.indexed) {
      for (var col = 1; col < fields.length; col++) {
        final key = fields[col]['key'];
        final value = key == 'name' || key == 'code'
            ? entry[key]
            : (entry['values'] as Map?)?[key];
        if (value != null) edits['$prefix|$row|$col'] = value.toString();
      }
    }
    final density = switch (text('density')) {
      'compact' => 1.22,
      'spacious' => .79,
      _ => 1.0
    };
    final capacity = (29 *
            (orientation == 'landscape' ? .65 : 1) *
            (size == 'A3' ? 1.4 : 1) *
            density)
        .floor();
    return makePages(current, values, edits, capacity: capacity);
  }
}

List<StudioList> studioListsForGrade(
        Iterable<StudioList> lists, String grade) =>
    lists.where((list) => list.grade == grade).toList();

List<PaperPage> studioPrintPages(Iterable<StudioList> lists, String size,
        String orientation, PaperMargins margins) =>
    [
      for (final list in lists)
        ..._repeatSheets(
            list.pages(size, orientation, margins: margins), list.copies),
    ];

Iterable<PaperPage> _repeatSheets(List<PaperPage> pages, int copies) sync* {
  for (var index = 0; index < copies; index++) yield* pages;
}
