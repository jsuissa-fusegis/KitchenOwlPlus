// KitchenOwlPlus: apps have a single instance, so no cross-tab lock is needed.

/// Runs [body]; on the web, only one tab at a time holds the lock [name].
Future<T> withCrossTabLock<T>(String name, Future<T> Function() body) => body();
