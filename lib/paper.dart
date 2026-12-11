import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'model.dart';
import 'paper_designs.dart';

const mm = 96 / 25.4;
const paperFontFamily = 'StudioArabic';
String _pageFont(Map<String, String> values) =>
    values['paperFont'] == 'serif' ? 'serif' : paperFontFamily;

Color? _paperColor(Map<String, String> values, String key) {
  final hex = (values[key] ?? '').replaceFirst('#', '');
  if (!RegExp(r'^[a-fA-F0-9]{6}$').hasMatch(hex)) return null;
  return Color(0xff000000 | int.parse(hex, radix: 16));
}

Size physicalPaperSize(Map<String, String> v) {
  final a3 = v['size'] == 'A3', land = v['orientation'] == 'landscape';
  final w = a3 ? 297 : 210, h = a3 ? 420 : 297;
  return Size((land ? h : w) * mm, (land ? w : h) * mm);
}

Size paperSize(Map<String, String> v) {
  final full = physicalPaperSize(v);
  final margins = PaperMargins.fromPaper(v);
  return Size(full.width - (margins.left + margins.right) * mm,
      full.height - (margins.top + margins.bottom) * mm);
}

class PaperPreviewPainter extends CustomPainter {
  PaperPreviewPainter(PaperPage page, ui.Image logo, {ui.Image? stamp})
      : _paper = PaperPainter(page, logo, stamp: stamp),
        size = physicalPaperSize(page.v),
        _margins = PaperMargins.fromPaper(page.v);

  final PaperPainter _paper;
  final PaperMargins _margins;
  final Size size;

  Offset get _origin => Offset(_margins.left * mm, _margins.top * mm);

  (int, int)? hit(Offset offset, Size actual) => _paper.layout.hit(Offset(
          offset.dx * size.width / actual.width,
          offset.dy * size.height / actual.height) -
      _origin);

  @override
  void paint(Canvas canvas, Size actual) {
    canvas.drawRect(Offset.zero & actual, Paint()..color = Colors.white);
    canvas.save();
    canvas.scale(actual.width / size.width, actual.height / size.height);
    canvas.translate(_origin.dx, _origin.dy);
    final content = _paper.layout.size;
    canvas.clipRect(Offset.zero & content);
    _paper.paint(canvas, content);
    canvas.restore();
  }

  @override
  bool shouldRepaint(PaperPreviewPainter oldDelegate) =>
      _paper.shouldRepaint(oldDelegate._paper);
}

const elementNames = {
  'bism': 'البسملة',
  'logo': 'شعار الجمهورية',
  'director': 'المديرية',
  'schoolLabel': 'إدارة مدرسة',
  'school': 'اسم المدرسة',
  'exam': 'عنوان الامتحان',
  'year': 'العام الدراسي',
  'round': 'الدور',
  'grade': 'الصف',
  'subject': 'المادة',
  'date': 'التاريخ',
  'section': 'الشعبة',
  'teacher': 'معلم المادة',
  'principal': 'مدير المدرسة',
  'stat0': 'المشتركون',
  'stat1': 'الممتحنون',
  'stat2': 'الناجحون',
  'stat3': 'الراسبون',
  'stat4': 'المكملون',
  'stat5': 'نسبة النجاح'
};

class PaperLayout {
  final PaperPage page;
  final Size size;
  late final List<double> xs, ys;
  late final double bodyTop, rowHeight, footerTop, pad, metadataTop;
  late final Map<String, Rect> elements;
  PaperLayout(this.page) : size = paperSize(page.v) {
    final v = page.v;
    pad = setting(v, 'pad', 4, 2, 12) * mm;
    final weights = List<double>.generate(page.t.cols,
        (i) => setting(v, 'width|${page.t.id}|$i', page.t.weights[i], .01, 12));
    final sum = weights.reduce((a, b) => a + b);
    xs = [size.width - pad];
    for (final w in weights) {
      xs.add(xs.last - (size.width - 2 * pad) * w / sum);
    }
    final hf = setting(v, 'headingFont', 11, 7, 18);
    final heights = List<double>.filled(page.t.h, math.max(20.0, hf * 1.8));
    for (final cell in page.t.cells) {
      if (cell.label.isEmpty) continue;
      final cw = xs[cell.x] - xs[cell.x + cell.span];
      final tp = TextPainter(
          text: TextSpan(
              text: ar(cell.label),
              style: TextStyle(
                  fontFamily: _pageFont(v),
                  fontFamilyFallback: const ['Roboto'],
                  fontSize: hf,
                  fontWeight: FontWeight.bold)),
          textDirection: TextDirection.rtl)
        ..layout(
            maxWidth:
                cell.dir.isEmpty ? math.max(1.0, cw - 4) : double.infinity);
      final have =
          heights.skip(cell.y).take(cell.rs).fold<double>(0, (a, b) => a + b);
      final need = (cell.dir.isEmpty ? tp.height : tp.width) + 8;
      tp.dispose();
      if (need > have) heights[cell.y + cell.rs - 1] += need - have;
    }
    final logo =
        v['show-logo'] == 'off' ? 0.0 : setting(v, 'logoSize', 16, 9, 30) * mm;
    final col = (size.width - 2 * pad) / 3;
    final line = math.max(18.0, setting(v, 'headerFont', 13, 8, 20) * 1.6);
    final y = pad + (v['show-header'] == 'off' ? 6 : 26 + logo + 6);
    metadataTop = y;
    elements = {
      'bism': Rect.fromLTWH(pad, pad, size.width - 2 * pad, 24),
      'logo': Rect.fromCenter(
          center: Offset(size.width / 2, pad + 26 + logo / 2),
          width: logo,
          height: logo)
    };
    const groups = [
      ['director', 'schoolLabel', 'school'],
      ['exam', 'year', 'round'],
      ['grade', 'subject', 'date', 'section']
    ];
    // The metadata keeps one RTL start line. Shortening this column moves
    // its right edge left by about 4 mm on a portrait A4 sheet.
    final metadataInset = math.min(20.0, size.width * .025);
    for (var g = 0; g < groups.length; g++) {
      final width = g == 2 ? col - metadataInset : col;
      for (var i = 0; i < groups[g].length; i++) {
        final key = groups[g][i];
        if (key == 'section' && !page.hasSection) continue;
        elements[key] = Rect.fromLTWH(
            size.width - pad - (g + 1) * col, y + i * line, width, line);
      }
    }
    ys = [
      y +
          (v['show-metadata'] == 'off' ? 0 : (page.hasSection ? 4 : 3) * line) +
          8
    ];
    for (final h in heights) {
      ys.add(ys.last + h);
    }
    bodyTop = ys.last;
    footerTop = size.height - pad - 64 - (page.showPageNumber ? 16 : 0);
    final rowScale = setting(v, 'rowHeightScale', 100, 40, 100) / 100;
    rowHeight = math.max(
        1.0,
        (footerTop - 8 - bodyTop) *
            rowScale /
            math.max(1, page.rowsOnSheet ?? page.end - page.start));
    final sw = (size.width - 2 * pad) / page.statistics.length;
    for (var i = 0; i < page.statistics.length; i++) {
      final id = i == page.statistics.length - 1 ? 'stat5' : 'stat$i';
      elements[id] =
          Rect.fromLTWH(size.width - pad - (i + 1) * sw, footerTop, sw, 22);
    }
    elements['teacher'] =
        Rect.fromLTWH(size.width / 2, footerTop + 25, size.width / 2 - pad, 23);
    elements['principal'] =
        Rect.fromLTWH(pad, footerTop + 25, size.width / 2 - pad, 23);
  }
  Rect elementRect(String key) {
    final r = elements[key]!;
    final parts = (positionValue(page.v, page.t.id, key) ?? '0,0').split(',');
    final dx = double.tryParse(parts.first) ?? 0,
        dy = parts.length > 1 ? double.tryParse(parts[1]) ?? 0 : 0;
    final w = r.width;
    final h =
        r.height; // normalized displacement, independent of paper orientation
    // Allow moving a centered single line horizontally, while keeping its anchor on the page.
    final moved = r.shift(Offset(dx * size.width, dy * size.height));
    final cx = moved.center.dx.clamp(pad / 2, size.width - pad / 2).toDouble();
    final cy = moved.center.dy.clamp(h / 2, size.height - h / 2).toDouble();
    return Rect.fromCenter(center: Offset(cx, cy), width: w, height: h);
  }

  Rect headerRect(Cell c) =>
      Rect.fromLTRB(xs[c.x + c.span], ys[c.y], xs[c.x], ys[c.y + c.rs]);
  Rect rowRect(int r, int c) => Rect.fromLTRB(
      xs[c + 1],
      bodyTop + (r - page.start) * rowHeight,
      xs[c],
      bodyTop + (r - page.start + 1) * rowHeight);
  (int, int)? hit(Offset p) {
    if (p.dy < bodyTop || p.dy >= bodyTop + (page.end - page.start) * rowHeight)
      return null;
    final r = page.start + ((p.dy - bodyTop) / rowHeight).floor();
    for (int c = 1; c < page.t.cols; c++) {
      if (p.dx >= xs[c + 1] && p.dx <= xs[c]) return (r, c);
    }
    return null;
  }
}

class PaperPainter extends CustomPainter {
  final PaperPage page;
  final ui.Image logo;
  final ui.Image? stamp;
  final String? selectedElement;
  final PaperLayout layout;
  PaperPainter(this.page, this.logo, {this.stamp, this.selectedElement})
      : layout = PaperLayout(page);
  Color get base => Color(page.v['paperTheme'] == 'custom'
      ? (int.tryParse(
                  en(page.v['paperColor'] ?? '#427d70').replaceFirst('#', ''),
                  radix: 16) ??
              0x427d70) |
          0xff000000
      : palette[page.v['paperTheme']] ?? palette['mono']!);
  bool active(String k) => page.v['paperTheme'] != 'mono' && page.v[k] == 'on';
  double get strength => setting(page.v, 'colorStrength', 18, 5, 40) / 100;
  Color shade(double factor) => Color.lerp(Colors.white, base, factor)!;
  // Fix the exported PDF alignment: tight paragraph width, not natural glyph width.
  void text(Canvas canvas, String s, Rect box,
      {double font = 11,
      bool bold = false,
      TextAlign align = TextAlign.center,
      bool vertical = false,
      bool reverse = false,
      Color color = const Color(0xff111111)}) {
    if (s.isEmpty || box.width < 2 || box.height < 2) return;
    final width = vertical ? box.height : box.width,
        height = vertical ? box.width : box.height;
    var f = font;
    final available = math.max(1.0, width - 3);
    TextPainter make() => TextPainter(
        text: TextSpan(
            text: ar(s),
            style: TextStyle(
                fontFamily: _pageFont(page.v),
                fontFamilyFallback: const ['Roboto'],
                color: color,
                fontSize: f,
                fontWeight: bold ? FontWeight.bold : FontWeight.normal,
                height: 1.10)),
        textDirection: TextDirection.rtl,
        textAlign: align)
      ..layout(minWidth: available, maxWidth: available);
    var p = make();
    while (p.height > height - 1 && f > 5) {
      p.dispose();
      f -= .5;
      p = make();
    }
    canvas.save();
    canvas.clipRect(box);
    if (vertical) {
      canvas.translate(box.center.dx, box.center.dy);
      canvas.rotate(reverse ? math.pi / 2 : -math.pi / 2);
      canvas.translate(-width / 2, -height / 2);
    } else {
      canvas.translate(box.left, box.top);
    }
    p.paint(canvas, Offset(1.5, (height - p.height) / 2));
    canvas.restore();
    p.dispose();
  }

  PaperColumn columnRole(int index) {
    if (index == 0) return PaperColumn.number;
    if (index == page.t.nameCol) return PaperColumn.name;
    if (page.t.nameCol == 2 && index == 1) return PaperColumn.registration;
    final label = page.t.cells
            .where((cell) =>
                index >= cell.x &&
                index < cell.x + cell.span &&
                cell.label.isNotEmpty)
            .lastOrNull
            ?.label
            .replaceAll('ـ', '')
            .trim() ??
        '';
    if (label.contains('ملاحظ')) return PaperColumn.notes;
    if (RegExp(r'^رقم[اً]*$').hasMatch(label)) return PaperColumn.numericGrade;
    if (RegExp(r'^كتاب[ةتاً]*$').hasMatch(label))
      return PaperColumn.writtenGrade;
    return PaperColumn.registration;
  }

  void fill(Canvas canvas, Rect rect, Color color) {
    if (color.a > 0) canvas.drawRect(rect, Paint()..color = color);
  }

  Color visible(Color value, Color fallback) => value.a == 0 ? fallback : value;

  @override
  void paint(Canvas canvas, Size actual) {
    final s = layout.size, v = page.v;
    final design = PaperDesignCatalog.find(paperDesignId(v, page.t));
    final p = layout.pad;
    final showHeader = v['show-header'] != 'off',
        showMetadata = v['show-metadata'] != 'off';
    final showStats = v['show-stats'] != 'off',
        showSign = v['show-sign'] != 'off';
    final customInk = _paperColor(v, 'textColor'),
        customBorder = _paperColor(v, 'borderColor');
    final showGrid = v['show-grid'] != 'off';
    final foreground = customInk ?? design?.ink ?? const Color(0xff111111);
    final frame = customBorder ??
        (design != null
            ? design.frame
            : active('colorFrame')
                ? base
                : Colors.black);
    final grid = customBorder ??
        (design != null
            ? visible(design.grid, const Color(0xffa0afb1))
            : active('colorFrame')
                ? shade(.83)
                : const Color(0xff222222));
    final border = Paint()
      ..color = showGrid ? grid : Colors.transparent
      ..style = PaintingStyle.stroke
      ..strokeWidth = setting(v, 'lineWidth', .85, .3, 3);
    final hf = setting(v, 'headerFont', 13, 8, 20),
        ff = setting(v, 'footerFont', 12, 7, 18),
        cf = setting(v, 'cellFont', 11, 7, 18),
        tf = setting(v, 'headingFont', 11, 7, 18);

    canvas.save();
    canvas.scale(actual.width / s.width, actual.height / s.height);
    fill(canvas, Offset.zero & s,
        _paperColor(v, 'backgroundColor') ?? design?.paper ?? Colors.white);
    if (v['show-ornaments'] != 'off') {
      design?.paintUpper(canvas, s, layout.metadataTop - 2);
      design?.paintLower(canvas, s, s.height - layout.footerTop + 8);
    }
    if (frame.a > 0 && v['show-frame'] != 'off') {
      canvas.drawRect(
          Rect.fromLTWH(1, 1, s.width - 2, s.height - 2),
          Paint()
            ..color = frame
            ..style = PaintingStyle.stroke
            ..strokeWidth = setting(v, 'frameWidth', 2, .5, 5));
    }

    final boxes = layout.elements;
    final metaColors = design?.metadata;
    final metaHeight = layout.ys.first - layout.metadataTop - 5;
    if (design != null && showMetadata) {
      final col = (s.width - 2 * p) / 3;
      for (int i = 0; i < 3; i++) {
        final block = Rect.fromLTWH(s.width - p - (i + 1) * col,
            layout.metadataTop - 2, col - 2, metaHeight);
        if (design.metadata[i].fill.a > 0) {
          canvas.drawRRect(
              RRect.fromRectAndRadius(
                  block, Radius.circular(design.radius * .75)),
              Paint()..color = design.metadata[i].fill);
        }
        if (design.metadataRule.a > 0) {
          canvas.drawLine(block.bottomLeft, block.bottomRight,
              Paint()..color = design.metadataRule);
        }
      }
    }
    void element(String key, String value,
        {double? font, TextAlign align = TextAlign.center, Color? color}) {
      if (boxes.containsKey(key))
        text(canvas, value, layout.elementRect(key),
            font: font ?? hf,
            bold: true,
            align: align,
            color: customInk ?? color ?? foreground);
    }

    void metadata(String key, String label, String value) {
      if (!boxes.containsKey(key)) return;
      final r = layout.elementRect(key),
          labelWidth = math.min(r.width * .37, math.max(52.0, hf * 4.2));
      final color = customInk ?? metaColors?[2].ink ?? foreground;
      final labelBox =
          Rect.fromLTRB(r.right - labelWidth, r.top, r.right, r.bottom);
      final valueBox =
          Rect.fromLTRB(r.left, r.top, labelBox.left - 4, r.bottom);
      text(canvas, label, labelBox,
          font: hf, bold: true, align: TextAlign.right, color: color);
      text(canvas, value, valueBox,
          font: hf, bold: true, align: TextAlign.right, color: color);
    }

    if (showHeader) {
      element('bism', v['topText'] ?? 'بسم الله الرحمن الرحيم',
          font: hf + 4, color: design?.bism);
      final logoRect = layout.elementRect('logo');
      if (design != null && v['show-logo'] != 'off') {
        final seal = logoRect.inflate(2);
        canvas.drawOval(seal, Paint()..color = Colors.white);
        if (design.seal.a > 0) {
          canvas.drawOval(
              seal,
              Paint()
                ..color = design.seal
                ..style = PaintingStyle.stroke
                ..strokeWidth = 1.1);
        }
      }
      if (v['show-logo'] != 'off')
        canvas.drawImageRect(
            logo,
            Rect.fromLTWH(0, 0, logo.width.toDouble(), logo.height.toDouble()),
            logoRect,
            Paint()..filterQuality = FilterQuality.high);
    }
    if (showMetadata) {
      final adminInk = metaColors?[0].ink;
      final examInk = metaColors?[1].ink;
      element('director', page.field('director'),
          align: TextAlign.right, color: adminInk);
      element('schoolLabel', v['schoolLabelText'] ?? 'إدارة مدرسة',
          align: TextAlign.right, color: adminInk);
      element('school', page.school, align: TextAlign.right, color: adminInk);
      element('exam', 'قائمة امتحان ' + page.field('exam'),
          color: design?.title ?? examInk);
      element('year', 'للعام الدراسي ' + page.field('year'), color: examInk);
      element('round', 'الدور (' + page.field('round') + ')', color: examInk);
      metadata('grade', 'الصف', page.t.sourceGrade);
      metadata('subject', 'المادة', page.t.sourceSubject);
      metadata('date', 'التاريخ', page.dateText);
      if (page.hasSection)
        metadata('section', 'الشعبة', page.field('section').trim());
    }

    final roles = List.generate(page.t.cols, columnRole);
    for (final cell in page.t.cells) {
      final rect = layout.headerRect(cell);
      final gradeGroup = cell.span > 1 &&
          (cell.label.contains('درجة') || cell.label.contains('المجموع'));
      final tone =
          design?.header(gradeGroup: gradeGroup, column: roles[cell.x]);
      fill(
          canvas,
          rect,
          _paperColor(v, 'headingColor') ??
              tone?.fill ??
              (active('colorHead') ? shade(strength) : Colors.white));
      canvas.drawRect(rect, border);
      text(canvas, cell.label, rect.deflate(1),
          font: tf,
          bold: true,
          vertical: cell.dir.isNotEmpty,
          reverse: cell.dir == 'tbRl',
          color: customInk ?? tone?.ink ?? foreground);
    }
    final customRow = _paperColor(v, 'rowColor');
    for (int i = page.start; i < page.end; i++) {
      final rowOnSheet = i - page.start;
      for (int j = 0; j < page.t.cols; j++) {
        final rect = layout.rowRect(i, j);
        final role = roles[j];
        final tone = design?.row(rowOnSheet, role);
        if (tone != null) {
          fill(canvas, rect, customRow ?? tone.fill);
          final rule = Paint()
            ..color = showGrid
                ? customBorder ?? visible(tone.rule, grid)
                : Colors.transparent
            ..strokeWidth = border.strokeWidth;
          if (design!.dotted) {
            for (double x = rect.left; x < rect.right; x += 4) {
              canvas.drawLine(Offset(x, rect.bottom),
                  Offset(math.min(x + 1.1, rect.right), rect.bottom), rule);
            }
          } else {
            canvas.drawLine(rect.bottomLeft, rect.bottomRight, rule);
          }
          if (design.verticalRules || j == 0 || j == page.t.cols - 1) {
            canvas.drawLine(rect.topLeft, rect.bottomLeft, border);
            if (j == 0)
              canvas.drawLine(rect.topRight, rect.bottomRight, border);
          }
          if (j == 0 && design.indexFill.a > 0) {
            final side =
                math.min(rect.height * .77, math.min(rect.width * .8, 23.0));
            final badge =
                Rect.fromCenter(center: rect.center, width: side, height: side);
            final radius =
                design.indexRadius.contains('%') ? side / 2 : side * .21;
            canvas.drawRRect(
                RRect.fromRectAndRadius(badge, Radius.circular(radius)),
                Paint()..color = design.indexFill);
          }
        } else {
          if (customRow != null) {
            fill(canvas, rect, customRow);
          } else if (active('colorRows') && rowOnSheet.isOdd)
            fill(canvas, rect, shade(strength * .48));
          canvas.drawRect(rect, border);
        }
        final valueInk = customInk ??
            (j == 0 && design != null
                ? visible(design.indexInk, tone?.ink ?? foreground)
                : tone?.ink ?? foreground);
        text(canvas, page.value(i, j), rect.deflate(1),
            font: cf,
            bold: v['bodyBold'] == 'on',
            align: j == 0
                ? TextAlign.center
                : switch (v['bodyAlign']) {
                    'right' => TextAlign.right,
                    'end' => TextAlign.left,
                    _ => TextAlign.center
                  },
            color: valueInk);
      }
    }

    final foot = layout.footerTop;
    if (showStats && design != null) {
      fill(canvas, Rect.fromLTWH(p, foot, s.width - 2 * p, 22),
          design.statBackground);
    } else if ((showStats || showSign) && active('colorFoot')) {
      fill(canvas, Rect.fromLTWH(p, foot, s.width - 2 * p, 48),
          shade(strength * .55));
    }
    if (showStats)
      for (int i = 0; i < page.statistics.length; i++) {
        final key = i == page.statistics.length - 1 ? 'stat5' : 'stat$i';
        final tone = design?.statistics[i % design.statistics.length];
        if (tone != null)
          fill(canvas, layout.elementRect(key).deflate(.6), tone.fill);
        element(key, page.statistics[i], font: ff, color: tone?.ink);
      }
    if (showSign)
      for (final entry in ['teacher', 'principal'].indexed) {
        final tone = design?.signatures[entry.$1];
        if (tone != null)
          fill(canvas, layout.elementRect(entry.$2).deflate(.6), tone.fill);
        final label =
            entry.$2 == 'teacher' ? page.signatureLabel : 'مدير المدرسة';
        final value = entry.$2 == 'teacher' ? page.teacher : page.principal;
        element(entry.$2, '$label / $value', font: ff, color: tone?.ink);
      }
    if (page.showPageNumber)
      text(canvas, 'صفحة ' + ar(page.index + 1) + ' من ' + ar(page.pages),
          Rect.fromLTWH(p, foot + 50, s.width - 2 * p, 16),
          font: 10, color: foreground);
    final opacity = setting(v, 'waterOpacity', 12, 2, 80) / 100;
    final cy = v['waterPosition'] == 'bottom' ? foot - 65 : s.height / 2;
    final water = Rect.fromCenter(
        center: Offset(s.width / 2, cy), width: s.width * .65, height: 70);
    if ((v['watermark'] ?? '').isNotEmpty)
      text(canvas, v['watermark']!, water,
          font: 32, bold: true, color: Colors.black.withValues(alpha: opacity));
    if (stamp != null) {
      final image = stamp!;
      final target = Rect.fromCenter(
          center: Offset(s.width * .75, cy), width: 90, height: 90);
      canvas.drawImageRect(
          image,
          Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
          target,
          Paint()..color = Colors.white.withValues(alpha: opacity));
    }
    if (selectedElement != null && boxes.containsKey(selectedElement)) {
      canvas.drawRect(
          layout.elementRect(selectedElement!),
          Paint()
            ..color = const Color(0xff1b9d81)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.8);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant PaperPainter oldDelegate) => true;
}

List<PaperPage> fittedPages(
    Template t, Map<String, String> v, Map<String, String> edits,
    {bool blank = false}) {
  final initial = makePages(t, v, edits, blank: blank);
  if (v['autoFit'] != 'on' || pageCount(v, t) != null) return initial;
  final l = PaperLayout(initial.first);
  final available = l.footerTop - 8 - l.bodyTop;
  final minRow = setting(v, 'rowMin', 16, 10, 40);
  final cap = (available / minRow).floor().clamp(1, 200).toInt();
  return makePages(t, v, edits, blank: blank, capacity: cap);
}

class FullPaperPreview extends StatefulWidget {
  final List<PaperPage> pages;
  final ui.Image logo;
  final ui.Image? stamp;
  const FullPaperPreview(
      {super.key, required this.pages, required this.logo, this.stamp});
  @override
  State<FullPaperPreview> createState() => _FullPaperPreviewState();
}

class _FullPaperPreviewState extends State<FullPaperPreview> {
  int index = 0;
  final controller = PageController();
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(
          title: Text('معاينة ${ar(index + 1)} / ${ar(widget.pages.length)}')),
      body: PageView.builder(
          controller: controller,
          itemCount: widget.pages.length,
          onPageChanged: (i) => setState(() => index = i),
          itemBuilder: (_, i) => LayoutBuilder(builder: (_, c) {
                final q = widget.pages[i],
                    p = PaperPreviewPainter(q, widget.logo,
                        stamp: widget.stamp);
                final s = p.size;
                final width = c.maxWidth < c.maxHeight * s.width / s.height
                    ? c.maxWidth
                    : c.maxHeight * s.width / s.height;
                return InteractiveViewer(
                    minScale: 1,
                    maxScale: 5,
                    child: Center(
                        child: CustomPaint(
                            size: Size(width, width * s.height / s.width),
                            painter: p)));
              })),
      bottomNavigationBar: SafeArea(
          child:
              Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
        IconButton(
            onPressed: index == 0
                ? null
                : () => controller.previousPage(
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOut),
            icon: const Icon(Icons.chevron_right)),
        Text('${ar(index + 1)} من ${ar(widget.pages.length)}'),
        IconButton(
            onPressed: index == widget.pages.length - 1
                ? null
                : () => controller.nextPage(
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOut),
            icon: const Icon(Icons.chevron_left))
      ])));
}
