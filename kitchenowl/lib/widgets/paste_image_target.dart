// KitchenOwlPlus: paste a recipe photo into the photo box.
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:kitchenowl/helpers/named_bytearray.dart';
import 'package:kitchenowl/kitchenowl.dart';
import 'package:kitchenowl/platform/clipboard_image/clipboard_image.dart';

/// Wraps a photo picker: adds a "Paste" button (web) and accepts an image
/// pasted with Ctrl+V anywhere on the page while this widget is shown.
class PasteImageTarget extends StatefulWidget {
  final Widget child;
  final void Function(NamedByteArray) onImage;

  const PasteImageTarget({super.key, required this.child, required this.onImage});

  @override
  State<PasteImageTarget> createState() => _PasteImageTargetState();
}

class _PasteImageTargetState extends State<PasteImageTarget> {
  void Function()? _stopListening;

  @override
  void initState() {
    super.initState();
    if (kIsWeb) _stopListening = listenForPastedImages(_use);
  }

  @override
  void dispose() {
    _stopListening?.call();
    super.dispose();
  }

  void _use(NamedByteArray image) {
    if (!mounted) return;
    widget.onImage(image);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context)!.photoPasted)),
    );
  }

  Future<void> _pasteButton() async {
    final image = await readClipboardImage();
    if (!mounted) return;
    if (image == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.photoPasteNone)),
      );
      return;
    }
    _use(image);
  }

  @override
  Widget build(BuildContext context) {
    if (!kIsWeb || !clipboardImagesSupported) return widget.child;
    return Stack(
      children: [
        widget.child,
        Positioned(
          right: 24,
          top: 24,
          child: Tooltip(
            message: AppLocalizations.of(context)!.photoPasteHint,
            child: FilledButton.tonalIcon(
              icon: const Icon(Icons.content_paste_rounded, size: 18),
              label: Text(AppLocalizations.of(context)!.photoPaste),
              onPressed: _pasteButton,
            ),
          ),
        ),
      ],
    );
  }
}
