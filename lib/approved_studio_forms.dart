part of 'approved_studio.dart';

extension ApprovedStudioForms on _ApprovedStudioState {
  Future<T?> studioDialog<T>({required WidgetBuilder builder}) => showDialog<T>(
        context: context,
        builder: (_) =>
            Theme(data: _approvedTheme, child: Builder(builder: builder)),
      );

  Future<int?> askNumber(
      String title, String label, int initial, int min, int max) async {
    final form = GlobalKey<FormState>();
    var value = initial;
    return studioDialog<int>(
        builder: (dialog) => AlertDialog(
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
        builder: (dialog) => AlertDialog(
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
                    DropdownButtonFormField<int>(
                      initialValue: total,
                      isExpanded: true,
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
      final pages = list.pages(size, orientation);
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
        builder: (dialog) => AlertDialog(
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
                    DropdownButtonFormField<int>(
                      initialValue: at,
                      isExpanded: true,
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
                row < math.min(page.end, list.rows.length);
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
    if (row >= list.rows.length) return;
    var value = list.cellValue(row, col);
    final result = await studioDialog<bool>(
        builder: (dialog) => AlertDialog(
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
        'principal'
      ])
        key: list?.text(key) ?? '',
    };
    var chosenGrade = list?.grade ?? grade;
    var total = list?.rows.length ?? 29;
    final primary = list?.isPrimary ?? false;
    String? after;
    final flags = {
      for (final key in ['header', 'metadata', 'stats', 'sign'])
        key: list?.data[key] != false
    };
    final accepted = await studioDialog<bool>(
        builder: (dialog) => StatefulBuilder(
            builder: (context, refresh) => AlertDialog(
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
                                  DropdownButtonFormField<String>(
                                    initialValue: chosenGrade,
                                    isExpanded: true,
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
                                    DropdownButtonFormField<String>(
                                      key: ValueKey(chosenGrade),
                                      initialValue: after ?? '',
                                      isExpanded: true,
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
                                  ],
                                  for (final (key, label) in [
                                    ('section', 'الشعبة (اختيارية)'),
                                    ('date', 'التاريخ'),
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
                          deleteList(list);
                        },
                        child: const Text('حذف القائمة',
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
      final template = current;
      final target = list ??
          StudioList({
            'id': 'native-${DateTime.now().microsecondsSinceEpoch}',
            'source': template?.data['source'],
            'customColumns': template?.columns,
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
        builder: (dialog) => AlertDialog(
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
        builder: (dialog) => AlertDialog(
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
    final result = await showModalBottomSheet<(StudioList, bool)>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheet) => Column(children: [
        ListTile(
            title: Text('قوائم الصف $grade'),
            trailing: IconButton(
              tooltip: 'إضافة قائمة',
              icon: const Icon(Icons.add),
              onPressed: () {
                Navigator.pop(sheet);
                editList();
              },
            )),
        Expanded(
            child: ListView(children: [
          for (final item in items)
            ListTile(
              title: Text(item.title),
              subtitle:
                  item.section.isEmpty ? null : Text('شعبة ${item.section}'),
              onTap: () => Navigator.pop(sheet, (item, false)),
              trailing: IconButton(
                  tooltip: 'حذف ${item.title}',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => Navigator.pop(sheet, (item, true))),
            )
        ])),
      ]),
    );
    if (!mounted || result == null) return;
    if (result.$2) {
      await deleteList(result.$1);
    } else {
      select(result.$1);
    }
  }

  Future<void> deleteList(StudioList list) async {
    final confirmed = await studioDialog<bool>(
        builder: (dialog) => AlertDialog(
              title: const Text('حذف القائمة؟'),
              content: Text(
                  'سيُحذف «${list.title}» من قوائم الصف ${list.grade} مع بياناته.'),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(dialog, false),
                    child: const Text('إلغاء')),
                FilledButton(
                    onPressed: () => Navigator.pop(dialog, true),
                    child: const Text('حذف')),
              ],
            ));
    if (!mounted || confirmed != true) return;
    await change(() {
      lists.remove(list);
      if (selected == list.id) selected = null;
      pageIndex = 0;
    });
  }
}
