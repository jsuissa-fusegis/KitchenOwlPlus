// KitchenOwlPlus: paste a recipe photo (right-click → Copy image on a site).
//
// Useful when a site blocks the server from downloading its photo: the
// browser already has it, so copying and pasting it works.
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'package:kitchenowl/helpers/named_bytearray.dart';

@JS('navigator.clipboard')
external JSObject? get _clipboard;

@JS('document')
external JSObject get _document;

/// File extension for image types the server stores (AVIF is converted there).
String? _extension(String type) => switch (type) {
      'image/png' => 'png',
      'image/jpeg' => 'jpg',
      'image/gif' => 'gif',
      'image/webp' => 'webp',
      'image/avif' => 'avif',
      _ => null,
    };

Future<Uint8List> _bytes(JSObject blob) async {
  final buffer =
      await blob.callMethod<JSPromise<JSArrayBuffer>>('arrayBuffer'.toJS).toDart;
  return buffer.toDart.asUint8List();
}

bool get clipboardImagesSupported {
  final clipboard = _clipboard;
  return clipboard != null && clipboard.has('read');
}

Future<NamedByteArray?> readClipboardImage() async {
  final clipboard = _clipboard;
  if (clipboard == null || !clipboard.has('read')) return null;
  try {
    final items = (await clipboard
            .callMethod<JSPromise<JSArray<JSObject>>>('read'.toJS)
            .toDart)
        .toDart;
    for (final item in items) {
      final types = item.getProperty<JSArray<JSString>>('types'.toJS).toDart;
      for (final type in types.map((t) => t.toDart)) {
        final ext = _extension(type);
        if (ext == null) continue;
        final blob = await item
            .callMethod<JSPromise<JSObject>>('getType'.toJS, type.toJS)
            .toDart;
        final bytes = await _bytes(blob);
        if (bytes.isEmpty) continue;
        return NamedByteArray('pasted.$ext', bytes);
      }
    }
  } catch (_) {
    // Permission denied or nothing readable on the clipboard.
  }
  return null;
}

void Function() listenForPastedImages(void Function(NamedByteArray) onImage) {
  void handler(JSObject event) {
    final data = event.getProperty<JSObject?>('clipboardData'.toJS);
    if (data == null) return;
    final files = data.getProperty<JSObject>('files'.toJS);
    final count = files.getProperty<JSNumber>('length'.toJS).toDartInt;
    for (var i = 0; i < count; i++) {
      final file = files.callMethod<JSObject>('item'.toJS, i.toJS);
      final ext = _extension(file.getProperty<JSString>('type'.toJS).toDart);
      if (ext == null) continue;
      _bytes(file).then((bytes) {
        if (bytes.isNotEmpty) onImage(NamedByteArray('pasted.$ext', bytes));
      });
      return;
    }
  }

  final jsHandler = handler.toJS;
  _document.callMethod('addEventListener'.toJS, 'paste'.toJS, jsHandler);
  return () =>
      _document.callMethod('removeEventListener'.toJS, 'paste'.toJS, jsHandler);
}
