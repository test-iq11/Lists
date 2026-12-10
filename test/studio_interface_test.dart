import 'dart:convert';

import 'package:exam_lists/main.dart';
import 'package:exam_lists/paper_designs.dart';
import 'package:exam_lists/studio_interface.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('app opens the Figma editor and design selection returns to it',
      (tester) async {
    tester.view.physicalSize = const Size(390, 840);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    databaseFactory = databaseFactorySqflitePlugin;
    const channel = MethodChannel('com.tekartik.sqflite');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final calls = <String>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      switch (call.method) {
        case 'getDatabasesPath':
          return '/tmp/qawaemi-tests';
        case 'openDatabase':
          return {'id': 1, 'recovered': false};
        case 'query':
          final args = Map<Object?, Object?>.from(call.arguments as Map);
          final sql = args['sql'] as String;
          if (sql.toLowerCase().contains('pragma user_version')) {
            return {
              'columns': ['user_version'],
              'rows': [
                [1]
              ]
            };
          }
          final key = (args['arguments'] as List?)?.firstOrNull;
          return {
            'columns': ['v'],
            'rows': key == 'draft'
                ? [
                    [
                      jsonEncode({
                        'values': {
                          'grade': 'الخامس',
                          'subject': 'الرياضيات',
                          'count': '29'
                        }
                      })
                    ]
                  ]
                : <List<Object>>[],
          };
        case 'insert':
        case 'update':
          return 1;
        default:
          return null;
      }
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    await tester.runAsync(PaperDesignCatalog.load);
    await tester.pumpWidget(const ExamApp());
    for (var attempt = 0;
        attempt < 25 && find.byType(ListEditorScreen).evaluate().isEmpty;
        attempt++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.byType(ListEditorScreen), findsOneWidget,
        reason: 'Calls: $calls, UI: ' +
            tester
                .widgetList<Text>(find.byType(Text))
                .map((widget) => widget.data)
                .join(', '));
    expect(find.text('قائمة الرياضيات'), findsOneWidget);
    expect(find.text('إضافة صف'), findsOneWidget);
    expect(find.text('إضافة عمود'), findsOneWidget);
    expect(find.text('تحرير الخلايا'), findsOneWidget);
    expect(find.byKey(const ValueKey('studio-paper-stage')), findsOneWidget);
    expect(
      tester
          .widget<ColoredBox>(find.byKey(const ValueKey('studio-header')))
          .color,
      const Color(0xff14282e),
    );
    expect(
      tester
          .widget<ColoredBox>(find.byKey(const ValueKey('studio-paper-stage')))
          .color,
      const Color(0xffdfe5df),
    );
    final screenContext =
        tester.element(find.byKey(const ValueKey('studio-editor-scroll')));
    expect(Theme.of(screenContext).scaffoldBackgroundColor,
        const Color(0xfffef7ff));
    final addRow = find.widgetWithText(FilledButton, 'إضافة صف');
    expect(
      tester.widget<FilledButton>(addRow).style!.backgroundColor!.resolve({}),
      const Color(0xff6750a4),
    );
    expect(find.byType(NavigationBar), findsNothing);

    await tester.tap(find.text('التصاميم'));
    await tester.pumpAndSettle();
    expect(find.byType(PaperDesignGallery), findsOneWidget);
    expect(find.text('تصاميم القوائم'), findsOneWidget);
    expect(find.text('اختر تصميم الورقة'), findsOneWidget);

    for (final width in [390.0, 320.0]) {
      tester.view.physicalSize = Size(width, 840);
      await tester.pumpAndSettle();
      final tabs = ['الأنماط', 'الأساليب', 'الترويسة']
          .map((label) => tester.getCenter(find.text(label)))
          .toList();
      expect(tabs.map((position) => position.dy).toSet(), hasLength(1));
      expect(tabs[0].dx, greaterThan(tabs[1].dx));
      expect(tabs[1].dx, greaterThan(tabs[2].dx));
      expect(tester.takeException(), isNull);
    }
    tester.view.physicalSize = const Size(390, 840);
    await tester.pumpAndSettle();
    await tester.tap(find.text('الترويسة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('موجة المحيط'));
    await tester.pumpAndSettle();
    expect(find.textContaining('موجة المحيط'), findsOneWidget);

    await tester.tap(find.text('إضافة صف'));
    await tester.pumpAndSettle();
    expect(find.text('اختر مكان الصف الجديد'), findsOneWidget);
    await tester.tap(find.text('في بداية الجدول'));
    await tester.pumpAndSettle();
    expect(find.text('تم إدراج الصف ١'), findsOneWidget);

    await tester.pump(const Duration(seconds: 5));
    final paperScroll = find.byKey(const ValueKey('studio-editor-scroll'));
    await tester.drag(paperScroll, const Offset(0, -350));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('٢'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('٢'));
    await tester.pumpAndSettle();
    expect(find.text('صفحة ١ من ٢'), findsOneWidget);

    await tester.drag(paperScroll, const Offset(0, 420));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('بيانات القائمة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('بيانات القائمة'));
    await tester.pumpAndSettle();
    expect(find.byType(StudioDetailsScreen), findsOneWidget);
    expect(find.text('الشعبة (اختيارية)'), findsOneWidget);
    await tester.tap(find.byTooltip('العودة إلى المحرّر'));
    await tester.pumpAndSettle();
    expect(find.byType(ListEditorScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
