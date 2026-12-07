import 'package:just_signals/just_signals.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/session_access.dart';
import '../../../app/widgets/common.dart';
import '../../../app/widgets/live_query.dart';
import '../../../core/format/money.dart';
import '../../../core/gst/gst_rates.dart';
import '../../../core/layout/window_size.dart';
import '../data/item_repository.dart';
import '../domain/item.dart';
import 'item_form.dart';

/// The product and service catalog used to fill invoice lines.
class ItemsPage extends StatefulWidget {
  const ItemsPage({super.key});

  @override
  State<ItemsPage> createState() => _ItemsPageState();
}

class _ItemsPageState extends State<ItemsPage> {
  final _repository = sessionGet<ItemRepository>();
  final _search = Signal('');
  late final _query = LiveQuery(
    () => _repository.list(search: _search.value),
    triggers: [_repository.revision, _search],
  );

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _delete(Item item) async {
    final ok = await confirm(
      context,
      title: 'Delete ${item.name}?',
      message: 'Invoices that already use it keep their lines.',
      action: 'Delete',
      destructive: true,
    );
    if (ok) await _repository.delete(item.id);
  }

  @override
  Widget build(BuildContext context) {
    final wide = WindowSize.of(context).showsListAndDetail;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Items'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.tonalIcon(
              onPressed: () => showItemForm(context),
              icon: const Icon(Icons.add),
              label: const Text('New item'),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: SearchField(
                  hint: 'Search name, description or HSN/SAC',
                  onChanged: (value) => _search.value = value,
                ),
              ),
            ),
          ),
          Expanded(
            child: SignalBuilder<List<Item>?>(
              signal: _query.data,
              builder: (context, items, _) {
                if (items == null) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (items.isEmpty) {
                  return _search.value.isEmpty
                      ? EmptyState(
                          icon: Icons.inventory_2_outlined,
                          title: 'No items yet',
                          message:
                              'Save the goods and services you sell to '
                              'fill invoice lines in one tap.',
                          action: FilledButton.icon(
                            onPressed: () => showItemForm(context),
                            icon: const Icon(Icons.add),
                            label: const Text('Add an item'),
                          ),
                        )
                      : const EmptyState(
                          icon: Icons.search_off,
                          title: 'No matching items',
                        );
                }
                return wide ? _table(items) : _list(items);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _list(List<Item> items) => ListView.builder(
    itemCount: items.length,
    itemBuilder: (context, index) {
      final item = items[index];
      return ListTile(
        title: Text(item.name),
        subtitle: Text(
          [
            if (item.hsnSac != null) '${item.kind.codeLabel} ${item.hsnSac}',
            'GST ${GstRates.label(item.gstRateBp)}',
          ].join(' · '),
        ),
        trailing: Text('${Money.format(item.ratePaise)}/${item.unit}'),
        onTap: () => showItemForm(context, item: item),
        onLongPress: () => _delete(item),
      );
    },
  );

  Widget _table(List<Item> items) {
    final theme = Theme.of(context);
    final header = theme.textTheme.labelMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    Widget row(List<Widget> cells) => Row(
      children: [
        Expanded(flex: 4, child: cells[0]),
        Expanded(flex: 2, child: cells[1]),
        Expanded(child: cells[2]),
        Expanded(
          flex: 2,
          child: Align(alignment: Alignment.centerRight, child: cells[3]),
        ),
        Expanded(
          child: Align(alignment: Alignment.centerRight, child: cells[4]),
        ),
        SizedBox(width: 56, child: cells[5]),
      ],
    );
    return ListView.separated(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      itemCount: items.length + 1,
      separatorBuilder: (_, _) => const Divider(),
      itemBuilder: (context, index) {
        if (index == 0) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: row([
              Text('Name', style: header),
              Text('HSN / SAC', style: header),
              Text('Unit', style: header),
              Text('Rate', style: header),
              Text('GST', style: header),
              const SizedBox.shrink(),
            ]),
          );
        }
        final item = items[index - 1];
        return InkWell(
          onTap: () => showItemForm(context, item: item),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: row([
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item.name, overflow: TextOverflow.ellipsis),
                  if (item.description != null)
                    Text(
                      item.description!,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall,
                    ),
                ],
              ),
              Text(item.hsnSac ?? '—'),
              Text(item.unit),
              Text(
                '${Money.format(item.ratePaise)}${item.priceIncludesTax ? ' incl.' : ''}',
              ),
              Text(GstRates.label(item.gstRateBp)),
              IconButton(
                tooltip: 'Delete',
                icon: const Icon(Icons.delete_outline),
                onPressed: () => _delete(item),
              ),
            ]),
          ),
        );
      },
    );
  }
}
