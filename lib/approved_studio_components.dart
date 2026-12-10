part of 'approved_studio.dart';

Future<T?> _showStudioDialog<T>(BuildContext context, WidgetBuilder builder) =>
    showDialog<T>(
      context: context,
      barrierColor: _dark.withValues(alpha: .56),
      builder: (_) =>
          Theme(data: _approvedTheme, child: Builder(builder: builder)),
    );

class _StudioDialog extends StatelessWidget {
  const _StudioDialog(
      {required this.title, required this.content, this.actions = const []});

  final Widget title, content;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        constraints: const BoxConstraints(maxWidth: 520),
        backgroundColor: _cream,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
        clipBehavior: Clip.antiAlias,
        child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ColoredBox(
                  color: _dark,
                  child: Padding(
                      padding:
                          const EdgeInsetsDirectional.fromSTEB(13, 6, 4, 6),
                      child: Row(children: [
                        Container(
                            width: 4,
                            height: 19,
                            decoration: BoxDecoration(
                                color: _accent,
                                borderRadius: BorderRadius.circular(2))),
                        const SizedBox(width: 9),
                        Expanded(
                            child: DefaultTextStyle.merge(
                                style: const TextStyle(
                                    fontFamily: paperFontFamily,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                    fontSize: 15,
                                    height: 1.5),
                                child: title)),
                        IconButton(
                            tooltip: 'إغلاق النافذة',
                            onPressed: () => Navigator.pop(context),
                            icon: const Icon(Icons.close,
                                color: Colors.white, size: 20)),
                      ]))),
              Flexible(
                  child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(13, 13, 13, 13),
                      child: DefaultTextStyle.merge(
                          style: const TextStyle(
                              fontFamily: paperFontFamily,
                              color: _ink,
                              fontSize: 13,
                              height: 1.55),
                          child: content))),
              if (actions.isNotEmpty) ...[
                const Divider(height: 1, thickness: 1, color: _line),
                ColoredBox(
                    color: Colors.white,
                    child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 11, vertical: 8),
                        child: OverflowBar(
                            spacing: 5,
                            overflowSpacing: 3,
                            alignment: MainAxisAlignment.end,
                            children: actions))),
              ],
            ]),
      );
}

class _StudioDropdown<T> extends StatefulWidget {
  const _StudioDropdown(
      {super.key,
      this.initialValue,
      required this.decoration,
      required this.items,
      required this.onChanged});

  final T? initialValue;
  final InputDecoration decoration;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?>? onChanged;

  @override
  State<_StudioDropdown<T>> createState() => _StudioDropdownState<T>();
}

class _StudioDropdownState<T> extends State<_StudioDropdown<T>> {
  late T? value = widget.initialValue;

  @override
  void didUpdateWidget(covariant _StudioDropdown<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialValue != oldWidget.initialValue)
      value = widget.initialValue;
  }

  bool get enabled => widget.onChanged != null && widget.items.isNotEmpty;

  Future<void> open() async {
    FocusManager.instance.primaryFocus?.unfocus();
    var query = '';
    final result = await _showStudioDialog<T>(
        context,
        (dialog) => StatefulBuilder(builder: (context, refresh) {
              final visible = widget.items.where((item) {
                final child = item.child;
                return query.isEmpty ||
                    child is! Text ||
                    ar(child.data)
                        .toLowerCase()
                        .contains(ar(query).toLowerCase());
              }).toList();
              return _StudioDialog(
                title: Text(widget.decoration.labelText ?? 'اختر'),
                content: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (widget.items.length > 12) ...[
                        TextField(
                            decoration: const InputDecoration(
                                labelText: 'بحث',
                                prefixIcon: Icon(Icons.search, size: 18)),
                            onChanged: (text) =>
                                refresh(() => query = text.trim())),
                        const SizedBox(height: 8),
                      ],
                      if (visible.isEmpty)
                        const Padding(
                            padding: EdgeInsets.all(8),
                            child: Text('لا توجد خيارات مطابقة.')),
                      for (final item in visible)
                        Padding(
                            padding: const EdgeInsets.only(bottom: 5),
                            child: Material(
                              color: item.value == value
                                  ? const Color(0xffe7f0e9)
                                  : Colors.white,
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                  side: BorderSide(
                                      color: item.value == value
                                          ? const Color(0xff8dae9c)
                                          : _line)),
                              clipBehavior: Clip.antiAlias,
                              child: Semantics(
                                  selected: item.value == value,
                                  button: true,
                                  child: InkWell(
                                    onTap: item.enabled
                                        ? () =>
                                            Navigator.pop(dialog, item.value)
                                        : null,
                                    child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 11, vertical: 9),
                                        child: Row(children: [
                                          Expanded(
                                              child: DefaultTextStyle.merge(
                                                  style: TextStyle(
                                                      fontWeight: item.value ==
                                                              value
                                                          ? FontWeight.w700
                                                          : FontWeight.w500),
                                                  child: item.child)),
                                          if (item.value == value)
                                            const Icon(
                                                Icons.check_circle_outline,
                                                color: _dark,
                                                size: 18),
                                        ])),
                                  )),
                            )),
                    ]),
              );
            }));
    if (result == null || !mounted) return;
    setState(() => value = result);
    widget.onChanged?.call(result);
  }

  @override
  Widget build(BuildContext context) {
    final active =
        widget.items.where((item) => item.value == value).firstOrNull;
    return Semantics(
        button: true,
        label: widget.decoration.labelText,
        child: InkWell(
          onTap: enabled ? open : null,
          borderRadius: BorderRadius.circular(8),
          child: InputDecorator(
            decoration: widget.decoration.copyWith(
                enabled: enabled,
                floatingLabelBehavior: FloatingLabelBehavior.always),
            child: Row(children: [
              Expanded(child: active?.child ?? const Text('اختر')),
              const SizedBox(width: 4),
              Icon(Icons.keyboard_arrow_down,
                  color: enabled ? _dark : _muted, size: 19),
            ]),
          ),
        ));
  }
}
