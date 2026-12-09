import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';

class PaperTone {
  const PaperTone(this.fill, this.ink, [this.rule = const ui.Color(0)]);

  factory PaperTone.fromJson(List<dynamic> data) => PaperTone(
        ui.Color(data[0] as int),
        ui.Color(data[1] as int),
        ui.Color(data.length > 2 ? data[2] as int : 0),
      );

  final ui.Color fill;
  final ui.Color ink;
  final ui.Color rule;
}

enum PaperColumn {
  number,
  registration,
  name,
  numericGrade,
  writtenGrade,
  notes
}

class PaperDesign {
  PaperDesign(this._data, this.art)
      : id = _data['id'] as String,
        name = _data['name'] as String,
        group = _data['group'] as int,
        metadata = _tones(_data['meta']),
        headers = _tones(_data['header']),
        rows = (_data['rows'] as List).map(_tones).toList(growable: false),
        statistics = _tones(_data['stats']),
        signatures = _tones(_data['signatures']);

  final Map<String, dynamic> _data;
  final ui.Image art;
  final String id;
  final String name;
  final int group;
  final List<PaperTone> metadata;
  final List<PaperTone> headers;
  final List<List<PaperTone>> rows;
  final List<PaperTone> statistics;
  final List<PaperTone> signatures;

  static List<PaperTone> _tones(dynamic rows) => (rows as List)
      .map((data) => PaperTone.fromJson(data as List))
      .toList(growable: false);

  ui.Color _color(String key) => ui.Color(_data[key] as int);

  ui.Color get paper => _color('sheet');
  ui.Color get ink => _color('ink');
  ui.Color get bism => _color('bism');
  ui.Color get frame => _color('frame');
  ui.Color get accent => _color('accent');
  ui.Color get seal => _color('seal');
  ui.Color get metadataRule => _color('metaRule');
  ui.Color get title => _color('title');
  ui.Color get grid => _color('grid');
  ui.Color get statBackground => _color('statBase');
  ui.Color get indexFill => ui.Color((_data['index'] as List)[0] as int);
  ui.Color get indexInk => ui.Color((_data['index'] as List)[1] as int);
  String get indexRadius => (_data['index'] as List)[2] as String;
  double get radius => (_data['radius'] as num).toDouble();
  bool get dotted => _data['dotted'] as bool;
  bool get verticalRules => _data['vertical'] as bool;

  PaperTone row(int index, PaperColumn column) =>
      rows[index % rows.length][column.index];

  PaperTone header({required bool gradeGroup, required PaperColumn column}) {
    if (gradeGroup) return headers[1];
    return switch (column) {
      PaperColumn.numericGrade => headers[2],
      PaperColumn.writtenGrade => headers[3],
      _ => headers[0],
    };
  }

  void paintUpper(ui.Canvas canvas, ui.Size size, double available) {
    final height = math.min(size.width * 154 / 790, available);
    if (height <= 0) return;
    _paintArt(canvas, 0, 125, ui.Rect.fromLTWH(0, 0, size.width, height));
  }

  void paintLower(ui.Canvas canvas, ui.Size size, double available) {
    final height = math.min(size.width * 126 / 790, available);
    if (height <= 0) return;
    _paintArt(
      canvas,
      125,
      102,
      ui.Rect.fromLTWH(0, size.height - height, size.width, height),
    );
  }

  void _paintArt(ui.Canvas canvas, double top, double height, ui.Rect target) =>
      canvas.drawImageRect(
        art,
        ui.Rect.fromLTWH(0, top, art.width.toDouble(), height),
        target,
        ui.Paint()..filterQuality = ui.FilterQuality.medium,
      );
}

class PaperDesignCatalog {
  PaperDesignCatalog._();

  static Future<void>? _loading;
  static Map<String, PaperDesign> _designs = const {};

  static Iterable<PaperDesign> get all => _designs.values;

  static PaperDesign? find(String? id) => _designs[id];

  static Future<void> load() async {
    try {
      await (_loading ??= _read());
    } catch (_) {
      _loading = null;
      rethrow;
    }
  }

  static Future<void> _read() async {
    const directory = 'assets/paper_themes';
    final json =
        jsonDecode(await rootBundle.loadString('$directory/catalog.json'))
            as List;
    final designs = <String, PaperDesign>{};
    try {
      for (final data in json.cast<Map<String, dynamic>>()) {
        final name = data['id'] as String;
        final bytes = await rootBundle.load('$directory/$name.png');
        final codec = await ui.instantiateImageCodec(
          bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
        );
        try {
          final design = PaperDesign(data, (await codec.getNextFrame()).image);
          designs[design.id] = design;
        } finally {
          codec.dispose();
        }
      }
    } catch (_) {
      for (final design in designs.values) {
        design.art.dispose();
      }
      rethrow;
    }
    _designs = Map.unmodifiable(designs);
  }
}
