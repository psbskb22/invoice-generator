import 'package:go_router/go_router.dart';
import 'package:just_signals/just_signals.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/session_access.dart';
import '../../../app/widgets/common.dart';
import '../../../app/widgets/list_detail_layout.dart';
import '../../../app/widgets/live_query.dart';
import '../../../core/format/dates.dart';
import '../../../core/format/money.dart';
import '../../documents/data/document_repository.dart';
import '../../documents/domain/document.dart';
import '../../documents/pdf/printable_document.dart';
import '../../documents/presentation/invoice_picker.dart';
import '../../documents/presentation/widgets/document_status_chip.dart';
import '../data/recurring_repository.dart';
import '../domain/recurring_profile.dart';
import 'schedule_dialog.dart';

/// Recurring invoice schedules, and the selected one beside them.
class RecurringPage extends StatelessWidget {
  const RecurringPage({super.key, this.selectedId});

  final String? selectedId;

  @override
  Widget build(BuildContext context) {
    return ListDetailLayout(
      list: _ScheduleList(selectedId: selectedId),
      detail: selectedId == null
          ? null
          : _ScheduleDetail(key: ValueKey(selectedId), id: selectedId!),
      emptyDetail: const EmptyState(
        icon: Icons.event_repeat_outlined,
        title: 'Select a schedule',
        message: 'Its invoices open here.',
      ),
    );
  }
}

/// Picks an invoice and sets up a schedule repeating it.
Future<void> _newSchedule(BuildContext context) async {
  final invoice = await pickInvoice(context, title: 'Repeat which invoice?');
  if (invoice == null || !context.mounted) return;
  final profile = await repeatInvoice(context, invoice);
  if (profile != null && context.mounted) {
    context.go('/recurring/${profile.id}');
  }
}

/// `Monthly · next 30 Apr 2026`, `Paused` or `Ended`.
String _describe(RecurringProfile profile) {
  if (!profile.active) return '${profile.frequency.label} · paused';
  final next = profile.nextRun;
  if (next == null) return '${profile.frequency.label} · ended';
  return '${profile.frequency.label} · next ${Dates.medium(next)}';
}

class _ScheduleList extends StatefulWidget {
  const _ScheduleList({required this.selectedId});

  final String? selectedId;

  @override
  State<_ScheduleList> createState() => _ScheduleListState();
}

class _ScheduleListState extends State<_ScheduleList> {
  final _recurring = sessionGet<RecurringRepository>();
  late final _query = LiveQuery(
    _recurring.list,
    triggers: [_recurring.revision],
  );

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('Recurring'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.tonalIcon(
              onPressed: () => _newSchedule(context),
              icon: const Icon(Icons.add),
              label: const Text('New'),
            ),
          ),
        ],
      ),
      body: SignalBuilder<List<RecurringProfile>?>(
        signal: _query.data,
        builder: (context, profiles, _) {
          if (profiles == null) {
            return const Center(child: CircularProgressIndicator());
          }
          if (profiles.isEmpty) {
            return EmptyState(
              icon: Icons.event_repeat_outlined,
              title: 'No recurring invoices yet',
              message:
                  'Repeat an invoice weekly, monthly, quarterly or yearly. '
                  'Due invoices are made when the app opens.',
              action: FilledButton.icon(
                onPressed: () => _newSchedule(context),
                icon: const Icon(Icons.add),
                label: const Text('Repeat an invoice'),
              ),
            );
          }
          return ListView.builder(
            padding: ListDetailLayout.listPadding,
            itemCount: profiles.length,
            itemBuilder: (context, index) {
              final profile = profiles[index];
              return ListTile(
                selected: profile.id == widget.selectedId,
                leading: CircleAvatar(
                  child: Icon(
                    profile.active
                        ? Icons.event_repeat
                        : Icons.pause_circle_outline,
                    size: 20,
                  ),
                ),
                title: Row(
                  children: [
                    Expanded(
                      child: Text(
                        profile.template.party?.name ?? 'No customer',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(Money.format(profile.template.totalPaise)),
                  ],
                ),
                subtitle: Text(_describe(profile)),
                onTap: () => context.go('/recurring/${profile.id}'),
              );
            },
          );
        },
      ),
    );
  }
}

typedef _Schedule = ({RecurringProfile? profile, List<Document> invoices});

class _ScheduleDetail extends StatefulWidget {
  const _ScheduleDetail({super.key, required this.id});

  final String id;

  @override
  State<_ScheduleDetail> createState() => _ScheduleDetailState();
}

class _ScheduleDetailState extends State<_ScheduleDetail> {
  final _recurring = sessionGet<RecurringRepository>();
  final _documents = sessionGet<DocumentRepository>();
  late final _query = LiveQuery<_Schedule>(() async {
    final profile = await _recurring.byId(widget.id);
    return (
      profile: profile,
      invoices: profile == null
          ? const <Document>[]
          : await _recurring.invoicesOf(profile),
    );
  }, triggers: [_recurring.revision, _documents.revision]);

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  /// A changed schedule starts afresh from its new first date.
  Future<void> _edit(RecurringProfile profile) async {
    final choice = await showScheduleDialog(
      context,
      title: 'Change schedule',
      initial: (
        frequency: profile.frequency,
        startDate: profile.nextRun ?? profile.startDate,
        endDate: profile.endDate,
        issueAutomatically: profile.issueAutomatically,
      ),
    );
    if (choice == null) return;
    await _recurring.save(
      profile.copyWith(
        frequency: choice.frequency,
        startDate: choice.startDate,
        endDate: choice.endDate,
        clearEndDate: choice.endDate == null,
        issueAutomatically: choice.issueAutomatically,
        generatedCount: 0,
      ),
    );
  }

  Future<void> _delete(RecurringProfile profile) async {
    final ok = await confirm(
      context,
      title: 'Delete this schedule?',
      message: 'No more invoices will be made. Invoices it made stay.',
      action: 'Delete',
      destructive: true,
    );
    if (!ok) return;
    await _recurring.delete(profile);
    if (mounted) context.go('/recurring');
  }

  @override
  Widget build(BuildContext context) {
    final back = ListDetailLayout.isSplit(context)
        ? null
        : BackButton(onPressed: () => context.go('/recurring'));
    return SignalBuilder<_Schedule?>(
      signal: _query.data,
      builder: (context, data, _) {
        final profile = data?.profile;
        if (data == null || profile == null) {
          return Scaffold(
            appBar: AppBar(automaticallyImplyLeading: false, leading: back),
            body: data == null
                ? const Center(child: CircularProgressIndicator())
                : const EmptyState(
                    icon: Icons.search_off,
                    title: 'This schedule no longer exists',
                  ),
          );
        }
        final theme = Theme.of(context);
        final template = profile.template;
        final ended = profile.nextRun == null;

        return Scaffold(
          appBar: AppBar(
            automaticallyImplyLeading: false,
            leading: back,
            title: Text(template.party?.name ?? 'Recurring invoice'),
            actions: [
              if (!ended)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: OutlinedButton(
                    onPressed: () =>
                        _recurring.setActive(profile, !profile.active),
                    child: Text(profile.active ? 'Pause' : 'Resume'),
                  ),
                ),
              PopupMenuButton<String>(
                onSelected: (action) => switch (action) {
                  'edit' => _edit(profile),
                  'delete' => _delete(profile),
                  _ => null,
                },
                itemBuilder: (context) => const [
                  PopupMenuItem(value: 'edit', child: Text('Change schedule')),
                  PopupMenuItem(value: 'delete', child: Text('Delete')),
                ],
              ),
              const SizedBox(width: 8),
            ],
          ),
          body: PageListView(
            children: [
              SectionCard(
                title: 'Schedule',
                children: [
                  Text(_describe(profile), style: theme.textTheme.titleMedium),
                  const SizedBox(height: 12),
                  _Row('First invoice', Dates.medium(profile.startDate)),
                  _Row(
                    'Last invoice',
                    profile.endDate == null
                        ? 'No end date'
                        : Dates.medium(profile.endDate!),
                  ),
                  _Row(
                    'New invoices',
                    profile.issueAutomatically
                        ? 'Issued and numbered automatically'
                        : 'Drafts to review and issue',
                  ),
                  _Row('Made so far', '${data.invoices.length}'),
                ],
              ),
              const SizedBox(height: 16),
              SectionCard(
                title: 'Each invoice',
                children: [
                  for (final line in template.lines)
                    _Row(
                      line.description,
                      '${formatQuantity(line.quantity)} × '
                      '${Money.format(line.ratePaise)}',
                    ),
                  const SizedBox(height: 8),
                  Text(
                    'Total ${Money.format(template.totalPaise)}',
                    style: theme.textTheme.titleSmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'To change the lines, repeat an updated invoice and '
                    'delete this schedule.',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              SectionCard(
                title: 'Invoices made',
                children: [
                  if (data.invoices.isEmpty)
                    Text(
                      'None yet. The first is made on '
                      '${Dates.medium(profile.startDate)}.',
                      style: theme.textTheme.bodyMedium,
                    ),
                  for (final invoice in data.invoices)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(invoice.number ?? 'Draft'),
                      subtitle: Text(Dates.medium(invoice.issueDate)),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(Money.format(invoice.totalPaise)),
                          const SizedBox(width: 12),
                          DocumentStatusChip(invoice.status),
                        ],
                      ),
                      onTap: () => context.go('/invoices/${invoice.id}'),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(width: 16),
          Text(value, style: theme.textTheme.bodyMedium),
        ],
      ),
    );
  }
}
