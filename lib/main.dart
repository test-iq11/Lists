import 'dart:convert';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:sqflite/sqflite.dart';

import 'app_files.dart';
import 'approved_studio.dart';
import 'model.dart';
import 'paper_designs.dart';
import 'studio_data.dart';

part 'choice_sheet.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ExamApp());
}

class ExamApp extends StatelessWidget {
  const ExamApp({super.key});

  @override
  Widget build(BuildContext context) => const MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'قوائمي',
        locale: Locale('ar', 'IQ'),
        supportedLocales: [Locale('ar', 'IQ'), Locale('ar'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: _Workspace(),
      );
}

class _Store {
  late final Database _db;

  Future<void> open() async {
    _db = await openDatabase('${await getDatabasesPath()}/exam_lists.db',
        version: 1,
        onCreate: (db, _) => db.execute(
            'CREATE TABLE data (k TEXT PRIMARY KEY, v TEXT NOT NULL)'));
  }

  Future<Map<String, dynamic>> readAll() async => {
        for (final row in await _db.query('data'))
          row['k'] as String: jsonDecode(row['v'] as String),
      };

  Future<void> write(String key, Object value) async {
    await _db.insert('data', {'k': key, 'v': jsonEncode(value)},
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> restore(Map<String, dynamic> values) async {
    await _db.transaction((transaction) async {
      final batch = transaction.batch();
      for (final entry in values.entries) {
        batch.insert('data', {'k': entry.key, 'v': jsonEncode(entry.value)},
            conflictAlgorithm: ConflictAlgorithm.replace);
      }
      await batch.commit(noResult: true);
    });
  }
}

class _Workspace extends StatefulWidget {
  const _Workspace();

  @override
  State<_Workspace> createState() => _WorkspaceState();
}

class _WorkspaceState extends State<_Workspace> {
  final _store = _Store();
  late final List<Template> _originals;
  ui.Image? _logo, _stamp;
  Map<String, dynamic>? _draft;
  String _school = 'default';
  bool _failed = false;
  int _revision = 0;

  String get _draftKey => 'approved-studio/$_school';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<ui.Image> _decode(Uint8List bytes) async {
    final codec = await ui.instantiateImageCodec(bytes);
    try {
      return (await codec.getNextFrame()).image;
    } finally {
      codec.dispose();
    }
  }

  Future<void> _load() async {
    try {
      final raw =
          jsonDecode(await rootBundle.loadString('assets/templates.json'))
              as List;
      _originals = raw.cast<Map<String, dynamic>>().map(Template.new).toList();
      final artwork = await rootBundle.load('assets/logo.png');
      final logo = await _decode(artwork.buffer
          .asUint8List(artwork.offsetInBytes, artwork.lengthInBytes));
      if (!mounted) {
        logo.dispose();
        return;
      }
      _logo = logo;
      await PaperDesignCatalog.load();
      await _store.open();
      await _useData(await _store.readAll());
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  List<Template> _templates(Map workspace) {
    final indexed = {for (final item in _originals) item.id: item};
    for (final raw in (workspace['customTemplates'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()) {
      final item = Template(raw);
      indexed[item.id] = item;
    }
    final order = workspace['templateOrder'] as Map? ?? const {};
    return [
      for (final grade in grades) ...[
        for (final id in (order[grade] as List? ?? const []))
          if (indexed[id]?.grade == grade) indexed.remove(id)!,
        ...indexed.values.where((item) => item.grade == grade),
      ],
      ...indexed.values.where((item) => !grades.contains(item.grade)),
    ];
  }

  Map<String, dynamic> _legacyDraft(Map<String, dynamic> data, Map workspace) {
    final legacy = data['draft'] as Map?;
    final values = defaults()
      ..addAll(Map<String, String>.from(legacy?['values'] as Map? ?? {}));
    final rosters = Map<String, String>.from(data['rosters'] as Map? ?? {});
    for (final entry in rosters.entries.toList()) {
      if (entry.key.split('|').length == 2) {
        rosters.putIfAbsent(
            '${values['year']}|${entry.key}', () => entry.value);
      }
    }
    return makeApprovedStudioDraft(
      templates: _templates(workspace),
      values: values,
      edits: Map<String, String>.from(legacy?['edits'] as Map? ?? {}),
      rosters: rosters,
      hasSavedDraft: legacy != null,
    );
  }

  Future<void> _useData(Map<String, dynamic> data) async {
    final workspace = data['workspace'] as Map? ?? {};
    final school = workspace['activeSchool'] as String? ?? 'default';
    final saved = data['approved-studio/$school'];
    final draft = saved is Map<String, dynamic> && saved['lists'] is List
        ? saved
        : _legacyDraft(data, workspace);
    ui.Image? stamp;
    if (workspace['stamp'] case final String encoded when encoded.isNotEmpty) {
      try {
        stamp = await _decode(base64Decode(encoded));
      } on Exception {/* A damaged stamp does not block opening the lists. */}
    }
    if (!mounted) {
      stamp?.dispose();
      return;
    }
    _stamp?.dispose();
    setState(() {
      _school = school;
      _draft = draft;
      _stamp = stamp;
      _revision++;
    });
  }

  Future<bool> _backup() async {
    final data = await _store.readAll()
      ..[_draftKey] = _draft;
    final legacy = data['draft'] as Map? ?? {};
    final bytes = utf8.encode(jsonEncode({
      'version': 17,
      'database': data,
      'approvedStudio': _draft,
      'workspace': data['workspace'] ?? {},
      'values': legacy['values'] ?? {},
      'edits': legacy['edits'] ?? {},
      'rosters': data['rosters'] ?? {},
      'archive': data['archive'] ?? [],
    }));
    return saveAppFile('قوائمي-نسخة-احتياطية.json', 'application/json', bytes);
  }

  Future<bool> _restore() async {
    final selection = await FilePicker.platform.pickFiles(
        type: FileType.custom, allowedExtensions: ['json'], withData: true);
    final bytes = selection?.files.single.bytes;
    if (bytes == null || !mounted) return false;
    final backup = jsonDecode(utf8.decode(bytes));
    if (backup is! Map<String, dynamic>)
      throw const FormatException('نسخة غير صالحة');
    final Map<String, dynamic> restored;
    if (backup['database'] case final Map<String, dynamic> database) {
      final workspace = database['workspace'] as Map? ?? {};
      final school = workspace['activeSchool'] ?? 'default';
      final studio = database['approved-studio/$school'];
      if (studio is! Map || studio['lists'] is! List)
        throw const FormatException('نسخة غير صالحة');
      restored = database;
    } else {
      if (backup['values'] is! Map || backup['rosters'] is! Map)
        throw const FormatException('نسخة غير صالحة');
      final workspace = backup['workspace'] as Map? ?? {};
      final school = workspace['activeSchool'] ?? 'default';
      final studio = backup['approvedStudio'];
      restored = {
        'workspace': workspace,
        'draft': {'values': backup['values'], 'edits': backup['edits'] ?? {}},
        'rosters': backup['rosters'],
        'archive': backup['archive'] ?? [],
        if (studio is Map && studio['lists'] is List)
          'approved-studio/$school': studio,
      };
    }
    final workspace = restored['workspace'] as Map? ?? {};
    final school = workspace['activeSchool'] ?? 'default';
    restored.putIfAbsent(
        'approved-studio/$school', () => _legacyDraft(restored, workspace));
    await _store.restore(restored);
    await _useData(restored);
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final draft = _draft;
    if (draft == null) {
      return Scaffold(
          body: Center(
              child: _failed
                  ? const Text('تعذّر فتح بيانات التطبيق')
                  : const CircularProgressIndicator()));
    }
    final key = _draftKey;
    return ApprovedStudio(
      key: ValueKey(_revision),
      draft: draft,
      logo: _logo!,
      originalTemplates: _originals,
      stamp: _stamp,
      onSave: (draft) async {
        if (_draftKey == key) _draft = draft;
        await _store.write(key, draft);
      },
      onBackup: _backup,
      onRestore: _restore,
    );
  }

  @override
  void dispose() {
    _logo?.dispose();
    _stamp?.dispose();
    super.dispose();
  }
}
