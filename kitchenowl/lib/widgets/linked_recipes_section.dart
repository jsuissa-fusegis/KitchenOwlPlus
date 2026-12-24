// KitchenOwlPlus: linked recipes on the recipe page.
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:kitchenowl/cubits/recipe_cubit.dart';
import 'package:kitchenowl/enums/update_enum.dart';
import 'package:kitchenowl/kitchenowl.dart';
import 'package:kitchenowl/models/household.dart';
import 'package:kitchenowl/models/item.dart';
import 'package:kitchenowl/models/linked_recipe.dart';
import 'package:kitchenowl/models/recipe.dart';
import 'package:kitchenowl/widgets/meal_plan/meal_plan_dialogs.dart'
    show formatServings;
import 'package:material_ui/material_ui.dart';
import 'package:tuple/tuple.dart';

/// "½ batch", "1 batch", "1½ batches"
String batchesLabel(AppLocalizations loc, double batches) {
  final amount = formatServings(batches);
  return batches > 1
      ? loc.linkedRecipeBatches(amount)
      : loc.linkedRecipeBatch(amount);
}

/// "½ batch · makes the rehydrated TVP"
String linkedRecipeSummary(
  AppLocalizations loc,
  double batches,
  String? itemName,
) {
  final amount = batchesLabel(loc, batches);
  return itemName == null
      ? amount
      : '$amount · ${loc.linkedRecipeMakes(itemName)}';
}

/// Lists the recipes inside this one; tap opens it. Renders nothing without
/// links.
class SliverLinkedRecipes extends StatelessWidget {
  final RecipeCubit cubit;

  const SliverLinkedRecipes({super.key, required this.cubit});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<RecipeCubit, RecipeState>(
      bloc: cubit,
      builder: (context, state) {
        final links = state.dynamicRecipe.links;
        if (links.isEmpty) return const SliverToBoxAdapter();
        final loc = AppLocalizations.of(context)!;
        return SliverPadding(
          padding: const EdgeInsets.only(top: 16),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  '${loc.linkedRecipesMakeFirst}:',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              for (final link in links)
                ListTile(
                  leading: const Icon(Icons.receipt_long_rounded),
                  title: Text(link.recipe.name),
                  subtitle: Text(
                    linkedRecipeSummary(loc, link.batches, link.itemName),
                  ),
                  trailing: const Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 18,
                  ),
                  onTap: state.household == null
                      ? null
                      : () => _open(context, state.household!, link),
                ),
            ]),
          ),
        );
      },
    );
  }

  Future<void> _open(
    BuildContext context,
    Household household,
    LinkedRecipe link,
  ) async {
    // Open it at the amount needed here, as far as the page can show it
    // (whole servings or ½).
    final servings = link.batches * link.recipe.baseYields;
    final res = await context.push<UpdateEnum>(
      Uri(
        path: "/household/${household.id}/recipes/details/${link.recipe.id}",
        queryParameters: {
          if (servings >= 1 && servings == servings.roundToDouble())
            "selectedYields": servings.round().toString(),
          if (servings == 0.5) "halfServing": "true",
        },
      ).toString(),
      extra: Tuple2<Household, Recipe>(household, link.recipe),
    );
    if (res == UpdateEnum.updated || res == UpdateEnum.deleted) {
      cubit.setUpdateState(UpdateEnum.updated);
      await cubit.refresh();
    }
  }
}

/// The ingredients of every recipe inside this one, to pick from for the
/// shopping list like the recipe's own. The header ticks a whole recipe.
class SliverLinkedIngredients extends StatelessWidget {
  final RecipeCubit cubit;

  const SliverLinkedIngredients({super.key, required this.cubit});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<RecipeCubit, RecipeState>(
      bloc: cubit,
      builder: (context, state) {
        final loc = AppLocalizations.of(context)!;
        return SliverMainAxisGroup(
          slivers: [
            for (final section in state.linkedSections) ...[
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: CheckboxListTile(
                    title: Text(
                      loc.linkedRecipeIngredientsOf(section.recipe.name),
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    subtitle: Text(
                      '${batchesLabel(loc, section.batches)} · ${loc.linkedRecipeFor(section.parentName)}',
                    ),
                    value: state.isSectionSelected(section),
                    onChanged: (_) => cubit.linkedSectionToggled(section),
                  ),
                ),
              ),
              SliverItemGridList<RecipeItem>(
                items: section.recipe.items,
                selected: (item) =>
                    state.linkedSelection[section.key]?.contains(item.name) ??
                    false,
                onPressed: Nullable(
                  (RecipeItem item) => cubit.linkedItemSelected(section, item),
                ),
                onLongPressed:
                    const Nullable<void Function(RecipeItem)>.empty(),
              ),
            ],
          ],
        );
      },
    );
  }
}
