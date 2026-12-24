// KitchenOwlPlus: link an ingredient to a recipe during import review.
import 'package:kitchenowl/kitchenowl.dart';
import 'package:kitchenowl/models/household.dart';
import 'package:kitchenowl/models/linked_recipe.dart';
import 'package:kitchenowl/models/recipe.dart';
import 'package:kitchenowl/widgets/linked_recipe_dialog.dart';
import 'package:kitchenowl/widgets/meal_plan/meal_plan_dialogs.dart';
import 'package:material_ui/material_ui.dart';

/// Under an ingredient line: links it to a household recipe that makes it.
/// Shows the linked recipe, else a likely one from [recipes], else "Link".
class ImportLinkButton extends StatelessWidget {
  final Household household;

  /// The imported ingredient line, e.g. "2 cups cashew Caesar dressing".
  final String line;
  final LinkedRecipe? link;
  final List<Recipe> recipes;

  /// Recipes linked to other lines; each can be linked only once.
  final Set<int?> usedIds;
  final ValueChanged<LinkedRecipe?> onChanged;

  const ImportLinkButton({
    super.key,
    required this.household,
    required this.line,
    required this.link,
    required this.recipes,
    required this.usedIds,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final suggestion = suggestRecipeForLine(
      line,
      recipes.where((r) => !usedIds.contains(r.id)),
    );
    final label = link != null
        ? link!.recipe.name
        : suggestion != null
        ? loc.linkedRecipeSuggest(suggestion.name)
        : loc.linkedRecipeAdd;
    return Tooltip(
      message: label,
      child: TextButton.icon(
        style: TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          alignment: Alignment.centerLeft,
          foregroundColor: link == null && suggestion == null
              ? Theme.of(context).colorScheme.onSurfaceVariant
              : null,
        ),
        icon: Icon(
          link != null ? Icons.link_rounded : Icons.add_link_rounded,
          size: 18,
        ),
        label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
        onPressed: () => _onPressed(context, suggestion),
      ),
    );
  }

  Future<void> _onPressed(BuildContext context, Recipe? suggestion) async {
    final current = link;
    if (current != null) {
      final res = await showLinkedRecipeDialog(
        context,
        current,
        canRemove: true,
      );
      if (res != null) onChanged(res.link);
      return;
    }
    // Opens on the suggestion, but any other recipe can be searched for.
    final recipe = await showRecipePicker(
      context,
      household,
      title: AppLocalizations.of(context)!.linkedRecipeAdd,
      initialQuery: suggestion?.name,
      where: (r) => !usedIds.contains(r.id),
    );
    if (recipe == null || !context.mounted) return;
    final res = await showLinkedRecipeDialog(
      context,
      LinkedRecipe(recipe: recipe),
    );
    if (res != null) onChanged(res.link);
  }
}
