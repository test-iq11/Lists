import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';

import 'exports.dart';
import 'model.dart';
import 'paper.dart';
import 'paper_designs.dart';
import 'studio_data.dart';
import 'studio_interface.dart';

part 'approved_studio_forms.dart';

const _ink = Color(0xff17282d);
const _dark = Color(0xff14282e);
const _cream = Color(0xfff8f7f3);
const _accent = Color(0xfff1a273);
const _line = Color(0xffd8dedb);
const _canvas = Color(0xffdfe5df);
const _muted = Color(0xff526368);

final _approvedTheme = ThemeData(
  colorScheme: ColorScheme.fromSeed(seedColor: _dark, surface: Colors.white)
      .copyWith(primary: _dark, onPrimary: Colors.white, onSurface: _ink),
  fontFamily: paperFontFamily,
  fontFamilyFallback: const ['Roboto'],
  scaffoldBackgroundColor: _cream,
  inputDecorationTheme: const InputDecorationTheme(
    isDense: true,
    border:
        OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(7))),
    contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 11),
  ),
);

class ApprovedStudio extends StatefulWidget {
  const ApprovedStudio({
    super.key,
    required this.draft,
    required this.logo,
    required this.onSave,
    required this.onWorkspace,
    this.stamp,
  });

  final Map<String, dynamic> draft;
  final ui.Image logo;
  final ui.Image? stamp;
  final Future<void> Function(Map<String, dynamic>) onSave;
  final VoidCallback onWorkspace;

  @override
  State<ApprovedStudio> createState() => _ApprovedStudioState();
}

class _ApprovedStudioState extends State<ApprovedStudio> {
  late final Map<String, dynamic> draft;
  late final List<StudioList> lists;
  late final Map<String, String> rememberedLists;
  late String grade;
  String? selected;
  int pageIndex = 0;
  bool table = false;
  late bool generalOnly;
  String? progress;

  @override
  void initState() {
    super.initState();
    draft = jsonDecode(jsonEncode(widget.draft)) as Map<String, dynamic>;
    lists = (draft['lists'] as List)
        .cast<Map<String, dynamic>>()
        .map(StudioList.new)
        .toList();
    rememberedLists =
        Map<String, String>.from(draft['rememberedLists'] as Map? ?? {});
    selected = draft['selected'] as String?;
    final previous = lists.where((list) => list.id == selected).firstOrNull;
    grade = draft['grade'] as String? ?? previous?.grade ?? grades.first;
    generalOnly = draft['listType'] == null
        ? previous?.isPrimary ?? false
        : draft['listType'] == 'general';
  }

  String get scope => '$grade|${generalOnly ? 'general' : 'subject'}';

  List<StudioList> get visibleLists => studioListsForGrade(lists, grade)
      .where((list) => list.isPrimary == generalOnly)
      .toList();
  StudioList? get current =>
      visibleLists.where((list) => list.id == selected).firstOrNull ??
      visibleLists.firstOrNull;
  String get size => draft['size'] == 'A3' ? 'A3' : 'A4';
  String get orientation =>
      draft['orientation'] == 'landscape' ? 'landscape' : 'portrait';
  int get copies => (draft['copies'] as int? ?? 1).clamp(1, 9);

  Future<void> change(VoidCallback update) async {
    setState(update);
    if (current case final list?) rememberedLists[scope] = list.id;
    try {
      await widget.onSave({
        ...draft,
        'grade': grade,
        'listType': generalOnly ? 'general' : 'subject',
        'rememberedLists': Map.of(rememberedLists),
        'selected': current?.id,
        'lists': lists.map((list) => list.data).toList(),
      });
    } catch (_) {
      if (mounted) notify('تعذّر حفظ التغييرات على الجهاز');
    }
  }

  void switchScope({String? newGrade, bool? general}) => change(() {
        if (current case final list?) rememberedLists[scope] = list.id;
        grade = newGrade ?? grade;
        generalOnly = general ?? generalOnly;
        selected = rememberedLists[scope];
        pageIndex = 0;
      });

  void select(StudioList list) => change(() {
        grade = list.grade;
        generalOnly = list.isPrimary;
        selected = list.id;
        pageIndex = 0;
      });

  void notify(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> showDesigns(StudioList list) async {
    final template = list.template;
    final result =
        await Navigator.of(context).push<(String, bool)>(MaterialPageRoute(
      builder: (_) => PaperDesignGallery(
        template: template,
        values: list.paperValues(template, size, orientation),
        current: list.style,
        logo: widget.logo,
        approvedColors: true,
      ),
    ));
    if (result == null || !mounted) return;
    await change(() {
      for (final item in result.$2 ? lists : [list]) {
        item.data['paperStyle'] = result.$1;
      }
    });
  }

  Future<void> printLists(List<StudioList> items) async {
    if (items.isEmpty || progress != null) return;
    setState(() => progress = 'إعداد الطباعة');
    try {
      final pages = [
        for (final list in items) ...list.pages(size, orientation)
      ];
      final repeated = [for (var i = 0; i < copies; i++) ...pages];
      final pdf = await makePdf(repeated, widget.logo, (page, total) {
        if (mounted)
          setState(() => progress = 'إعداد الورقة ${ar(page)} من ${ar(total)}');
      }, stamp: widget.stamp);
      if (!mounted) return;
      final format = size == 'A3' ? PdfPageFormat.a3 : PdfPageFormat.a4;
      await Printing.layoutPdf(
        name: items.length == 1
            ? '${items.first.title}.pdf'
            : 'قوائم الصف $grade.pdf',
        dynamicLayout: false,
        format: orientation == 'landscape' ? format.landscape : format,
        onLayout: (_) => pdf,
      );
    } catch (_) {
      if (mounted) notify('تعذّر إعداد الطباعة');
    } finally {
      if (mounted) setState(() => progress = null);
    }
  }

  void preview(List<PaperPage> pages) =>
      Navigator.of(context).push<void>(MaterialPageRoute(
        builder: (_) => FullPaperPreview(
            pages: pages, logo: widget.logo, stamp: widget.stamp),
      ));

  Widget action(String label, VoidCallback? callback,
          {Color? background, IconData? icon, Key? key}) =>
      FilledButton(
        key: key,
        onPressed: callback,
        style: FilledButton.styleFrom(
          foregroundColor: background == _dark ? Colors.white : _ink,
          backgroundColor: background ?? Colors.white,
          minimumSize: const Size(0, 36),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          side: BorderSide(color: background ?? _line),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(7)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 16), const SizedBox(width: 4)],
          Flexible(
              child: Text(label,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 11, fontWeight: FontWeight.bold))),
        ]),
      );

  Widget panel(Widget child,
          {EdgeInsetsGeometry padding = const EdgeInsets.all(10)}) =>
      Container(
        padding: padding,
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: _line),
          borderRadius: BorderRadius.circular(10),
        ),
        child: child,
      );

  Widget dropdown<T>(String label, T? value, List<DropdownMenuItem<T>> items,
          ValueChanged<T?> onChanged,
          {Key? key}) =>
      InputDecorator(
        decoration: InputDecoration(labelText: label),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<T>(
            key: key,
            isExpanded: true,
            isDense: true,
            value: value,
            items: items,
            hint: const Text('اختر'),
            onChanged: items.isEmpty ? null : onChanged,
          ),
        ),
      );

  Widget header(StudioList? list) => ColoredBox(
        color: _dark,
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(9, 6, 9, 4),
            child: Column(children: [
              Row(children: [
                const DecoratedBox(
                  decoration: BoxDecoration(
                      color: _accent,
                      borderRadius: BorderRadius.all(Radius.circular(7))),
                  child: Padding(
                      padding: EdgeInsets.all(8),
                      child: Icon(Icons.list_alt, size: 19, color: _dark)),
                ),
                const SizedBox(width: 8),
                const Expanded(
                    child: Text('قوائمي',
                        style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 22))),
                action('إضافة قائمة', () => editList(),
                    background: _accent, icon: Icons.add),
              ]),
              Row(children: [
                for (final item in <(String, VoidCallback?)>[
                  ('ملف الامتحان', widget.onWorkspace),
                  ('القوائم', manageLists),
                  ('التصاميم', list == null ? null : () => showDesigns(list)),
                  ('المحرّر', () {}),
                ])
                  Expanded(
                    child: TextButton(
                      onPressed: item.$2,
                      style: TextButton.styleFrom(
                          foregroundColor: Colors.white,
                          minimumSize: const Size(0, 32),
                          padding: EdgeInsets.zero),
                      child: Text(item.$1,
                          style: const TextStyle(
                              fontSize: 11, fontWeight: FontWeight.bold)),
                    ),
                  ),
              ]),
            ]),
          ),
        ),
      );

  Widget selectors(StudioList? list) {
    final gradeLists = visibleLists;
    final allGradeLists = studioListsForGrade(lists, grade);
    final gradeOptions = {...grades, ...lists.map((item) => item.grade), grade};
    return panel(
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      dropdown('الصف', grade, [
        for (final option in gradeOptions)
          DropdownMenuItem(value: option, child: Text(option))
      ], (option) {
        if (option != null) switchScope(newGrade: option);
      }, key: const ValueKey('approved-grade')),
      const SizedBox(height: 9),
      Row(children: [
        for (final (general, label) in [
          (false, 'قوائم المواد'),
          (true, 'القوائم العامة')
        ])
          Expanded(
              child: Padding(
            padding: const EdgeInsetsDirectional.only(end: 4),
            child: action(label, () => switchScope(general: general),
                background: generalOnly == general ? _dark : null),
          )),
      ]),
      const SizedBox(height: 9),
      dropdown('القائمة الحالية', list?.id, [
        for (final item in gradeLists)
          DropdownMenuItem(
              value: item.id,
              child: Text(item.title, overflow: TextOverflow.ellipsis))
      ], (id) {
        if (id != null) select(gradeLists.firstWhere((item) => item.id == id));
      }, key: const ValueKey('approved-list')),
      const SizedBox(height: 7),
      Wrap(spacing: 5, runSpacing: 5, children: [
        action('معلمو مواد الصف', assignTeachers, icon: Icons.person_outline),
        action('مرشد الصف', assignAdvisor, icon: Icons.badge_outlined),
        action('طباعة جميع قوائم الصف',
            allGradeLists.isEmpty ? null : () => printLists(allGradeLists),
            icon: Icons.print_outlined,
            key: const ValueKey('approved-print-grade')),
      ]),
    ]));
  }

  Widget heading(StudioList list, List<PaperPage> pages) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('قائمة ${list.title}',
              style: const TextStyle(
                  fontWeight: FontWeight.bold, fontSize: 24, height: 1.4)),
          Text(
              [
                '${list.grade} الابتدائي',
                if (list.section.isNotEmpty) 'شعبة ${list.section}',
                PaperDesignCatalog.find(list.style)?.name ??
                    'قالب المشروع الأصلي',
              ].join(' · '),
              style: const TextStyle(color: _muted, fontSize: 11)),
          const SizedBox(height: 6),
          Wrap(spacing: 5, runSpacing: 5, children: [
            action('معاينة مكبّرة', () => preview(pages)),
            action('طباعة القائمة', () => printLists([list]),
                background: _dark, icon: Icons.print_outlined),
          ]),
        ],
      );

  Widget workbench(StudioList list, List<PaperPage> pages, int index) {
    final page = pages[index];
    return panel(
        Column(children: [
          Padding(
            padding: const EdgeInsets.all(6),
            child: Row(children: [
              Expanded(
                  child: action('إضافة صف', () => addRows(list),
                      background: _accent, icon: Icons.add)),
              const SizedBox(width: 5),
              Expanded(
                  child: action('إضافة عمود', () => addColumn(list),
                      icon: Icons.add)),
              const SizedBox(width: 5),
              Expanded(
                  child: action('إعدادات القائمة', () => editList(list),
                      icon: Icons.edit_outlined)),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
            child: Row(children: [
              action('الورقة', () => setState(() => table = false),
                  background: table ? null : _dark),
              const SizedBox(width: 4),
              action('الجدول', () => setState(() => table = true),
                  background: table ? _dark : null),
              const Spacer(),
              IconButton(
                  tooltip: 'الورقة السابقة',
                  onPressed: index == 0
                      ? null
                      : () => setState(() => pageIndex = index - 1),
                  icon: const Icon(Icons.chevron_right, size: 18)),
              Text('${ar(index + 1)} من ${ar(pages.length)}',
                  key: const ValueKey('approved-pager'),
                  style: const TextStyle(fontSize: 11)),
              IconButton(
                  tooltip: 'الورقة التالية',
                  onPressed: index + 1 == pages.length
                      ? null
                      : () => setState(() => pageIndex = index + 1),
                  icon: const Icon(Icons.chevron_left, size: 18)),
            ]),
          ),
          if (table) editableGrid(list, page) else compactPaper(list, page),
          Padding(
            padding: const EdgeInsets.all(7),
            child: Row(children: [
              Expanded(
                  child: Text(
                      '$size · ${orientation == 'landscape' ? 'أفقي' : 'عمودي'}',
                      style: const TextStyle(color: _muted, fontSize: 10))),
              Text('${ar(list.rows.length)} صفًا في القائمة',
                  key: const ValueKey('approved-row-total'),
                  style: const TextStyle(color: _muted, fontSize: 10)),
            ]),
          ),
        ]),
        padding: EdgeInsets.zero);
  }

  Widget compactPaper(StudioList list, PaperPage page) =>
      LayoutBuilder(builder: (context, constraints) {
        final painter = PaperPainter(page, widget.logo, stamp: widget.stamp);
        final ratio = painter.layout.size.aspectRatio;
        final width =
            math.min(constraints.maxWidth * .75, ratio > 1 ? 302.0 : 246.0);
        final dimensions = Size(width, width / ratio);
        return ColoredBox(
          color: _canvas,
          child: SizedBox(
            width: double.infinity,
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Center(
                child: Semantics(
                  label: 'معاينة ورقة الامتحان',
                  child: GestureDetector(
                    onTapUp: (event) {
                      final at = event.localPosition;
                      final hit = painter.layout.hit(Offset(
                          at.dx / width * painter.layout.size.width,
                          at.dy /
                              dimensions.height *
                              painter.layout.size.height));
                      if (hit != null) editCell(list, hit.$1, hit.$2);
                    },
                    child: DecoratedBox(
                      decoration: const BoxDecoration(boxShadow: [
                        BoxShadow(
                            color: Color(0x2714282e),
                            blurRadius: 10,
                            offset: Offset(0, 3))
                      ]),
                      child: CustomPaint(
                          key: const ValueKey('approved-native-paper'),
                          size: dimensions,
                          painter: painter),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      });

  Widget printSettings(StudioList list) => panel(Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('إعدادات الطباعة',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
                child: dropdown(
                    'الورق',
                    size,
                    const [
                      DropdownMenuItem(value: 'A4', child: Text('A4')),
                      DropdownMenuItem(value: 'A3', child: Text('A3'))
                    ],
                    (value) => change(() {
                          draft['size'] = value;
                          pageIndex = 0;
                        }))),
            const SizedBox(width: 8),
            Expanded(
                child: dropdown(
                    'الاتجاه',
                    orientation,
                    const [
                      DropdownMenuItem(value: 'portrait', child: Text('عمودي')),
                      DropdownMenuItem(value: 'landscape', child: Text('أفقي'))
                    ],
                    (value) => change(() {
                          draft['orientation'] = value;
                          pageIndex = 0;
                        }))),
          ]),
          const SizedBox(height: 9),
          const Text('عدد الأوراق لكل قائمة',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
          const SizedBox(height: 5),
          Row(children: [
            for (final (count, label) in [
              (null, 'تلقائي'),
              (1, 'ورقة'),
              (2, 'ورقتان'),
              (3, 'عدد آخر')
            ])
              Expanded(
                  child: Padding(
                padding: const EdgeInsetsDirectional.only(end: 3),
                child: action(label, () => setPageCount(list, count),
                    background: (count == 3
                            ? (list.requestedPages ?? 0) >= 3
                            : list.requestedPages == count)
                        ? _dark
                        : null),
              )),
          ]),
          const SizedBox(height: 9),
          dropdown(
              'عدد النسخ المطبوعة',
              copies,
              [
                for (var i = 1; i <= 9; i++)
                  DropdownMenuItem(value: i, child: Text(ar(i)))
              ],
              (value) => change(() => draft['copies'] = value)),
        ],
      ));

  @override
  Widget build(BuildContext context) {
    final list = current;
    final pages = list?.pages(size, orientation);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
          statusBarColor: _dark,
          systemNavigationBarColor: _cream,
          systemNavigationBarIconBrightness: Brightness.dark),
      child: Theme(
        data: _approvedTheme,
        child: Scaffold(
          body: Stack(children: [
            Column(children: [
              header(list),
              Expanded(
                  child: SafeArea(
                      top: false,
                      child: Center(
                          child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 620),
                        child: ListView(
                            key: const ValueKey('approved-scroll'),
                            padding: const EdgeInsets.all(8),
                            children: [
                              if (list != null) ...[
                                heading(list, pages!),
                                const SizedBox(height: 8)
                              ],
                              selectors(list),
                              const SizedBox(height: 8),
                              if (list != null) ...[
                                workbench(list, pages!,
                                    pageIndex.clamp(0, pages.length - 1)),
                                const SizedBox(height: 8),
                                printSettings(list),
                              ] else
                                panel(Text(generalOnly
                                    ? 'لا توجد قوائم عامة لهذا الصف.'
                                    : 'لا توجد قوائم مواد لهذا الصف.')),
                            ]),
                      )))),
            ]),
            if (progress case final message?)
              Positioned.fill(
                  child: ColoredBox(
                color: const Color(0x66000000),
                child: Center(
                    child: Card(
                        child: Padding(
                  padding: const EdgeInsets.all(21),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    const CircularProgressIndicator(),
                    const SizedBox(height: 12),
                    Text(message),
                  ]),
                ))),
              )),
          ]),
        ),
      ),
    );
  }
}
