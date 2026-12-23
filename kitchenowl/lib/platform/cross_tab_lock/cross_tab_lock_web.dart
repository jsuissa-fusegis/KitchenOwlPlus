// KitchenOwlPlus: cross-tab lock using the browser's Web Locks API.
//
// Several KitchenOwl tabs share one login. When two tabs refreshed it at the
// same moment, the server saw the same refresh token used twice, treated it as
// stolen and signed the user out everywhere. Holding this lock while
// refreshing makes the tabs take turns.
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

@JS('navigator.locks')
external JSObject? get _locks;

/// Runs [body] while holding the lock [name], shared by all tabs of this site.
/// Without Web Locks (very old browsers, insecure http origins) [body] just
/// runs, as before.
Future<T> withCrossTabLock<T>(String name, Future<T> Function() body) async {
  final locks = _locks;
  if (locks == null) return body();

  late T result;
  Object? error;
  StackTrace? stack;
  JSPromise<JSAny?> callback(JSAny? _) => (() async {
        try {
          result = await body();
        } catch (e, s) {
          error = e;
          stack = s;
        }
      })()
          .toJS;
  final promise = locks.callMethod<JSPromise<JSAny?>>(
      'request'.toJS, name.toJS, callback.toJS);
  await promise.toDart;
  if (error != null) Error.throwWithStackTrace(error!, stack!);
  return result;
}
