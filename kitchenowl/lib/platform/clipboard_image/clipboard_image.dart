// KitchenOwlPlus: read images from the clipboard (web only).
export 'clipboard_image_non_web.dart'
    if (dart.library.js_interop) 'clipboard_image_web.dart';
