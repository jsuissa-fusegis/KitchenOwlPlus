// KitchenOwlPlus: recipe search by ingredient.
import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenowl/helpers/recipe_ingredient_search.dart';
import 'package:kitchenowl/models/item.dart';
import 'package:kitchenowl/models/recipe.dart';

const ragu = Recipe(id: 1, name: "Mushroom ragu", items: [
  RecipeItem(name: "Mushroom"),
  RecipeItem(name: "Garlic"),
  RecipeItem(name: "Tomatoes"),
]);
const stew = Recipe(id: 2, name: "Bean stew", items: [
  RecipeItem(name: "Beans"),
  RecipeItem(name: "Cremini mushrooms"),
]);
const salad = Recipe(id: 3, name: "Apple salad", items: [
  RecipeItem(name: "Apple"),
  RecipeItem(name: "Berries"),
]);
const all = [ragu, stew, salad];

List<String> names(List<Recipe> r) => r.map((e) => e.name).toList();

void main() {
  test("finds recipes containing an ingredient, plural or not", () {
    expect(names(recipesWithIngredients("mushroom", all)),
        ["Bean stew", "Mushroom ragu"]);
    expect(names(recipesWithIngredients("Mushrooms", all)),
        ["Bean stew", "Mushroom ragu"]);
    expect(names(recipesWithIngredients("tomato", all)), ["Mushroom ragu"]);
    expect(names(recipesWithIngredients("tomatoes", all)), ["Mushroom ragu"]);
    expect(names(recipesWithIngredients("berry", all)), ["Apple salad"]);
  });

  test("comma-separated terms must all match", () {
    expect(names(recipesWithIngredients("mushroom, garlic", all)),
        ["Mushroom ragu"]);
    expect(names(recipesWithIngredients("mushroom, apple", all)), isEmpty);
  });

  test("ignores empty and one-letter terms", () {
    expect(recipesWithIngredients("", all), isEmpty);
    expect(recipesWithIngredients(" , a", all), isEmpty);
  });

  test("name matches come first, without duplicates", () {
    expect(names(withIngredientMatches("mushroom", [ragu], all)),
        ["Mushroom ragu", "Bean stew"]);
  });

  test("a comma query lists only ingredient matches", () {
    expect(names(withIngredientMatches("apple, berries", [ragu], all)),
        ["Apple salad"]);
  });
}
