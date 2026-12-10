part of 'approved_studio.dart';

int _columnCounter = 0;
String _newColumnKey() =>
    'column-${DateTime.now().microsecondsSinceEpoch}-${_columnCounter++}';

List<Map<String, dynamic>> _editableColumns(StudioList list) =>
    [for (final column in list.columns) Map<String, dynamic>.of(column)];

class _ColumnControls extends StatelessWidget {
  const _ColumnControls({required this.list, required this.onChanged});

  final StudioList list;
  final ValueChanged<List<Map<String, dynamic>>> onChanged;

  String groupAt(int index) {
    final column = list.columns[index];
    if (column['standalone'] == true) return '';
    return (column['manualGroup'] ??
            column['group'] ??
            list.template.cells
                .where((cell) =>
                    cell.span > 1 &&
                    index >= cell.x &&
                    index < cell.x + cell.span)
                .firstOrNull
                ?.label ??
            '')
        .toString();
  }

  Future<void> edit(BuildContext context, int index) async {
    final columns = _editableColumns(list);
    final field = columns[index];
    final form = GlobalKey<FormState>();
    var title = field['label'] as String;
    var width = (field['width'] as num?)?.toDouble() ?? 12;
    var direction = field['direction']?.toString() ??
        list.template.cells
            .where((cell) => cell.x == index && cell.span == 1)
            .lastOrNull
            ?.dir ??
        '';
    final saved = await _showStudioDialog<bool>(
        context,
        (dialog) => _StudioDialog(
              title: const Text('خصائص العمود'),
              content: Form(
                  key: form,
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    TextFormField(
                        key: const ValueKey('editor-column-title'),
                        initialValue: title,
                        decoration:
                            const InputDecoration(labelText: 'عنوان العمود'),
                        validator: (text) {
                          title = text?.trim() ?? '';
                          return title.isEmpty ? 'أدخل عنوان العمود' : null;
                        }),
                    const SizedBox(height: 8),
                    TextFormField(
                        key: const ValueKey('editor-column-width'),
                        initialValue: ar(width.toStringAsFixed(
                            width == width.roundToDouble() ? 0 : 1)),
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        decoration: const InputDecoration(
                            labelText: 'عرض العمود النسبي',
                            helperText: 'العرض ٢٠ يساوي ضعف العرض ١٠'),
                        validator: (text) {
                          final value = double.tryParse(
                              en(text?.trim() ?? '').replaceAll('٫', '.'));
                          if (value == null ||
                              !value.isFinite ||
                              value < .1 ||
                              value > 1000) return 'أدخل قيمة بين ٠٫١ و١٠٠٠';
                          width = value;
                          return null;
                        }),
                    const SizedBox(height: 8),
                    _StudioDropdown<String>(
                        initialValue: direction,
                        decoration:
                            const InputDecoration(labelText: 'اتجاه العنوان'),
                        items: const [
                          DropdownMenuItem(value: '', child: Text('أفقي')),
                          DropdownMenuItem(
                              value: 'btLr', child: Text('عمودي من الأسفل')),
                          DropdownMenuItem(
                              value: 'tbRl', child: Text('عمودي من الأعلى'))
                        ],
                        onChanged: (value) => direction = value ?? ''),
                  ])),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(dialog),
                    child: const Text('إلغاء')),
                FilledButton(
                    onPressed: () {
                      if (form.currentState!.validate())
                        Navigator.pop(dialog, true);
                    },
                    child: const Text('حفظ العمود'))
              ],
            ));
    if (saved != true || !context.mounted) return;
    field.addAll({'label': title, 'width': width, 'direction': direction});
    onChanged(columns);
  }

  Future<void> group(BuildContext context, int index,
      {required bool split}) async {
    final columns = _editableColumns(list);
    final original = columns[index];
    final form = GlobalKey<FormState>();
    var title = split ? original['label'] as String : groupAt(index);
    var first = title.contains('درج') ? 'رقمًا' : 'الجزء الأول';
    var second = title.contains('درج') ? 'كتابةً' : 'الجزء الثاني';
    TextFormField field(String label, String value, ValueChanged<String> save,
            {Key? key}) =>
        TextFormField(
            key: key,
            initialValue: value,
            decoration: InputDecoration(labelText: label),
            validator: (text) {
              final value = text?.trim() ?? '';
              if (value.isEmpty) return 'أدخل $label';
              save(value);
              return null;
            });
    final saved = await _showStudioDialog<bool>(
        context,
        (dialog) => _StudioDialog(
              title: Text(split ? 'تقسيم العمود' : 'عنوان مشترك'),
              content: Form(
                  key: form,
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (!split)
                          Padding(
                              padding: const EdgeInsets.only(bottom: 9),
                              child: Text(
                                  '${original['label']} · ${columns[index + 1]['label']}')),
                        field(
                            'العنوان المشترك', title, (value) => title = value,
                            key: const ValueKey('editor-group-title')),
                        if (split) ...[
                          const SizedBox(height: 8),
                          field('عنوان الفرع الأول', first,
                              (value) => first = value),
                          const SizedBox(height: 8),
                          field('عنوان الفرع الثاني', second,
                              (value) => second = value),
                        ],
                      ])),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(dialog),
                    child: const Text('إلغاء')),
                FilledButton(
                    onPressed: () {
                      if (form.currentState!.validate())
                        Navigator.pop(dialog, true);
                    },
                    child: Text(split ? 'تقسيم إلى فرعين' : 'جمع العنوانين'))
              ],
            ));
    if (saved != true || !context.mounted) return;
    if (split) {
      final width = (original['width'] as num?)?.toDouble() ?? 12;
      original.addAll({'label': first, 'width': width / 2});
      columns.insert(index + 1,
          {'key': _newColumnKey(), 'label': second, 'width': width / 2});
    }
    final id = _newColumnKey();
    for (final field in columns.skip(index).take(2)) {
      field.addAll({'manualGroup': title, 'manualGroupId': id});
      field.remove('standalone');
    }
    onChanged(columns);
  }

  void ungroup(int index) {
    final columns = _editableColumns(list);
    final field = columns[index];
    final manual = field['manualGroupId'], simple = field['group'];
    final source = list.template.cells
        .where((cell) =>
            cell.span > 1 && index >= cell.x && index < cell.x + cell.span)
        .firstOrNull;
    for (final (at, item) in columns.indexed) {
      final included = manual != null
          ? item['manualGroupId'] == manual
          : simple != null
              ? item['group'] == simple
              : source != null && at >= source.x && at < source.x + source.span;
      if (!included) continue;
      item.remove('manualGroup');
      item.remove('manualGroupId');
      item.remove('group');
      item['standalone'] = true;
    }
    onChanged(columns);
  }

  Future<void> remove(BuildContext context, int index) async {
    final columns = _editableColumns(list);
    final saved = await _showStudioDialog<bool>(
        context,
        (dialog) => _StudioDialog(
              title: const Text('حذف العمود؟'),
              content: Text(
                  'سيختفي عمود «${columns[index]['label']}» وقيمه من القائمة.'),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(dialog),
                    child: const Text('إلغاء')),
                FilledButton(
                    onPressed: () => Navigator.pop(dialog, true),
                    child: const Text('حذف العمود'))
              ],
            ));
    if (saved == true && context.mounted) onChanged(columns..removeAt(index));
  }

  void move(int from, int to) {
    final columns = _editableColumns(list);
    columns.insert(to, columns.removeAt(from));
    onChanged(columns);
  }

  @override
  Widget build(BuildContext context) {
    final columns = list.columns;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      OutlinedButton.icon(
          onPressed: columns.length >= studioMaxColumns
              ? null
              : () async {
                  final items = _editableColumns(list)
                    ..add({
                      'key': _newColumnKey(),
                      'label': 'عمود جديد',
                      'width': 12
                    });
                  onChanged(items);
                },
          icon: const Icon(Icons.add, size: 18),
          label: const Text('إضافة عمود')),
      const SizedBox(height: 8),
      for (final (index, field) in columns.indexed)
        _EditorCard(children: [
          Row(children: [
            Expanded(
                child: Text('${ar(index + 1)}. ${field['label']}',
                    style: const TextStyle(fontWeight: FontWeight.w800))),
            if (index > 0) ...[
              IconButton(
                  tooltip: 'تقديم العمود',
                  onPressed: index > 1 ? () => move(index, index - 1) : null,
                  icon: const Icon(Icons.arrow_upward, size: 17)),
              IconButton(
                  tooltip: 'تأخير العمود',
                  onPressed: index + 1 < columns.length
                      ? () => move(index, index + 1)
                      : null,
                  icon: const Icon(Icons.arrow_downward, size: 17)),
            ],
          ]),
          Text(
              'العرض ${ar((field['width'] as num?)?.toStringAsFixed(1) ?? '12')}${groupAt(index).isEmpty ? '' : ' · تحت «${groupAt(index)}»'}',
              style: const TextStyle(color: _muted, fontSize: 11)),
          const SizedBox(height: 5),
          Wrap(spacing: 4, runSpacing: 4, children: [
            OutlinedButton(
                key: ValueKey('editor-properties-$index'),
                onPressed: () => edit(context, index),
                child: const Text('العنوان والعرض')),
            if (index > 0 && columns.length < studioMaxColumns)
              OutlinedButton(
                  key: ValueKey('editor-split-$index'),
                  onPressed: () => group(context, index, split: true),
                  child: const Text('تقسيم')),
            if (index > 0 && index + 1 < columns.length)
              OutlinedButton(
                  key: ValueKey('editor-group-$index'),
                  onPressed: () => group(context, index, split: false),
                  child: const Text('جمع مع التالي')),
            if (groupAt(index).isNotEmpty)
              TextButton(
                  onPressed: () => ungroup(index),
                  child: const Text('فك التجميع')),
            if (index > 0)
              TextButton(
                  onPressed: () => remove(context, index),
                  child: const Text('حذف',
                      style: TextStyle(color: Color(0xff9a3324)))),
          ]),
        ]),
    ]);
  }
}

class _ColumnSetupScreen extends StatefulWidget {
  const _ColumnSetupScreen({required this.list});
  final StudioList list;
  @override
  State<_ColumnSetupScreen> createState() => _ColumnSetupScreenState();
}

class _ColumnSetupScreenState extends State<_ColumnSetupScreen> {
  @override
  Widget build(BuildContext context) => Theme(
      data: _approvedTheme,
      child: Scaffold(
        appBar: AppBar(
            title: const Text('إعداد الأعمدة'),
            backgroundColor: _dark,
            foregroundColor: Colors.white,
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(context, widget.list.columns),
                  child:
                      const Text('تم', style: TextStyle(color: Colors.white)))
            ]),
        body: ListView(padding: const EdgeInsets.all(9), children: [
          _ColumnControls(
              list: widget.list,
              onChanged: (columns) =>
                  setState(() => widget.list.replaceColumns(columns))),
        ]),
      ));
}
