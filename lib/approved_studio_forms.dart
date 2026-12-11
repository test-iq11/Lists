part of 'approved_studio.dart';

class _ColumnTitle {
  _ColumnTitle(this.text, [this.settings = const {}]);
  String text;
  final Map<String, dynamic> settings;
}

enum _ListCommand { open, create, trash }

extension ApprovedStudioForms on _ApprovedStudioState {
  Future<T?> studioDialog<T>({required WidgetBuilder builder}) =>
      _showStudioDialog<T>(context, builder);

  Future<int?> askNumber(
      String title, String label, int initial, int min, int max) async {
    final form = GlobalKey<FormState>();
    var value = initial;
    return studioDialog<int>(
        builder: (dialog) => _StudioDialog(
              title: Text(title),
              content: Form(
                  key: form,
                  child: TextFormField(
                    initialValue: ar(initial),
                    autofocus: true,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(labelText: label),
                    validator: (text) {
                      final entered = int.tryParse(en(text?.trim() ?? ''));
                      if (entered == null || entered < min || entered > max)
                        return 'أدخل عددًا من ${ar(min)} إلى ${ar(max)}';
                      value = entered;
                      return null;
                    },
                  )),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(dialog),
                    child: const Text('إلغاء')),
                FilledButton(
                    onPressed: () {
                      if (form.currentState!.validate())
                        Navigator.pop(dialog, value);
                    },
                    child: const Text('حفظ')),
              ],
            ));
  }

  Future<void> setCopies(StudioList list, int count) async {
    final value = count == 3
        ? await askNumber('عدد نسخ القائمة', 'عدد النسخ الكاملة',
            math.max(3, list.copies), 3, studioMaxCopies)
        : count;
    if (mounted && value != null)
      await change(() => list.data['printCopies'] = value);
  }

  Future<void> editMargins() async {
    final form = GlobalKey<FormState>();
    final values = margins.toJson();
    final saved = await studioDialog<bool>(
        builder: (dialog) => _StudioDialog(
              title: const Text('هوامش الطباعة بالملّيمتر'),
              content: Form(
                  key: form,
                  child: SingleChildScrollView(
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                    for (final (edge, label) in [
                      (PaperEdge.top, 'أعلى'),
                      (PaperEdge.bottom, 'أسفل'),
                      (PaperEdge.right, 'يمين'),
                      (PaperEdge.left, 'يسار')
                    ])
                      Padding(
                          padding: const EdgeInsets.only(bottom: 9),
                          child: TextFormField(
                            key: ValueKey('print-margin-${edge.name}'),
                            initialValue: ar(values[edge.name]!
                                .toString()
                                .replaceFirst(RegExp(r'\.0$'), '')),
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            decoration: InputDecoration(
                                labelText: label, suffixText: 'مم'),
                            validator: (text) {
                              final value = double.tryParse(
                                  en(text?.trim() ?? '').replaceAll('٫', '.'));
                              if (value == null ||
                                  !value.isFinite ||
                                  value < 0 ||
                                  value > PaperMargins.maxMillimeters) {
                                return 'أدخل هامشًا من ٠ إلى ${ar(PaperMargins.maxMillimeters.toInt())} مم';
                              }
                              values[edge.name] = value;
                              return null;
                            },
                          )),
                    const Text(
                        'القيمة ٠ تصل بالتصميم إلى حافة ملف PDF. تتطلب الطباعة حتى الحافة طابعة تدعمها.',
                        style: TextStyle(fontSize: 12)),
                  ]))),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(dialog),
                    child: const Text('إلغاء')),
                FilledButton(
                    onPressed: () {
                      if (form.currentState!.validate())
                        Navigator.pop(dialog, true);
                    },
                    child: const Text('حفظ الهوامش')),
              ],
            ));
    if (mounted && saved == true)
      await change(() => draft['printMargins'] = values);
  }

  Future<void> setPageCount(StudioList list, int? count) async {
    final value = count == 3
        ? await askNumber('عدد الأوراق لكل قائمة', 'عدد الأوراق',
            math.max(3, list.requestedPages ?? 3), 3, 50)
        : count;
    if (!mounted || (count == 3 && value == null)) return;
    await change(() {
      list.data['pages'] = value ?? 'auto';
      pageIndex = 0;
    });
  }

  Future<void> addRows(StudioList list) async {
    final total = list.rows.length;
    final available = studioMaxRows - total;
    if (available <= 0) {
      notify('وصلت القائمة إلى ${ar(studioMaxRows)} صف.');
      return;
    }
    final form = GlobalKey<FormState>();
    var count = 1, position = total;
    final add = await studioDialog<bool>(
        builder: (dialog) => _StudioDialog(
              title: const Text('إضافة صفوف'),
              content: Form(
                  key: form,
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    TextFormField(
                      key: const ValueKey('approved-add-count'),
                      initialValue: ar(1),
                      autofocus: true,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                          labelText: 'عدد الصفوف المراد إضافتها'),
                      validator: (value) {
                        final entered = int.tryParse(en(value?.trim() ?? ''));
                        if (entered == null ||
                            entered < 1 ||
                            entered > available)
                          return 'أدخل عددًا من ١ إلى ${ar(available)}';
                        count = entered;
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    _StudioDropdown<int>(
                      initialValue: total,
                      decoration: const InputDecoration(
                          labelText: 'مكان الصفوف الجديدة'),
                      items: [
                        const DropdownMenuItem(
                            value: 0, child: Text('في بداية الجدول')),
                        for (var row = 1; row <= total; row++)
                          DropdownMenuItem(
                              value: row,
                              child: Text(row == total
                                  ? 'في نهاية الجدول'
                                  : 'بعد الصف ${ar(row)}')),
                      ],
                      onChanged: (value) => position = value ?? total,
                    ),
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
                  child: const Text('إضافة الصفوف'),
                ),
              ],
            ));
    if (!mounted || add != true || !list.insertRows(position, count)) return;
    await change(() {
      final pages = pagesFor(list);
      pageIndex = math.max(
          0,
          pages.indexWhere(
              (page) => position >= page.start && position < page.end));
    });
  }

  Future<void> addColumn(StudioList list) async {
    final columns = list.columns;
    final form = GlobalKey<FormState>();
    var name = '', at = columns.length;
    final add = await studioDialog<bool>(
        builder: (dialog) => _StudioDialog(
              title: const Text('إضافة عمود'),
              content: Form(
                  key: form,
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    TextFormField(
                      autofocus: true,
                      maxLength: 30,
                      decoration:
                          const InputDecoration(labelText: 'اسم العمود'),
                      validator: (value) {
                        name = value?.trim() ?? '';
                        return name.isEmpty ? 'أدخل اسم العمود' : null;
                      },
                    ),
                    _StudioDropdown<int>(
                      initialValue: at,
                      decoration:
                          const InputDecoration(labelText: 'مكان العمود'),
                      items: [
                        for (var i = 1; i <= columns.length; i++)
                          DropdownMenuItem(
                            value: i,
                            child: Text('بعد ${columns[i - 1]['label']}',
                                overflow: TextOverflow.ellipsis),
                          )
                      ],
                      onChanged: (value) => at = value ?? columns.length,
                    ),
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
                    child: const Text('إضافة العمود')),
              ],
            ));
    if (!mounted || add != true) return;
    await change(() => list.data['customColumns'] = [...columns]..insert(at, {
        'key': 'custom-${DateTime.now().microsecondsSinceEpoch}',
        'label': name,
        'width': 12,
      }));
  }

  Widget editableGrid(StudioList list, PaperPage page) {
    final columns = list.columns;
    return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          columnSpacing: 14,
          horizontalMargin: 8,
          dataRowMinHeight: 34,
          dataRowMaxHeight: 39,
          headingRowHeight: 42,
          columns: [
            for (final column in columns)
              DataColumn(label: Text(column['label'] as String))
          ],
          rows: [
            for (var row = page.start;
                row < math.min(page.end, list.editableRowCount);
                row++)
              DataRow(
                cells: [
                  for (var col = 0; col < columns.length; col++)
                    DataCell(
                      Text(ar(list.cellValue(row, col))),
                      onTap: col == 0 ? null : () => editCell(list, row, col),
                    )
                ],
              )
          ],
        ));
  }

  Future<void> editCell(StudioList list, int row, int col) async {
    if (row >= list.editableRowCount) return;
    var value = list.cellValue(row, col);
    final result = await studioDialog<bool>(
        builder: (dialog) => _StudioDialog(
              title:
                  Text('${list.columns[col]['label']} · الصف ${ar(row + 1)}'),
              content: TextFormField(
                  initialValue: value,
                  autofocus: true,
                  onChanged: (text) => value = text),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(dialog),
                    child: const Text('إلغاء')),
                FilledButton(
                    onPressed: () => Navigator.pop(dialog, true),
                    child: const Text('حفظ')),
              ],
            ));
    if (mounted && result == true)
      await change(() => list.setCell(row, col, value));
  }

  Future<void> editList([StudioList? list]) async {
    final creating = list == null;
    final form = GlobalKey<FormState>();
    final fields = <String, String>{
      for (final key in [
        'title',
        'section',
        'date',
        'school',
        'director',
        'teacher',
        'principal',
        'year',
        'exam',
        'round'
      ])
        key: list?.text(key) ??
            (draft['examFile'] as Map?)?[key]?.toString() ??
            (['year', 'exam', 'round'].contains(key) ? defaults()[key]! : ''),
    };
    var chosenGrade = list?.grade ?? grade;
    var total = list?.rows.length ?? 29;
    const maxColumns = studioMaxColumns;
    final titles = [
      for (final title in [
        'ت',
        'اسم التلميذ',
        'رقم القيد',
        'الدرجة',
        'الملاحظات'
      ])
        _ColumnTitle(title)
    ];
    var columnCount = titles.length;
    var columnsRevision = 0;
    List<Map<String, dynamic>> selectedColumns() {
      final selected = titles.take(columnCount).toList();
      final name = selected.indexWhere((item) => item.text.contains('اسم'), 1);
      final code =
          selected.indexWhere((item) => item.text.trim() == 'رقم القيد', 1);
      return [
        for (final (index, item) in selected.indexed)
          {
            'key': index == 0
                ? 'sequence'
                : index == name
                    ? 'name'
                    : index == code
                        ? 'code'
                        : _newColumnKey(),
            'width': index == 0
                ? 6
                : index == name
                    ? 30
                    : 14,
            ...item.settings,
            'label': item.text.trim(),
          }
      ];
    }

    final primary = list?.isPrimary ?? false;
    String? after;
    final flags = {
      for (final key in ['header', 'metadata', 'stats', 'sign'])
        key: list?.data[key] != false
    };
    final accepted = await studioDialog<bool>(
        builder: (dialog) => StatefulBuilder(
            builder: (context, refresh) => _StudioDialog(
                  title: Text(creating ? 'إضافة قائمة' : 'إعدادات القائمة'),
                  content: SizedBox(
                      width: 420,
                      child: SingleChildScrollView(
                          child: Form(
                              key: form,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  TextFormField(
                                    initialValue: fields['title'],
                                    decoration: const InputDecoration(
                                        labelText: 'اسم القائمة'),
                                    onChanged: (value) =>
                                        fields['title'] = value.trim(),
                                    validator: (value) =>
                                        value == null || value.trim().isEmpty
                                            ? 'أدخل اسم القائمة'
                                            : null,
                                  ),
                                  const SizedBox(height: 9),
                                  _StudioDropdown<String>(
                                    initialValue: chosenGrade,
                                    decoration: const InputDecoration(
                                        labelText: 'الصف'),
                                    items: [
                                      for (final option in {
                                        ...grades,
                                        chosenGrade
                                      })
                                        DropdownMenuItem(
                                            value: option, child: Text(option))
                                    ],
                                    onChanged: (value) {
                                      if (value != null)
                                        refresh(() {
                                          chosenGrade = value;
                                          after = null;
                                        });
                                    },
                                  ),
                                  const SizedBox(height: 9),
                                  TextFormField(
                                    key: const ValueKey('approved-total-count'),
                                    initialValue: ar(total),
                                    keyboardType: TextInputType.number,
                                    decoration: const InputDecoration(
                                        labelText: 'العدد الإجمالي للصفوف'),
                                    validator: (value) {
                                      final entered =
                                          int.tryParse(en(value?.trim() ?? ''));
                                      if (entered == null ||
                                          entered < 1 ||
                                          entered > studioMaxRows)
                                        return 'أدخل عددًا من ١ إلى ${ar(studioMaxRows)}';
                                      final minimum = list?.minimumRows ?? 1;
                                      if (entered < minimum)
                                        return 'الصف ${ar(minimum)} يحتوي على بيانات. أفرغه أولًا لتقليل العدد.';
                                      total = entered;
                                      return null;
                                    },
                                  ),
                                  const SizedBox(height: 9),
                                  if (creating) ...[
                                    _StudioDropdown<String>(
                                      key: ValueKey(chosenGrade),
                                      initialValue: after ?? '',
                                      decoration: const InputDecoration(
                                          labelText: 'مكان القائمة'),
                                      items: [
                                        const DropdownMenuItem(
                                            value: '',
                                            child: Text('في بداية قوائم الصف')),
                                        for (final item in studioListsForGrade(
                                            lists, chosenGrade))
                                          DropdownMenuItem(
                                              value: item.id,
                                              child: Text('بعد ${item.title}',
                                                  overflow:
                                                      TextOverflow.ellipsis)),
                                      ],
                                      onChanged: (value) => after = value,
                                    ),
                                    const SizedBox(height: 9),
                                    KeyedSubtree(
                                        key: ValueKey(columnsRevision),
                                        child: TextFormField(
                                          key: const ValueKey(
                                              'approved-column-count'),
                                          initialValue: ar(columnCount),
                                          keyboardType: TextInputType.number,
                                          decoration: const InputDecoration(
                                              labelText: 'عدد الأعمدة',
                                              helperText: 'يشمل عمود التسلسل'),
                                          onChanged: (text) {
                                            final entered =
                                                int.tryParse(en(text.trim()));
                                            if (entered == null ||
                                                entered < 1 ||
                                                entered > maxColumns) return;
                                            refresh(() {
                                              while (titles.length < entered) {
                                                titles.add(_ColumnTitle(''));
                                              }
                                              columnCount = entered;
                                            });
                                          },
                                          validator: (text) {
                                            final entered = int.tryParse(
                                                en(text?.trim() ?? ''));
                                            return entered == null ||
                                                    entered < 1 ||
                                                    entered > maxColumns
                                                ? 'أدخل عددًا من ١ إلى ${ar(maxColumns)}'
                                                : null;
                                          },
                                        )),
                                    const SizedBox(height: 8),
                                    OutlinedButton.icon(
                                      key: const ValueKey(
                                          'create-column-settings'),
                                      icon: const Icon(
                                          Icons.view_column_outlined,
                                          size: 18),
                                      label: const Text(
                                          'عرض الأعمدة وتجميع العناوين'),
                                      onPressed: () async {
                                        final columns = selectedColumns();
                                        for (final (index, column)
                                            in columns.indexed) {
                                          if ((column['label'] as String)
                                              .isEmpty)
                                            column['label'] =
                                                'عمود ${ar(index + 1)}';
                                        }
                                        final result = await Navigator.of(
                                                dialog)
                                            .push<List<Map<String, dynamic>>>(
                                                MaterialPageRoute(
                                                    builder: (_) =>
                                                        _ColumnSetupScreen(
                                                            list: StudioList({
                                                          'id': 'new',
                                                          'title':
                                                              fields['title'],
                                                          'grade': chosenGrade,
                                                          'customColumns':
                                                              columns,
                                                          'students': <Map<
                                                              String,
                                                              dynamic>>[],
                                                        }))));
                                        if (result == null || !context.mounted)
                                          return;
                                        refresh(() {
                                          titles
                                            ..clear()
                                            ..addAll(result.map((column) =>
                                                _ColumnTitle(
                                                    column['label'] as String,
                                                    column)));
                                          columnCount = titles.length;
                                          columnsRevision++;
                                        });
                                      },
                                    ),
                                    const SizedBox(height: 10),
                                    const Text('عناوين الأعمدة من اليمين',
                                        style: TextStyle(
                                            fontWeight: FontWeight.w700)),
                                    const SizedBox(height: 6),
                                    for (var index = 0;
                                        index < columnCount;
                                        index++)
                                      Padding(
                                          key: ObjectKey(titles[index]),
                                          padding:
                                              const EdgeInsets.only(bottom: 7),
                                          child: Row(children: [
                                            Expanded(
                                                child: TextFormField(
                                              key: ValueKey(
                                                  'approved-column-title-$index'),
                                              initialValue: titles[index].text,
                                              decoration: InputDecoration(
                                                  labelText:
                                                      'عنوان العمود ${ar(index + 1)}'),
                                              onChanged: (value) =>
                                                  titles[index].text = value,
                                              validator: (value) =>
                                                  value == null ||
                                                          value.trim().isEmpty
                                                      ? 'أدخل عنوان العمود'
                                                      : null,
                                            )),
                                            if (index > 0) ...[
                                              IconButton(
                                                  tooltip: 'تقديم العمود',
                                                  visualDensity:
                                                      VisualDensity.compact,
                                                  onPressed: index > 1
                                                      ? () => refresh(() {
                                                            final item =
                                                                titles.removeAt(
                                                                    index);
                                                            titles.insert(
                                                                index - 1,
                                                                item);
                                                          })
                                                      : null,
                                                  icon: const Icon(
                                                      Icons.keyboard_arrow_up)),
                                              IconButton(
                                                  tooltip: 'تأخير العمود',
                                                  visualDensity:
                                                      VisualDensity.compact,
                                                  onPressed: index + 1 <
                                                          columnCount
                                                      ? () => refresh(() {
                                                            final item =
                                                                titles.removeAt(
                                                                    index);
                                                            titles.insert(
                                                                index + 1,
                                                                item);
                                                          })
                                                      : null,
                                                  icon: const Icon(Icons
                                                      .keyboard_arrow_down)),
                                            ],
                                          ])),
                                    const SizedBox(height: 6),
                                  ],
                                  for (final (key, label) in [
                                    ('section', 'الشعبة (اختيارية)'),
                                    ('date', 'التاريخ'),
                                    ('year', 'العام الدراسي'),
                                    ('exam', 'نوع الامتحان'),
                                    ('round', 'الدور'),
                                    ('school', 'المدرسة'),
                                    ('director', 'المديرية'),
                                    if (!primary) ('teacher', 'المعلّم'),
                                    ('principal', 'مدير المدرسة')
                                  ])
                                    Padding(
                                        padding:
                                            const EdgeInsets.only(bottom: 8),
                                        child: TextFormField(
                                          initialValue: fields[key],
                                          decoration:
                                              InputDecoration(labelText: label),
                                          onChanged: (value) =>
                                              fields[key] = value.trim(),
                                        )),
                                  if (!creating)
                                    ExpansionTile(
                                        title: const Text('محتوى الورقة'),
                                        tilePadding: EdgeInsets.zero,
                                        children: [
                                          for (final (key, label) in [
                                            ('header', 'الترويسة'),
                                            ('metadata', 'بيانات القائمة'),
                                            ('stats', 'الإحصائيات'),
                                            ('sign', 'التوقيعات')
                                          ])
                                            SwitchListTile(
                                                title: Text(label),
                                                value: flags[key]!,
                                                onChanged: (value) => refresh(
                                                    () => flags[key] = value)),
                                        ]),
                                ],
                              )))),
                  actions: [
                    if (list != null)
                      TextButton(
                        onPressed: () {
                          Navigator.pop(dialog);
                          moveToTrash(list);
                        },
                        child: const Text('نقل إلى المحذوفات',
                            style: TextStyle(color: Color(0xff9a3324))),
                      ),
                    TextButton(
                        onPressed: () => Navigator.pop(dialog),
                        child: const Text('إلغاء')),
                    FilledButton(
                        onPressed: () {
                          if (form.currentState!.validate())
                            Navigator.pop(dialog, true);
                        },
                        child: const Text('حفظ')),
                  ],
                )));
    if (!mounted || accepted != true) return;
    await change(() {
      final target = list ??
          StudioList({
            'id': 'native-${DateTime.now().microsecondsSinceEpoch}',
            'customColumns': selectedColumns(),
            'students': <Map<String, dynamic>>[],
            'pages': 'auto',
            'density': 'standard',
          });
      if (creating && fields['teacher']!.isEmpty) {
        fields['teacher'] = teacherFor(chosenGrade, fields['title']!);
      }
      target.data.addAll({
        ...fields,
        ...flags,
        'grade': '$chosenGrade الابتدائي',
        if (hasAdvisor(chosenGrade) ||
            (list != null && list.grade != chosenGrade))
          'advisor': advisorFor(chosenGrade),
      });
      target.resize(total);
      if (creating) {
        final index = after?.isNotEmpty == true
            ? lists.indexWhere((item) => item.id == after) + 1
            : lists.indexWhere((item) => item.grade == chosenGrade);
        lists.insert(index < 0 ? lists.length : index, target);
      }
      grade = chosenGrade;
      generalOnly = target.isPrimary;
      selected = target.id;
      pageIndex = 0;
    });
  }

  Map<String, dynamic> teacherSettings(String grade) =>
      Map<String, dynamic>.from(
          (draft['gradeTeachers'] as Map?)?[grade] as Map? ?? {});

  String teacherFor(String grade, String subject) {
    final settings = teacherSettings(grade);
    return ((settings['subjects'] as Map?)?[norm(subject)] ?? settings['all'])
            ?.toString() ??
        '';
  }

  Future<void> assignTeachers() async {
    final selectedGrade = grade;
    final items = studioListsForGrade(lists, selectedGrade)
        .where((list) => !list.isPrimary)
        .toList();
    final settings = teacherSettings(selectedGrade);
    var common = settings['all']?.toString() ?? '';
    final overrides =
        Map<String, dynamic>.from(settings['subjects'] as Map? ?? {});
    final subjects = {
      for (final item in items)
        norm(item.title): overrides[norm(item.title)]?.toString() ??
            (settings.isEmpty ? item.text('teacher') : ''),
    };
    final saved = await studioDialog<bool>(
        builder: (dialog) => _StudioDialog(
              title: Text('معلمو مواد الصف $selectedGrade'),
              content: SizedBox(
                  width: 420,
                  child: ListView(shrinkWrap: true, children: [
                    TextFormField(
                      key: const ValueKey('approved-common-teacher'),
                      initialValue: common,
                      decoration: const InputDecoration(
                          labelText: 'اسم عام لجميع قوائم الصف'),
                      onChanged: (value) => common = value.trim(),
                    ),
                    const Padding(
                        padding: EdgeInsets.symmetric(vertical: 9),
                        child: Text(
                          'اكتب اسم معلم المادة إذا كان مختلفًا عن الاسم العام.',
                          style: TextStyle(fontSize: 12),
                        )),
                    for (final entry in subjects.entries)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: TextFormField(
                          key: ValueKey('approved-teacher-${entry.key}'),
                          initialValue: entry.value,
                          decoration: InputDecoration(labelText: entry.key),
                          onChanged: (value) =>
                              subjects[entry.key] = value.trim(),
                        ),
                      ),
                  ])),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(dialog),
                    child: const Text('إلغاء')),
                FilledButton(
                    onPressed: () => Navigator.pop(dialog, true),
                    child: const Text('حفظ لجميع القوائم')),
              ],
            ));
    if (!mounted || saved != true) return;
    subjects.removeWhere((_, value) => value.isEmpty);
    await change(() {
      final teacherGrades =
          Map<String, dynamic>.from(draft['gradeTeachers'] as Map? ?? {});
      draft['gradeTeachers'] = teacherGrades
        ..[selectedGrade] = {
          'all': common,
          'subjects': {...overrides, ...subjects}..removeWhere((key, _) =>
              items.any((item) => norm(item.title) == key) &&
              !subjects.containsKey(key)),
        };
      for (final item in items) {
        item.data['teacher'] = teacherFor(selectedGrade, item.title);
      }
    });
  }

  bool hasAdvisor(String grade) =>
      (draft['gradeAdvisors'] as Map?)?.containsKey(grade) == true;

  String advisorFor(String grade) =>
      (draft['gradeAdvisors'] as Map?)?[grade]?.toString() ?? '';

  Future<void> assignAdvisor() async {
    final selectedGrade = grade;
    final items = studioListsForGrade(lists, selectedGrade)
        .where((list) => list.isPrimary);
    var name = hasAdvisor(selectedGrade)
        ? advisorFor(selectedGrade)
        : items.firstOrNull?.text('teacher') ?? '';
    final saved = await studioDialog<bool>(
        builder: (dialog) => _StudioDialog(
              title: Text('مرشد الصف $selectedGrade'),
              content: TextFormField(
                key: const ValueKey('approved-advisor'),
                initialValue: name,
                decoration: const InputDecoration(labelText: 'اسم مرشد الصف'),
                onChanged: (value) => name = value.trim(),
              ),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(dialog),
                    child: const Text('إلغاء')),
                FilledButton(
                    onPressed: () => Navigator.pop(dialog, true),
                    child: const Text('حفظ')),
              ],
            ));
    if (!mounted || saved != true) return;
    await change(() {
      final advisors =
          Map<String, dynamic>.from(draft['gradeAdvisors'] as Map? ?? {});
      draft['gradeAdvisors'] = advisors..[selectedGrade] = name;
      for (final item in studioListsForGrade(lists, selectedGrade)) {
        item.data['advisor'] = name;
      }
    });
  }

  Future<void> manageLists() async {
    final items = visibleLists;
    final open = current;
    final result = await showModalBottomSheet<(_ListCommand, StudioList?)>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: _cream,
      constraints: const BoxConstraints(maxWidth: 620),
      builder: (sheet) => Theme(
          data: _approvedTheme,
          child: FractionallySizedBox(
            heightFactor: .79,
            child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(children: [
                      const CircleAvatar(
                          backgroundColor: Color(0xffe3ede6),
                          foregroundColor: _dark,
                          child: Icon(Icons.folder_open_outlined)),
                      const SizedBox(width: 9),
                      Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                            const Text('قوائم الصف',
                                style: TextStyle(
                                    fontSize: 17, fontWeight: FontWeight.w700)),
                            Text(
                                '$grade · ${generalOnly ? 'القوائم العامة' : 'قوائم المواد'}',
                                style: const TextStyle(
                                    color: _muted, fontSize: 11)),
                          ])),
                      action(
                          'إضافة قائمة',
                          () =>
                              Navigator.pop(sheet, (_ListCommand.create, null)),
                          background: _accent,
                          icon: Icons.add),
                    ]),
                    const SizedBox(height: 8),
                    Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: action(
                          'المحذوفات',
                          () =>
                              Navigator.pop(sheet, (_ListCommand.trash, null)),
                          icon: Icons.restore,
                        )),
                    const SizedBox(height: 8),
                    if (items.isEmpty)
                      const Padding(
                          padding: EdgeInsets.all(12),
                          child: Text('لا توجد قوائم في هذه الفئة.')),
                    Expanded(
                        child: ListView.separated(
                      itemCount: items.length,
                      separatorBuilder: (_, index) => const SizedBox(height: 7),
                      itemBuilder: (_, index) {
                        final item = items[index];
                        final active = item.id == open?.id;
                        return Material(
                          color:
                              active ? const Color(0xffedf4ef) : Colors.white,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(9),
                              side: BorderSide(
                                  color: active
                                      ? const Color(0xff9db6a5)
                                      : _line)),
                          child: ListTile(
                            leading: Icon(
                                active
                                    ? Icons.check_circle_outline
                                    : Icons.article_outlined,
                                color: _dark,
                                size: 20),
                            title: Text(item.title,
                                style: const TextStyle(
                                    fontSize: 13, fontWeight: FontWeight.w700)),
                            subtitle: Text(
                                [
                                  if (active) 'القائمة الحالية',
                                  if (item.section.isNotEmpty)
                                    'شعبة ${item.section}',
                                  '${ar(item.rows.length)} صفًا'
                                ].join(' · '),
                                style: const TextStyle(
                                    fontSize: 11, color: _muted)),
                            onTap: () =>
                                Navigator.pop(sheet, (_ListCommand.open, item)),
                            trailing: IconButton(
                              tooltip: 'فتح ' + item.title,
                              icon:
                                  const Icon(Icons.chevron_left, color: _dark),
                              onPressed: () => Navigator.pop(
                                  sheet, (_ListCommand.open, item)),
                            ),
                          ),
                        );
                      },
                    )),
                  ],
                )),
          )),
    );
    if (!mounted || result == null) return;
    switch (result.$1) {
      case _ListCommand.open:
        select(result.$2!);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) focusEditor();
        });
      case _ListCommand.create:
        await editList();
      case _ListCommand.trash:
        await showTrash();
    }
  }

  StudioTrash get trash => StudioTrash(draft, lists);

  Future<void> moveToTrash(StudioList list) async {
    final confirmed = await studioDialog<bool>(
      builder: (dialog) => _StudioDialog(
        title: const Text('نقل القائمة إلى المحذوفات؟'),
        content: Text(
            'يمكنك استعادة «' + list.title + '» مع بياناتها من المحذوفات.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('إلغاء')),
          FilledButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: const Text('نقل القائمة')),
        ],
      ),
    );
    if (!mounted || confirmed != true || !lists.contains(list)) return;
    final saved = await change(() {
      trash.move(list);
      rememberedLists.removeWhere((_, id) => id == list.id);
      if (selected == list.id) selected = null;
      pageIndex = 0;
    });
    if (mounted && saved)
      notify('نُقلت القائمة إلى المحذوفات',
          action: SnackBarAction(
            label: 'تراجع',
            onPressed: () => restoreList(list.id),
          ));
  }

  Future<void> restoreList(String id) async {
    var restored = false;
    final saved = await change(() => restored = trash.restore(id));
    if (mounted && restored && saved) notify('استُعيدت القائمة مع بياناتها');
  }

  Future<void> showTrash() async {
    final entries = trash.items.toList();
    final missing = trash.missingOriginals(widget.originalTemplates);
    final result = await studioDialog<({String? id, bool originals})>(
      builder: (dialog) => _StudioDialog(
        title: const Text('المحذوفات'),
        content: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (entries.isEmpty) const Text('لا توجد قوائم في المحذوفات.'),
              for (final entry in entries)
                Builder(builder: (_) {
                  final item = entry.list;
                  return _EditorCard(children: [
                    Row(children: [
                      Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                            Text(item.title,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700)),
                            Text('الصف ' + item.grade,
                                style: const TextStyle(
                                    color: _muted, fontSize: 11)),
                          ])),
                      OutlinedButton.icon(
                        onPressed: () => Navigator.pop(
                            dialog, (id: item.id, originals: false)),
                        icon: const Icon(Icons.restore, size: 17),
                        label: const Text('استعادة'),
                      ),
                    ]),
                  ]);
                }),
              if (missing.isNotEmpty) ...[
                const SizedBox(height: 10),
                const Text(
                    'يمكن إرجاع القوالب الأصلية الناقصة بأعمدتها وصفوفها الفارغة.',
                    style: TextStyle(fontSize: 12)),
                OutlinedButton(
                  onPressed: () =>
                      Navigator.pop(dialog, (id: null, originals: true)),
                  child: const Text('إرجاع القوالب الأصلية الناقصة'),
                ),
              ],
            ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('إغلاق'))
        ],
      ),
    );
    if (!mounted || result == null) return;
    if (result.originals) {
      await restoreOriginalTemplates(missing);
    } else if (result.id case final id?) {
      await restoreList(id);
    }
  }

  Future<void> restoreOriginalTemplates(List<Template> missing) async {
    if (missing.isEmpty) return;
    final exam = draft['examFile'] as Map? ?? {};
    final restored = makeApprovedStudioDraft(
      templates: missing,
      values: defaults()
        ..addAll(exam.map((key, value) => MapEntry('$key', '$value'))),
      edits: {},
      rosters: {},
      hasSavedDraft: false,
    );
    final saved = await change(() {
      for (final data
          in (restored['lists'] as List).cast<Map<String, dynamic>>()) {
        final item = StudioList(data);
        data['teacher'] = teacherFor(item.grade, item.title);
        if (item.isPrimary && hasAdvisor(item.grade))
          data['advisor'] = advisorFor(item.grade);
        final tail = lists.lastIndexWhere((list) => list.grade == item.grade);
        lists.insert(tail == -1 ? lists.length : tail + 1, item);
      }
    });
    if (mounted && saved)
      notify('استُعيد ' + ar(missing.length) + ' قالبًا أصليًا');
  }
}
