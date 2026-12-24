import 'package:collection/collection.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:fraction/fraction.dart';
import 'package:kitchenowl/app.dart';
import 'package:kitchenowl/enums/update_enum.dart';
import 'package:kitchenowl/models/household.dart';
import 'package:kitchenowl/models/item.dart';
import 'package:kitchenowl/models/linked_recipe.dart';
import 'package:kitchenowl/models/planner.dart';
import 'package:kitchenowl/models/recipe.dart';
import 'package:kitchenowl/models/shoppinglist.dart';
import 'package:kitchenowl/services/api/api_service.dart';
import 'package:kitchenowl/services/transaction_handler.dart';
import 'package:kitchenowl/services/transactions/household.dart';
import 'package:kitchenowl/services/transactions/planner.dart';
import 'package:kitchenowl/services/transactions/recipe.dart';
import 'package:kitchenowl/services/transactions/shoppinglist.dart';

class RecipeCubit extends Cubit<RecipeState> {
  final TransactionHandler _transactionHandler;

  RecipeCubit(Household? household, Recipe recipe, int? selectedYields)
      : this.forTesting(TransactionHandler.getInstance(), household, recipe,
            selectedYields);

  RecipeCubit.forTesting(TransactionHandler transactionHandler,
      Household? household, Recipe recipe, int? selectedYields)
      : _transactionHandler = transactionHandler,
        super(RecipeState(
          recipe: recipe,
          selectedYields: selectedYields,
          household: household,
        )) {
    refresh();
  }

  void itemSelected(RecipeItem item) {
    final Set<String> selectedItems = Set.from(state.selectedItems);
    if (!selectedItems.remove(item.name)) {
      selectedItems.add(item.name);
    }
    emit(state.copyWith(selectedItems: selectedItems));
  }

  /// KitchenOwlPlus: tick or untick one ingredient of a linked recipe.
  void linkedItemSelected(LinkedRecipePlan section, RecipeItem item) {
    final names = Set.of(state.linkedSelection[section.key] ?? const <String>{});
    if (!names.remove(item.name)) names.add(item.name);
    emit(state.copyWith(
        linkedSelection: {...state.linkedSelection, section.key: names}));
  }

  /// KitchenOwlPlus: tick or untick a linked recipe and those inside it.
  void linkedSectionToggled(LinkedRecipePlan section) {
    final select = !state.isSectionSelected(section);
    emit(state.copyWith(linkedSelection: {
      ...state.linkedSelection,
      for (final s in state.linkedSections)
        if (s == section || section.isAbove(s))
          s.key: select
              ? s.recipe.ownItemsToBuy.map((i) => i.name).toSet()
              : const <String>{},
    }));
  }

  void setSelectedYields(int selectedYields) {
    emit(state.copyWith(
      selectedYields: selectedYields,
      halfServing: false,
    ));
  }

  /// KitchenOwlPlus: scale the recipe to half a serving.
  void setHalfServing() {
    emit(state.copyWith(halfServing: true));
  }

  void setUpdateState(UpdateEnum updateState) {
    emit(state.copyWith(updateState: updateState));
  }

  Future<void> refresh() async {
    final recipeFuture = _transactionHandler
        .runTransaction(TransactionRecipeGetRecipe(recipe: state.recipe));
    Future<List<ShoppingList>>? shoppingLists;
    Future<Household?>? household;
    if (state.household != null) {
      shoppingLists = _transactionHandler.runTransaction(
        TransactionShoppingListGet(household: state.household!),
        forceOffline: true,
      );
      household = _transactionHandler.runTransaction(
        TransactionHouseholdGet(household: state.household!),
      );
    }
    final (recipe, statusCode) = await recipeFuture;
    if (recipe == null) {
      emit(RecipeErrorState(recipe: state.recipe));
      return;
    }

    Recipe? inHouseholdRecipe;
    if (state.household != null && recipe.householdId != state.household!.id) {
      final allRecipes = await TransactionHandler.getInstance().runTransaction(
        TransactionRecipeGetRecipes(household: state.household!),
        forceOffline: true,
      );
      inHouseholdRecipe = allRecipes.firstWhereOrNull((r) {
        if (r.source.trim().isEmpty) return false;
        final match = RegExp(
                """(kitchenowl:\/\/|${App.currentServer})\/recipe\/${recipe.id}""")
            .matchAsPrefix(r.source.trim());

        return match != null;
      });
    }

    emit(RecipeState(
      recipe: recipe,
      updateState: state.updateState,
      selectedYields: state.selectedYields ?? recipe.yields,
      shoppingLists: shoppingLists != null ? await shoppingLists : const [],
      household: (await household) ?? state.household,
      inHouseholdRecipe: inHouseholdRecipe,
      // KitchenOwlPlus: keep a "½ serving" selection across refreshes
    ).copyWith(halfServing: state.halfServing));
  }

  Future<void> addItemsToList([ShoppingList? shoppingList]) async {
    shoppingList ??= state.household?.defaultShoppingList;
    if (shoppingList != null) {
      await _transactionHandler
          .runTransaction(TransactionShoppingListAddRecipeItems(
        household: state.household!,
        shoppinglist: shoppingList,
        items: state.itemsToAdd,
      ));
      emit(state.copyWith(
        selectedItems: {},
        linkedSelection: {},
      ));
    }
  }

  Future<void> addRecipeToPlanner(
      {DateTime? cookingDate, bool updateOnAdd = false}) async {
    if (state.household != null) {
      await _transactionHandler.runTransaction(TransactionPlannerAddRecipe(
        household: state.household!,
        recipePlan: RecipePlan(
          recipe: state.recipe,
          cookingDate: cookingDate,
          // KitchenOwlPlus: planner servings are whole numbers for now, so
          // half a serving is planned as 1.
          yields: state.halfServing
              ? 1
              : state.selectedYields != null &&
                      state.recipe.yields != state.selectedYields &&
                      state.selectedYields! > 0
                  ? state.selectedYields
                  : null,
        ),
      ));
      if (updateOnAdd) setUpdateState(UpdateEnum.updated);
    }
  }

  Future<Recipe?> addRecipeToHousehold() async {
    if (state.household != null) {
      final res = await ApiService.getInstance().addRecipe(
        state.household!,
        state.recipe.copyWith(
          source: "kitchenowl:///recipe/${state.recipe.id}",
          visibility: RecipeVisibility.private,
          // KitchenOwlPlus: they belong to the other household
          linkedRecipes: const [],
        ),
      );
      if (res != null) setUpdateState(UpdateEnum.updated);
      return res;
    }
    return null;
  }
}

final class RecipeState extends Equatable {
  final Set<String> selectedItems;

  /// KitchenOwlPlus: ticked ingredient names per linked recipe
  /// ([LinkedRecipePlan.key]).
  final Map<String, Set<String>> linkedSelection;
  final Recipe recipe;
  final Recipe dynamicRecipe;
  final int? selectedYields;

  /// KitchenOwlPlus: true when "½" servings is selected (overrides selectedYields).
  final bool halfServing;
  final UpdateEnum updateState;
  final List<ShoppingList> shoppingLists;
  final Household? household;
  final Recipe? inHouseholdRecipe;

  RecipeState.custom({
    required this.recipe,
    required this.selectedItems,
    this.linkedSelection = const {},
    this.selectedYields = 0,
    this.halfServing = false,
    this.updateState = UpdateEnum.unchanged,
    this.shoppingLists = const [],
    this.household,
    this.inHouseholdRecipe,
  }) : dynamicRecipe =
            recipe.withScale(scaleFactorFor(recipe, selectedYields, halfServing));

  RecipeState({
    required this.recipe,
    this.updateState = UpdateEnum.unchanged,
    int? selectedYields,
    this.shoppingLists = const [],
    this.household,
    this.inHouseholdRecipe,
  })  : selectedYields = selectedYields,
        halfServing = false,
        dynamicRecipe =
            recipe.withScale(scaleFactorFor(recipe, selectedYields, false)),
        // KitchenOwlPlus: ingredients made by a linked recipe aren't bought
        selectedItems = recipe.ownItemsToBuy.map((e) => e.name).toSet(),
        linkedSelection = {
          for (final s in _sectionsOf(recipe))
            s.key: s.optional
                ? const <String>{}
                : s.recipe.ownItemsToBuy.map((i) => i.name).toSet(),
        };

  static List<LinkedRecipePlan> _sectionsOf(Recipe recipe) =>
      RecipePlan(recipe: recipe)
          .withLinkedPlans()
          .whereType<LinkedRecipePlan>()
          .toList();

  /// KitchenOwlPlus: every recipe inside this one, with scaled amounts.
  List<LinkedRecipePlan> get linkedSections => _sectionsOf(dynamicRecipe);

  /// KitchenOwlPlus: whether everything to buy for [section] is ticked.
  bool isSectionSelected(LinkedRecipePlan section) {
    final own = section.recipe.ownItemsToBuy;
    final names = linkedSelection[section.key] ?? const <String>{};
    if (own.isNotEmpty) return own.every((i) => names.contains(i.name));
    return linkedSections.any((s) =>
        section.isAbove(s) && (linkedSelection[s.key]?.isNotEmpty ?? false));
  }

  /// KitchenOwlPlus: the ticked ingredients, linked recipes included.
  List<RecipeItem> get itemsToAdd => [
        ...dynamicRecipe.items.where((i) => selectedItems.contains(i.name)),
        for (final s in linkedSections)
          ...s.recipe.items.where(
              (i) => linkedSelection[s.key]?.contains(i.name) ?? false),
      ];

  RecipeState copyWith({
    Recipe? recipe,
    Set<String>? selectedItems,
    Map<String, Set<String>>? linkedSelection,
    int? selectedYields,
    bool? halfServing,
    UpdateEnum? updateState,
    List<ShoppingList>? shoppingLists,
    Household? household,
    Recipe? inHouseholdRecipe,
  }) =>
      RecipeState.custom(
        recipe: recipe ?? this.recipe,
        selectedItems: selectedItems ?? this.selectedItems,
        linkedSelection: linkedSelection ?? this.linkedSelection,
        selectedYields: selectedYields ?? this.selectedYields,
        halfServing: halfServing ?? this.halfServing,
        shoppingLists: shoppingLists ?? this.shoppingLists,
        updateState: updateState ?? this.updateState,
        household: household ?? this.household,
        inHouseholdRecipe: inHouseholdRecipe ?? this.inHouseholdRecipe,
      );

  @override
  List<Object?> get props => [
        recipe,
        selectedItems,
        linkedSelection,
        selectedYields,
        halfServing,
        dynamicRecipe,
        shoppingLists,
        updateState,
        household,
        inHouseholdRecipe,
      ];

  /// KitchenOwlPlus: factor from the recipe's servings to the selected ones,
  /// or null when unscaled. Used for ingredients, markdown and cooking mode.
  Fraction? get scaleFactor =>
      scaleFactorFor(recipe, selectedYields, halfServing);

  static Fraction? scaleFactorFor(
      Recipe recipe, int? selectedYields, bool halfServing) {
    final base = recipe.baseYields;
    if (halfServing) return Fraction(1, 2 * base);
    if (selectedYields == null || selectedYields <= 0) return null;
    if (selectedYields == base) return null;
    return Fraction(selectedYields, base);
  }

  bool get isOwningHousehold =>
      household != null && recipe.householdId == household!.id;
}

final class RecipeErrorState extends RecipeState {
  RecipeErrorState({required super.recipe});
}
