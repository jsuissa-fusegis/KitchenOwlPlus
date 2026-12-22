// KitchenOwlPlus: meal plan API (moves, notes, calendar feed). Online only.
import 'dart:convert';

import 'package:kitchenowl/models/household.dart';
import 'package:kitchenowl/models/meal_plan.dart';
import 'package:kitchenowl/models/planner.dart';
import 'package:kitchenowl/services/api/api_service.dart';

/// Leave a field unchanged in an update.
const unchanged = Object();

extension MealPlanApi on ApiService {
  static const baseRoute = '/planner';

  String _planDay(RecipePlan plan) =>
      plan.isWithoutPlannedDay || plan.cookingDate == null
          ? ''
          : isoDay(plan.cookingDate!);

  /// Move a planned recipe and/or change its meal or servings. Pass
  /// [unchanged] for fields to keep; null [newDay] = not scheduled.
  /// Returns the HTTP status (200 = done; 400 = the recipe is already
  /// planned on that day).
  Future<int> updateRecipePlan(
    Household household,
    RecipePlan plan, {
    Object? newDay = unchanged,
    Object? meal = unchanged,
    Object? servings = unchanged,
  }) async {
    final day = _planDay(plan);
    final body = <String, dynamic>{'date': day.isEmpty ? null : day};
    if (newDay != unchanged) {
      body['new_date'] = newDay == null ? null : isoDay(newDay as DateTime);
    }
    if (meal != unchanged) body['meal'] = (meal as MealSlot?)?.name;
    if (servings != unchanged) body['servings'] = servings;
    final res = await post(
      '${householdPath(household)}$baseRoute/recipe/${plan.recipe.id}/plan',
      jsonEncode(body),
    );
    return res.statusCode;
  }

  Future<List<PlannerNote>?> getPlannerNotes(Household household) async {
    final res = await get('${householdPath(household)}$baseRoute/notes');
    if (res.statusCode != 200) return null;
    return List.from(jsonDecode(res.body))
        .map((e) => PlannerNote.fromJson(e))
        .toList();
  }

  Map<String, dynamic> _noteBody({
    Object? title = unchanged,
    Object? day = unchanged,
    Object? meal = unchanged,
    Object? items = unchanged,
  }) =>
      {
        if (title != unchanged) 'title': title,
        if (day != unchanged)
          'date': day == null ? null : isoDay(day as DateTime),
        if (meal != unchanged) 'meal': (meal as MealSlot?)?.name,
        if (items != unchanged)
          'items': (items as List<ItemWithDescriptionLike>)
              .map((i) => {'name': i.name, 'description': i.description})
              .toList(),
      };

  Future<PlannerNote?> addPlannerNote(
    Household household, {
    required String title,
    DateTime? day,
    MealSlot? meal,
    List<ItemWithDescriptionLike> items = const [],
  }) async {
    final res = await post(
      '${householdPath(household)}$baseRoute/notes',
      jsonEncode(_noteBody(title: title, day: day, meal: meal, items: items)),
    );
    if (res.statusCode != 200) return null;
    return PlannerNote.fromJson(jsonDecode(res.body));
  }

  Future<PlannerNote?> updatePlannerNote(
    Household household,
    int noteId, {
    Object? title = unchanged,
    Object? day = unchanged,
    Object? meal = unchanged,
    Object? items = unchanged,
  }) async {
    final res = await post(
      '${householdPath(household)}$baseRoute/notes/$noteId',
      jsonEncode(_noteBody(title: title, day: day, meal: meal, items: items)),
    );
    if (res.statusCode != 200) return null;
    return PlannerNote.fromJson(jsonDecode(res.body));
  }

  Future<bool> deletePlannerNote(Household household, int noteId) async {
    final res =
        await delete('${householdPath(household)}$baseRoute/notes/$noteId');
    return res.statusCode == 200;
  }

  Future<CalendarFeedStatus?> getCalendarFeed(Household household) async {
    final res = await get('${householdPath(household)}$baseRoute/calendar');
    if (res.statusCode != 200) return null;
    return CalendarFeedStatus.fromJson(jsonDecode(res.body));
  }

  /// Set the secret iCal address and/or keywords; the server syncs right
  /// away. Returns (status, HTTP status code); 400 = unusable address.
  Future<(CalendarFeedStatus?, int)> setCalendarFeed(
    Household household, {
    String? url,
    List<String>? keywords,
  }) async {
    final res = await post(
      '${householdPath(household)}$baseRoute/calendar',
      jsonEncode({
        if (url != null && url.isNotEmpty) 'url': url,
        if (keywords != null) 'keywords': keywords,
      }),
    );
    if (res.statusCode == 200) {
      return (CalendarFeedStatus.fromJson(jsonDecode(res.body)), 200);
    }
    return (null, res.statusCode);
  }

  Future<CalendarFeedStatus?> deleteCalendarFeed(Household household) async {
    final res = await delete('${householdPath(household)}$baseRoute/calendar');
    if (res.statusCode != 200) return null;
    return CalendarFeedStatus.fromJson(jsonDecode(res.body));
  }

  Future<CalendarFeedStatus?> syncCalendarFeed(Household household) async {
    final res =
        await post('${householdPath(household)}$baseRoute/calendar/sync', '{}');
    if (res.statusCode != 200) return null;
    return CalendarFeedStatus.fromJson(jsonDecode(res.body));
  }
}

/// Anything with a name and description (ItemWithDescription, RecipeItem).
typedef ItemWithDescriptionLike = ({String name, String description});
