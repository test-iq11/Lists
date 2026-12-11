part of 'approved_studio.dart';

class _EditorCard extends StatelessWidget {
  const _EditorCard({this.title, required this.children});
  final String? title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Card(
        margin: const EdgeInsets.only(bottom: 8),
        elevation: 0,
        color: Colors.white,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: const BorderSide(color: _line)),
        child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (title != null) ...[
                    Text(title!,
                        style: const TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 9)
                  ],
                  ...children,
                ])),
      );
}

extension _OpenListEditor on _ApprovedStudioState {
  Future<void> openListEditor(StudioList list) async {
    final edited = await Navigator.of(context)
        .push<Map<String, dynamic>>(MaterialPageRoute(
            builder: (_) => _ListEditorScreen(
                  source: list,
                  size: size,
                  orientation: orientation,
                  margins: margins,
                  logo: widget.logo,
                  stamp: widget.stamp,
                )));
    if (!mounted || edited == null) return;
    await change(() {
      final oldGrade = list.grade;
      list.data
        ..clear()
        ..addAll(edited);
      if (oldGrade != list.grade && list.isPrimary && hasAdvisor(list.grade)) {
        list.data['advisor'] = advisorFor(list.grade);
      }
      grade = list.grade;
      generalOnly = list.isPrimary;
      selected = list.id;
      pageIndex = 0;
    });
  }
}

class _ListEditorScreen extends StatefulWidget {
  const _ListEditorScreen(
      {required this.source,
      required this.size,
      required this.orientation,
      required this.margins,
      required this.logo,
      this.stamp});
  final StudioList source;
  final String size, orientation;
  final PaperMargins margins;
  final ui.Image logo;
  final ui.Image? stamp;

  @override
  State<_ListEditorScreen> createState() => _ListEditorScreenState();
}

class _ListEditorScreenState extends State<_ListEditorScreen> {
  late final list = StudioList(
      jsonDecode(jsonEncode(widget.source.data)) as Map<String, dynamic>);
  bool dirty = false;
  bool leaving = false;
  int sheet = 0, row = 0;
  int rowRevision = 0;
  String position = 'logo';

  List<PaperPage> get pages =>
      list.pages(widget.size, widget.orientation, margins: widget.margins);

  void update(VoidCallback change) => setState(() {
        change();
        dirty = true;
      });

  void save() {
    if (list.title.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('اكتب اسم القائمة في تبويب البيانات')));
      return;
    }
    leave(list.data);
  }

  void leave([Map<String, dynamic>? result]) {
    setState(() => leaving = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.pop(context, result);
    });
  }

  Future<void> dismiss() async {
    if (!dirty) {
      leave();
      return;
    }
    final discard = await _showStudioDialog<bool>(
        context,
        (dialog) => _StudioDialog(
              title: const Text('الخروج من المحرّر'),
              content: const Text('توجد تعديلات غير محفوظة على القائمة.'),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(dialog),
                    child: const Text('متابعة التحرير')),
                FilledButton(
                    onPressed: () => Navigator.pop(dialog, true),
                    child: const Text('الخروج دون حفظ'))
              ],
            ));
    if (mounted && discard == true) leave();
  }

  Future<void> preview() => Navigator.of(context).push<void>(MaterialPageRoute(
      builder: (_) => Theme(
            data: _approvedTheme,
            child: FullPaperPreview(
                pages: pages, logo: widget.logo, stamp: widget.stamp),
          )));

  Widget input(String label, String value, ValueChanged<String> onChanged,
          {Key? key}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 7),
        child: TextFormField(
            key: key,
            initialValue: value,
            decoration: InputDecoration(labelText: label),
            onChanged: onChanged),
      );

  Widget details() => ListView(padding: const EdgeInsets.all(9), children: [
        _EditorCard(title: 'تعريف القائمة', children: [
          input('اسم القائمة', list.title, (value) {
            list.data['title'] = value.trim();
            dirty = true;
          }, key: const ValueKey('editor-list-title')),
          _StudioDropdown<String>(
              initialValue: list.grade,
              decoration: const InputDecoration(labelText: 'الصف'),
              items: [
                for (final grade in {...grades, list.grade})
                  DropdownMenuItem(value: grade, child: Text(grade))
              ],
              onChanged: (grade) {
                if (grade != null)
                  update(() => list.data['grade'] = '$grade الابتدائي');
              }),
          const SizedBox(height: 7),
          input('الشعبة', list.text('section'), (value) {
            list.data['section'] = value.trim();
            dirty = true;
          }),
        ]),
        _EditorCard(title: 'بيانات الورقة', children: [
          for (final (key, label) in [
            ..._examFields,
            (
              list.isPrimary ? 'advisor' : 'teacher',
              list.isPrimary ? 'مرشد الصف' : 'معلم المادة'
            )
          ])
            input(label, list.text(key), (value) {
              list.data[key] = value.trim();
              dirty = true;
            }),
        ]),
      ]);

  Future<int?> rowNumber(
      String title, String label, int initial, int min, int max) async {
    final form = GlobalKey<FormState>();
    var number = initial;
    return _showStudioDialog<int>(
        context,
        (dialog) => _StudioDialog(
              title: Text(title),
              content: Form(
                  key: form,
                  child: TextFormField(
                    autofocus: true,
                    initialValue: ar(initial),
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(labelText: label),
                    validator: (text) {
                      final value = int.tryParse(en(text?.trim() ?? ''));
                      if (value == null || value < min || value > max)
                        return 'أدخل عددًا بين ${ar(min)} و${ar(max)}';
                      number = value;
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
                        Navigator.pop(dialog, number);
                    },
                    child: const Text('حفظ'))
              ],
            ));
  }

  Future<void> resizeRows() async {
    final total = await rowNumber('عدد الصفوف', 'العدد الإجمالي',
        list.rowsPerSheet, list.minimumRows, studioMaxRows);
    if (mounted && total != null)
      update(() {
        list.resize(total);
        rowRevision++;
      });
  }

  Future<void> addRows(int after) async {
    final count = await rowNumber('إضافة صفوف', 'عدد الصفوف الجديدة', 1, 1,
        studioMaxRows - list.rows.length);
    if (mounted && count != null)
      update(() {
        list.insertRows(after, count);
        rowRevision++;
      });
  }

  Future<void> deleteRow(int current) async {
    final confirmed = await _showStudioDialog<bool>(
        context,
        (dialog) => _StudioDialog(
              title: const Text('حذف الصف؟'),
              content: Text('سيُحذف الصف ${ar(current + 1)} وقيمه من القائمة.'),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(dialog),
                    child: const Text('إلغاء')),
                FilledButton(
                    onPressed: () => Navigator.pop(dialog, true),
                    child: const Text('حذف الصف'))
              ],
            ));
    if (mounted && confirmed == true)
      update(() {
        list.removeRow(current);
        rowRevision++;
      });
  }

  Widget table() {
    final sheets = pages;
    final index = sheet.clamp(0, sheets.length - 1);
    final page = sheets[index];
    final selected =
        row.clamp(page.start, math.max(page.start, page.end - 1)).toInt();
    final columns = list.columns;
    return ListView(padding: const EdgeInsets.all(9), children: [
      _EditorCard(title: 'صفوف القائمة', children: [
        Wrap(spacing: 5, runSpacing: 5, children: [
          OutlinedButton(
              onPressed: resizeRows,
              child: Text('${ar(list.rowsPerSheet)} صفًا')),
          OutlinedButton(
              onPressed: list.rows.length < studioMaxRows
                  ? () => addRows(math.min(list.rows.length, selected + 1))
                  : null,
              child: const Text('إضافة بعد الصف')),
          if (selected < list.rows.length)
            TextButton(
                onPressed:
                    list.rows.length > 1 ? () => deleteRow(selected) : null,
                child: const Text('حذف الصف',
                    style: TextStyle(color: Color(0xff9a3324)))),
        ]),
        if (sheets.length > 1) ...[
          const SizedBox(height: 8),
          _StudioDropdown<int>(
              initialValue: index,
              decoration: const InputDecoration(labelText: 'الورقة'),
              items: [
                for (final (at, _) in sheets.indexed)
                  DropdownMenuItem(
                      value: at, child: Text('الورقة ${ar(at + 1)}'))
              ],
              onChanged: (value) {
                if (value != null)
                  setState(() {
                    sheet = value;
                    row = sheets[value].start;
                  });
              }),
        ],
        const SizedBox(height: 7),
        _StudioDropdown<int>(
            initialValue: selected,
            decoration: const InputDecoration(labelText: 'الصف المراد تحريره'),
            items: [
              for (var at = page.start; at < page.end; at++)
                DropdownMenuItem(value: at, child: Text('الصف ${ar(at + 1)}'))
            ],
            onChanged: (value) {
              if (value != null) setState(() => row = value);
            }),
      ]),
      if (columns.length > 1)
        _EditorCard(title: 'خلايا الصف ${ar(selected + 1)}', children: [
          for (var index = 1; index < columns.length; index++)
            input(columns[index]['label'] as String,
                list.cellValue(selected, index), (value) {
              list.setCell(selected, index, value);
              dirty = true;
            },
                key: ValueKey(
                    'editor-cell-$selected-${columns[index]['key']}-$rowRevision')),
        ]),
    ]);
  }

  Widget numberStyle(
      String key, String label, double fallback, double min, double max) {
    final value = (double.tryParse('${list.appearance[key]}') ?? fallback)
        .clamp(min, max);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('$label · ${ar(value.toStringAsFixed(1))}',
          style: const TextStyle(fontSize: 12)),
      Slider(
          value: value,
          min: min,
          max: max,
          onChanged: (value) =>
              update(() => list.appearance[key] = value.toStringAsFixed(1))),
    ]);
  }

  Widget permission(String key, String label, {bool appearance = false}) {
    final enabled =
        appearance ? list.appearance[key] != 'off' : list.data[key] != false;
    return SwitchListTile(
        dense: true,
        contentPadding: EdgeInsets.zero,
        value: enabled,
        title: Text(label),
        onChanged: (value) => update(() {
              if (appearance) {
                list.appearance[key] = value ? 'on' : 'off';
              } else {
                list.data[key] = value;
              }
            }));
  }

  Future<void> color(String key, String label) async {
    final form = GlobalKey<FormState>();
    var value = list.appearance[key]?.toString() ?? '';
    final result = await _showStudioDialog<String>(
        context,
        (dialog) => _StudioDialog(
              title: Text(label),
              content: Form(
                  key: form,
                  child: Column(children: [
                    TextFormField(
                        initialValue: value,
                        decoration: const InputDecoration(
                            labelText: 'رمز اللون', hintText: '#14282E'),
                        validator: (text) {
                          value = (text ?? '').trim().replaceFirst('#', '');
                          return value.isEmpty ||
                                  RegExp(r'^[a-fA-F0-9]{6}$').hasMatch(value)
                              ? null
                              : 'اكتب رمزًا من ست خانات';
                        }),
                    const SizedBox(height: 7),
                    Wrap(spacing: 7, runSpacing: 7, children: [
                      for (final (hex, name) in [
                        ('14282E', 'كحلي'),
                        ('F1A273', 'برتقالي'),
                        ('31745D', 'أخضر'),
                        ('F8F7F3', 'عاجي'),
                        ('FFFFFF', 'أبيض'),
                        ('111111', 'أسود')
                      ])
                        Semantics(
                            button: true,
                            label: name,
                            child: InkWell(
                                onTap: () => Navigator.pop(dialog, hex),
                                child: Container(
                                  width: 32,
                                  height: 32,
                                  decoration: BoxDecoration(
                                      color: Color(0xff000000 |
                                          int.parse(hex, radix: 16)),
                                      border: Border.all(color: _line),
                                      borderRadius: BorderRadius.circular(6)),
                                ))),
                    ]),
                  ])),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(dialog, ''),
                    child: const Text('لون التصميم')),
                FilledButton(
                    onPressed: () {
                      if (form.currentState!.validate())
                        Navigator.pop(dialog, value);
                    },
                    child: const Text('اعتماد اللون'))
              ],
            ));
    if (mounted && result != null) update(() => list.appearance[key] = result);
  }

  Widget offsets() {
    final key = 'pos|$position';
    final stored = '${list.appearance[key] ?? '0,0'}'.split(',');
    final horizontal = (double.tryParse(stored.first) ?? 0).clamp(-.45, .45);
    final vertical = (double.tryParse(stored.last) ?? 0).clamp(-.45, .45);
    return ExpansionTile(
        title: const Text('مواضع عناصر الورقة'),
        tilePadding: EdgeInsets.zero,
        children: [
          _StudioDropdown<String>(
              initialValue: position,
              decoration: const InputDecoration(labelText: 'العنصر'),
              items: [
                for (final field in elementNames.entries)
                  DropdownMenuItem(value: field.key, child: Text(field.value))
              ],
              onChanged: (value) {
                if (value != null) setState(() => position = value);
              }),
          Text('أفقي · ${ar((horizontal * 100).round())}٪'),
          Slider(
              value: horizontal,
              min: -.45,
              max: .45,
              onChanged: (value) =>
                  update(() => list.appearance[key] = '$value,$vertical')),
          Text('عمودي · ${ar((vertical * 100).round())}٪'),
          Slider(
              value: vertical,
              min: -.45,
              max: .45,
              onChanged: (value) =>
                  update(() => list.appearance[key] = '$horizontal,$value')),
          TextButton(
              onPressed: () => update(() => list.appearance.remove(key)),
              child: const Text('إعادة الموضع الأصلي')),
        ]);
  }

  Widget appearance() => ListView(padding: const EdgeInsets.all(9), children: [
        _EditorCard(title: 'التصميم ومعاينة التغييرات', children: [
          SizedBox(
              height: 170,
              child: Center(child: Builder(builder: (_) {
                final painter = PaperPreviewPainter(pages.first, widget.logo,
                    stamp: widget.stamp);
                return CustomPaint(
                    size: Size(158 * painter.size.aspectRatio, 158),
                    painter: painter);
              }))),
          OutlinedButton.icon(
              onPressed: () async {
                final template = list.template;
                final result = await Navigator.of(context)
                    .push<(String, bool)>(MaterialPageRoute(
                        builder: (_) => PaperDesignGallery(
                              template: template,
                              values: list.paperValues(
                                  template, widget.size, widget.orientation),
                              current: list.style,
                              logo: widget.logo,
                              approvedColors: true,
                              allowApplyAll: false,
                            )));
                if (mounted && result != null)
                  update(() => list.data['paperStyle'] = result.$1);
              },
              icon: const Icon(Icons.palette_outlined, size: 18),
              label: const Text('اختيار تصميم الورقة')),
        ]),
        _EditorCard(title: 'عناصر الترويسة والتذييل', children: [
          for (final (key, label) in [
            ('header', 'الترويسة'),
            ('metadata', 'البيانات'),
            ('stats', 'الإحصائيات'),
            ('sign', 'التوقيعات')
          ])
            permission(key, label),
          permission('show-logo', 'الشعار', appearance: true),
          permission('show-ornaments', 'الزخارف العلوية والسفلية',
              appearance: true),
          input(
              'النص العلوي',
              list.appearance['topText']?.toString() ??
                  'بسم الله الرحمن الرحيم',
              (text) => update(() => list.appearance['topText'] = text)),
          input(
              'عبارة المدرسة',
              list.appearance['schoolLabelText']?.toString() ?? 'إدارة مدرسة',
              (text) =>
                  update(() => list.appearance['schoolLabelText'] = text)),
          input(
              'العلامة المائية',
              list.appearance['watermark']?.toString() ?? '',
              (text) => update(() => list.appearance['watermark'] = text)),
          offsets(),
        ]),
        _EditorCard(title: 'الخطوط والمحاذاة', children: [
          _StudioDropdown<String>(
              initialValue: list.appearance['paperFont']?.toString() ?? '',
              decoration: const InputDecoration(labelText: 'نوع الخط'),
              items: const [
                DropdownMenuItem(value: '', child: Text('خط قوائمي')),
                DropdownMenuItem(value: 'serif', child: Text('خط بنمط طباعي'))
              ],
              onChanged: (value) =>
                  update(() => list.appearance['paperFont'] = value ?? '')),
          const SizedBox(height: 7),
          _StudioDropdown<String>(
              initialValue:
                  list.appearance['bodyAlign']?.toString() ?? 'center',
              decoration: const InputDecoration(labelText: 'محاذاة الخلايا'),
              items: const [
                DropdownMenuItem(value: 'right', child: Text('يمين')),
                DropdownMenuItem(value: 'center', child: Text('وسط')),
                DropdownMenuItem(value: 'end', child: Text('يسار'))
              ],
              onChanged: (value) => update(
                  () => list.appearance['bodyAlign'] = value ?? 'center')),
          SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('خط عريض للخلايا'),
              value: list.appearance['bodyBold'] == 'on',
              onChanged: (value) => update(
                  () => list.appearance['bodyBold'] = value ? 'on' : 'off')),
          numberStyle('headerFont', 'خط الترويسة', 13, 8, 20),
          numberStyle('headingFont', 'خط عناوين الأعمدة', 11, 7, 18),
          numberStyle('cellFont', 'خط الخلايا', 11, 7, 18),
          numberStyle('footerFont', 'خط التذييل', 12, 7, 18),
        ]),
        _EditorCard(title: 'الألوان والحدود', children: [
          Wrap(spacing: 5, runSpacing: 5, children: [
            for (final (key, title) in [
              ('backgroundColor', 'الورقة'),
              ('headingColor', 'عناوين الجدول'),
              ('rowColor', 'الصفوف'),
              ('textColor', 'النص'),
              ('borderColor', 'الحدود')
            ])
              OutlinedButton(
                  onPressed: () => color(key, 'لون $title'),
                  child: Text(title)),
          ]),
          permission('show-frame', 'إطار الورقة', appearance: true),
          permission('show-grid', 'خطوط الجدول', appearance: true),
          numberStyle('lineWidth', 'سماكة خطوط الجدول', .85, .3, 3),
          numberStyle('frameWidth', 'سماكة الإطار', 2, .5, 5),
          numberStyle('rowHeightScale', 'ارتفاع الصفوف ٪', 100, 40, 100),
          numberStyle('pad', 'المسافة الداخلية بالملّيمتر',
              double.tryParse(list.text('margin')) ?? 4, 2, 12),
          numberStyle('logoSize', 'حجم الشعار بالملّيمتر', 16, 9, 30),
          numberStyle('waterOpacity', 'شفافية العلامة المائية', 12, 2, 80),
        ]),
      ]);

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: leaving,
        onPopInvokedWithResult: (popped, _) {
          if (!popped) dismiss();
        },
        child: Theme(
            data: _approvedTheme,
            child: DefaultTabController(
                length: 4,
                child: Scaffold(
                  appBar: AppBar(
                    title: const Text('تحرير القائمة'),
                    titleTextStyle: const TextStyle(
                        fontFamily: paperFontFamily,
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w800),
                    backgroundColor: _dark,
                    foregroundColor: Colors.white,
                    leading: BackButton(onPressed: dismiss),
                    actions: [
                      IconButton(
                          tooltip: 'معاينة التعديلات',
                          onPressed: preview,
                          icon: const Icon(Icons.visibility_outlined)),
                      Padding(
                          padding: const EdgeInsetsDirectional.only(end: 7),
                          child: FilledButton(
                              onPressed: save,
                              style: FilledButton.styleFrom(
                                  backgroundColor: _accent,
                                  foregroundColor: _ink),
                              child: const Text('حفظ التعديلات'))),
                    ],
                    bottom: const TabBar(
                        labelColor: Colors.white,
                        unselectedLabelColor: Color(0xffc6d5d4),
                        indicatorColor: _accent,
                        tabs: [
                          Tab(text: 'الجدول'),
                          Tab(text: 'الأعمدة'),
                          Tab(text: 'البيانات'),
                          Tab(text: 'المظهر')
                        ]),
                  ),
                  body: SafeArea(
                      top: false,
                      child: Center(
                          child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 660),
                        child: TabBarView(children: [
                          table(),
                          ListView(padding: const EdgeInsets.all(9), children: [
                            _ColumnControls(
                                list: list,
                                onChanged: (columns) =>
                                    update(() => list.replaceColumns(columns))),
                          ]),
                          details(),
                          appearance()
                        ]),
                      ))),
                ))),
      );
}
