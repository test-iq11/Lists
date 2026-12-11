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

class PaperDesignGallery extends StatefulWidget {
  const PaperDesignGallery({
    super.key,
    required this.template,
    required this.values,
    required this.logo,
    required this.current,
    this.approvedColors = false,
    this.allowApplyAll = true,
  });

  final Template template;
  final Map<String, String> values;
  final ui.Image logo;
  final String current;
  final bool approvedColors;
  final bool allowApplyAll;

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
                                if (widget.allowApplyAll)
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
