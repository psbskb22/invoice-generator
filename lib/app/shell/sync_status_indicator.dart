import 'package:just_di/just_di.dart';
import 'package:just_signals/just_signals.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/session/session_controller.dart';
import '../../core/sync/sync_engine.dart';

/// Shows whether local changes are saved to the cloud. Tap to sync now.
class SyncStatusIndicator extends StatelessWidget {
  const SyncStatusIndicator({super.key});

  @override
  Widget build(BuildContext context) {
    final session = JustDi.getOrNull<SessionController>();
    if (session == null) return const SizedBox.shrink();
    final theme = Theme.of(context);

    return SignalBuilder<SyncStatus>(
      signal: session.syncStatus,
      builder: (context, status, _) {
        final (icon, label, color) = switch (status.phase) {
          SyncPhase.idle || SyncPhase.syncing => (
            Icons.sync,
            'Syncing…',
            theme.colorScheme.onSurfaceVariant,
          ),
          SyncPhase.synced when status.pending == 0 => (
            Icons.cloud_done_outlined,
            'All changes saved',
            theme.colorScheme.onSurfaceVariant,
          ),
          SyncPhase.synced => (
            Icons.cloud_upload_outlined,
            '${status.pending} to upload',
            theme.colorScheme.onSurfaceVariant,
          ),
          SyncPhase.offline => (
            Icons.cloud_off_outlined,
            status.pending == 0
                ? 'Offline'
                : 'Offline · ${status.pending} saved on this device',
            theme.colorScheme.onSurfaceVariant,
          ),
          SyncPhase.failed => (
            Icons.sync_problem_outlined,
            'Sync failed · tap to retry',
            theme.colorScheme.error,
          ),
        };
        return Tooltip(
          message: status.message ?? 'Sync now',
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: session.syncNow,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 18, color: color),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      label,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(color: color),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
