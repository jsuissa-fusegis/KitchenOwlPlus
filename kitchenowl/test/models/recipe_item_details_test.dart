// KitchenOwlPlus: original ingredient text and prep notes.
import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenowl/cubits/recipe_scraper_cubit.dart';
import 'package:kitchenowl/models/item.dart';
import 'package:kitchenowl/models/nullable.dart';
import 'package:kitchenowl/models/recipe.dart';
import 'package:kitchenowl/models/recipe_scrape.dart';
import 'package:kitchenowl/widgets/sliver_recipe_prep_list.dart';

void main() {
  test("RecipeItem reads and writes original_text and prep", () {
    final item = RecipeItem.fromJson({
      "id": 1,
      "name": "garlic",
      "description": "3 cloves",
      "optional": false,
      "original_text": "3 cloves garlic, minced",
      "prep": "minced",
    });
    expect(item.originalText, "3 cloves garlic, minced");
    expect(item.prep, "minced");

    final json = item.toJson();
    expect(json["original_text"], "3 cloves garlic, minced");
    expect(json["prep"], "minced");
  });

  test("RecipeItem sends null prep so clearing it saves", () {
    const item = RecipeItem(name: "salt");
    expect(item.toJson().containsKey("prep"), isTrue);
    expect(item.toJson()["prep"], isNull);
  });

  test("copyWith keeps details unless replaced, and scaling keeps them", () {
    const item = RecipeItem(
        name: "garlic",
        description: "2 cloves",
        originalText: "2 cloves garlic, minced",
        prep: "minced");
    expect(item.copyWith(description: "4 cloves").prep, "minced");
    expect(item.copyWith(prep: const Nullable(null)).prep, isNull);
    expect(item.copyWith(prep: const Nullable(null)).originalText,
        "2 cloves garlic, minced");
  });

  test("prepLine uses the parser's words", () {
    expect(
        prepLine(const RecipeItem(
            name: "garlic", description: "3 cloves", prep: "minced")),
        "garlic, 3 cloves: minced");
    expect(prepLine(const RecipeItem(name: "parsley", prep: "chopped")),
        "parsley: chopped");
    expect(prepLine(const RecipeItem(name: "salt", description: "1 tsp")),
        isNull);
    expect(prepLine(const RecipeItem(name: "salt", prep: "  ")), isNull);
  });

  test("RecipeScrape reads prep notes from ingredient_details", () {
    final scrape = RecipeScrape.fromJson({
      "recipe": {"name": "Bread", "description": ""},
      "items": {"3 cloves garlic, minced": null, "1 tsp salt": null},
      "ingredient_details": {
        "3 cloves garlic, minced": {"prep": "minced"},
      },
    });
    expect(scrape.prepNotes, {"3 cloves garlic, minced": "minced"});
  });

  test("RecipeScrape without ingredient_details (older servers)", () {
    final scrape = RecipeScrape.fromJson({
      "recipe": {"name": "Bread", "description": ""},
      "items": <String, dynamic>{},
    });
    expect(scrape.prepNotes, isEmpty);
  });

  test("Imported recipe keeps each ingredient's line and prep note", () {
    final state = RecipeScraperLoadedState.fromScrape(const RecipeScrape(
      recipe: Recipe(name: "Bread", source: "https://example.com/bread"),
      items: {
        "3 cloves garlic, minced":
            RecipeItem(name: "garlic", description: "3 cloves"),
        "1 tsp salt": RecipeItem(name: "salt", description: "1 tsp"),
        "unmatched line": null,
      },
      prepNotes: {"3 cloves garlic, minced": "minced"},
    ));
    final items = {for (final i in state.toRecipe().items) i.name: i};
    expect(items.keys, unorderedEquals(["garlic", "salt"]));
    expect(items["garlic"]!.originalText, "3 cloves garlic, minced");
    expect(items["garlic"]!.prep, "minced");
    expect(items["salt"]!.originalText, "1 tsp salt");
    expect(items["salt"]!.prep, isNull);
  });

  test("Copy from another KitchenOwl doesn't use keys as original text", () {
    const state = RecipeScraperLoadedState(
      recipe: Recipe(name: "Bread", source: "kitchenowl:///recipe/5"),
      items: {"garlic 3 cloves": RecipeItem(name: "garlic", prep: "minced")},
    );
    final garlic = state.toRecipe().items.single;
    expect(garlic.originalText, isNull);
    expect(garlic.prep, "minced");
  });

  test("Review screen items carry their line and prep before saving", () {
    final state = RecipeScraperLoadedState.fromScrape(RecipeScrape.fromJson({
      "recipe": {
        "name": "Bread",
        "description": "",
        "source": "https://example.com/bread"
      },
      "items": {
        "3 cloves garlic, minced": {
          "id": 1,
          "name": "garlic",
          "description": "3 cloves",
          "optional": false
        },
        "1 onion": null,
      },
      "ingredient_details": {
        "3 cloves garlic, minced": {"prep": "minced"},
      },
    }));
    final garlic = state.items["3 cloves garlic, minced"]!;
    expect(garlic.originalText, "3 cloves garlic, minced");
    expect(garlic.prep, "minced");

    // Picking an item for an unmatched line attaches that line too.
    final picked = state.withDetails("1 onion", const RecipeItem(name: "onion"));
    expect(picked.originalText, "1 onion");
  });
}
