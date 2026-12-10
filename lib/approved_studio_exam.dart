part of 'approved_studio.dart';

const _examFields = [
  ('school', 'اسم المدرسة'),
  ('director', 'المديرية'),
  ('principal', 'اسم المدير'),
  ('year', 'العام الدراسي'),
  ('exam', 'نوع الامتحان'),
  ('round', 'الدور'),
  ('date', 'التاريخ'),
];

enum _ExamScope { list, grade, all, selected }

typedef _ExamResult = ({
  Map<String, String> fields,
  Set<String> ids,
  bool print,
  bool restore
});

extension ApprovedStudioExamFile on _ApprovedStudioState {
  Future<void> openExamFile() async {
    final list = current;
    final preset = draft['examFile'] as Map? ?? {};
    final values = defaults()
      ..addAll(list?.data
              .map((key, value) => MapEntry(key, value?.toString() ?? '')) ??
          {});
    final answer =
        await Navigator.of(context).push<_ExamResult>(MaterialPageRoute(
            builder: (_) => _ExamFileScreen(
                  grade: grade,
                  lists: lists,
                  current: list?.id,
                  onBackup: widget.onBackup,
                  canRestore: widget.onRestore != null,
                  initial: {
                    for (final (key, _) in _examFields)
                      key: (preset[key] ?? values[key] ?? '').toString()
                  },
                )));
    if (!mounted || answer == null) return;
    if (answer.restore) {
      try {
        final restored = await widget.onRestore?.call();
        if (mounted && restored == true) notify('تمت استعادة البيانات');
      } catch (_) {
        if (mounted) notify('تعذّر استعادة النسخة الاحتياطية');
      }
      return;
    }
    final targets =
        lists.where((item) => answer.ids.contains(item.id)).toList();
    await change(() {
      draft['examFile'] = answer.fields;
      for (final item in targets) {
        item.data.addAll(answer.fields);
      }
    });
    if (!mounted) return;
    if (answer.print) {
      await printLists(targets, title: 'قوائم الامتحان');
    } else {
      notify('تم حفظ بيانات الامتحان');
    }
  }
}

class _ExamFileScreen extends StatefulWidget {
  const _ExamFileScreen(
      {required this.grade,
      required this.lists,
      required this.current,
      required this.initial,
      required this.onBackup,
      required this.canRestore});

  final String grade;
  final List<StudioList> lists;
  final String? current;
  final Map<String, String> initial;
  final Future<bool> Function()? onBackup;
  final bool canRestore;

  @override
  State<_ExamFileScreen> createState() => _ExamFileScreenState();
}

class _ExamFileScreenState extends State<_ExamFileScreen> {
  late final fields = Map<String, String>.of(widget.initial);
  late _ExamScope scope =
      widget.current == null ? _ExamScope.grade : _ExamScope.list;
  Set<String> selected = {};
  bool backingUp = false;

  List<StudioList> get targets => switch (scope) {
        _ExamScope.list =>
          widget.lists.where((item) => item.id == widget.current).toList(),
        _ExamScope.grade => studioListsForGrade(widget.lists, widget.grade),
        _ExamScope.all => widget.lists,
        _ExamScope.selected =>
          widget.lists.where((item) => selected.contains(item.id)).toList(),
      };

  void finish({bool print = false, bool restore = false}) =>
      Navigator.pop(context, (
        fields: fields,
        ids: targets.map((item) => item.id).toSet(),
        print: print,
        restore: restore,
      ));

  Future<void> chooseLists() async {
    final checked = Set<String>.of(selected);
    final picked = await showDialog<Set<String>>(
        context: context,
        builder: (dialog) => AlertDialog(
              title: const Text('اختر القوائم'),
              content: SizedBox(
                  width: 430,
                  child: StatefulBuilder(
                      builder: (_, refresh) =>
                          ListView(shrinkWrap: true, children: [
                            for (final grade in widget.lists
                                .map((item) => item.grade)
                                .toSet()) ...[
                              Padding(
                                  padding: const EdgeInsets.only(top: 7),
                                  child: Text(grade,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w700))),
                              for (final item
                                  in studioListsForGrade(widget.lists, grade))
                                CheckboxListTile(
                                  contentPadding: EdgeInsets.zero,
                                  dense: true,
                                  title: Text(item.title),
                                  value: checked.contains(item.id),
                                  onChanged: (value) => refresh(() {
                                    if (value == true) {
                                      checked.add(item.id);
                                    } else {
                                      checked.remove(item.id);
                                    }
                                  }),
                                ),
                            ],
                          ]))),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(dialog),
                    child: const Text('إلغاء')),
                FilledButton(
                    onPressed: () => Navigator.pop(dialog, checked),
                    child: const Text('اختيار')),
              ],
            ));
    if (mounted && picked != null)
      setState(() {
        selected = picked;
        scope = _ExamScope.selected;
      });
  }

  Future<void> backup() async {
    setState(() => backingUp = true);
    try {
      if (await widget.onBackup?.call() == true && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('تم حفظ النسخة الاحتياطية')));
      }
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('تعذّر حفظ النسخة الاحتياطية')));
    } finally {
      if (mounted) setState(() => backingUp = false);
    }
  }

  Future<void> restore() async {
    final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
              title: const Text('استعادة نسخة احتياطية؟'),
              content: const Text(
                  'ستُستبدل بيانات القوائم ببيانات الملف الذي تختاره.'),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(dialog, false),
                    child: const Text('إلغاء')),
                FilledButton(
                    onPressed: () => Navigator.pop(dialog, true),
                    child: const Text('اختيار ملف النسخة')),
              ],
            ));
    if (mounted && confirmed == true) finish(restore: true);
  }

  Widget section(String title, List<Widget> children) => Card(
        color: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: const BorderSide(color: _line)),
        margin: const EdgeInsets.only(bottom: 10),
        child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(title,
                      style: const TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 9),
                  ...children,
                ])),
      );

  Widget field(String key, String label) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: TextFormField(
        key: ValueKey('exam-$key'),
        initialValue: fields[key],
        decoration: InputDecoration(labelText: label),
        onChanged: (value) => fields[key] = value.trim(),
      ));

  @override
  Widget build(BuildContext context) => Theme(
      data: _approvedTheme,
      child: Builder(
          builder: (context) => Scaffold(
                appBar: AppBar(
                    title: const Text('ملف الامتحان'),
                    backgroundColor: _dark,
                    foregroundColor: Colors.white),
                body: SafeArea(
                    top: false,
                    child: Center(
                        child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 620),
                      child: ListView(
                          key: const ValueKey('exam-file-scroll'),
                          padding: const EdgeInsets.all(10),
                          children: [
                            section('بيانات المدرسة', [
                              for (final (key, label) in _examFields.take(3))
                                field(key, label)
                            ]),
                            section('بيانات الامتحان', [
                              for (final (key, label) in _examFields.skip(3))
                                field(key, label)
                            ]),
                            section('تطبيق البيانات على القوائم', [
                              DropdownButtonFormField<_ExamScope>(
                                key: const ValueKey('exam-scope'),
                                initialValue: scope,
                                isExpanded: true,
                                decoration: const InputDecoration(
                                    labelText: 'نطاق التطبيق'),
                                items: [
                                  if (widget.current != null)
                                    const DropdownMenuItem(
                                        value: _ExamScope.list,
                                        child: Text('القائمة الحالية')),
                                  DropdownMenuItem(
                                      value: _ExamScope.grade,
                                      child: Text(
                                          'جميع قوائم الصف ${widget.grade}')),
                                  const DropdownMenuItem(
                                      value: _ExamScope.all,
                                      child: Text('قوائم جميع الصفوف')),
                                  const DropdownMenuItem(
                                      value: _ExamScope.selected,
                                      child: Text('قوائم أختارها')),
                                ],
                                onChanged: (value) {
                                  if (value != null) {
                                    setState(() => scope = value);
                                    if (value == _ExamScope.selected)
                                      chooseLists();
                                  }
                                },
                              ),
                              const SizedBox(height: 8),
                              if (scope == _ExamScope.selected)
                                OutlinedButton(
                                    onPressed: chooseLists,
                                    child: const Text('تعديل الاختيار')),
                              Text('${ar(targets.length)} قائمة محددة',
                                  style: const TextStyle(
                                      color: _muted, fontSize: 12)),
                              if (targets.length <= 5 && targets.isNotEmpty)
                                Text(
                                    targets
                                        .map((item) => item.title)
                                        .join('، '),
                                    style: const TextStyle(fontSize: 12)),
                              const SizedBox(height: 7),
                              Wrap(spacing: 7, runSpacing: 5, children: [
                                FilledButton(
                                    onPressed: () => finish(),
                                    child: Text(targets.isEmpty
                                        ? 'حفظ بيانات الامتحان'
                                        : 'حفظ وتطبيق')),
                                OutlinedButton.icon(
                                    onPressed: targets.isEmpty
                                        ? null
                                        : () => finish(print: true),
                                    icon: const Icon(Icons.print_outlined,
                                        size: 17),
                                    label: const Text('تطبيق وطباعة القوائم')),
                              ]),
                            ]),
                            if (widget.onBackup != null || widget.canRestore)
                              section('النسخ الاحتياطي', [
                                Wrap(spacing: 7, runSpacing: 5, children: [
                                  if (widget.onBackup != null)
                                    OutlinedButton(
                                        onPressed: backingUp ? null : backup,
                                        child: const Text('حفظ نسخة احتياطية')),
                                  if (widget.canRestore)
                                    TextButton(
                                        onPressed: backingUp ? null : restore,
                                        child: const Text('استعادة نسخة')),
                                ]),
                              ]),
                          ]),
                    ))),
              )));
}
