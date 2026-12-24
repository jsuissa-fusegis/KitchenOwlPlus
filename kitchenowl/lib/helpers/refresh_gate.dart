// KitchenOwlPlus

/// Runs one refresh at a time without losing requests: a call that arrives
/// while a refresh is running causes one more run afterwards, because the
/// running one may have read the data before the caller changed it.
///
/// Every caller's future completes once data at least as new as its call is in.
class RefreshGate {
  Future<void>? _running;
  bool _again = false;

  Future<void> run(Future<void> Function() refresh) {
    if (_running != null) {
      _again = true;
      return _running!;
    }
    return _running = _loop(refresh);
  }

  Future<void> _loop(Future<void> Function() refresh) async {
    try {
      do {
        _again = false;
        await refresh();
      } while (_again);
    } finally {
      // In here, not in a later callback: no call can slip in between the last
      // check of _again and this.
      _running = null;
    }
  }
}
