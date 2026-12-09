import 'model.dart';

Map<String, dynamic> insertTemplateColumn(
    Map<String, dynamic> source, int position, String label) {
  final template = Template(source);
  if (position < 1 || position > template.cols || label.trim().isEmpty) {
    throw ArgumentError('Invalid column position or label');
  }
  final cells = <Map<String, dynamic>>[];
  final covered = List.filled(template.h, false);
  Map<String, dynamic> cell(Cell c, {int? x, int? span}) => {
        'x': x ?? c.x,
        'y': c.y,
        'span': span ?? c.span,
        'rs': c.rs,
        'label': c.label,
        'dir': c.dir,
      };
  for (final c in template.cells) {
    if (c.x >= position) {
      cells.add(cell(c, x: c.x + 1));
    } else if (c.x + c.span <= position) {
      cells.add(cell(c));
    } else if (c.y + c.rs < template.h) {
      cells.add(cell(c, span: c.span + 1));
      for (var y = c.y; y < c.y + c.rs; y++) {
        covered[y] = true;
      }
    } else {
      // Split a bottom-tier merged cell around the inserted heading.
      cells.add(cell(c, span: position - c.x));
      cells.add(cell(c, x: position + 1, span: c.x + c.span - position));
    }
  }
  var labelAvailable = true;
  for (var y = 0; y < covered.length;) {
    if (covered[y]) {
      y++;
      continue;
    }
    final start = y;
    do {
      y++;
    } while (y < covered.length && !covered[y]);
    cells.add({
      'x': position,
      'y': start,
      'span': 1,
      'rs': y - start,
      'label': labelAvailable ? label.trim() : '',
      'dir': ''
    });
    labelAvailable = false;
  }
  cells.sort((a, b) {
    final byRow = (a['y'] as int).compareTo(b['y'] as int);
    return byRow == 0 ? (a['x'] as int).compareTo(b['x'] as int) : byRow;
  });
  return {...source, 'cols': template.cols + 1, 'cells': cells};
}

void shiftColumnWidths(Map<String, String> values, String templateId, int at) {
  final prefix = 'width|$templateId|';
  final affected = values.entries.where((entry) {
    if (!entry.key.startsWith(prefix)) return false;
    final column = int.tryParse(entry.key.substring(prefix.length));
    return column != null && column >= at;
  }).toList();
  for (final entry in affected) {
    values.remove(entry.key);
  }
  for (final entry in affected) {
    final column = int.parse(entry.key.substring(prefix.length)) + 1;
    values['$prefix$column'] = entry.value;
  }
}
