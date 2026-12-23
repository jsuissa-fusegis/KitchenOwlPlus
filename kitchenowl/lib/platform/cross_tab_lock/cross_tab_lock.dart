// KitchenOwlPlus: run code in one browser tab at a time (see cross_tab_lock_web.dart).
export 'cross_tab_lock_non_web.dart'
    if (dart.library.js_interop) 'cross_tab_lock_web.dart';
