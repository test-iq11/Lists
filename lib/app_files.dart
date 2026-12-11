import 'package:flutter/services.dart';

const _files = MethodChannel('exam_lists/files');

Future<bool> saveAppFile(String name, String mime, Uint8List bytes) async =>
    await _files.invokeMethod<bool>(
        'save', {'name': name, 'mime': mime, 'bytes': bytes}) ??
    false;
