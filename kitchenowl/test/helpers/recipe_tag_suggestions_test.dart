// KitchenOwlPlus: rule-based tag suggestions.
import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenowl/helpers/recipe_tag_suggestions.dart';

List<String> s(String name, List<String> items, [List<String> tags = const []]) =>
    suggestTags(name: name, ingredients: items, existingTags: tags);

void main() {
  test("vegan pasta sauce with cashew cream", () {
    expect(
      s("Mushroom Ragu", [
        "mushroom | 2 lb mushrooms, chopped",
        "olive oil",
        "onion",
        "garlic",
        "tomato | 28 oz crushed tomatoes",
        "cream | 1 cup cashew cream",
        "pasta | 1 lb pappardelle",
      ]),
      ["Vegan", "Vegetarian", "Pasta", "Main dish"],
    );
  });

  test("vegetarian but not vegan", () {
    expect(s("Cheese omelette", ["egg", "cheddar", "butter"]), ["Vegetarian"]);
  });

  test("plant milks and nut butters are vegan", () {
    expect(
      s("Smoothie", ["milk | 1 cup oat milk", "peanut butter", "banana"]),
      ["Vegan", "Vegetarian"],
    );
  });

  test("meat dishes get their protein and Main dish", () {
    expect(s("Weeknight stir fry", ["chicken thighs", "soy sauce", "rice"]),
        ["Poultry", "Main dish"]);
    expect(s("Spaghetti carbonara", ["spaghetti", "pancetta", "egg", "parmesan"]),
        ["Pork", "Pasta", "Main dish"]);
    expect(s("Fish tacos", ["cod", "tortillas"]), ["Seafood", "Main dish"]);
  });

  test("broth rules out vegetarian but isn't the main protein", () {
    expect(s("Lentil soup", ["lentils", "chicken broth", "carrot"]),
        ["Beans & legumes", "Soup", "Main dish"]);
  });

  test("hidden animal ingredients", () {
    expect(s("Caesar salad", ["romaine", "worcestershire sauce"]), ["Salad"]);
  });

  test("dish types from the title", () {
    expect(s("Tomato soup", ["tomato", "vegetable stock"]),
        ["Vegan", "Vegetarian", "Soup"]);
    expect(s("Garlic hummus", ["chickpeas", "tahini", "garlic"]),
        ["Vegan", "Vegetarian", "Beans & legumes", "Appetizer"]);
    expect(s("Roasted potatoes", ["potato", "olive oil"]),
        ["Vegan", "Vegetarian", "Side dish"]);
    expect(s("Chocolate cake", ["flour", "egg", "egg noodles"]),
        ["Vegetarian"]);
  });

  test("green beans are a vegetable, not a legume protein", () {
    expect(s("Green bean salad", ["green beans", "almonds"]),
        ["Vegan", "Vegetarian", "Salad"]);
  });

  test("tags the recipe already has are left out (any case)", () {
    expect(s("Tomato soup", ["tomato"], ["vegan", "SOUP"]), ["Vegetarian"]);
  });

  test("nothing to go on", () {
    expect(s("", []), isEmpty);
  });
}
