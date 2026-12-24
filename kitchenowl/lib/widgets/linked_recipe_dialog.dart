// KitchenOwlPlus: batches (and ingredient) of a linked recipe.
import 'package:kitchenowl/kitchenowl.dart';
import 'package:kitchenowl/models/item.dart';
import 'package:kitchenowl/models/linked_recipe.dart';
import 'package:kitchenowl/widgets/meal_plan/meal_plan_dialogs.dart'
    show formatServings;
import 'package:material_ui/material_ui.dart';

/// Result of [showLinkedRecipeDialog]; a null [link] means "remove it".
typedef LinkedRecipeResult = ({LinkedRecipe? link});

/// Edit a link. With [items], also choose which of them the recipe makes;
/// without, the link's ingredient stays as is. Null when cancelled.
Future<LinkedRecipeResult?> showLinkedRecipeDialog(
  BuildContext context,
  LinkedRecipe link, {
  List<RecipeItem>? items,
  bool canRemove = false,
}) => showDialog<LinkedRecipeResult>(
  context: context,
  builder: (context) =>
      _LinkedRecipeDialog(link: link, items: items, canRemove: canRemove),
);

class _LinkedRecipeDialog extends StatefulWidget {
  final LinkedRecipe link;
  final List<RecipeItem>? items;
  final bool canRemove;

  const _LinkedRecipeDialog({
    required this.link,
    required this.items,
    required this.canRemove,
  });

  @override
  State<_LinkedRecipeDialog> createState() => _LinkedRecipeDialogState();
}

class _LinkedRecipeDialogState extends State<_LinkedRecipeDialog> {
  late double batches = widget.link.batches;
  late String? itemName =
      widget.items == null ||
          widget.items!.any((i) => i.name == widget.link.itemName)
      ? widget.link.itemName
      : null;

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    return AlertDialog(
      title: Text(widget.link.recipe.name),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: Text(loc.linkedRecipeBatchesLabel)),
                IconButton(
                  icon: const Icon(Icons.remove),
                  onPressed: batches <= 0.5
                      ? null
                      : () => setState(() => batches -= 0.5),
                ),
                SizedBox(
                  width: 48,
                  child: Text(
                    formatServings(batches),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.add),
                  onPressed: batches >= 100
                      ? null
                      : () => setState(() => batches += 0.5),
                ),
              ],
            ),
            if (widget.items != null) ...[
              const SizedBox(height: 16),
              DropdownButtonFormField<String?>(
                initialValue: itemName,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: loc.linkedRecipeReplaces,
                  helperText: loc.linkedRecipeReplacesHint,
                  helperMaxLines: 3,
                ),
                items: [
                  DropdownMenuItem(child: Text(loc.linkedRecipeNoItem)),
                  for (final name in {for (final i in widget.items!) i.name})
                    DropdownMenuItem(
                      value: name,
                      child: Text(name, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (v) => itemName = v,
              ),
            ],
          ],
        ),
      ),
      actions: [
        if (widget.canRemove)
          TextButton(
            onPressed: () => Navigator.of(context).pop((link: null)),
            child: Text(loc.linkedRecipeUnlink),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(loc.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop((
            link: LinkedRecipe(
              recipe: widget.link.recipe,
              batches: batches,
              itemName: itemName,
            ),
          )),
          child: Text(loc.okay),
        ),
      ],
    );
  }
}
