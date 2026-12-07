import 'package:material_ui/material_ui.dart';

import '../../../app/session_access.dart';
import '../../../app/widgets/common.dart';
import '../../../app/widgets/fields.dart';
import '../../../core/format/dates.dart';
import '../../documents/domain/document.dart';
import '../data/recurring_repository.dart';
import '../domain/recurring_profile.dart';
import '../domain/schedule.dart';

/// The schedule as entered in [showScheduleDialog].
typedef ScheduleChoice = ({
  RecurrenceFrequency frequency,
  DateTime startDate,
  DateTime? endDate,
  bool issueAutomatically,
});

/// Sets up a schedule that repeats [invoice]; returns the new schedule, or
/// `null` if cancelled.
Future<RecurringProfile?> repeatInvoice(
  BuildContext context,
  Document invoice,
) async {
  final choice = await showScheduleDialog(
    context,
    title: 'Repeat ${invoice.number ?? 'invoice'}',
    initial: (
      frequency: RecurrenceFrequency.monthly,
      startDate: RecurrenceFrequency.monthly.occurrence(invoice.issueDate, 1),
      endDate: null,
      issueAutomatically: false,
    ),
  );
  if (choice == null) return null;
  return sessionGet<RecurringRepository>().createFrom(
    invoice,
    frequency: choice.frequency,
    startDate: choice.startDate,
    endDate: choice.endDate,
    issueAutomatically: choice.issueAutomatically,
  );
}

/// Asks how often, from when, until when, and whether to issue right away.
Future<ScheduleChoice?> showScheduleDialog(
  BuildContext context, {
  required String title,
  required ScheduleChoice initial,
  String action = 'Save',
}) => showResponsiveDialog<ScheduleChoice>(
  context,
  maxHeight: 560,
  builder: (context) =>
      _ScheduleDialog(title: title, initial: initial, action: action),
);

class _ScheduleDialog extends StatefulWidget {
  const _ScheduleDialog({
    required this.title,
    required this.initial,
    required this.action,
  });

  final String title;
  final ScheduleChoice initial;
  final String action;

  @override
  State<_ScheduleDialog> createState() => _ScheduleDialogState();
}

class _ScheduleDialogState extends State<_ScheduleDialog> {
  late var _frequency = widget.initial.frequency;
  late var _start = widget.initial.startDate;
  late DateTime? _end = widget.initial.endDate;
  late var _issue = widget.initial.issueAutomatically;

  bool get _endsBeforeStart => _end != null && _end!.isBefore(_start);

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 16);
    final theme = Theme.of(context);
    final next = [for (var n = 0; n < 3; n++) _frequency.occurrence(_start, n)]
        .where((date) => _end == null || !date.isAfter(_end!));

    return Scaffold(
      appBar: AppBar(
        leading: const CloseButton(),
        title: Text(widget.title),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton(
              onPressed: _endsBeforeStart
                  ? null
                  : () => Navigator.pop<ScheduleChoice>(context, (
                      frequency: _frequency,
                      startDate: _start,
                      endDate: _end,
                      issueAutomatically: _issue,
                    )),
              child: Text(widget.action),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          DropdownButtonFormField<RecurrenceFrequency>(
            initialValue: _frequency,
            decoration: const InputDecoration(labelText: 'Repeat'),
            items: [
              for (final frequency in RecurrenceFrequency.values)
                DropdownMenuItem(
                  value: frequency,
                  child: Text(frequency.label),
                ),
            ],
            onChanged: (value) => setState(() => _frequency = value!),
          ),
          gap,
          Row(
            children: [
              Expanded(
                child: DateFormField(
                  label: 'First invoice',
                  date: _start,
                  onChanged: (date) => setState(() => _start = date!),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: DateFormField(
                  label: 'Last invoice (optional)',
                  date: _end,
                  clearable: true,
                  firstDate: _start,
                  onChanged: (date) => setState(() => _end = date),
                ),
              ),
            ],
          ),
          if (_endsBeforeStart) ...[
            const SizedBox(height: 8),
            Text(
              'The last invoice cannot be before the first.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
          ],
          gap,
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Issue automatically'),
            subtitle: const Text(
              'Number each invoice when it is made. Off: drafts to review.',
            ),
            value: _issue,
            onChanged: (value) => setState(() => _issue = value),
          ),
          gap,
          Text(
            next.isEmpty
                ? 'No invoices in this period.'
                : 'Invoices on ${next.map(Dates.medium).join(', ')}'
                      '${next.length == 3 ? '…' : ''}',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Due invoices are made when the app opens, including any '
            'missed while it was closed.',
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
