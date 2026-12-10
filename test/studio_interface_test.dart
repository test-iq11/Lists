import 'dart:convert';

import 'package:exam_lists/approved_studio.dart';
import 'package:exam_lists/main.dart';
import 'package:exam_lists/paper_designs.dart';
import 'package:exam_lists/studio_interface.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
      'native launch, exam file, list management and column setup use one editor',
      (tester) async {
    tester.view.physicalSize = const Size(390, 890);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    databaseFactory = databaseFactorySqflitePlugin;
    const channel = MethodChannel('com.tekartik.sqflite');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final database = <String, String>{};
    messenger.setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'getDatabasesPath':
          return '/tmp/qawaemi-tests';
        case 'openDatabase':
          return {'id': 1, 'recovered': false};
        case 'query':
          final args = call.arguments as Map;
          if ((args['sql'] as String)
              .toLowerCase()
              .contains('pragma user_version')) {
            return {
              'columns': ['user_version'],
              'rows': [
                [1]
              ]
            };
          }
          return {
            'columns': ['k', 'v'],
            'rows': [
              for (final entry in database.entries) [entry.key, entry.value]
            ],
          };
        case 'insert':
          final args = (call.arguments as Map)['arguments'] as List? ?? [];
          if (args.length == 2) database[args[0] as String] = args[1] as String;
          return 1;
      }
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    await tester.runAsync(PaperDesignCatalog.load);
    await tester.pumpWidget(const ExamApp());
    for (var i = 0;
        i < 35 && find.byType(ApprovedStudio).evaluate().isEmpty;
        i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.byType(ApprovedStudio), findsOneWidget);
    expect(find.text('قائمة الرياضيات'), findsOneWidget);

    await tester.tap(find.text('التصاميم'));
    await tester.pumpAndSettle();
    expect(find.byType(PaperDesignGallery), findsOneWidget);
    for (final width in [390.0, 320.0]) {
      tester.view.physicalSize = Size(width, 890);
      await tester.pumpAndSettle();
      final tabs = ['الأنماط', 'الأساليب', 'الترويسة']
          .map((label) => tester.getCenter(find.text(label)))
          .toList();
      expect(tabs.map((at) => at.dy).toSet(), hasLength(1));
      expect(tabs[0].dx, greaterThan(tabs[1].dx));
      expect(tabs[1].dx, greaterThan(tabs[2].dx));
    }
    tester.view.physicalSize = const Size(390, 890);
    await tester.pumpAndSettle();
    await tester.tap(find.text('الترويسة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('موجة المحيط'));
    await tester.pumpAndSettle();
    expect(find.textContaining('موجة المحيط'), findsOneWidget);

    await tester.tap(find.text('ملف الامتحان'));
    await tester.pumpAndSettle();
    expect(find.text('بيانات المدرسة'), findsOneWidget);
    expect(find.text('إدارة الامتحانات\nالمدرسية'), findsNothing);
    await tester.enterText(
        find.byKey(const ValueKey('exam-school')), 'مدرسة النخيل');
    final apply = find.text('حفظ وتطبيق');
    await tester.scrollUntilVisible(apply, 220,
        scrollable: find
            .descendant(
                of: find.byKey(const ValueKey('exam-file-scroll')),
                matching: find.byType(Scrollable))
            .first);
    await tester.tap(apply);
    await tester.pumpAndSettle();
    final saved = jsonDecode(database['approved-studio/default']!) as Map;
    expect((saved['examFile'] as Map)['school'], 'مدرسة النخيل');
    expect(
        (saved['lists'] as List)
            .where((item) => item['school'] == 'مدرسة النخيل'),
        hasLength(1));

    await tester.tap(find.text('المحرّر'));
    await tester.pumpAndSettle();
    expect(find.text('تحرير القائمة'), findsOneWidget);
    await tester.tap(find.text('الأعمدة'));
    await tester.pumpAndSettle();
    final width = find.byKey(const ValueKey('editor-properties-1'));
    await tester.ensureVisible(width);
    await tester.tap(width);
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const ValueKey('editor-column-width')), '٢٠');
    await tester.tap(find.text('حفظ العمود'));
    await tester.pumpAndSettle();
    expect(find.textContaining('العرض ٢٠.٠'), findsOneWidget);
    final split = find.byKey(const ValueKey('editor-split-1'));
    await tester.ensureVisible(split);
    await tester.tap(split);
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const ValueKey('editor-group-title')), 'رقم الطالب');
    await tester.tap(find.text('تقسيم إلى فرعين'));
    await tester.pumpAndSettle();
    expect(find.textContaining('تحت «رقم الطالب»'), findsNWidgets(2));
    await tester.tap(find.text('حفظ التعديلات'));
    await tester.pumpAndSettle();
    expect(find.text('تحرير القائمة'), findsNothing);
    final updated = jsonDecode(database['approved-studio/default']!) as Map;
    final edited = (updated['lists'] as List)
        .firstWhere((item) => item['id'] == 'github-fifth-math');
    final columns = edited['customColumns'] as List;
    expect(columns, hasLength(7));
    expect(columns[1]['width'], 10);
    expect(columns[1]['manualGroup'], 'رقم الطالب');
    expect(columns[1]['manualGroupId'], columns[2]['manualGroupId']);

    await tester.tap(find.text('القوائم'));
    await tester.pumpAndSettle();
    expect(find.text('القائمة الحالية · ٢٩ صفًا'), findsOneWidget);
    await tester.tap(find.byTooltip('فتح العلوم'));
    await tester.pumpAndSettle();
    expect(find.text('قائمة العلوم'), findsOneWidget);

    await tester.tap(find.text('إضافة قائمة'));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.widgetWithText(TextFormField, 'اسم القائمة'), 'تجربة الأعمدة');
    await tester.enterText(
        find.byKey(const ValueKey('approved-total-count')), '١٧');
    final count = find.byKey(const ValueKey('approved-column-count'));
    await tester.ensureVisible(count);
    await tester.enterText(count, '٣');
    await tester.pumpAndSettle();
    final third = find.byKey(const ValueKey('approved-column-title-2'));
    await tester.ensureVisible(third);
    await tester.enterText(third, 'النتيجة النهائية');
    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();
    final after = jsonDecode(database['approved-studio/default']!) as Map;
    final copy = (after['lists'] as List)
        .singleWhere((item) => item['title'] == 'تجربة الأعمدة');
    expect(copy['students'], hasLength(17));
    expect((copy['customColumns'] as List).map((item) => item['label']),
        ['ت', 'اسم التلميذ', 'النتيجة النهائية']);

    const files = MethodChannel('exam_lists/files');
    final exports = <Map<Object?, Object?>>[];
    messenger.setMockMethodCallHandler(files, (call) async {
      if (call.method == 'save') {
        exports.add(Map<Object?, Object?>.from(call.arguments as Map));
      }
      return true;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(files, null));
    for (final (label, extension, prefix) in [
      ('حفظ Word', 'docx', 'PK'),
      ('حفظ PDF', 'pdf', '%PDF')
    ]) {
      final button = find.text(label);
      await tester.ensureVisible(button);
      await tester.tap(button);
      for (var i = 0;
          i < 160 &&
              !exports.any((file) => '${file['name']}'.endsWith(extension));
          i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 35)));
        await tester.pump(const Duration(milliseconds: 35));
      }
      final file = exports
          .singleWhere((file) => file['name'] == 'تجربة الأعمدة.$extension');
      expect(
          latin1.decode(
              (file['bytes'] as Uint8List).take(prefix.length).toList()),
          prefix);
      await tester.pumpAndSettle();
    }
    expect(tester.takeException(), isNull);
  });
}
