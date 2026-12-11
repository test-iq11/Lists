import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:exam_lists/approved_studio.dart';
import 'package:exam_lists/model.dart';
import 'package:exam_lists/paper.dart';
import 'package:exam_lists/studio_data.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
      'native editor resizes rows, filters grades, saves staff and prints a grade',
      (tester) async {
    tester.view.physicalSize = const Size(390, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final logo = (await tester.runAsync(() async {
      final recorder = ui.PictureRecorder();
      ui.Canvas(recorder).drawColor(Colors.white, ui.BlendMode.src);
      final picture = recorder.endRecording();
      final image = await picture.toImage(16, 16);
      picture.dispose();
      return image;
    }))!;
    addTearDown(logo.dispose);

    Map<String, dynamic> list(
            String id, String title, String grade, int count, int pages) =>
        {
          'id': id,
          'title': title,
          'grade': '$grade الابتدائي',
          'pages': pages,
          'students': List.generate(count, (_) => <String, dynamic>{}),
        };
    final draft = <String, dynamic>{
      'selected': 'math',
      'printSettingsVersion': 2,
      'lists': [
        list('math', 'الرياضيات', 'الخامس', 29, 2),
        list('science', 'العلوم', 'الخامس', 4, 1),
        list('primary', 'النتائج العامة', 'الخامس', 4, 1),
        list('sixth', 'اللغة العربية', 'السادس', 4, 1),
      ],
    };
    final missingTemplate = Template({
      'g': 'السادس',
      'm': 'العلوم',
      'sourceG': 'السادس',
      'sourceM': 'العلوم',
      'cols': 2,
      'h': 1,
      'sourceRows': 3,
      'cells': [
        {'label': 'ت', 'dir': '', 'x': 0, 'y': 0, 'span': 1, 'rs': 1},
        {'label': 'اسم التلميذ', 'dir': '', 'x': 1, 'y': 0, 'span': 1, 'rs': 1},
      ],
    });
    var saved = draft;
    StudioList stored(String id) => StudioList((saved['lists'] as List)
        .cast<Map<String, dynamic>>()
        .singleWhere((list) => list['id'] == id));
    await tester.pumpWidget(MaterialApp(
      builder: (_, child) =>
          Directionality(textDirection: TextDirection.rtl, child: child!),
      home: ApprovedStudio(
          draft: draft,
          logo: logo,
          originalTemplates: [missingTemplate],
          onSave: (value) async {
            saved = value;
          }),
    ));
    await tester.pumpAndSettle();
    final paper = find.byKey(const ValueKey('approved-native-paper'));
    final preview = tester.widget<CustomPaint>(paper);
    expect(preview.painter, isA<PaperPreviewPainter>());
    expect(tester.getSize(paper).width, lessThanOrEqualTo(246));

    await tester.tap(find.text('إضافة صف'));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const ValueKey('approved-add-count')), '٥');
    await tester.tap(find.text('إضافة الصفوف'));
    await tester.pumpAndSettle();
    expect(stored('math').rows, hasLength(34));
    await tester.tap(find.text('إعدادات القائمة'));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const ValueKey('approved-total-count')), '٢٨');
    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();
    expect(stored('math').rows, hasLength(28));

    await tester.tap(find.text('معلمو مواد الصف'));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const ValueKey('approved-common-teacher')), 'سالم');
    await tester.enterText(
        find.byKey(const ValueKey('approved-teacher-الرياضيات')), 'أحمد');
    await tester.tap(find.text('حفظ لجميع القوائم'));
    await tester.pumpAndSettle();
    expect(stored('math').text('teacher'), 'أحمد');
    expect(stored('science').text('teacher'), 'سالم');
    expect(stored('sixth').text('teacher'), isEmpty);
    await tester.tap(find.text('مرشد الصف'));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const ValueKey('approved-advisor')), 'حسين');
    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('القوائم العامة'));
    await tester.pumpAndSettle();
    expect(find.text('قائمة النتائج العامة'), findsOneWidget);
    expect(stored('primary').pages('A4', 'portrait').single.teacher, 'حسين');
    expect(stored('primary').pages('A4', 'portrait').single.v['signatureRole'],
        'advisor');
    expect(stored('math').pages('A4', 'portrait').first.teacher, 'أحمد');
    await tester.tap(find.text('قوائم المواد'));
    await tester.pumpAndSettle();
    expect(find.text('قائمة الرياضيات'), findsOneWidget);
    await tester.tap(find.text('القوائم العامة'));
    await tester.pumpAndSettle();

    const channel = MethodChannel('net.nfet.printing');
    const codec = StandardMethodCodec();
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final printDocument = Completer<Uint8List>();
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method != 'printPdf') return null;
      final args = call.arguments as Map;
      expect(args['name'], contains('الخامس'));
      await messenger.handlePlatformMessage(
          channel.name, codec.encodeMethodCall(MethodCall('onLayout', args)),
          (response) {
        printDocument.complete(codec.decodeEnvelope(response!) as Uint8List);
      });
      await messenger.handlePlatformMessage(
          channel.name,
          codec.encodeMethodCall(MethodCall(
              'onCompleted', {'job': args['job'], 'completed': true})),
          (_) {});
      return 0;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await tester.tap(find.byKey(const ValueKey('approved-print-grade')));
    for (var i = 0; i < 160 && !printDocument.isCompleted; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 35)));
      await tester.pump(const Duration(milliseconds: 35));
    }
    expect(printDocument.isCompleted, isTrue);
    final pdf = await printDocument.future;
    expect(RegExp(r'/Type\s*/Page\b').allMatches(latin1.decode(pdf)),
        hasLength(4));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('approved-grade')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('السادس').last);
    await tester.pumpAndSettle();
    expect(find.text('لا توجد قوائم عامة لهذا الصف.'), findsOneWidget);
    await tester.tap(find.text('قوائم المواد'));
    await tester.pumpAndSettle();
    expect(find.text('قائمة اللغة العربية'), findsOneWidget);
    await tester.tap(find.text('القوائم'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('حذف اللغة العربية'), findsNothing);
    await tester.tap(find.byTooltip('فتح اللغة العربية'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('إعدادات القائمة'));
    await tester.tap(find.text('إعدادات القائمة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('نقل إلى المحذوفات'));
    await tester.pumpAndSettle();
    expect(find.text('نقل القائمة إلى المحذوفات؟'), findsOneWidget);
    await tester.tap(find.text('نقل القائمة'));
    await tester.pumpAndSettle();
    expect(find.text('لا توجد قوائم مواد لهذا الصف.'), findsOneWidget);
    expect((saved['lists'] as List).map((list) => list['id']),
        isNot(contains('sixth')));
    expect((saved['trash'] as List).single['list']['id'], 'sixth');

    await tester.tap(find.text('القوائم'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('المحذوفات'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('استعادة'));
    await tester.pumpAndSettle();
    expect(find.text('قائمة اللغة العربية'), findsOneWidget);
    expect((saved['trash'] as List), isEmpty);
    expect(stored('sixth').rows, hasLength(4));

    await tester.tap(find.text('القوائم'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('المحذوفات'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('إرجاع القوالب الأصلية الناقصة'));
    await tester.pumpAndSettle();
    expect(stored(studioTemplateId(missingTemplate)).rows, hasLength(3));
    expect(stored('sixth').rows, hasLength(4));
    expect(tester.takeException(), isNull);
  });
}
