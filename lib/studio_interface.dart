import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'model.dart';
import 'paper.dart';
import 'paper_designs.dart';

const _studioHeader = Color(0xff14282e);
const _studioInk = Color(0xff17282d);
const _studioMuted = Color(0xff52666b);
const _studioSurface = Color(0xfffef7ff);
const _studioCanvas = Color(0xffdfe5df);
const _studioAccent = Color(0xff6750a4);
const _studioBorder = Color(0xffd6ded8);
const _studioHighlight = Color(0xfff1a273);

ThemeData _studioTheme(BuildContext context, {bool approvedColors = false}) {
  final base = Theme.of(context);
  return base.copyWith(
    scaffoldBackgroundColor:
        approvedColors ? const Color(0xfff8f7f3) : _studioSurface,
    colorScheme: base.colorScheme.copyWith(
      primary: approvedColors ? _studioHeader : _studioAccent,
      onPrimary: Colors.white,
      surface: approvedColors ? Colors.white : _studioSurface,
      onSurface: _studioInk,
      onSurfaceVariant: _studioMuted,
      outlineVariant: _studioBorder,
    ),
    textTheme: base.textTheme.apply(
      fontFamily: paperFontFamily,
      fontFamilyFallback: const ['Roboto'],
      bodyColor: _studioInk,
      displayColor: _studioInk,
    ),
  );
}

const _actionText = TextStyle(
  fontFamily: paperFontFamily,
  fontFamilyFallback: ['Roboto'],
  fontSize: 12,
  fontWeight: FontWeight.w700,
  height: 1.45,
);

ButtonStyle _studioButton({bool selected = false}) => FilledButton.styleFrom(
      backgroundColor: _studioAccent,
      side: selected
          ? const BorderSide(color: Color(0xff4f378b), width: 1.5)
          : null,
      foregroundColor: Colors.white,
      minimumSize: const Size(0, 42),
      padding: const EdgeInsets.symmetric(horizontal: 13),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      textStyle: _actionText,
    );

enum StudioAction {
  home,
  details,
  newList,
  paperOptions,
  printCenter,
  print,
  pdf,
  word,
  excel,
  save,
}

class StudioHeader extends StatelessWidget {
  const StudioHeader({
    super.key,
    required this.title,
    required this.subtitle,
    this.trailing,
  });

  final String title;
  final String subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      key: const ValueKey('studio-header'),
      color: _studioHeader,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 15, 14, 14),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
        ),
      ),
    );
  }
}

class ListEditorScreen extends StatefulWidget {
  const ListEditorScreen({
    super.key,
    required this.pages,
    required this.logo,
    required this.onDesigns,
    required this.onAddRow,
    required this.onAddColumn,
    required this.onEditCells,
    required this.onEditCell,
    required this.onPaperCount,
    required this.onAction,
    this.stamp,
    this.requestedPages,
    this.progress,
  });

  final List<PaperPage> pages;
  final ui.Image logo;
  final ui.Image? stamp;
  final int? requestedPages;
  final String? progress;
  final VoidCallback onDesigns;
  final VoidCallback onAddRow;
  final VoidCallback onAddColumn;
  final ValueChanged<PaperPage> onEditCells;
  final void Function(PaperPage page, int row, int column) onEditCell;
  final ValueChanged<String> onPaperCount;
  final ValueChanged<StudioAction> onAction;

  @override
  State<ListEditorScreen> createState() => _ListEditorScreenState();
}

class _ListEditorScreenState extends State<ListEditorScreen> {
  int pageIndex = 0;

  void _move(int index) => setState(() => pageIndex = index);

  @override
  Widget build(BuildContext context) {
    final total = widget.pages.length;
    final index = math.min(pageIndex, math.max(0, total - 1));
    final page = widget.pages.isEmpty ? null : widget.pages[index];
    final design = page == null
        ? null
        : PaperDesignCatalog.find(paperDesignId(page.v, page.t));
    final label = page == null ? 'القوائم' : 'قائمة ' + page.t.subject;
    final subtitle = page == null
        ? 'اختر قائمة للبدء'
        : [
            page.t.grade + ' الابتدائي',
            if (page.hasSection) 'شعبة ' + page.field('section').trim(),
            design?.name ?? 'قالب المشروع الأصلي',
          ].join(' · ');
    final count = widget.requestedPages;
    final activeMode = count == null
        ? 'auto'
        : count <= 2
            ? '$count'
            : 'custom';

    return Theme(
      data: _studioTheme(context),
      child: Scaffold(
        body: Stack(
          children: [
            Column(
              children: [
                StudioHeader(
                  title: 'قوائمي',
                  subtitle: 'ملف الامتحان  /  محرّر القوائم',
                  trailing: PopupMenuButton<StudioAction>(
                    color: Colors.white,
                    iconColor: Colors.white,
                    tooltip: 'خيارات المحرّر',
                    onSelected: widget.onAction,
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                          value: StudioAction.home, child: Text('الرئيسية')),
                      PopupMenuItem(
                          value: StudioAction.details,
                          child: Text('بيانات القائمة')),
                      PopupMenuItem(
                          value: StudioAction.newList,
                          child: Text('إضافة قائمة جديدة')),
                      PopupMenuItem(
                          value: StudioAction.paperOptions,
                          child: Text('القياسات وتنسيق الورقة')),
                      PopupMenuItem(
                          value: StudioAction.printCenter,
                          child: Text('مركز الطباعة')),
                      PopupMenuDivider(),
                      PopupMenuItem(
                          value: StudioAction.pdf, child: Text('تنزيل PDF')),
                      PopupMenuItem(
                          value: StudioAction.word, child: Text('تصدير Word')),
                      PopupMenuItem(
                          value: StudioAction.excel,
                          child: Text('تصدير Excel')),
                      PopupMenuItem(
                          value: StudioAction.save, child: Text('حفظ القائمة')),
                    ],
                  ),
                ),
                Expanded(
                  child: SafeArea(
                    top: false,
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 620),
                        child: ListView(
                          key: const ValueKey('studio-editor-scroll'),
                          padding: EdgeInsets.zero,
                          children: [
                            Padding(
                              padding:
                                  const EdgeInsets.fromLTRB(16, 17, 16, 15),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          label,
                                          key: const ValueKey(
                                              'studio-list-title'),
                                          style: const TextStyle(
                                            fontSize: 25,
                                            height: 1.45,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          subtitle,
                                          style: const TextStyle(
                                            color: _studioMuted,
                                            fontSize: 12,
                                            height: 1.6,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      _StudioLink('التصاميم', widget.onDesigns),
                                      _StudioLink(
                                          'بيانات القائمة',
                                          () => widget
                                              .onAction(StudioAction.details)),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            ColoredBox(
                              color: Colors.white,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 8),
                                child: Wrap(
                                  key: const ValueKey('studio-editor-tools'),
                                  spacing: 7,
                                  runSpacing: 7,
                                  children: [
                                    FilledButton(
                                      style: _studioButton(),
                                      onPressed: widget.onAddRow,
                                      child: const Text('إضافة صف'),
                                    ),
                                    FilledButton(
                                      style: _studioButton(),
                                      onPressed: widget.onAddColumn,
                                      child: const Text('إضافة عمود'),
                                    ),
                                    FilledButton(
                                      style: _studioButton(),
                                      onPressed:
                                          page == null || page.start == page.end
                                              ? null
                                              : () => widget.onEditCells(page),
                                      child: const Text('تحرير الخلايا'),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            ColoredBox(
                              key: const ValueKey('studio-paper-stage'),
                              color: _studioCanvas,
                              child: Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(13, 8, 13, 14),
                                child: Column(
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            'صفحة ' +
                                                ar(total == 0 ? 0 : index + 1) +
                                                ' من ' +
                                                ar(total),
                                            key: const ValueKey(
                                                'studio-page-label'),
                                            style: const TextStyle(
                                                color: _studioMuted,
                                                fontSize: 11),
                                          ),
                                        ),
                                        if (total > 1) ...[
                                          IconButton(
                                            visualDensity:
                                                VisualDensity.compact,
                                            tooltip: 'الورقة السابقة',
                                            onPressed: index == 0
                                                ? null
                                                : () => _move(index - 1),
                                            icon: const Icon(
                                                Icons.chevron_right,
                                                size: 20),
                                          ),
                                          IconButton(
                                            visualDensity:
                                                VisualDensity.compact,
                                            tooltip: 'الورقة التالية',
                                            onPressed: index + 1 == total
                                                ? null
                                                : () => _move(index + 1),
                                            icon: const Icon(Icons.chevron_left,
                                                size: 20),
                                          ),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    if (page != null)
                                      LayoutBuilder(
                                          builder: (context, constraints) {
                                        final paper = PaperPainter(
                                            page, widget.logo,
                                            stamp: widget.stamp);
                                        final size = paper.layout.size;
                                        final width = math.min(
                                          constraints.maxWidth,
                                          size.width > size.height
                                              ? 310.0
                                              : 248.0,
                                        );
                                        final height =
                                            width * size.height / size.width;
                                        return Semantics(
                                          label: 'معاينة ورقة الامتحان',
                                          child: GestureDetector(
                                            onTapUp: (event) {
                                              final hit =
                                                  paper.layout.hit(Offset(
                                                event.localPosition.dx *
                                                    size.width /
                                                    width,
                                                event.localPosition.dy *
                                                    size.height /
                                                    height,
                                              ));
                                              if (hit != null)
                                                widget.onEditCell(
                                                    page, hit.$1, hit.$2);
                                            },
                                            child: DecoratedBox(
                                              decoration: const BoxDecoration(
                                                color: Colors.white,
                                                boxShadow: [
                                                  BoxShadow(
                                                      color: Color(0x2714282e),
                                                      blurRadius: 12,
                                                      offset: Offset(0, 3))
                                                ],
                                              ),
                                              child: CustomPaint(
                                                  size: Size(width, height),
                                                  painter: paper),
                                            ),
                                          ),
                                        );
                                      }),
                                  ],
                                ),
                              ),
                            ),
                            Padding(
                              padding:
                                  const EdgeInsets.fromLTRB(16, 12, 16, 15),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'عدد الأوراق لكل قائمة',
                                    style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700),
                                  ),
                                  const SizedBox(height: 5),
                                  Wrap(
                                    spacing: 7,
                                    runSpacing: 6,
                                    children: [
                                      for (final mode in const [
                                        ('auto', 'تلقائي'),
                                        ('1', '١'),
                                        ('2', '٢'),
                                        ('custom', 'أخرى')
                                      ])
                                        Semantics(
                                          selected: activeMode == mode.$1,
                                          child: FilledButton(
                                            style: _studioButton(
                                                selected:
                                                    activeMode == mode.$1),
                                            onPressed: () =>
                                                widget.onPaperCount(mode.$1),
                                            child: Text(mode.$1 == 'custom' &&
                                                    count != null &&
                                                    count > 2
                                                ? ar(count)
                                                : mode.$2),
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 9),
                                  FilledButton.icon(
                                    style: _studioButton(),
                                    onPressed: page == null
                                        ? null
                                        : () =>
                                            widget.onAction(StudioAction.print),
                                    icon: const Icon(Icons.print_outlined,
                                        size: 18),
                                    label: const Text('طباعة القائمة'),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            if (widget.progress case final progress?)
              Positioned.fill(
                child: ColoredBox(
                  color: const Color(0x66000000),
                  child: Center(
                    child: Card(
                      color: Colors.white,
                      child: Padding(
                        padding: const EdgeInsets.all(22),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const CircularProgressIndicator(),
                            const SizedBox(height: 12),
                            Text(progress),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _StudioLink extends StatelessWidget {
  const _StudioLink(this.label, this.onPressed);

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: _studioAccent,
        minimumSize: const Size(0, 42),
        visualDensity: VisualDensity.compact,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        textStyle: _actionText,
      ),
      child: Text(label),
    );
  }
}

class StudioDetailsScreen extends StatelessWidget {
  const StudioDetailsScreen(
      {super.key, required this.form, required this.onBack});

  final Widget form;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) => Theme(
        data: _studioTheme(context),
        child: Scaffold(
          body: Column(
            children: [
              StudioHeader(
                title: 'بيانات القائمة',
                subtitle: 'محرّر القوائم  /  بيانات الامتحان',
                trailing: IconButton(
                  onPressed: onBack,
                  tooltip: 'العودة إلى المحرّر',
                  color: Colors.white,
                  icon: const BackButtonIcon(),
                ),
              ),
              Expanded(
                child: SafeArea(
                  top: false,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                    children: [form],
                  ),
                ),
              ),
            ],
          ),
        ),
      );
}

class PaperDesignGallery extends StatefulWidget {
  const PaperDesignGallery({
    super.key,
    required this.template,
    required this.values,
    required this.logo,
    required this.current,
    this.approvedColors = false,
  });

  final Template template;
  final Map<String, String> values;
  final ui.Image logo;
  final String current;
  final bool approvedColors;

  @override
  State<PaperDesignGallery> createState() => _PaperDesignGalleryState();
}

class _PaperDesignGalleryState extends State<PaperDesignGallery> {
  late int group = PaperDesignCatalog.find(widget.current)?.group ?? 0;
  bool allLists = false;

  PaperPage _sample(String id) {
    final values = Map<String, String>.of(widget.values)
      ..['design|' + widget.template.id] = id
      ..['section'] = ''
      ..['size'] = 'A4'
      ..['orientation'] = 'portrait';
    return PaperPage(widget.template, values, {}, false, 0, 12, 0, 1, const []);
  }

  @override
  Widget build(BuildContext context) {
    final designs = PaperDesignCatalog.all
        .where((design) => design.group == group)
        .toList();
    final accent = widget.approvedColors ? _studioHeader : _studioAccent;
    return Theme(
      data: _studioTheme(context, approvedColors: widget.approvedColors),
      child: Scaffold(
        body: Column(
          children: [
            StudioHeader(
              title: 'تصاميم القوائم',
              subtitle: widget.template.subject +
                  ' · ' +
                  widget.template.grade +
                  ' الابتدائي',
              trailing: IconButton(
                onPressed: () => Navigator.pop(context),
                tooltip: 'العودة إلى المحرّر',
                color: Colors.white,
                icon: const BackButtonIcon(),
              ),
            ),
            Expanded(
              child: SafeArea(
                top: false,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 740),
                    child: CustomScrollView(
                      key: const ValueKey('studio-gallery-scroll'),
                      slivers: [
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(16, 13, 16, 11),
                          sliver: SliverToBoxAdapter(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'اختر تصميم الورقة',
                                  style: TextStyle(
                                      fontSize: 23,
                                      height: 1.4,
                                      fontWeight: FontWeight.w700),
                                ),
                                const SizedBox(height: 9),
                                _DesignGroups(
                                  selected: group,
                                  approvedColors: widget.approvedColors,
                                  onSelect: (index) =>
                                      setState(() => group = index),
                                ),
                                SwitchListTile(
                                  contentPadding: EdgeInsets.zero,
                                  title: const Text('تطبيق على جميع القوائم',
                                      style: TextStyle(fontSize: 13)),
                                  dense: true,
                                  value: allLists,
                                  activeThumbColor: accent,
                                  onChanged: (value) =>
                                      setState(() => allLists = value),
                                ),
                              ],
                            ),
                          ),
                        ),
                        SliverPadding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          sliver: SliverGrid(
                            gridDelegate:
                                const SliverGridDelegateWithMaxCrossAxisExtent(
                              maxCrossAxisExtent: 205,
                              crossAxisSpacing: 10,
                              mainAxisSpacing: 10,
                              mainAxisExtent: 154,
                            ),
                            delegate: SliverChildBuilderDelegate(
                              (context, index) {
                                final description = designs[index];
                                final active = description.id == widget.current;
                                return Semantics(
                                  selected: active,
                                  child: Material(
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                      side: BorderSide(
                                          color:
                                              active ? accent : _studioBorder),
                                    ),
                                    color: Colors.white,
                                    clipBehavior: Clip.antiAlias,
                                    child: InkWell(
                                      onTap: () => Navigator.pop(
                                          context, (description.id, allLists)),
                                      child: Padding(
                                        padding: const EdgeInsets.fromLTRB(
                                            8, 6, 8, 8),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.stretch,
                                          children: [
                                            Text(
                                              description.name,
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w700),
                                            ),
                                            const SizedBox(height: 4),
                                            Expanded(
                                              child: ColoredBox(
                                                color: _studioCanvas,
                                                child: Center(
                                                  child: LayoutBuilder(
                                                      builder: (context, box) {
                                                    final width = math.min(
                                                        box.maxWidth - 6,
                                                        (box.maxHeight - 8) *
                                                            190 /
                                                            277);
                                                    return CustomPaint(
                                                      size: Size(width,
                                                          width * 277 / 190),
                                                      painter: PaperPainter(
                                                          _sample(
                                                              description.id),
                                                          widget.logo),
                                                    );
                                                  }),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              },
                              childCount: designs.length,
                            ),
                          ),
                        ),
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(16, 11, 16, 18),
                          sliver: SliverToBoxAdapter(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                const Divider(color: _studioHighlight),
                                _StudioLink(
                                    'قالب المشروع الأصلي',
                                    () =>
                                        Navigator.pop(context, ('', allLists))),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DesignGroups extends StatelessWidget {
  const _DesignGroups(
      {required this.selected,
      required this.onSelect,
      required this.approvedColors});

  final int selected;
  final ValueChanged<int> onSelect;
  final bool approvedColors;

  @override
  Widget build(BuildContext context) {
    const labels = [
      ('الأنماط', 'الأنماط المدرسية'),
      ('الأساليب', 'الأساليب البصرية'),
      ('الترويسة', 'الترويسات المنحنية'),
    ];
    return Row(
      key: const ValueKey('studio-design-groups'),
      children: [
        for (final entry in labels.indexed) ...[
          if (entry.$1 > 0) const SizedBox(width: 6),
          Expanded(
            child: Semantics(
              selected: selected == entry.$1,
              child: Tooltip(
                message: entry.$2.$2,
                child: OutlinedButton(
                  onPressed: () => onSelect(entry.$1),
                  style: OutlinedButton.styleFrom(
                    backgroundColor: selected == entry.$1
                        ? (approvedColors
                            ? _studioHeader
                            : const Color(0xffeadff6))
                        : (approvedColors
                            ? const Color(0xffeff2ef)
                            : Colors.white),
                    foregroundColor: approvedColors && selected == entry.$1
                        ? Colors.white
                        : _studioInk,
                    minimumSize: const Size(0, 40),
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    side: BorderSide(
                      color: selected == entry.$1
                          ? (approvedColors ? _studioHeader : _studioAccent)
                          : _studioBorder,
                    ),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8)),
                    textStyle: _actionText,
                  ),
                  child: Text(entry.$2.$1,
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
