import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class ApprovedStudio extends StatefulWidget {
  const ApprovedStudio({
    super.key,
    required this.draft,
    required this.catalog,
    required this.onSave,
    required this.onWorkspace,
    required this.onMessage,
  });

  final Map<String, dynamic> draft;
  final String catalog;
  final Future<void> Function(Map<String, dynamic>) onSave;
  final VoidCallback onWorkspace;
  final ValueChanged<String> onMessage;

  @override
  State<ApprovedStudio> createState() => _ApprovedStudioState();
}

class _ApprovedStudioState extends State<ApprovedStudio> {
  MethodChannel? _channel;

  void _connect(int id) {
    _channel = MethodChannel('exam_lists/studio/$id')
      ..setMethodCallHandler((message) async {
        if (!mounted) return;
        switch (message.method) {
          case 'save':
            final raw = message.arguments as String;
            final draft = Map<String, dynamic>.from(jsonDecode(raw) as Map);
            if (draft['lists'] is! List || (draft['lists'] as List).isEmpty) {
              return;
            }
            try {
              await widget.onSave(draft);
            } catch (_) {
              if (mounted) widget.onMessage('تعذّر حفظ القوائم على الجهاز');
            }
          case 'workspace':
            widget.onWorkspace();
          case 'message':
            widget.onMessage(message.arguments as String);
        }
      });
  }

  @override
  void dispose() {
    _channel?.setMethodCallHandler(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: const Color(0xff14282e),
        systemNavigationBarColor: const Color(0xfff8f7f3),
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: const Color(0xff14282e),
        body: SafeArea(
          child: AndroidView(
            viewType: 'exam_lists/approved-studio',
            onPlatformViewCreated: _connect,
            creationParamsCodec: const StandardMessageCodec(),
            creationParams: {
              'payload': jsonEncode({
                'draft': widget.draft,
                'catalog': widget.catalog,
              }),
            },
          ),
        ),
      ),
    );
  }
}
