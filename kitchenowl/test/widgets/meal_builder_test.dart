import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenowl/models/item.dart';
import 'package:kitchenowl/models/linked_recipe.dart';
import 'package:kitchenowl/models/recipe.dart';
import 'package:kitchenowl/widgets/meal_plan/meal_builder_dialog.dart';

void main() {
  test(
    'a meal keeps its parts and items, and serves as many as its first part',
    () {
      final sauce = Recipe(id: 1, name: 'Sauce', yields: 4);
      final meal = mealRecipe(
        ' Sloppy joes ',
        [LinkedRecipe(recipe: sauce)],
        [ItemWithDescription(name: 'Buns', description: '4')],
      );
      expect(meal.name, 'Sloppy joes');
      expect(meal.yields, 4);
      expect(meal.linkedRecipes!.single.recipe.id, 1);
      expect(meal.items.single.name, 'Buns');
      expect(meal.items.single.description, '4');
      expect(meal.tags.map((t) => t.name), ['Meal']);
    },
  );

  test('a meal of items only serves one', () {
    final meal = mealRecipe('Bagels', [], [
      ItemWithDescription(name: 'Bagels'),
    ]);
    expect(meal.yields, 1);
  });
}
