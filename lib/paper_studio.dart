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

  Future<void> openPaperDesigns() async {
    final template = selected;
    final current = paperDesignId(v, template);
    if (logo == null) return;
    final choice = await Navigator.of(context).push<(String, bool)>(
      MaterialPageRoute(
          builder: (_) => _PaperDesignGallery(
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

class _PaperDesignGallery extends StatefulWidget {
  const _PaperDesignGallery(
      {required this.template,
      required this.values,
      required this.logo,
      required this.current});
  final Template template;
  final Map<String, String> values;
  final ui.Image logo;
  final String current;
  @override
  State<_PaperDesignGallery> createState() => _PaperDesignGalleryState();
}

class _PaperDesignGalleryState extends State<_PaperDesignGallery> {
  late int group = PaperDesignCatalog.find(widget.current)?.group ?? 0;
  bool allLists = false;

  PaperPage sample(String id) {
    final values = Map<String, String>.of(widget.values)
      ..['design|' + widget.template.id] = id
      ..['section'] = ''
      ..['size'] = 'A4'
      ..['orientation'] = 'portrait';
    return PaperPage(widget.template, values, {}, false, 0, 15, 0, 1, const []);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final styles =
        PaperDesignCatalog.all.where((design) => design.group == group);
    return Scaffold(
      appBar: AppBar(title: const Text('تصاميم الورقة')),
      body: SafeArea(
          child: CustomScrollView(slivers: [
        SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            sliver: SliverToBoxAdapter(
                child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('٣٠ تصميمًا للترويسة والجدول والتذييل',
                    style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 5),
                Text(
                    'اختر تصميمًا للمعاينة والطباعة مع الاحتفاظ بأعمدة القائمة وصفوفها.',
                    style: TextStyle(color: colors.onSurfaceVariant)),
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 6, children: [
                  for (final label in const [
                    'الأنماط المدرسية',
                    'الأساليب البصرية',
                    'الترويسات المنحنية'
                  ].indexed)
                    ChoiceChip(
                        label: Text(label.$2),
                        selected: group == label.$1,
                        onSelected: (_) => setState(() => group = label.$1)),
                ]),
                SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('تطبيق على جميع القوائم'),
                    value: allLists,
                    onChanged: (value) => setState(() => allLists = value)),
                OutlinedButton.icon(
                  onPressed: () => Navigator.pop(context, ('', allLists)),
                  icon: const Icon(Icons.restore),
                  label: const Text('التنسيق الأصلي / الألوان اليدوية'),
                ),
              ],
            ))),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
          sliver: SliverGrid(
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 220,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: .58,
            ),
            delegate: SliverChildListDelegate([
              for (final design in styles)
                Material(
                  color: colors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(16),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => Navigator.pop(context, (design.id, allLists)),
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Column(children: [
                        Expanded(child: LayoutBuilder(builder: (context, box) {
                          final width =
                              math.min(box.maxWidth, box.maxHeight * 190 / 277);
                          return Center(
                              child: CustomPaint(
                            size: Size(width, width * 277 / 190),
                            painter:
                                PaperPainter(sample(design.id), widget.logo),
                          ));
                        })),
                        const SizedBox(height: 5),
                        Text(design.name,
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis),
                        if (widget.current == design.id)
                          Icon(Icons.check_circle,
                              color: colors.primary, size: 16),
                      ]),
                    ),
                  ),
                ),
            ]),
          ),
        ),
      ])),
    );
  }
}
