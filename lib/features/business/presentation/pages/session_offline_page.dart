import 'package:just_di/just_di.dart';
import 'package:just_signals/just_signals.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/session/session_controller.dart';
import '../../../auth/presentation/controller/auth_controller.dart';
import '../../../auth/presentation/widgets/auth_layout.dart';

/// Shown when a device has never loaded the business and cannot reach the
/// server, or when opening the session failed.
class SessionOfflinePage extends StatelessWidget {
  const SessionOfflinePage({super.key});

  @override
  Widget build(BuildContext context) {
    final session = JustDi.get<SessionController>();
    return SignalBuilder<SessionState>(
      signal: session.state,
      builder: (context, state, _) {
        final opening = state is SessionOpening;
        return AuthLayout(
          title: state is SessionFailed
              ? 'Something went wrong'
              : 'You are offline',
          subtitle: state is SessionFailed
              ? state.message
              : 'This device needs to connect once to load your business. '
                    'After that it works offline.',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FilledButton.icon(
                onPressed: opening ? null : session.retry,
                icon: opening
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.refresh),
                label: const Text('Try again'),
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: JustDi.get<AuthController>().signOut,
                child: const Text('Sign out'),
              ),
            ],
          ),
        );
      },
    );
  }
}
