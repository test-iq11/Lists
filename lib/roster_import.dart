import 'dart:math' as math;

import 'model.dart';
import 'roster_excel.dart';
import 'studio_data.dart';

String _nameKey(String name) =>
    name.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();

String _codeKey(String code) => en(code.trim()).replaceAllMapped(
    RegExp(r'[۰-۹]'), (match) => '۰۱۲۳۴۵۶۷۸۹'.indexOf(match[0]!).toString());

bool _hasValue(Object? value) =>
    value != null && value.toString().trim().isNotEmpty;

class RosterImport {
  RosterImport(StudioList list, List<StudentName> incoming,
      {Map<StudentName, RosterGender> genders = const {}}) {
    final codes = <String>{};
    final unnamedByCode = <String, int>{};
    final names = <String>{};
    final namesWithoutCode = <String>{};
    for (final (index, row) in list.rows.indexed) {
      final name = _nameKey(row['name']?.toString() ?? '');
      final code = _codeKey(row['code']?.toString() ?? '');
      if (code.isNotEmpty) {
        if (!codes.add(code)) {
          unnamedByCode.remove(code);
        } else if (name.isEmpty) {
          unnamedByCode[code] = index;
        }
      }
      if (name.isNotEmpty) {
        names.add(name);
        if (code.isEmpty) namesWithoutCode.add(name);
      }
      if (name.isEmpty &&
          code.isEmpty &&
          !(row['values'] as Map? ?? {}).values.any(_hasValue)) {
        emptyRows.add(index);
      }
    }
    final seenInSheet = <String>{};
    final linkedByCode = <String, int>{};
    for (final student in incoming) {
      final name = _nameKey(student.name);
      final code = _codeKey(student.code);
      if (name.isNotEmpty && code.isNotEmpty) {
        final knownRow = unnamedByCode.remove(code);
        if (knownRow != null) {
          linkedByCode[code] = knownRow;
          seenInSheet.add(name);
          students.add(student);
          continue;
        }
      }
      if (name.isEmpty ||
          (code.isEmpty
              ? names.contains(name) || seenInSheet.contains(name)
              : codes.contains(code) || namesWithoutCode.contains(name))) {
        skipped++;
        continue;
      }
      seenInSheet.add(name);
      if (code.isEmpty) namesWithoutCode.add(name);
      if (code.isNotEmpty) codes.add(code);
      students.add(student);
    }
    students.setAll(0, sortRosterNames(students, genders));
    for (final (index, student) in students.indexed) {
      if (linkedByCode[_codeKey(student.code)] case final row?) {
        linkedRows[index] = row;
      }
    }
    capacity = linkedRows.length +
        emptyRows.length +
        math.max(0, studioMaxRows - list.rows.length);
  }

  final students = <StudentName>[];
  final emptyRows = <int>[];
  final linkedRows = <int, int>{};
  int skipped = 0;
  late final int capacity;

  bool get canImport => students.isNotEmpty && students.length <= capacity;

  void apply(StudioList list) {
    if (!canImport) return;
    final originalSize = list.rows.length;
    final add = students.length - linkedRows.length - emptyRows.length;
    if (add > 0 && !list.insertRows(originalSize, add)) return;
    var available = 0;
    for (final (index, student) in students.indexed) {
      final linked = linkedRows[index];
      final position = linked ??
          (available < emptyRows.length
              ? emptyRows[available]
              : originalSize + available - emptyRows.length);
      final row = list.rows[position];
      row['name'] = student.name;
      if (linked == null) {
        available++;
        if (student.code.isNotEmpty) row['code'] = student.code;
      }
    }
  }
}
