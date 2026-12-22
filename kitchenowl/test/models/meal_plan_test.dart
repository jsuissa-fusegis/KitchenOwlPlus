// KitchenOwlPlus: meal plan calendar models.
import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenowl/cubits/meal_plan_cubit.dart';
import 'package:kitchenowl/models/item.dart';
import 'package:kitchenowl/models/meal_plan.dart';
import 'package:kitchenowl/models/planner.dart';
import 'package:kitchenowl/models/recipe.dart';
import 'package:kitchenowl/widgets/meal_plan/meal_plan_dialogs.dart';

const soup = Recipe(
    id: 1,
    name: "Soup",
    yields: 2,
    items: [RecipeItem(name: "Onion", description: "1")]);
const pasta = Recipe(id: 2, name: "Pasta", items: []);

RecipePlan plan(Recipe r, DateTime? day, {MealSlot? meal}) => RecipePlan(
      recipe: r,
      cookingDate: day == null ? null : DateTime.utc(day.year, day.month, day.day),
      meal: meal,
    );

void main() {
  test("weeks start on Sunday", () {
    // 2027-01-06 is a Wednesday
    expect(weekStartOf(DateTime(2027, 1, 6, 15)), DateTime(2027, 1, 3));
    expect(weekStartOf(DateTime(2027, 1, 3)), DateTime(2027, 1, 3)); // Sunday
    expect(weekStartOf(DateTime(2027, 1, 9)), DateTime(2027, 1, 3)); // Saturday
    expect(
      MealPlanState(weekStart: DateTime(2027, 1, 3)).days.last,
      DateTime(2027, 1, 9),
    );
  });

  test("isoDay pads", () {
    expect(isoDay(DateTime(2027, 1, 5)), "2027-01-05");
  });

  test("RecipePlan reads meal and servings; ½ scales the items", () {
    final p = RecipePlan.fromJson({
      "recipe": {"id": 1, "name": "Soup", "description": "", "yields": 2,
        "items": [{"id": 3, "name": "Onion", "description": "1", "optional": false}]},
      "cooking_date": DateTime.utc(2027, 1, 5).millisecondsSinceEpoch,
      "yields": 1,
      "meal": "dinner",
      "servings": 0.5,
    });
    expect(p.meal, MealSlot.dinner);
    expect(p.servings, 0.5);
    expect(p.displayServings, 0.5);
    // 1 onion for 2 servings -> 1/4 onion for half a serving
    expect(p.recipeWithYields.items.single.description, "¼");
    expect(p.toJson()["meal"], "dinner");
    expect(p.toJson()["servings"], 0.5);
  });

  test("RecipePlan without new fields (older servers)", () {
    final p = RecipePlan.fromJson({
      "recipe": {"id": 1, "name": "Soup", "description": ""},
      "cooking_date": DateTime.utc(2027, 1, 5).millisecondsSinceEpoch,
      "yields": 3,
    });
    expect(p.meal, isNull);
    expect(p.displayServings, 3);
    expect(p.toJson().containsKey("meal"), isFalse);
  });

  test("PlannerNote parses and becomes a pseudo plan for the shopping list", () {
    final note = PlannerNote.fromJson({
      "id": 7,
      "title": "Bagel",
      "date": "2027-01-05",
      "meal": "breakfast",
      "source_uid": null,
      "items": [{"id": 1, "name": "bagels", "description": "2x"}],
    });
    expect(note.date, DateTime(2027, 1, 5));
    expect(note.fromCalendar, isFalse);
    final p = note.toRecipePlan();
    expect(p.recipe.name, "Bagel");
    expect(p.recipe.items.single.name, "bagels");
    expect(p.recipe.items.single.description, "2x");
    expect(p.recipeWithYields.mandatoryItems.single.description, "2x");
  });

  test("entries are grouped by day and ordered by meal", () {
    final day = DateTime(2027, 1, 5);
    final state = MealPlanState(
      weekStart: DateTime(2027, 1, 3),
      notes: [
        PlannerNote(id: 1, title: "Eat out", date: day, meal: MealSlot.dinner,
            sourceUid: "x/2027-01-05"),
        const PlannerNote(id: 2, title: "Bagel", meal: MealSlot.breakfast),
      ],
    );
    final plans = [
      plan(soup, day, meal: MealSlot.lunch),
      plan(pasta, day),
      plan(soup, null),
    ];
    expect(state.entriesOn(day, plans).map((e) => e.title),
        ["Pasta", "Soup", "Eat out"]);
    expect(state.entriesOn(null, plans).map((e) => e.title), ["Soup", "Bagel"]);
    expect(state.entriesOn(DateTime(2027, 1, 6), plans), isEmpty);
  });

  test("formatServings", () {
    expect(formatServings(0.5), "½");
    expect(formatServings(1), "1");
    expect(formatServings(2.5), "2½");
    expect(formatServings(4), "4");
  });
}
