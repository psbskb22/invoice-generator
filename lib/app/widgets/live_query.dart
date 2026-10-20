import 'package:flutter/foundation.dart';
import 'package:just_signals/just_signals.dart';

/// Loads data and loads it again whenever one of [triggers] changes, such as
/// a store's revision after a local edit or a sync.
class LiveQuery<T> {
  LiveQuery(this._load, {this._triggers = const []}) {
    for (final trigger in _triggers) {
      trigger.addListener(reload);
    }
    reload();
  }

  final Future<T> Function() _load;
  final List<Listenable> _triggers;

  /// The latest result; `null` until the first load finishes.
  final Signal<T?> data = Signal(null);
  final Signal<Object?> error = Signal(null);

  var _generation = 0;
  var _disposed = false;

  Future<void> reload() async {
    final generation = ++_generation;
    try {
      final value = await _load();
      // Ignore results overtaken by a newer load.
      if (!_disposed && generation == _generation) {
        error.value = null;
        data.value = value;
      }
    } catch (e, stack) {
      debugPrint('LiveQuery failed ($e)\n$stack');
      if (!_disposed && generation == _generation) error.value = e;
    }
  }

  void dispose() {
    _disposed = true;
    for (final trigger in _triggers) {
      trigger.removeListener(reload);
    }
  }
}
