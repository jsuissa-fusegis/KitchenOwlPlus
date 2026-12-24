// KitchenOwlPlus: recipes that contain other recipes.
import 'package:collection/collection.dart';
import 'package:equatable/equatable.dart';
import 'package:fraction/fraction.dart';
import 'package:kitchenowl/models/item.dart';
import 'package:kitchenowl/models/planner.dart';
import 'package:kitchenowl/models/recipe.dart';

bool _sameName(String a, String b) =>
    a.trim().toLowerCase() == b.trim().toLowerCase();

/// A recipe inside another one: "make [batches] of [recipe]", optionally in
/// place of the ingredient [itemName] ("rehydrated TVP").
class LinkedRecipe extends Equatable {
  /// The linked recipe as saved (unscaled), including its own links.
  final Recipe recipe;
  final double batches;
  final String? itemName;

  const LinkedRecipe({required this.recipe, this.batches = 1, this.itemName});

  /// Null for entries without the nested recipe (e.g. our own [toJson]).
  static LinkedRecipe? fromJson(dynamic map) =>
      map is Map<String, dynamic> && map['recipe'] is Map<String, dynamic>
      ? LinkedRecipe(
          recipe: Recipe.fromJson(map['recipe']),
          batches: (map['batches'] as num?)?.toDouble() ?? 1,
          itemName: map['item_name'],
        )
      : null;

  /// Null when [json] doesn't say (older server, public recipe): "unknown"
  /// must not be saved back as "no links".
  static List<LinkedRecipe>? listFromJson(dynamic json) {
    if (json is! List) return null;
    final links = json.map(fromJson).nonNulls.toList();
    return links.isEmpty && json.isNotEmpty ? null : links;
  }

  LinkedRecipe withFactor(Fraction factor) => LinkedRecipe(
    recipe: recipe,
    batches: batches * factor.toDouble(),
    itemName: itemName,
  );

  /// The linked recipe with amounts (and its own links) for [batches].
  Recipe get scaledRecipe => recipe.withScale(Fraction.fromDouble(batches));

  Map<String, dynamic> toJson() => {
    "recipe_id": recipe.id,
    "batches": batches,
    "item_name": itemName,
  };

  Map<String, dynamic> toJsonWithId() =>
      toJson()..addAll({"recipe": recipe.toJsonWithId()});

  @override
  List<Object?> get props => [recipe, batches, itemName];
}

extension RecipeLinks on Recipe {
  List<LinkedRecipe> get links => linkedRecipes ?? const [];

  /// True when a linked recipe makes [item], so it needn't be bought.
  bool isMadeByLink(RecipeItem item) =>
      links.any((l) => l.itemName != null && _sameName(l.itemName!, item.name));

  /// Required ingredients to buy for this recipe itself.
  List<RecipeItem> get ownItemsToBuy =>
      mandatoryItems.where((i) => !isMadeByLink(i)).toList();

  /// A link that only makes an optional ingredient is optional too.
  bool isOptionalLink(LinkedRecipe link) =>
      link.itemName != null &&
      optionalItems.any((i) => _sameName(i.name, link.itemName!));

  /// Names of all recipes to make before this one, in cooking order.
  List<String> get makeFirst => {
    for (final link in links) ...[...link.recipe.makeFirst, link.recipe.name],
  }.toList();

  /// Whether this is recipe [id] or has it anywhere inside.
  bool containsRecipe(int id) =>
      this.id == id || links.any((l) => l.recipe.containsRecipe(id));
}

Set<String> _words(String s) => s
    .toLowerCase()
    .split(RegExp(r'[^\p{L}\p{N}]+', unicode: true))
    .where((w) => w.isNotEmpty)
    .toSet();

/// The recipe whose whole name occurs in an ingredient [line] ("2 cups cashew
/// Caesar dressing" -> "Cashew Caesar Dressing"); the longest name wins.
Recipe? suggestRecipeForLine(String line, Iterable<Recipe> recipes) {
  final inLine = _words(line);
  Recipe? best;
  var bestLength = 0;
  for (final recipe in recipes) {
    final name = _words(recipe.name);
    if (name.length > bestLength && inLine.containsAll(name)) {
      best = recipe;
      bestLength = name.length;
    }
  }
  return best;
}

/// The amount in an ingredient [line], read as what stands before the recipe's
/// [name]: "2 cups" in "2 cups cashew Caesar dressing". Empty when the line
/// doesn't start with a number or doesn't contain the name.
String amountInLine(String line, String name) {
  final nameWords = _words(name);
  final words = line.trim().split(RegExp(r'\s+'));
  final start = words.indexWhere((w) => _words(w).any(nameWords.contains));
  if (start < 1 || !RegExp(r'^[\d¼½¾⅓⅔⅛⅜⅝⅞]').hasMatch(words.first)) return '';
  return words.take(start).join(' ');
}

/// The ingredient of [items] that [linked] most likely makes, by name:
/// "rehydrated basic TVP" for the recipe "Basic TVP". Null if none fits.
String? guessItemMadeBy(Recipe linked, List<RecipeItem> items) {
  final name = _words(linked.name);
  return items.firstWhereOrNull((i) {
    final item = _words(i.name);
    return item.isNotEmpty &&
        name.isNotEmpty &&
        (item.containsAll(name) || name.containsAll(item));
  })?.name;
}

/// A linked recipe as its own section on the planner's shopping screen.
/// [recipe] is already scaled.
class LinkedRecipePlan extends RecipePlan {
  /// Recipe ids from the planned recipe down to this one.
  final List<int?> path;
  final String parentName;
  final double batches;

  /// Not ticked by default.
  final bool optional;

  /// Identifies this section within its planned recipe, at any scale.
  String get key => path.join('/');

  LinkedRecipePlan({
    required super.recipe,
    super.cookingDate,
    required this.path,
    required this.parentName,
    required this.batches,
    this.optional = false,
  });

  @override
  List<Object?> get props => [
    ...super.props,
    path,
    parentName,
    batches,
    optional,
  ];
}

extension RecipePlanLinks on RecipePlan {
  List<int?> get _path {
    final self = this;
    return self is LinkedRecipePlan ? self.path : [recipe.id];
  }

  /// This plan followed by one section per recipe inside it.
  List<RecipePlan> withLinkedPlans() {
    final self = this;
    final scaled = recipeWithYields;
    return [
      self,
      for (final link in scaled.links)
        ...LinkedRecipePlan(
          recipe: link.scaledRecipe,
          cookingDate: cookingDate,
          path: [..._path, link.recipe.id],
          parentName: recipe.name,
          batches: link.batches,
          optional:
              scaled.isOptionalLink(link) ||
              (self is LinkedRecipePlan && self.optional),
        ).withLinkedPlans(),
    ];
  }

  /// Whether [other] is a recipe somewhere inside this plan.
  bool isAbove(RecipePlan other) {
    if (other is! LinkedRecipePlan || other.cookingDate != cookingDate) {
      return false;
    }
    final path = _path;
    return other.path.length > path.length &&
        const ListEquality<int?>().equals(
          other.path.sublist(0, path.length),
          path,
        );
  }
}
