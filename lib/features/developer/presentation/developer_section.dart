import 'package:material_ui/material_ui.dart';

import '../../../app/session_access.dart';
import '../../../app/widgets/common.dart';
import '../../../core/data/stores.dart';
import '../data/test_data_generator.dart';

/// Developer options: fills the business with test data that reaches every
/// screen, and takes it out again. Settings shows this in debug builds only.
class DeveloperSection extends StatefulWidget {
  const DeveloperSection({super.key});

  @override
  State<DeveloperSection> createState() => _DeveloperSectionState();
}

class _DeveloperSectionState extends State<DeveloperSection> {
  /// What is being done; `null` when idle.
  String? _step;

  Future<void> _generate() async {
    final go = await confirm(
      context,
      title: 'Generate test data?',
      message:
          'Adds customers, items, invoices, quotes, credit notes, payments '
          'and recurring schedules dated over the last 14 months, replacing '
          'any test data added before. They take numbers in your series and '
          'sync to your account. Your business profile and your own records '
          'stay as they are.',
      action: 'Generate',
    );
    if (!go || !mounted) return;
    await _run('Starting', (generator) async {
      final summary = await generator.generate(onProgress: _show);
      return 'Added $summary';
    });
  }

  Future<void> _remove() async {
    final go = await confirm(
      context,
      title: 'Remove test data?',
      message:
          'Deletes every test record here and, after the next sync, on your '
          'other devices. Your own records stay.',
      action: 'Remove',
      destructive: true,
    );
    if (!go || !mounted) return;
    await _run('Removing test data', (generator) async {
      final removed = await generator.remove();
      return removed == 0
          ? 'There was no test data to remove'
          : 'Removed $removed test records';
    });
  }

  void _show(String step) {
    if (mounted) setState(() => _step = step);
  }

  /// Runs [task] on the open session's data and shows what it reports.
  Future<void> _run(
    String step,
    Future<String> Function(TestDataGenerator generator) task,
  ) async {
    setState(() => _step = step);
    try {
      final message = await task(
        TestDataGenerator(sessionGet<Stores>(), currentBusiness()),
      );
      if (mounted) showMessage(context, message);
    } catch (e, stack) {
      debugPrint('Test data failed ($e)\n$stack');
      if (mounted) showMessage(context, 'Test data failed: $e', error: true);
    } finally {
      if (mounted) setState(() => _step = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final step = _step;
    return SectionCard(
      title: 'Developer',
      trailing: Text('Debug builds only', style: muted),
      children: [
        const Text(
          'Fill this business with made-up records that reach every screen '
          'and state: invoices unpaid, partly paid, paid, credited, voided and '
          'overdue in each age bracket; quotes in every status; credit notes; '
          'payments by every method; recurring schedules running, upcoming, '
          'paused and ended; and sales within and across states, B2B and B2C, '
          'at every GST rate.',
        ),
        const SizedBox(height: 8),
        Text(
          'Test records have ids starting with '
          '"${TestDataGenerator.idPrefix}", which is how removing them leaves '
          'your own records alone.',
          style: muted,
        ),
        const SizedBox(height: 16),
        if (step != null) ...[
          const LinearProgressIndicator(),
          const SizedBox(height: 8),
          Text(step, style: muted),
          const SizedBox(height: 16),
        ],
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.tonalIcon(
              onPressed: step == null ? _generate : null,
              icon: const Icon(Icons.science_outlined),
              label: const Text('Generate test data'),
            ),
            OutlinedButton.icon(
              onPressed: step == null ? _remove : null,
              icon: const Icon(Icons.delete_sweep_outlined),
              label: const Text('Remove test data'),
            ),
          ],
        ),
      ],
    );
  }
}
