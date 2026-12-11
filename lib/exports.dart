import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart' show compute;
import 'package:image/image.dart' as img;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'model.dart';
import 'paper.dart';

PdfPageFormat pdfFormat(Map<String, String> values) {
  final paper = values['size'] == 'A3' ? PdfPageFormat.a3 : PdfPageFormat.a4;
  final oriented =
      values['orientation'] == 'landscape' ? paper.landscape : paper;
  final margins = PaperMargins.fromPaper(values);
  return PdfPageFormat(oriented.width, oriented.height,
      marginTop: margins.top * PdfPageFormat.mm,
      marginRight: margins.right * PdfPageFormat.mm,
      marginBottom: margins.bottom * PdfPageFormat.mm,
      marginLeft: margins.left * PdfPageFormat.mm);
}

Uint8List _compressSheet((int, int, Uint8List) pixels) => img.encodeJpg(
    img.Image.fromBytes(
        width: pixels.$1,
        height: pixels.$2,
        bytes: pixels.$3.buffer,
        bytesOffset: pixels.$3.offsetInBytes,
        numChannels: 4),
    quality: 95);

Future<ui.Image> _paintSheet(
    PaperPage page, ui.Image logo, ui.Image? stamp, double dpi) async {
  final scale = dpi / 96;
  final size = paperSize(page.v);
  final width = (size.width * scale).round(),
      height = (size.height * scale).round();
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder)
    ..scale(width / size.width, height / size.height);
  PaperPainter(page, logo, stamp: stamp).paint(canvas, size);
  final picture = recorder.endRecording();
  try {
    return await picture.toImage(width, height);
  } finally {
    picture.dispose();
  }
}

Future<pw.MemoryImage> _renderSheet(
    PaperPage page, ui.Image logo, ui.Image? stamp) async {
  final image = await _paintSheet(page, logo, stamp, 150);
  final width = image.width, height = image.height;
  final ByteData? data;
  try {
    data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  } finally {
    image.dispose();
  }
  if (data == null) throw StateError('تعذر رسم الورقة');
  // Keep only JPEG data in the document, so the PDF does not decode and hold
  // all the full-size page bitmaps when printing a grade or multiple copies.
  final compressed = await compute(_compressSheet, (
    width,
    height,
    data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes)
  ));
  return pw.MemoryImage(compressed);
}

Future<Uint8List> makePdf(
    List<PaperPage> pages, ui.Image logo, void Function(int, int) progress,
    {ui.Image? stamp}) async {
  final doc = pw.Document();
  final images = Map<PaperPage, pw.MemoryImage>.identity();
  for (int i = 0; i < pages.length; i++) {
    final page = pages[i];
    final image = images[page] ??= await _renderSheet(page, logo, stamp);
    final format = pdfFormat(page.v);
    doc.addPage(pw.Page(
        pageFormat: format,
        margin: pw.EdgeInsets.fromLTRB(format.marginLeft, format.marginTop,
            format.marginRight, format.marginBottom),
        build: (_) => pw.Image(image,
            fit: pw.BoxFit.fill,
            width: format.availableWidth,
            height: format.availableHeight)));
    progress(i + 1, pages.length);
  }
  return doc.save();
}

String x(String s) => s
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
    .replaceAll("'", '&apos;');
const xml = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>';
const rel = 'http://schemas.openxmlformats.org/package/2006/relationships';
const officeRel =
    'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
Uint8List pack(Map<String, String> files) {
  final a = Archive();
  for (final e in files.entries) {
    final b = utf8.encode(e.value);
    a.addFile(ArchiveFile(e.key, b.length, b));
  }
  return Uint8List.fromList(ZipEncoder().encode(a));
}

/// Places the shared, lossless raster of each sheet at its physical page coordinates.
Future<Uint8List> makeVisualDocx(
    List<PaperPage> pages, ui.Image logo, void Function(int, int) progress,
    {ui.Image? stamp}) async {
  final archive = Archive();
  void add(String name, List<int> bytes) =>
      archive.addFile(ArchiveFile(name, bytes.length, bytes));
  void markup(String name, String value) =>
      add(name, utf8.encode('$xml$value'));
  int emu(double points) => (points * 12700).round();
  int twips(double points) => (points * 20).round();

  final body = StringBuffer();
  final media = StringBuffer('<Relationships xmlns="$rel">');
  for (final (index, page) in pages.indexed) {
    final number = index + 1;
    final image = await _paintSheet(page, logo, stamp, 192);
    final ByteData? png;
    try {
      png = await image.toByteData(format: ui.ImageByteFormat.png);
    } finally {
      image.dispose();
    }
    if (png == null) throw StateError('تعذّر تجهيز صورة الورقة');
    add('word/media/page-$number.png',
        png.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes));
    media.write(
        '<Relationship Id="sheet$number" Type="$officeRel/image" Target="media/page-$number.png"/>');
    final format = pdfFormat(page.v);
    final width = emu(format.availableWidth),
        height = emu(format.availableHeight);
    body.write(
        '''<w:p><w:pPr>${index == 0 ? '' : '<w:pageBreakBefore/>'}<w:spacing w:before="0" w:after="0" w:line="1" w:lineRule="exact"/></w:pPr><w:r><w:drawing>
<wp:anchor distT="0" distB="0" distL="0" distR="0" simplePos="0" relativeHeight="0" behindDoc="0" locked="0" layoutInCell="1" allowOverlap="1">
<wp:simplePos x="0" y="0"/>
<wp:positionH relativeFrom="page"><wp:posOffset>${emu(format.marginLeft)}</wp:posOffset></wp:positionH>
<wp:positionV relativeFrom="page"><wp:posOffset>${emu(format.marginTop)}</wp:posOffset></wp:positionV>
<wp:extent cx="$width" cy="$height"/><wp:effectExtent l="0" t="0" r="0" b="0"/><wp:wrapNone/>
<wp:docPr id="$number" name="Sheet $number"/><wp:cNvGraphicFramePr><a:graphicFrameLocks noChangeAspect="1"/></wp:cNvGraphicFramePr>
<a:graphic><a:graphicData uri="http://schemas.openxmlformats.org/drawingml/2006/picture"><pic:pic>
<pic:nvPicPr><pic:cNvPr id="$number" name="page-$number.png"/><pic:cNvPicPr/></pic:nvPicPr>
<pic:blipFill><a:blip r:embed="sheet$number"/><a:stretch><a:fillRect/></a:stretch></pic:blipFill>
<pic:spPr><a:xfrm><a:off x="0" y="0"/><a:ext cx="$width" cy="$height"/></a:xfrm><a:prstGeom prst="rect"><a:avLst/></a:prstGeom></pic:spPr>
</pic:pic></a:graphicData></a:graphic></wp:anchor></w:drawing></w:r></w:p>''');
    progress(number, pages.length);
  }
  final format = pdfFormat(pages.first.v);
  final landscape = pages.first.v['orientation'] == 'landscape';
  body.write(
      '<w:sectPr><w:pgSz w:w="${twips(format.width)}" w:h="${twips(format.height)}"${landscape ? ' w:orient="landscape"' : ''}/><w:pgMar w:top="0" w:right="0" w:bottom="0" w:left="0" w:header="0" w:footer="0" w:gutter="0"/></w:sectPr>');
  markup('[Content_Types].xml',
      '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="png" ContentType="image/png"/><Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/></Types>');
  markup('_rels/.rels',
      '<Relationships xmlns="$rel"><Relationship Id="rId1" Type="$officeRel/officeDocument" Target="word/document.xml"/></Relationships>');
  markup('word/_rels/document.xml.rels', '$media</Relationships>');
  markup('word/document.xml',
      '<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main" xmlns:r="$officeRel" xmlns:wp="http://schemas.openxmlformats.org/drawingml/2006/wordprocessingDrawing" xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" xmlns:pic="http://schemas.openxmlformats.org/drawingml/2006/picture"><w:body>$body</w:body></w:document>');
  return Uint8List.fromList(ZipEncoder().encode(archive));
}

String p(String s, {bool bold = false}) =>
    '<w:p><w:pPr><w:bidi/><w:jc w:val="center"/><w:spacing w:after="0"/></w:pPr><w:r><w:rPr><w:rtl/>${bold ? '<w:b/>' : ''}<w:sz w:val="20"/><w:szCs w:val="20"/></w:rPr><w:t xml:space="preserve">${x(ar(s))}</w:t></w:r></w:p>';
String tc(String s,
        {int span = 1,
        String merge = '',
        String dir = '',
        bool bold = false}) =>
    '<w:tc><w:tcPr>${span > 1 ? '<w:gridSpan w:val="$span"/>' : ''}${merge.isNotEmpty ? '<w:vMerge${merge == 'restart' ? ' w:val="restart"' : ''}/>' : ''}${dir.isNotEmpty ? '<w:textDirection w:val="${x(dir)}"/>' : ''}<w:vAlign w:val="center"/></w:tcPr>${p(s, bold: bold)}</w:tc>';
Uint8List makeDocx(List<PaperPage> pages) {
  final body = StringBuffer();
  int twips(double points) => (points * 20).round();
  for (int k = 0; k < pages.length; k++) {
    final q = pages[k], t = q.t;
    final pageWidth = twips(pdfFormat(q.v).availableWidth);
    if (q.v['show-header'] != 'off') {
      body.write(p('بسم الله الرحمن الرحيم', bold: true));
    }
    if (q.v['show-metadata'] != 'off') {
      body.write(
          p('${q.field('director')}     إدارة مدرسة ${q.school}', bold: true));
      body.write(p(
          'قائمة امتحان ${q.field('exam')}  •  العام الدراسي ${q.field('year')}  •  الدور (${q.field('round')})',
          bold: true));
      body.write(p(
          'الصف / ${q.gradeText}   المادة / ${t.sourceSubject}   التاريخ / ${q.dateText}',
          bold: true));
    }
    body.write(
        '<w:tbl><w:tblPr><w:bidiVisual/><w:tblW w:w="$pageWidth" w:type="dxa"/><w:tblLayout w:type="fixed"/><w:tblBorders>${[
      'top',
      'left',
      'bottom',
      'right',
      'insideH',
      'insideV'
    ].map((s) => '<w:$s w:val="single" w:sz="4" w:color="222222"/>').join()}</w:tblBorders></w:tblPr><w:tblGrid>');
    final weights = [
      for (final (index, weight) in t.weights.indexed)
        setting(q.v, 'width|${t.id}|$index', weight, .3, 12)
    ];
    final sum = weights.reduce((a, b) => a + b);
    for (final w in weights) {
      body.write('<w:gridCol w:w="${(pageWidth * w / sum).round()}"/>');
    }
    body.write('</w:tblGrid>');
    for (int y = 0; y < t.h; y++) {
      body.write('<w:tr><w:trPr><w:tblHeader/></w:trPr>');
      final cs = t.cells.where((c) => c.y <= y && c.y + c.rs > y).toList()
        ..sort((a, b) => a.x.compareTo(b.x));
      for (final c in cs) {
        body.write(tc(c.y == y ? c.label : '',
            span: c.span,
            merge: c.rs > 1 ? (c.y == y ? 'restart' : 'continue') : '',
            dir: c.dir,
            bold: true));
      }
      body.write('</w:tr>');
    }
    for (int r = q.start; r < q.end; r++) {
      body.write('<w:tr>');
      for (int c = 0; c < t.cols; c++) {
        body.write(tc(q.value(r, c)));
      }
      body.write('</w:tr>');
    }
    body.write('</w:tbl>');
    if (q.v['show-stats'] != 'off')
      body.write(p(q.statistics.join('     '), bold: true));
    if (q.v['show-sign'] != 'off')
      body.write(p(
          '${q.signatureLabel} / ${q.teacher}                 مدير المدرسة / ${q.principal}',
          bold: true));
    if (k < pages.length - 1)
      body.write('<w:p><w:r><w:br w:type="page"/></w:r></w:p>');
  }
  final v = pages.first.v;
  final format = pdfFormat(v);
  final land = v['orientation'] == 'landscape';
  body.write(
      '<w:sectPr><w:pgSz w:w="${twips(format.width)}" w:h="${twips(format.height)}"${land ? ' w:orient="landscape"' : ''}/><w:pgMar w:top="${twips(format.marginTop)}" w:bottom="${twips(format.marginBottom)}" w:left="${twips(format.marginLeft)}" w:right="${twips(format.marginRight)}" w:header="0" w:footer="0" w:gutter="0"/></w:sectPr>');
  return pack({
    '[Content_Types].xml':
        '$xml<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/></Types>',
    '_rels/.rels':
        '$xml<Relationships xmlns="$rel"><Relationship Id="rId1" Type="$officeRel/officeDocument" Target="word/document.xml"/></Relationships>',
    'word/document.xml':
        '$xml<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"><w:body>$body</w:body></w:document>'
  });
}

String colName(int i) {
  String s = '';
  for (i++; i > 0; i = (i - 1) ~/ 26) {
    s = String.fromCharCode(65 + (i - 1) % 26) + s;
  }
  return s;
}

Uint8List makeXlsx(List<PaperPage> pages) {
  final files = <String, String>{};
  final types = StringBuffer(), sheets = StringBuffer(), rels = StringBuffer();
  for (int k = 0; k < pages.length; k++) {
    final q = pages[k], t = q.t, n = k + 1;
    types.write(
        '<Override PartName="/xl/worksheets/sheet$n.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>');
    sheets.write(
        '<sheet name="${x('${q.t.grade} $n')}" sheetId="$n" r:id="rId$n"/>');
    rels.write(
        '<Relationship Id="rId$n" Type="$officeRel/worksheet" Target="worksheets/sheet$n.xml"/>');
    final rows = <int, Map<int, (String, int)>>{}, merges = <String>[];
    void set(int r, int c, String s, [int style = 0]) {
      (rows[r] ??= {})[c] = (ar(s), style);
    }

    void merge(int r, int c, int re, int ce) {
      if (r != re || c != ce) merges.add('${colName(c)}$r:${colName(ce)}$re');
    }

    final title = [
      'بسم الله الرحمن الرحيم',
      '${q.field('director')} — إدارة مدرسة ${q.school}',
      'قائمة امتحان ${q.field('exam')} — العام الدراسي ${q.field('year')} — الدور ${q.field('round')}',
      'الصف / ${q.gradeText} — المادة / ${t.sourceSubject} — التاريخ / ${q.dateText}'
    ];
    for (int i = 0; i < title.length; i++) {
      set(i + 1, 0, title[i], 1);
      merge(i + 1, 0, i + 1, t.cols - 1);
    }
    const offset = 5;
    for (final c in t.cells) {
      set(offset + c.y, c.x, c.label, c.dir.isEmpty ? 1 : 2);
      merge(offset + c.y, c.x, offset + c.y + c.rs - 1, c.x + c.span - 1);
    }
    for (int r = q.start; r < q.end; r++) {
      for (int c = 0; c < t.cols; c++) {
        set(offset + t.h + r - q.start, c, q.value(r, c), 3);
      }
    }
    final foot = offset + t.h + q.end - q.start;
    set(foot, 0, q.statistics.join('    '), 1);
    merge(foot, 0, foot, t.cols - 1);
    set(
        foot + 1,
        0,
        '${t.general ? 'مرشد الصف' : 'معلم المادة'} / ${q.teacher}         مدير المدرسة / ${q.principal}',
        1);
    merge(foot + 1, 0, foot + 1, t.cols - 1);
    final data = StringBuffer();
    final keys = rows.keys.toList()..sort();
    for (final r in keys) {
      data.write(
          '<row r="$r"${r >= offset && r < offset + t.h ? ' ht="48" customHeight="1"' : ''}>');
      final cs = rows[r]!.keys.toList()..sort();
      for (final c in cs) {
        final val = rows[r]![c]!;
        data.write(
            '<c r="${colName(c)}$r" s="${val.$2}" t="inlineStr"><is><t xml:space="preserve">${x(val.$1)}</t></is></c>');
      }
      data.write('</row>');
    }
    files['xl/worksheets/sheet$n.xml'] =
        '$xml<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><sheetViews><sheetView workbookViewId="0" rightToLeft="1"/></sheetViews><cols>${List.generate(t.cols, (i) => '<col min="${i + 1}" max="${i + 1}" width="${(t.weights[i] * 8).clamp(5, 40)}" customWidth="1"/>').join()}</cols><sheetData>$data</sheetData><mergeCells count="${merges.length}">${merges.map((m) => '<mergeCell ref="$m"/>').join()}</mergeCells><pageMargins left="0.39" right="0.39" top="0.39" bottom="0.39" header="0" footer="0"/><pageSetup paperSize="${q.v['size'] == 'A3' ? 8 : 9}" orientation="${q.v['orientation']}" fitToWidth="1" fitToHeight="1"/></worksheet>';
  }
  files.addAll({
    '[Content_Types].xml':
        '$xml<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/><Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>$types</Types>',
    '_rels/.rels':
        '$xml<Relationships xmlns="$rel"><Relationship Id="rId1" Type="$officeRel/officeDocument" Target="xl/workbook.xml"/></Relationships>',
    'xl/workbook.xml':
        '$xml<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="$officeRel"><sheets>$sheets</sheets></workbook>',
    'xl/_rels/workbook.xml.rels':
        '$xml<Relationships xmlns="$rel">$rels<Relationship Id="style1" Type="$officeRel/styles" Target="styles.xml"/></Relationships>',
    'xl/styles.xml':
        '$xml<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><fonts count="2"><font><sz val="11"/><name val="Arial"/></font><font><b/><sz val="11"/><name val="Arial"/></font></fonts><fills count="2"><fill><patternFill patternType="none"/></fill><fill><patternFill patternType="gray125"/></fill></fills><borders count="2"><border/><border><left style="thin"/><right style="thin"/><top style="thin"/><bottom style="thin"/></border></borders><cellStyleXfs count="1"><xf/></cellStyleXfs><cellXfs count="4"><xf fontId="0" fillId="0" borderId="0" xfId="0"/><xf fontId="1" fillId="0" borderId="1" xfId="0" applyAlignment="1"><alignment horizontal="center" vertical="center" wrapText="1"/></xf><xf fontId="1" fillId="0" borderId="1" xfId="0" applyAlignment="1"><alignment horizontal="center" vertical="center" textRotation="90" wrapText="1"/></xf><xf fontId="0" fillId="0" borderId="1" xfId="0" applyAlignment="1"><alignment horizontal="center" vertical="center"/></xf></cellXfs></styleSheet>'
  });
  return pack(files);
}
