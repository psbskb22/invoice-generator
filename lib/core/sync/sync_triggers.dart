import 'dart:async';

import 'package:flutter/widgets.dart';

import '../network/network_info.dart';
import '../session/session_controller.dart';

/// Syncs when the app returns to the foreground or the device comes back
/// online. Local edits and a timer trigger syncs inside the session itself.
class SyncTriggers extends StatefulWidget {
  const SyncTriggers({
    super.key,
    required this.session,
    required this.network,
    required this.child,
  });

  final SessionController session;
  final NetworkInfo network;
  final Widget child;

  @override
  State<SyncTriggers> createState() => _SyncTriggersState();
}

class _SyncTriggersState extends State<SyncTriggers> {
  late final AppLifecycleListener _lifecycle;
  late final StreamSubscription<bool> _connectivity;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: widget.session.syncNow);
    _connectivity = widget.network.onStatusChange
        .where((online) => online)
        .listen((_) => widget.session.syncNow());
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _connectivity.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
