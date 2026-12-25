import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenowl/cubits/recipe_add_update_cubit.dart';
import 'package:kitchenowl/models/household.dart';
import 'package:kitchenowl/models/item.dart';
import 'package:kitchenowl/models/linked_recipe.dart';
import 'package:kitchenowl/models/recipe.dart';

/// Without loading the household's tags.
class _Cubit extends AddUpdateRecipeCubit {
  _Cubit(Recipe recipe) : super(const Household(id: 1), recipe);

  @override
  Future<void> getTags() async {}
}

void main() {
  const onion = RecipeItem(id: 1, name: 'Onion', description: '1');
  const garlic = RecipeItem(id: 2, name: 'Garlic', description: '2 cloves');
  const shallot = RecipeItem(id: 3, name: 'Shallot', description: '1');
  _Cubit cubit(String steps) => _Cubit(
    Recipe(
      id: 1,
      name: 'Soup',
      description: steps,
      items: const [onion, garlic],
      linkedRecipes: const [
        LinkedRecipe(recipe: Recipe(id: 9), itemName: 'Onion'),
      ],
    ),
  );

  test('replacing an ingredient keeps its tags and link', () {
    final c = cubit('Fry @onion{1}, add @garlic.')..replaceItem(onion, shallot);
    expect(c.state.items, [shallot, garlic]);
    expect(c.state.description, 'Fry @shallot{1}, add @garlic.');
    expect(c.state.linkedRecipes!.single.itemName, 'Shallot');
    expect(c.state.hasChanges, isTrue);
    c.undo(); // everything at once
    expect(c.state.items, [onion, garlic]);
    expect(c.state.description, 'Fry @onion{1}, add @garlic.');
  });

  test('replacing by one that is already there adds up the amounts', () {
    final c = cubit('')..replaceItem(onion, garlic.copyWith(description: '1'));
    expect(c.state.items.single.name, 'Garlic');
    expect(c.state.items.single.description, '2 cloves, 1');
  });

  test('a removed ingredient leaves plain words', () {
    final c = cubit('Fry @onion and @garlic.')..removeItem(onion);
    expect(c.state.items, [garlic]);
    expect(c.state.description, 'Fry onion and @garlic.');
  });

  test('an added ingredient is tagged if the steps have tags', () {
    final tagged = cubit('Fry @onion and shallots.')..addItem(shallot);
    expect(tagged.state.description, 'Fry @onion and @shallot.');
    final plain = cubit('Fry onion and shallots.')..addItem(shallot);
    expect(plain.state.description, 'Fry onion and shallots.');
    // The button finds it, though it wasn't there when editing started
    expect(plain.state.canMatchIngredients(), isTrue);
    plain.detectIngridientsInDescription();
    expect(plain.state.description, 'Fry @onion and @shallot.');
    expect(plain.state.canMatchIngredients(), isFalse);
  });
}
