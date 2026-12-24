// KitchenOwlPlus: "Linked recipes" in the recipe editor.
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:kitchenowl/cubits/recipe_add_update_cubit.dart';
import 'package:kitchenowl/kitchenowl.dart';
import 'package:kitchenowl/models/item.dart';
import 'package:kitchenowl/models/linked_recipe.dart';
import 'package:kitchenowl/widgets/linked_recipe_dialog.dart';
import 'package:kitchenowl/widgets/linked_recipes_section.dart';
import 'package:kitchenowl/widgets/meal_plan/meal_plan_dialogs.dart';
import 'package:material_ui/material_ui.dart';

/// Add, change and remove the recipes this recipe contains.
class LinkedRecipesEditor extends StatelessWidget {
  final AddUpdateRecipeCubit cubit;

  const LinkedRecipesEditor({super.key, required this.cubit});

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    return BlocBuilder<AddUpdateRecipeCubit, AddUpdateRecipeState>(
      bloc: cubit,
      buildWhen: (previous, current) =>
          previous.linkedRecipes != current.linkedRecipes ||
          previous.items != current.items,
      builder: (context, state) {
        final links = state.linkedRecipes ?? const <LinkedRecipe>[];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${loc.linkedRecipes}:',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.add),
                    tooltip: loc.linkedRecipeAdd,
                    onPressed: () => _add(context),
                    padding: EdgeInsets.zero,
                  ),
                ],
              ),
            ),
            if (links.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  loc.linkedRecipesHint,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            for (final link in links)
              ListTile(
                leading: const Icon(Icons.receipt_long_rounded),
                title: Text(link.recipe.name),
                subtitle: Text(
                  linkedRecipeSummary(
                    loc,
                    link.batches,
                    // The ingredient may have been removed since
                    _hasItem(state.items, link.itemName) ? link.itemName : null,
                  ),
                ),
                trailing: IconButton(
                  icon: const Icon(Icons.close_rounded),
                  tooltip: loc.remove,
                  onPressed: () => cubit.setLinkedRecipes(
                    links.where((l) => l != link).toList(),
                  ),
                ),
                onTap: () => _edit(context, link),
              ),
          ],
        );
      },
    );
  }

  static bool _hasItem(List<RecipeItem> items, String? name) =>
      items.any((i) => i.name == name);

  Future<void> _add(BuildContext context) async {
    final links = cubit.state.linkedRecipes ?? const <LinkedRecipe>[];
    final ownId = cubit.recipe.id;
    final recipe = await showRecipePicker(
      context,
      cubit.household,
      title: AppLocalizations.of(context)!.linkedRecipeAdd,
      // The server refuses loops and duplicates; don't offer them.
      where: (r) =>
          (ownId == null || !r.containsRecipe(ownId)) &&
          !links.any((l) => l.recipe.id == r.id),
    );
    if (recipe == null || !context.mounted) return;
    final res = await showLinkedRecipeDialog(
      context,
      LinkedRecipe(
        recipe: recipe,
        itemName: guessItemMadeBy(recipe, cubit.state.items),
      ),
      items: cubit.state.items,
    );
    if (res != null) cubit.setLinkedRecipes([...links, res.link!]);
  }

  Future<void> _edit(BuildContext context, LinkedRecipe link) async {
    final res = await showLinkedRecipeDialog(
      context,
      link,
      items: cubit.state.items,
    );
    if (res == null) return;
    cubit.setLinkedRecipes([
      for (final l in cubit.state.linkedRecipes ?? const <LinkedRecipe>[])
        l.recipe.id == link.recipe.id ? res.link! : l,
    ]);
  }
}
