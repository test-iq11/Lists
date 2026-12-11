part of 'approved_studio.dart';

extension _ExcelRosterActions on _ApprovedStudioState {
  Future<void> importNames(StudioList list) async {
    if (progress != null) return;
    var sheets = <ExcelRosterSheet>[];
    var picked = false;
    await runDocumentJob('قراءة الأسماء من Excel',
        'تعذّرت قراءة الملف. اختر ملف Excel بصيغة XLSX.', () async {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['xlsx'],
        withData: true,
      );
      if (result == null) return;
      final bytes = result.files.single.bytes;
      if (bytes == null) throw const FormatException();
      sheets = await compute(readExcelRoster, bytes);
      picked = true;
    });
    if (!mounted || !picked) return;
    if (sheets.isEmpty) {
      notify('لم أجد أوراقًا تحتوي على بيانات في ملف Excel');
      return;
    }

    final names = await _showStudioDialog<List<StudentName>>(
      context,
      (_) => _ExcelRosterPreview(list: list, sheets: sheets),
    );
    if (!mounted || names == null) return;

    final roster = RosterImport(list, names);
    final extraColumns = _newRosterColumns(list, roster);
    if (!roster.canImport ||
        list.columns.length + extraColumns.length > studioMaxColumns) return;
    final saved = await change(() {
      if (extraColumns.isNotEmpty)
        list.replaceColumns([...list.columns, ...extraColumns]);
      roster.apply(list);
      pageIndex = 0;
    });
    if (mounted && saved)
      notify('استُورد ' + ar(roster.students.length) + ' اسمًا إلى القائمة');
  }
}

List<Map<String, dynamic>> _newRosterColumns(
    StudioList list, RosterImport roster) {
  final fields = list.columns.map((col) => col['key']).toSet();
  return [
    if (!fields.contains('name'))
      {'key': 'name', 'label': 'اسم التلميذ', 'width': 30},
    if (!fields.contains('code') &&
        roster.students.any((student) => student.code.isNotEmpty))
      {'key': 'code', 'label': 'رقم القيد', 'width': 14},
  ];
}

class _ExcelRosterPreview extends StatefulWidget {
  const _ExcelRosterPreview({required this.list, required this.sheets});
  final StudioList list;
  final List<ExcelRosterSheet> sheets;

  @override
  State<_ExcelRosterPreview> createState() => _ExcelRosterPreviewState();
}

class _ExcelRosterPreviewState extends State<_ExcelRosterPreview> {
  int index = 0;
  late int nameColumn, codeColumn, firstRow;

  ExcelRosterSheet get sheet => widget.sheets[index];

  @override
  void initState() {
    super.initState();
    _suggestedColumns();
  }

  void _suggestedColumns() {
    final suggestion = sheet.suggestedMapping();
    nameColumn = suggestion.name;
    codeColumn = suggestion.code ?? -1;
    firstRow = suggestion.start;
  }

  String _columnLabel(int column) {
    final header = sheet.rows
        .takeWhile((row) => row.number < firstRow)
        .where((row) => row.cells.containsKey(column))
        .lastOrNull
        ?.cells[column];
    final example = header ??
        sheet.rows
            .where((row) => row.cells.containsKey(column))
            .firstOrNull
            ?.cells[column];
    return example == null
        ? colName(column)
        : colName(column) + ' · ' + example;
  }

  @override
  Widget build(BuildContext context) {
    final columns = sheet.columns;
    final selectedNames = firstRow > 0
        ? sheet.names(
            nameColumn: nameColumn,
            codeColumn: codeColumn < 0 ? null : codeColumn,
            firstRow: firstRow)
        : <StudentName>[];
    final roster = RosterImport(widget.list, selectedNames);
    final newColumns = _newRosterColumns(widget.list, roster);
    final fits =
        widget.list.columns.length + newColumns.length <= studioMaxColumns;
    return _StudioDialog(
      title: const Text('استيراد الأسماء من Excel'),
      content: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('القائمة المستقبِلة · ' + widget.list.title,
                style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            if (widget.sheets.length > 1) ...[
              _StudioDropdown<int>(
                initialValue: index,
                decoration: const InputDecoration(labelText: 'ورقة Excel'),
                items: [
                  for (final (position, item) in widget.sheets.indexed)
                    DropdownMenuItem(
                        value: position,
                        child:
                            Text(item.title, overflow: TextOverflow.ellipsis))
                ],
                onChanged: (value) {
                  if (value != null)
                    setState(() {
                      index = value;
                      _suggestedColumns();
                    });
                },
              ),
              const SizedBox(height: 9),
            ],
            _StudioDropdown<int>(
              initialValue: nameColumn,
              decoration: const InputDecoration(labelText: 'عمود الأسماء'),
              items: [
                for (final column in columns)
                  DropdownMenuItem(
                      value: column,
                      child: Text(_columnLabel(column),
                          overflow: TextOverflow.ellipsis))
              ],
              onChanged: (value) {
                if (value != null)
                  setState(() {
                    nameColumn = value;
                    if (codeColumn == value) codeColumn = -1;
                  });
              },
            ),
            const SizedBox(height: 9),
            _StudioDropdown<int>(
              initialValue: codeColumn,
              decoration: const InputDecoration(labelText: 'عمود رقم القيد'),
              items: [
                const DropdownMenuItem(value: -1, child: Text('بدون رقم قيد')),
                for (final column
                    in columns.where((value) => value != nameColumn))
                  DropdownMenuItem(
                      value: column,
                      child: Text(_columnLabel(column),
                          overflow: TextOverflow.ellipsis))
              ],
              onChanged: (value) {
                if (value != null) setState(() => codeColumn = value);
              },
            ),
            const SizedBox(height: 9),
            TextFormField(
              key: ValueKey('excel-first-row-$index'),
              initialValue: ar(firstRow),
              decoration:
                  const InputDecoration(labelText: 'أول صف يحتوي على أسماء'),
              keyboardType: TextInputType.number,
              onChanged: (value) => setState(
                  () => firstRow = int.tryParse(en(value.trim())) ?? 0),
            ),
            const SizedBox(height: 10),
            Text(
                ar(roster.students.length) +
                    ' اسمًا للاستيراد' +
                    (roster.skipped == 0
                        ? ''
                        : ' · ' + ar(roster.skipped) + ' مكررًا تم تجاوزه'),
                style: const TextStyle(fontWeight: FontWeight.w700)),
            if (roster.students.isEmpty)
              const Text('اختر ورقة وعمودًا وصف بداية يحتوي على أسماء.'),
            if (roster.students.length > roster.capacity)
              Text('تتّسع القائمة لـ' +
                  ar(roster.capacity) +
                  ' اسمًا إضافيًا ضمن الحد المسموح.'),
            if (!fits) const Text('لا توجد مساحة لأعمدة الاسم أو رقم القيد.'),
            if (newColumns.isNotEmpty && fits && roster.students.isNotEmpty)
              Text('ستُضاف الأعمدة المطلوبة · ' +
                  newColumns.map((column) => column['label']).join('، ')),
            if (roster.students.isNotEmpty) ...[
              const SizedBox(height: 8),
              for (final student in roster.students.take(8))
                Padding(
                  padding: const EdgeInsets.only(bottom: 5),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(7),
                        border: Border.all(color: _line)),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 9, vertical: 6),
                      child: Row(children: [
                        Expanded(child: Text(student.name)),
                        if (student.code.isNotEmpty)
                          Text(ar(student.code),
                              style: const TextStyle(color: _muted)),
                      ]),
                    ),
                  ),
                ),
              if (roster.students.length > 8)
                Text('و' + ar(roster.students.length - 8) + ' أسماء أخرى'),
              const SizedBox(height: 5),
              const Text('تُحفظ الأسماء والدرجات المدخلة سابقًا.',
                  style: TextStyle(color: _muted, fontSize: 12)),
            ],
          ]),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إلغاء')),
        FilledButton(
            onPressed: roster.canImport && fits
                ? () => Navigator.pop(context, selectedNames)
                : null,
            child: const Text('استيراد الأسماء')),
      ],
    );
  }
}
