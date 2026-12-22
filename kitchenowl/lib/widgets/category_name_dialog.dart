// KitchenOwlPlus: add/rename a category with an emoji icon.
import 'package:material_ui/material_ui.dart';
import 'package:kitchenowl/kitchenowl.dart';

/// Emoji offered as category icons (grocery store sections first).
const categoryEmojis = [
  '🥦', '🥕', '🍎', '🍌', '🍋', '🍓', '🥬', '🧅', '🧄', '🥔', '🍅', '🌶️', //
  '🥑', '🌿', '🍄', '🌱', '🫘', '🥜', '🌾', '🍝', '🍚', '🥫', '🫙', '🧂', //
  '🫒', '🍞', '🥐', '🧁', '🥛', '🧀', '🧈', '🥚', '🍦', '❄️', '🧊', '💧', //
  '🥩', '🍗', '🐟', '🍫', '🍪', '🍿', '🍹', '☕', '🍷', '🧃', '🧻', '🧼', //
  '🧽', '🧴', '💊', '🍼', '🐾', '🧹', '🏠', '🛒', '📦', '🎉', //
];

/// Splits a category name into its leading emoji icon (if any) and the
/// rest, e.g. "❄️ Freezer" -> ("❄️", "Freezer"). Upstream's default
/// categories store their icon this way, so we keep the same convention.
(String?, String) splitCategoryName(String name) {
  final match = RegExp(r'^([^\p{L}\p{N}\s]+)\s+(.+)$', unicode: true)
      .firstMatch(name.trim());
  if (match == null) return (null, name.trim());
  return (match.group(1), match.group(2)!.trim());
}

/// Joins an icon and a name back into a stored category name.
String joinCategoryName(String? emoji, String name) =>
    emoji == null || emoji.isEmpty ? name.trim() : '$emoji ${name.trim()}';

/// Dialog with a name field and an emoji picker. Pops the full name
/// ("🥦 Produce") or null when cancelled.
class CategoryNameDialog extends StatefulWidget {
  final String title;
  final String doneText;
  final String? initialName;

  /// Names that may not be used (e.g. the unchanged name when renaming).
  final bool Function(String fullName)? isValid;

  const CategoryNameDialog({
    super.key,
    required this.title,
    required this.doneText,
    this.initialName,
    this.isValid,
  });

  @override
  State<CategoryNameDialog> createState() => _CategoryNameDialogState();
}

class _CategoryNameDialogState extends State<CategoryNameDialog> {
  late final TextEditingController controller;
  String? emoji;

  @override
  void initState() {
    super.initState();
    final (icon, name) = splitCategoryName(widget.initialName ?? '');
    emoji = icon;
    controller = TextEditingController(text: name);
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  String get fullName => joinCategoryName(emoji, controller.text);

  bool get valid =>
      controller.text.trim().isNotEmpty &&
      (widget.isValid?.call(fullName) ?? true);

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;

    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: controller,
                autofocus: true,
                textCapitalization: TextCapitalization.sentences,
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) {
                  if (valid) Navigator.of(context).pop(fullName);
                },
                decoration: InputDecoration(
                  hintText: loc.name,
                  prefixIcon: emoji == null
                      ? const Icon(Icons.category_outlined)
                      : Center(
                          widthFactor: 1,
                          child: Text(emoji!,
                              style: const TextStyle(fontSize: 20)),
                        ),
                ),
              ),
              const SizedBox(height: 16),
              Text(loc.categoryIcon,
                  style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 8),
              Wrap(
                spacing: 4,
                runSpacing: 4,
                children: [
                  _EmojiChoice(
                    selected: emoji == null,
                    tooltip: loc.none,
                    onTap: () => setState(() => emoji = null),
                    child: Icon(Icons.block_rounded,
                        size: 20, color: scheme.onSurfaceVariant),
                  ),
                  for (final e in categoryEmojis)
                    _EmojiChoice(
                      selected: emoji == e,
                      onTap: () => setState(() => emoji = e),
                      child: Text(e, style: const TextStyle(fontSize: 20)),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(loc.cancel),
        ),
        FilledButton(
          onPressed: valid ? () => Navigator.of(context).pop(fullName) : null,
          child: Text(widget.doneText),
        ),
      ],
    );
  }
}

class _EmojiChoice extends StatelessWidget {
  final bool selected;
  final VoidCallback onTap;
  final Widget child;
  final String? tooltip;

  const _EmojiChoice({
    required this.selected,
    required this.onTap,
    required this.child,
    this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final button = InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: 40,
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          color: selected ? scheme.secondaryContainer : null,
          border: Border.all(
            color: selected ? scheme.primary : Colors.transparent,
            width: 2,
          ),
        ),
        child: child,
      ),
    );
    return tooltip == null ? button : Tooltip(message: tooltip, child: button);
  }
}
