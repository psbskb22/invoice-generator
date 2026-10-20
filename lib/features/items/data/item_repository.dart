import 'package:just_signals/just_signals.dart';
import 'package:uuid/uuid.dart';

import '../../../core/data/local_store.dart';
import '../domain/item.dart';

class ItemRepository {
  ItemRepository(this._items, {String Function()? newId})
    : _newId = newId ?? const Uuid().v4;

  final LocalStore<Item> _items;
  final String Function() _newId;

  Signal<int> get revision => _items.revision;

  String newId() => _newId();

  Future<Item?> byId(String id) => _items.byId(id);

  /// Alphabetical; [search] matches name, description or HSN/SAC code.
  Future<List<Item>> list({String search = ''}) async {
    final items = await _items.find(orderBy: 'name');
    final query = search.trim().toLowerCase();
    if (query.isEmpty) return items;
    return [
      for (final item in items)
        if ([
          item.name,
          item.description,
          item.hsnSac,
        ].any((field) => field?.toLowerCase().contains(query) ?? false))
          item,
    ];
  }

  Future<void> save(Item item) => _items.save(item);

  Future<void> delete(String id) => _items.delete(id);
}
