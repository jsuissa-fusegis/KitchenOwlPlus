// KitchenOwlPlus: "New meal" in the planner.
import 'package:kitchenowl/kitchenowl.dart';
import 'package:kitchenowl/models/household.dart';
import 'package:kitchenowl/models/item.dart';
import 'package:kitchenowl/models/linked_recipe.dart';
import 'package:kitchenowl/models/recipe.dart';
import 'package:kitchenowl/models/tag.dart';
import 'package:kitchenowl/widgets/linked_recipe_dialog.dart';
import 'package:kitchenowl/widgets/linked_recipes_section.dart';
import 'package:kitchenowl/widgets/meal_plan/item_amounts_field.dart';
import 'package:kitchenowl/widgets/meal_plan/meal_plan_dialogs.dart';
import 'package:material_ui/material_ui.dart';

/// The recipe that stands for a meal. It serves as many as its first part, so
/// one batch of that part is right for the unscaled meal.
Recipe mealRecipe(
  String name,
  List<LinkedRecipe> parts,
  List<ItemWithDescription> items,
) => Recipe(
  name: name.trim(),
  yields: parts.isEmpty ? 1 : parts.first.recipe.baseYields,
  items: [for (final i in items) RecipeItem.fromItem(item: i)],
  linkedRecipes: parts,
  tags: {const Tag(name: 'Meal')},
);

/// Put recipes and items together under one name. Returns an unsaved recipe,
/// or null when cancelled.
Future<Recipe?> showMealBuilder(BuildContext context, Household household) =>
    showDialog<Recipe>(
      context: context,
      builder: (context) => _MealBuilderDialog(household: household),
    );

class _MealBuilderDialog extends StatefulWidget {
  final Household household;
  const _MealBuilderDialog({required this.household});

  @override
  State<_MealBuilderDialog> createState() => _MealBuilderDialogState();
}

class _MealBuilderDialogState extends State<_MealBuilderDialog> {
  final name = TextEditingController();
  List<LinkedRecipe> parts = [];
  List<ItemWithDescription> items = [];

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  Future<void> _addRecipe() async {
    final recipe = await showRecipePicker(
      context,
      widget.household,
      where: (r) => !parts.any((p) => p.recipe.id == r.id),
    );
    if (recipe == null || !mounted) return;
    setState(() => parts = [...parts, LinkedRecipe(recipe: recipe)]);
  }

  Future<void> _editPart(LinkedRecipe part) async {
    final res = await showLinkedRecipeDialog(context, part);
    if (res == null || !mounted) return;
    setState(() {
      parts = [for (final p in parts) p == part ? res.link! : p];
    });
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final valid =
        name.text.trim().isNotEmpty && (parts.isNotEmpty || items.isNotEmpty);
    return AlertDialog(
      title: Text(loc.mealPlanNewMeal),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                loc.mealPlanNewMealExplanation,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: name,
                autofocus: true,
                maxLength: 128,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: loc.name,
                  hintText: loc.mealPlanNewMealHint,
                  counterText: '',
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 16),
              Text(loc.recipes, style: Theme.of(context).textTheme.titleSmall),
              for (final part in parts)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.receipt_long_rounded),
                  title: Text(part.recipe.name),
                  subtitle: Text(batchesLabel(loc, part.batches)),
                  trailing: IconButton(
                    icon: const Icon(Icons.close_rounded),
                    tooltip: loc.remove,
                    onPressed: () => setState(
                      () => parts = parts.where((p) => p != part).toList(),
                    ),
                  ),
                  onTap: () => _editPart(part),
                ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  icon: const Icon(Icons.add_rounded),
                  label: Text(loc.mealPlanMealAddRecipe),
                  onPressed: _addRecipe,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                loc.mealPlanMealItems,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              ItemAmountsField(
                household: widget.household,
                onChanged: (v) => setState(() => items = v),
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
          onPressed: valid
              ? () =>
                    Navigator.of(context)
                        .pop(mealRecipe(name.text, parts, items))
              : null,
          child: Text(loc.save),
        ),
      ],
    );
  }
}
