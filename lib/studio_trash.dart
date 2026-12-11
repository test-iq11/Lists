import 'model.dart';
import 'studio_data.dart';

class TrashedList {
  const TrashedList(this.data);
  final Map<String, dynamic> data;

  StudioList get list => StudioList(data['list'] as Map<String, dynamic>);

  int restoreIndex(List<StudioList> active) {
    final after = active.indexWhere((item) => item.id == data['after']);
    if (after != -1) return after;
    final before = active.indexWhere((item) => item.id == data['before']);
    return before != -1
        ? before + 1
        : (data['index'] as int).clamp(0, active.length);
  }
}

class StudioTrash {
  StudioTrash(this.draft, this.active);
  final Map<String, dynamic> draft;
  final List<StudioList> active;

  List<Map<String, dynamic>> get _items =>
      (draft['trash'] as List? ?? const []).cast<Map<String, dynamic>>();

  Iterable<TrashedList> get items => _items.map(TrashedList.new);

  bool move(StudioList list) {
    final index = active.indexOf(list);
    if (index == -1) return false;
    draft['trash'] = [
      {
        'list': list.data,
        'index': index,
        if (index > 0) 'before': active[index - 1].id,
        if (index + 1 < active.length) 'after': active[index + 1].id,
      },
      ..._items,
    ];
    active.removeAt(index);
    return true;
  }

  bool restore(String id) {
    final entry = items.where((item) => item.list.id == id).firstOrNull;
    if (entry == null || active.any((list) => list.id == id)) return false;
    active.insert(entry.restoreIndex(active), entry.list);
    draft['trash'] =
        _items.where((item) => !identical(item, entry.data)).toList();
    return true;
  }

  List<Template> missingOriginals(List<Template> originals) {
    final known = {
      ...active.map((item) => item.id),
      ...items.map((item) => item.list.id)
    };
    return originals
        .where((template) => !known.contains(studioTemplateId(template)))
        .toList();
  }
}
