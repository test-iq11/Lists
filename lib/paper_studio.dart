part of 'main.dart';

extension PaperStudio on _HomeState {
  Future<T?> studioChoice<T>(
    String title,
    List<T> options,
    List<String> labels, {
    T? selectedValue,
  }) =>
      showModalBottomSheet<T>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        builder: (_) => ChoiceSheet<T>(
            label: title,
            options: options,
            labels: labels,
            selected: selectedValue),
      );

  Widget listEditorScreen() => ListEditorScreen(
        key: ValueKey(selected.id),
        pages: pages,
        logo: logo!,
        stamp: stamp,
        requestedPages: pageCount(paperValuesFor(selected), selected),
        progress: busy ? progress : null,
        onDesigns: openPaperDesigns,
        onAddRow: insertRow,
        onAddColumn: addColumn,
        onEditCells: selectStudioCell,
        onEditCell: edit,
        onPaperCount: choosePageCount,
        onAction: runStudioAction,
      );

  void runStudioAction(StudioAction action) {
    switch (action) {
      case StudioAction.home:
        goHub(0);
      case StudioAction.details:
        go(1, 8);
      case StudioAction.newList:
        unawaited(createPaperList());
      case StudioAction.paperOptions:
        go(1, 2);
      case StudioAction.printCenter:
        go(1, 5);
      case StudioAction.print:
        unawaited(export('print'));
      case StudioAction.pdf:
        unawaited(export('pdf'));
      case StudioAction.word:
        unawaited(export('word'));
      case StudioAction.excel:
        unawaited(export('excel'));
      case StudioAction.save:
        unawaited(saveArchive());
    }
  }

  Future<void> selectStudioCell(PaperPage page) async {
    final rows = List.generate(page.end - page.start, (i) => page.start + i);
    if (rows.isEmpty) return;
    final row = await studioChoice<int>(
      'صف التلميذ',
      rows,
      [
        for (final at in rows)
          'الصف ' +
              ar(at + 1) +
              (page.value(at, page.t.nameCol).isEmpty
                  ? ''
                  : ' · ' + page.value(at, page.t.nameCol)),
      ],
    );
    if (row == null || !mounted) return;
    final columns = List.generate(page.t.cols - 1, (i) => i + 1);
    final column = await studioChoice<int>(
      'الخلية',
      columns,
      [
        for (final at in columns)
          page.t.cells
              .where((cell) =>
                  cell.x <= at &&
                  cell.x + cell.span > at &&
                  cell.label.isNotEmpty)
              .map((cell) => cell.label)
              .join(' / '),
      ],
    );
    if (column != null && mounted) await edit(page, row, column);
  }

  Future<void> openPaperDesigns() async {
    final template = selected;
    final current = paperDesignId(v, template);
    if (logo == null) return;
    final choice = await Navigator.of(context).push<(String, bool)>(
      MaterialPageRoute(
          builder: (_) => PaperDesignGallery(
                template: template,
                values: Map.of(v),
                logo: logo!,
                current: current,
              )),
    );
    if (choice == null || !mounted) return;
    checkpoint();
    refresh(() {
      if (choice.$2) {
        v.removeWhere((key, _) => key.startsWith('design|'));
        v['paperDesign'] = choice.$1;
      } else {
        v['design|' + template.id] = choice.$1;
      }
    });
    persist();
  }

  Widget studioToolbar() => Wrap(spacing: 7, runSpacing: 7, children: [
        btn('معرض تصاميم الورقة', Icons.palette_outlined, openPaperDesigns),
        if (!batch) ...[
          btn('إضافة صف في الجدول', Icons.playlist_add, insertRow,
              secondary: true),
          btn('إضافة عمود', Icons.view_column_outlined, addColumn,
              secondary: true),
        ],
      ]);

  Widget printPageControls() {
    final specified = pageCount(paperValuesFor(selected), selected);
    const options = ['auto', '1', '2', 'custom'];
    final active = specified == null
        ? 'auto'
        : specified <= 2
            ? specified.toString()
            : 'custom';
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SizedBox(height: 10),
      const Text('عدد الأوراق لكل قائمة',
          style: TextStyle(fontWeight: FontWeight.bold)),
      Wrap(spacing: 7, runSpacing: 6, children: [
        for (final entry in options.indexed)
          ChoiceChip(
            label: Text(entry.$2 == 'custom' && active == 'custom'
                ? ar(specified)
                : const [
                    'تلقائي',
                    'ورقة واحدة',
                    'ورقتان',
                    'عدد آخر'
                  ][entry.$1]),
            selected: active == entry.$2,
            onSelected: (_) => choosePageCount(entry.$2),
          ),
      ]),
      select('printCopies', 'عدد النسخ المطبوعة',
          List.generate(9, (index) => (index + 1).toString())),
    ]);
  }

  Future<void> choosePageCount(String mode) async {
    final key = batch ? 'batchPaperPages' : 'pages|' + selected.id;
    var value = mode;
    if (mode == 'custom') {
      final previous = pageCount(paperValuesFor(selected), selected);
      final input = await ask('عدد الأوراق (من ٣ إلى ٥٠)',
          initial: ar(previous != null && previous >= 3 ? previous : 3));
      if (input == null || !mounted) return;
      final count = int.tryParse(en(input));
      if (count == null || count < 3 || count > 50) {
        notice('أدخل عددًا من ٣ إلى ٥٠ ورقة.');
        return;
      }
      value = count.toString();
    }
    checkpoint();
    refresh(() {
      v[key] = value;
    });
    persist();
  }

  Future<void> insertRow() async {
    final total = paperRowCount(v, rosterRows(v).length);
    if (total >= 200) {
      notice('وصلت القائمة إلى ٢٠٠ صف.');
      return;
    }
    final key = listKey(v);
    final at = await studioChoice<int>(
      'مكان الصف الجديد',
      List.generate(total + 1, (i) => i),
      ['في بداية الجدول', for (var i = 1; i <= total; i++) 'بعد الصف ' + ar(i)],
      selectedValue: total,
    );
    if (at == null || !mounted || listKey(v) != key) return;
    refresh(() {
      edits = insertBlankRow(v, edits, at);
      syncControllers();
    });
    persist();
    notice('تم إدراج الصف ' + ar(at + 1));
  }

  Future<void> insertColumnAt() async {
    final template = selected;
    final label = await ask('اسم العمود الجديد');
    if (label == null || label.trim().isEmpty || !mounted) return;
    final positions = List.generate(template.cols, (i) => i + 1);
    final descriptions = [
      for (final at in positions)
        'بعد العمود ' +
            ar(at) +
            ' · ' +
            (template.cells
                    .where((cell) =>
                        cell.x <= at - 1 &&
                        cell.x + cell.span > at - 1 &&
                        cell.label.isNotEmpty)
                    .lastOrNull
                    ?.label ??
                ''),
    ];
    final at = await studioChoice<int>(
      'مكان العمود الجديد',
      positions,
      descriptions,
      selectedValue: positions.last,
    );
    if (at == null || !mounted || selected.id != template.id) return;
    final raw = insertTemplateColumn(templateJson(template), at, label);
    final prefix = template.grade + '|';
    refresh(() {
      workspace['customTemplates'] = records('customTemplates')
        ..removeWhere((item) => Template(item).id == template.id)
        ..add(raw);
      edits =
          shiftCells(edits, prefix, at, rows: false, subject: template.subject);
      shiftColumnWidths(v, template.id, at);
      for (final item in archive) {
        final values = Map<String, String>.from(item['values'] as Map);
        final previous = Map<String, String>.from(item['edits'] as Map? ?? {});
        item['edits'] = shiftCells(previous, prefix, at,
            rows: false, subject: template.subject);
        shiftColumnWidths(values, template.id, at);
        item['values'] = values;
      }
      applyCustomTemplates();
    });
    if (await saveTemplateStructure() && mounted)
      notice('تم إدراج العمود ' + ar(at + 1));
  }

  Future<bool> saveTemplateStructure() async {
    timer?.cancel();
    try {
      await store.writeAll({
        'workspace': workspace,
        'draft': {'values': v, 'edits': edits},
        'archive': archive,
      });
      return true;
    } catch (e) {
      if (mounted) notice('تعذر حفظ التعديل محليًا: $e');
      return false;
    }
  }

  Future<void> createPaperList() async {
    final baseTemplate = selected;
    final name = await ask('اسم القائمة أو المادة');
    if (name == null || name.isEmpty || !mounted) return;
    if (name.contains('|')) {
      notice('استخدم اسمًا للقائمة دون الرمز |.');
      return;
    }
    final grade = await studioChoice<String>('الصف', grades, grades,
        selectedValue: baseTemplate.grade);
    if (grade == null || !mounted) return;
    final items = templates.where((item) => item.grade == grade).toList();
    final subject = norm(name);
    if (items.any((item) => item.subject == subject)) {
      notice('توجد قائمة بهذا الاسم في الصف المختار.');
      return;
    }
    final start = await studioChoice<int>(
      'مكان القائمة',
      List.generate(items.length + 1, (i) => i),
      [
        'في بداية القوائم',
        for (final item in items) 'بعد ' + item.sourceSubject
      ],
      selectedValue: items.length,
    );
    if (start == null || !mounted) return;
    final section = await ask('الشعبة (اختيارية)',
        hintText: 'اتركها فارغة إذا لم تكن مطلوبة');
    if (section == null || !mounted) return;
    final data = templateJson(baseTemplate)
      ..addAll({'g': grade, 'sourceG': grade, 'm': subject, 'sourceM': name});
    final newTemplate = Template(data);
    final order = items.map((item) => item.id).toList()
      ..insert(start, newTemplate.id);
    refresh(() {
      workspace['customTemplates'] = records('customTemplates')..add(data);
      workspace['templateOrder'] =
          Map<String, dynamic>.from(workspace['templateOrder'] as Map? ?? {})
            ..[grade] = order;
      applyCustomTemplates();
      v.addAll({
        'grade': grade,
        'subject': subject,
        'section': section,
        'count': ar(newTemplate.sourceRows > 0 ? newTemplate.sourceRows : 28)
      });
      v['names'] = rosters[rosterKey(v)] ?? '';
      assignTeacher();
      syncControllers();
      batch = false;
    });
    if (await saveTemplateStructure() && mounted) go(1, 0);
  }
}
