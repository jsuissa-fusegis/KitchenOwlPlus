import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenowl/cubits/item_selection_cubit.dart';
import 'package:kitchenowl/cubits/recipe_cubit.dart';
import 'package:kitchenowl/cubits/recipe_scraper_cubit.dart';
import 'package:kitchenowl/models/item.dart';
import 'package:kitchenowl/models/linked_recipe.dart';
import 'package:kitchenowl/models/planner.dart';
import 'package:kitchenowl/models/recipe.dart';
import 'package:kitchenowl/models/recipe_scrape.dart';
import 'package:kitchenowl/widgets/meal_plan/meal_builder_dialog.dart';

import '../cubits/local_only_transaction_handler.dart';

RecipeItem item(String name, String amount, {bool optional = false}) =>
    RecipeItem(name: name, description: amount, optional: optional);

final tvp = Recipe(
  id: 1,
  name: 'Basic TVP',
  yields: 2,
  items: [item('TVP', '1 cup'), item('Broth', '2 cups')],
);
final sauce = Recipe(
  id: 2,
  name: 'TVP meatsauce',
  yields: 4,
  items: [item('Rehydrated TVP', '2 cups'), item('Tomato', '4')],
  linkedRecipes: [
    LinkedRecipe(recipe: tvp, batches: 0.5, itemName: 'rehydrated TVP'),
  ],
);
final joe = Recipe(
  id: 3,
  name: 'Sloppy Joe',
  yields: 1,
  items: [item('Buns', '2')],
  linkedRecipes: [LinkedRecipe(recipe: sauce)],
);

List<RecipeItem> allToBuy(Recipe recipe) =>
    ItemSelectionCubit([RecipePlan(recipe: recipe)]).getResult();

Map<String, String> amounts(Iterable<RecipeItem> items) => {
  for (final i in items) i.name: i.description,
};

void main() {
  group('Shopping amounts', () {
    test('swap a linked ingredient for the recipe that makes it', () {
      expect(amounts(allToBuy(joe)), {
        'Buns': '2',
        'Tomato': '4',
        'TVP': '½ cup',
        'Broth': '1 cup',
      });
    });

    test('scale through every level', () {
      expect(amounts(allToBuy(joe.withYields(2))), {
        'Buns': '4',
        'Tomato': '8',
        'TVP': '1 cup',
        'Broth': '2 cups',
      });
    });

    test('skip a link that only makes an optional ingredient', () {
      final pasta = Recipe(
        name: 'Pasta',
        items: [item('Pasta', '1'), item('Sauce', '1', optional: true)],
        linkedRecipes: [LinkedRecipe(recipe: tvp, itemName: 'Sauce')],
      );
      expect(amounts(allToBuy(pasta)), {'Pasta': '1'});
    });
  });

  test('makeFirst lists the deepest recipe first', () {
    expect(joe.makeFirst, ['Basic TVP', 'TVP meatsauce']);
    expect(joe.containsRecipe(1), isTrue);
    expect(tvp.containsRecipe(3), isFalse);
  });

  group('JSON', () {
    test('round trips nested links', () {
      expect(Recipe.fromJson(joe.toJsonWithId()).makeFirst, joe.makeFirst);
      expect(sauce.toJson()['linked_recipes'], [
        {'recipe_id': 1, 'batches': 0.5, 'item_name': 'rehydrated TVP'},
      ]);
    });

    test('unknown links are not sent back as "none"', () {
      final json = tvp.toJsonWithId();
      expect(
        Recipe.fromJson(json).toJson().containsKey('linked_recipes'),
        isFalse,
      );
      // Links without the nested recipe (offline queue) are unknown too
      final queued = Recipe.fromJson({...sauce.toJson(), 'id': 2, 'items': []});
      expect(queued.linkedRecipes, isNull);
    });

    test('removing every link is sent', () {
      expect(
        sauce.copyWith(linkedRecipes: const []).toJson()['linked_recipes'],
        [],
      );
    });
  });

  test('guessItemMadeBy matches by words', () {
    expect(guessItemMadeBy(tvp, [item('TVP', ''), item('x', '')]), 'TVP');
    expect(
      guessItemMadeBy(tvp, [item('rehydrated basic TVP', '')]),
      'rehydrated basic TVP',
    );
    expect(guessItemMadeBy(tvp, [item('Tomato', '')]), isNull);
  });

  group('Planner shopping screen', () {
    final day = DateTime.now().toUtc().add(const Duration(days: 2));
    ItemSelectionCubit cubitFor(List<Recipe> recipes) => ItemSelectionCubit([
      for (final r in recipes) RecipePlan(recipe: r, cookingDate: day),
    ]);
    RecipePlan section(ItemSelectionCubit c, String name) =>
        c.state.plans.firstWhere((p) => p.recipe.name == name);

    test('has a section per recipe and leaves the replaced item unticked', () {
      final c = cubitFor([joe]);
      expect(c.state.plans.map((p) => p.recipe.name), [
        'Sloppy Joe',
        'TVP meatsauce',
        'Basic TVP',
      ]);
      expect(amounts(c.getResult()), amounts(allToBuy(joe)));
    });

    test('leftover sauce: unticking it also drops what goes in it', () {
      final c = cubitFor([joe]);
      c.remove(section(c, 'TVP meatsauce'));
      expect(amounts(c.getResult()), {'Buns': '2'});
      expect(c.state.isPlanSelected(section(c, 'Sloppy Joe')), isTrue);
      expect(c.state.isPlanSelected(section(c, 'TVP meatsauce')), isFalse);

      c.add(section(c, 'TVP meatsauce'));
      expect(c.getResult(), hasLength(4));
    });

    test('the same sauce in two meals is counted twice', () {
      final pasta = joe.copyWith(
        name: 'TVP pasta',
        items: [item('Pasta', '1')],
      );
      final other = Recipe(
        id: 4,
        name: pasta.name,
        items: pasta.items,
        linkedRecipes: pasta.linkedRecipes,
      );
      final c = cubitFor([joe, other]);
      expect(c.getResult().where((i) => i.name == 'Tomato'), hasLength(2));
      c.remove(section(c, 'TVP meatsauce'));
      expect(c.getResult().where((i) => i.name == 'Tomato'), hasLength(1));
    });

    test('a meal made only of recipes follows them', () {
      final meal = Recipe(
        id: 9,
        name: 'Meal',
        linkedRecipes: [LinkedRecipe(recipe: tvp)],
      );
      final c = cubitFor([meal]);
      expect(c.state.isPlanSelected(section(c, 'Meal')), isTrue);
      c.remove(section(c, 'Meal'));
      expect(c.state.isPlanSelected(section(c, 'Meal')), isFalse);
      expect(c.getResult(), isEmpty);
    });
  });

  test('Recipe page adds or skips linked ingredients', () {
    final cubit = RecipeCubit.forTesting(
      LocalOnlyTransactionHandler(),
      null,
      sauce,
      null,
    );
    expect(cubit.state.selectedItems, {'Tomato'});
    expect(amounts(cubit.state.itemsToAdd), {
      'Tomato': '4',
      'TVP': '½ cup',
      'Broth': '1 cup',
    });
    final section = cubit.state.linkedSections.single;
    cubit.linkedItemSelected(section, tvp.items.last);
    expect(amounts(cubit.state.itemsToAdd), {'Tomato': '4', 'TVP': '½ cup'});
    expect(cubit.state.isSectionSelected(section), isFalse);
    cubit.linkedSectionToggled(section);
    expect(cubit.state.itemsToAdd, hasLength(3));
    cubit.linkedSectionToggled(section);
    expect(amounts(cubit.state.itemsToAdd), {'Tomato': '4'});

    // Ticks survive scaling
    cubit.linkedItemSelected(section, tvp.items.first);
    cubit.setSelectedYields(8);
    expect(amounts(cubit.state.itemsToAdd), {'Tomato': '8', 'TVP': '1 cup'});
  });

  test('Unticking a linked recipe unticks the recipes inside it', () {
    final cubit = RecipeCubit.forTesting(
      LocalOnlyTransactionHandler(),
      null,
      joe,
      null,
    );
    expect(cubit.state.linkedSections, hasLength(2));
    cubit.linkedSectionToggled(cubit.state.linkedSections.first);
    expect(amounts(cubit.state.itemsToAdd), {'Buns': '2'});
  });

  test('suggestRecipeForLine finds the longest full name in the line', () {
    const dressing = Recipe(id: 1, name: 'Dressing');
    const caesar = Recipe(id: 2, name: 'Cashew Caesar Dressing');
    expect(
      suggestRecipeForLine('2 cups cashew caesar dressing', [dressing, caesar]),
      caesar,
    );
    expect(suggestRecipeForLine('2 cups cashews', [dressing, caesar]), isNull);
  });

  test('amountInLine reads the amount before the recipe name', () {
    const name = 'Cashew Caesar Dressing';
    expect(amountInLine('2 cups cashew Caesar dressing', name), '2 cups');
    expect(amountInLine('½ cup Cashew caesar dressing, cold', name), '½ cup');
    expect(
      amountInLine('1 1/2 cups cashew caesar dressing', name),
      '1 1/2 cups',
    );
    expect(amountInLine('cashew caesar dressing', name), '');
    expect(amountInLine('some cashew caesar dressing', name), '');
    expect(amountInLine('2 cups salsa', name), '');
  });

  group('Import review', () {
    const line = '2 cups basic TVP';
    const review = RecipeScraperLoadedState(
      recipe: Recipe(name: 'Chili'),
      items: {
        line: null,
        '1 onion': RecipeItem(name: 'Onion'),
      },
    );

    test('linking an unmatched line adds the ingredient', () {
      final saved = review
          .withLink(line, LinkedRecipe(recipe: tvp, batches: 2))
          .toRecipe();
      expect(saved.items.map((i) => i.name), ['Basic TVP', 'Onion']);
      expect(saved.items.first.originalText, line);
      expect(saved.links.single.itemName, 'Basic TVP');
      expect(saved.links.single.batches, 2);
    });

    test('an extra ingredient is saved, can be linked and removed', () {
      final added = review
          .withAdded(const RecipeItem(name: 'Lime', description: '1'))
          .withAdded(const RecipeItem(name: 'Salsa'));
      final [lime, salsa] = added.added.toList();
      expect(added.toRecipe().items.map((i) => i.name), [
        'Onion',
        'Lime',
        'Salsa',
      ]);
      // Editing it doesn't turn its key into a recipe line
      final edited = added.withEdited(lime, const RecipeItem(name: 'Lemon'));
      expect(edited.toRecipe().items[1].originalText, isNull);

      final linked = edited.withLink(salsa, LinkedRecipe(recipe: tvp));
      expect(linked.toRecipe().links.single.itemName, 'Salsa');
      final removed = linked.withoutAdded(salsa);
      expect(removed.toRecipe().links, isEmpty);
      expect(removed.toRecipe().items.map((i) => i.name), ['Onion', 'Lemon']);
      // A removed one's key isn't given to another that is still there
      final again = linked
          .withoutAdded(lime)
          .withAdded(const RecipeItem(name: 'Rice'));
      expect(again.toRecipe().items.map((i) => i.name), [
        'Onion',
        'Salsa',
        'Rice',
      ]);
    });

    test('two lines with the same ingredient keep both amounts', () {
      final saved = review
          .withEdited(
            '1 onion',
            const RecipeItem(name: 'Onion', description: '1', optional: true),
          )
          .withAdded(const RecipeItem(name: 'Onion', description: '1 cup'))
          .toRecipe();
      expect(saved.items.single.description, '1, 1 cup');
      expect(saved.items.single.optional, isFalse);
    });

    test('what the server read from a line is available for editing', () {
      const line = '1 onion, diced';
      final state = RecipeScraperLoadedState.fromScrape(
        RecipeScrape.fromJson({
          'recipe': {'id': null, 'name': 'Chili', 'description': ''},
          'items': {line: null},
          'ingredient_details': {
            line: {'name': 'onion', 'amount': '1', 'prep': 'diced'},
          },
        }),
      );
      expect(state.parsed[line], (name: 'onion', amount: '1'));
      expect(
        state.withDetails(line, const RecipeItem(name: 'Onion')).prep,
        'diced',
      );

      // A prep note cleared on the edit screen stays cleared when saved
      final saved = state
          .withEdited(line, const RecipeItem(name: 'Onion'))
          .toRecipe()
          .items
          .single;
      expect(saved.prep, isNull);
      expect(saved.originalText, line);
    });

    test('the link follows a changed item and goes with a removed one', () {
      final linked = review.withLink('1 onion', LinkedRecipe(recipe: tvp));
      final renamed = linked.copyWith(
        items: {
          ...linked.items,
          '1 onion': const RecipeItem(name: 'Shallot'),
        },
      );
      expect(renamed.toRecipe().links.single.itemName, 'Shallot');
      final removed = linked.copyWith(
        items: {...linked.items, '1 onion': null},
      );
      expect(removed.toRecipe().linkedRecipes, isNull);
      expect(linked.withLink('1 onion', null).toRecipe().linkedRecipes, isNull);
    });
  });

  test('A new meal shops for its parts and items', () {
    final meal = mealRecipe(
      ' Sloppy joes ',
      [LinkedRecipe(recipe: sauce)],
      const [ItemWithDescription(name: 'Buns', description: '4')],
    );
    expect(meal.name, 'Sloppy joes');
    expect(meal.yields, 4);
    expect(amounts(allToBuy(meal)), {
      'Buns': '4',
      'Tomato': '4',
      'TVP': '½ cup',
      'Broth': '1 cup',
    });
  });
}
