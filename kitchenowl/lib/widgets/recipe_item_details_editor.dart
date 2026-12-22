// KitchenOwlPlus: original ingredient line + prep note on the ingredient page.
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:kitchenowl/kitchenowl.dart';

/// Shown under the description field when editing a recipe ingredient.
///
/// Shows the line the ingredient was imported from (selectable, with a copy
/// button) so the description can be matched to it exactly, and an editable
/// prep note ("minced") that feeds the recipe page's Prep list.
class RecipeItemDetailsEditor extends StatelessWidget {
  final String? originalText;
  final TextEditingController prepController;
  final ValueChanged<String> onPrepChanged;

  const RecipeItemDetailsEditor({
    super.key,
    required this.originalText,
    required this.prepController,
    required this.onPrepChanged,
  });

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final original = originalText?.trim() ?? '';

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (original.isNotEmpty)
            Card(
              margin: const EdgeInsets.only(bottom: 16),
              child: ListTile(
                leading: const Icon(Icons.format_quote_rounded),
                title: Text(loc.ingredientOriginalText),
                subtitle: SelectableText(original),
                trailing: IconButton(
                  icon: const Icon(Icons.copy_rounded),
                  tooltip: loc.copyToClipboard,
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: original));
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(loc.copied)),
                    );
                  },
                ),
              ),
            ),
          TextField(
            controller: prepController,
            onChanged: onPrepChanged,
            textCapitalization: TextCapitalization.none,
            decoration: InputDecoration(
              border: const OutlineInputBorder(
                borderRadius: BorderRadius.all(Radius.circular(14)),
              ),
              labelText: loc.ingredientPrep,
              hintText: loc.ingredientPrepHint,
            ),
          ),
        ],
      ),
    );
  }
}
