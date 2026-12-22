import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenowl/cubits/recipe_cubit.dart';
import 'package:kitchenowl/models/item.dart';
import 'package:kitchenowl/models/recipe.dart';

import 'local_only_transaction_handler.dart';

const flour = RecipeItem(name: "Flour");
const salt = RecipeItem(name: "Salt");
const recipe = Recipe(
    id: 100,
    name: "foo",
    description: "The desc",
    items: [flour, salt],
    yields: 1);

RecipeCubit createSampleCubit() =>
    RecipeCubit.forTesting(LocalOnlyTransactionHandler(), null, recipe, 1);

void main() {
  test("Item selection works", () {
    final cubit = createSampleCubit();
    final allItems = recipe.mandatoryItems.map((e) => e.name).toSet();

    expect(cubit.state.selectedItems, allItems);

    cubit.itemSelected(flour);
    expect(cubit.state.selectedItems, {salt.name});

    cubit.itemSelected(flour);
    expect(cubit.state.selectedItems, allItems);

    cubit.itemSelected(flour);
    cubit.itemSelected(salt);
    expect(cubit.state.selectedItems, isEmpty);
  });

  test("Changing the yield works", () {
    final cubit = createSampleCubit();
    expect(cubit.state.selectedYields, 1);

    cubit.setSelectedYields(4);
    expect(cubit.state.selectedYields, 4);
  });

  test("Half a serving scales the items and stepping up clears it", () {
    const cubit2Recipe = Recipe(
        name: "bar",
        items: [RecipeItem(name: "Onion", description: "1 medium")],
        yields: 2);
    final cubit =
        RecipeCubit.forTesting(LocalOnlyTransactionHandler(), null, cubit2Recipe, 2);

    cubit.setHalfServing();
    expect(cubit.state.halfServing, isTrue);
    // 1 medium for 2 servings -> 1/4 medium for half a serving
    expect(cubit.state.dynamicRecipe.items.single.description, "¼ medium");

    cubit.setSelectedYields(1);
    expect(cubit.state.halfServing, isFalse);
    expect(cubit.state.dynamicRecipe.items.single.description, "½ medium");
  });

  test("A recipe without servings can be halved", () {
    const noServings = Recipe(
        name: "baz", items: [RecipeItem(name: "Apple", description: "1")]);
    final cubit =
        RecipeCubit.forTesting(LocalOnlyTransactionHandler(), null, noServings, null);

    expect(cubit.state.scaleFactor, isNull);
    cubit.setHalfServing();
    expect(cubit.state.dynamicRecipe.items.single.description, "½");
  });
}
