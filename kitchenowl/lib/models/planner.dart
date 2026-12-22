import 'package:fraction/fraction.dart';
import 'package:kitchenowl/models/meal_plan.dart';
import 'package:kitchenowl/models/model.dart';
import 'package:kitchenowl/models/recipe.dart';

class RecipePlan extends Model {
  final Recipe recipe;
  final DateTime? cookingDate;
  final int? yields;

  /// KitchenOwlPlus: meal slot (null = any time) and fractional servings.
  final MealSlot? meal;
  final double? servings;

  RecipePlan({
    required this.recipe,
    this.cookingDate,
    this.yields,
    this.meal,
    this.servings,
  });

  factory RecipePlan.fromJson(Map<String, dynamic> map) {
    final date =
        DateTime.fromMillisecondsSinceEpoch(map["cooking_date"], isUtc: true);
    return RecipePlan(
      recipe: Recipe.fromJson(map['recipe']),
      cookingDate: DateTime.utc(date.year, date.month, date.day),
      yields: map['yields'],
      meal: MealSlot.fromJson(map['meal']),
      servings: (map['servings'] as num?)?.toDouble(),
    );
  }

  Recipe get recipeWithYields {
    // KitchenOwlPlus: fractional servings (e.g. ½) win over whole yields
    if (servings != null && servings! > 0) {
      return recipe.withScale(
          Fraction.fromDouble(servings!) / Fraction(recipe.baseYields));
    }
    if (yields == null || yields! <= 0) return recipe;
    return recipe.withYields(yields!);
  }

  /// Servings to show: fractional servings, else yields.
  double? get displayServings =>
      servings ?? (yields != null && yields! > 0 ? yields!.toDouble() : null);

  @override
  List<Object?> get props => [recipe, cookingDate, yields, meal, servings];

  @override
  Map<String, dynamic> toJson() => {
        "recipe_id": recipe.id,
        if (cookingDate != null)
          "cooking_date": cookingDate?.millisecondsSinceEpoch,
        if (yields != null) "yields": yields,
        if (meal != null) "meal": meal!.name,
        if (servings != null) "servings": servings,
      };

  @override
  Map<String, dynamic> toJsonWithId() => toJson()
    ..addAll({
      "recipe": recipe.toJson(),
    });

  bool get isWithoutPlannedDay =>
      cookingDate == null ||
      (cookingDate != null && cookingDate!.millisecondsSinceEpoch < 0);
}
