// KitchenOwlPlus: no clipboard images outside the web (apps use camera/gallery).
import 'package:kitchenowl/helpers/named_bytearray.dart';

/// Whether a "Paste" button can read images from the clipboard.
bool get clipboardImagesSupported => false;

/// The image on the clipboard, if any.
Future<NamedByteArray?> readClipboardImage() async => null;

/// Calls [onImage] for images pasted with Ctrl+V; returns a stop function.
void Function() listenForPastedImages(void Function(NamedByteArray) onImage) =>
    () {};
