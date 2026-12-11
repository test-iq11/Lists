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

    final assignments =
        await _showStudioDialog<Map<StudioList, List<StudentName>>>(
      context,
      (_) => _ExcelRosterPreview(list: list, lists: lists, sheets: sheets),
    );
    if (!mounted || assignments == null) return;

    await runDocumentJob(
        'حفظ الأسماء المستوردة', 'تعذّر حفظ الأسماء على الجهاز', () async {
      final replacements = <StudioList, StudioList>{};
      var imported = 0;
      for (final entry in assignments.entries) {
        final list = entry.key;
        final plan = _RosterDestination(list, entry.value);
        if (!lists.contains(list) || !plan.fits) {
          notify('تغيّرت إحدى القوائم. افتح معاينة الاستيراد مجددًا.');
          return;
        }
        if (plan.roster.students.isEmpty) continue;
        final updated = StudioList(
            jsonDecode(jsonEncode(list.data)) as Map<String, dynamic>);
        if (plan.columns.isNotEmpty)
          updated.replaceColumns([...updated.columns, ...plan.columns]);
        plan.roster.apply(updated);
        replacements[list] = updated;
        imported += plan.roster.students.length;
      }
      if (replacements.isEmpty) return;
      await saveDraft(replacements: replacements);
      if (!mounted) return;
      for (final entry in replacements.entries) {
        lists[lists.indexOf(entry.key)] = entry.value;
      }
      if (replacements.containsKey(list)) pageIndex = 0;
      notify(
          'استُورد ${ar(imported)} اسمًا إلى ${ar(replacements.length)} من القوائم');
    });
  }
}

class _RosterDestination {
  _RosterDestination(this.list, List<StudentName> names)
      : roster = RosterImport(list, names);

  final StudioList list;
  final RosterImport roster;

  late final columns = [
    if (roster.students.isNotEmpty && !fields.contains('name'))
      {'key': 'name', 'label': 'اسم التلميذ', 'width': 30},
    if (!fields.contains('code') &&
        roster.students.any((student) => student.code.isNotEmpty))
      {'key': 'code', 'label': 'رقم القيد', 'width': 14},
  ];
  late final fields = list.columns.map((col) => col['key']).toSet();

  bool get fits =>
      roster.students.length <= roster.capacity &&
      list.columns.length + columns.length <= studioMaxColumns;
}

class _ExcelRosterPreview extends StatefulWidget {
  const _ExcelRosterPreview(
      {required this.list, required this.lists, required this.sheets});
  final StudioList list;
  final List<StudioList> lists;
  final List<ExcelRosterSheet> sheets;

  @override
  State<_ExcelRosterPreview> createState() => _ExcelRosterPreviewState();
}

class _ExcelRosterPreviewState extends State<_ExcelRosterPreview> {
  int index = 0;
  late int nameColumn, codeColumn, gradeColumn, firstRow;
  int visibleGroups = 8;
  final destinations = <String, String>{};
  final listsByGrade = <String, List<StudioList>>{};
  late final listsById = {for (final list in widget.lists) list.id: list};

  ExcelRosterSheet get sheet => widget.sheets[index];

  @override
  void initState() {
    super.initState();
    for (final list in widget.lists) {
      listsByGrade.putIfAbsent(excelGradeKey(list.grade), () => []).add(list);
    }
    _suggestedColumns();
  }

  void _suggestedColumns() {
    final suggestion = sheet.suggestedMapping();
    nameColumn = suggestion.name;
    codeColumn = suggestion.code ?? -1;
    gradeColumn = suggestion.grade ?? -1;
    firstRow = suggestion.start;
    destinations.clear();
    visibleGroups = 8;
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

  String? _destination(String grade) {
    if (destinations.containsKey(grade)) return destinations[grade];
    final matches = listsByGrade[grade];
    if (grade.isEmpty || matches == null) return null;
    if (matches.contains(widget.list)) return widget.list.id;
    if (matches.length == 1) return matches.single.id;
    final sameTitle = matches.where((list) => list.title == widget.list.title);
    return sameTitle.length == 1 ? sameTitle.single.id : null;
  }

  Widget _gradeGroup(String grade, String label, List<StudentName> students) {
    final candidates = listsByGrade[grade] ??
        (grades.contains(grade) ? const <StudioList>[] : widget.lists);
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: DecoratedBox(
        decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: _line),
            borderRadius: BorderRadius.circular(8)),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                  '${grade.isEmpty ? 'صف غير مذكور' : label} · ${ar(students.length)} اسمًا',
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              Text(students.take(2).map((student) => student.name).join('، '),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: _muted)),
              const SizedBox(height: 6),
              if (candidates.isEmpty) const Text('لا توجد قائمة لهذا الصف.'),
              _StudioDropdown<String>(
                initialValue: _destination(grade),
                decoration:
                    const InputDecoration(labelText: 'القائمة المستقبِلة'),
                items: [
                  for (final list in candidates)
                    DropdownMenuItem(
                      value: list.id,
                      child: Text(
                        [
                          list.grade,
                          list.title,
                          if (list.section.isNotEmpty) list.section
                        ].join(' · '),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  const DropdownMenuItem(
                      value: '', child: Text('تجاوز هذه المجموعة')),
                ],
                onChanged: (value) {
                  if (value != null)
                    setState(() => destinations[grade] = value);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final columns = sheet.columns;
    final groups = firstRow > 0
        ? sheet.namesByGrade(
            nameColumn: nameColumn,
            codeColumn: codeColumn < 0 ? null : codeColumn,
            gradeColumn: gradeColumn < 0 ? null : gradeColumn,
            firstRow: firstRow)
        : const <String, ({String label, List<StudentName> students})>{};
    final assignments = <StudioList, List<StudentName>>{};
    var unresolved = 0;
    var skipped = 0;
    for (final entry in groups.entries) {
      final names = entry.value.students;
      final id = gradeColumn < 0 ? widget.list.id : _destination(entry.key);
      if (listsById[id] case final list?) {
        assignments.putIfAbsent(list, () => []).addAll(names);
      } else if (id == '') {
        skipped += names.length;
      } else {
        unresolved++;
      }
    }
    final plans = [
      for (final entry in assignments.entries)
        _RosterDestination(entry.key, entry.value)
    ];
    final imported =
        plans.fold(0, (count, plan) => count + plan.roster.students.length);
    final duplicates =
        plans.fold(0, (count, plan) => count + plan.roster.skipped);
    return _StudioDialog(
      title: const Text('استيراد الأسماء من Excel'),
      content: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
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
                    if (gradeColumn == value) {
                      gradeColumn = -1;
                      destinations.clear();
                    }
                  });
              },
            ),
            const SizedBox(height: 9),
            _StudioDropdown<int>(
              initialValue: codeColumn,
              decoration: const InputDecoration(labelText: 'عمود رقم القيد'),
              items: [
                const DropdownMenuItem(value: -1, child: Text('بدون رقم قيد')),
                for (final column in columns.where(
                    (value) => value != nameColumn && value != gradeColumn))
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
            _StudioDropdown<int>(
              initialValue: gradeColumn,
              decoration: const InputDecoration(labelText: 'عمود الصف الدراسي'),
              items: [
                const DropdownMenuItem(
                    value: -1, child: Text('بدون توزيع حسب الصف')),
                for (final column in columns.where(
                    (value) => value != nameColumn && value != codeColumn))
                  DropdownMenuItem(
                    value: column,
                    child: Text(_columnLabel(column),
                        overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (value) {
                if (value != null) {
                  setState(() {
                    gradeColumn = value;
                    destinations.clear();
                    visibleGroups = 8;
                  });
                }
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
            if (gradeColumn < 0)
              Text(
                  'ستُستورد الأسماء إلى القائمة الحالية · ${widget.list.grade} · ${widget.list.title}')
            else if (groups.isNotEmpty) ...[
              const Text('راجع القائمة المستقبِلة لكل صف قبل الاستيراد.',
                  style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              for (final entry in groups.entries.take(visibleGroups))
                _gradeGroup(entry.key, entry.value.label, entry.value.students),
              if (groups.length > visibleGroups)
                TextButton(
                  onPressed: () => setState(() => visibleGroups += 8),
                  child: const Text('عرض مزيد من المجموعات'),
                ),
              if (unresolved > 0)
                Text(
                    'بقيت ${ar(unresolved)} من المجموعات. اختر قائمة لكل مجموعة أو تجاوزها.'),
            ],
            Text(
                '${ar(imported)} اسمًا للاستيراد'
                '${duplicates == 0 ? '' : ' · ${ar(duplicates)} من المكررات'}'
                '${skipped == 0 ? '' : ' · ${ar(skipped)} اسمًا من المجموعات المتجاوزة'}',
                style: const TextStyle(fontWeight: FontWeight.w700)),
            if (groups.isEmpty)
              const Text('اختر ورقة وعمودًا وصف بداية يحتوي على أسماء.'),
            for (final plan in plans) ...[
              if (plan.roster.students.length > plan.roster.capacity)
                Text(
                    '${plan.list.grade} · ${plan.list.title} تتّسع لـ${ar(plan.roster.capacity)} اسمًا إضافيًا.'),
              if (plan.list.columns.length + plan.columns.length >
                  studioMaxColumns)
                Text(
                    '${plan.list.grade} · ${plan.list.title} لا تتّسع للأعمدة المطلوبة.')
              else if (plan.columns.isNotEmpty)
                Text(
                    '${plan.list.grade} · ${plan.list.title} · ستُضاف أعمدة ${plan.columns.map((column) => column['label']).join('، ')}'),
            ],
            if (gradeColumn < 0 && imported > 0) ...[
              const SizedBox(height: 8),
              for (final student in plans.single.roster.students.take(8))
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
              if (imported > 8) Text('و${ar(imported - 8)} أسماء أخرى'),
            ],
            if (imported > 0) ...[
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
            onPressed: unresolved == 0 &&
                    imported > 0 &&
                    plans.every((plan) => plan.fits)
                ? () => Navigator.pop(context, assignments)
                : null,
            child: const Text('استيراد الأسماء')),
      ],
    );
  }
}
