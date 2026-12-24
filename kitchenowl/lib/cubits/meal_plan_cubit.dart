// KitchenOwlPlus: week calendar state for the meal planner.
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:kitchenowl/cubits/planner_cubit.dart';
import 'package:kitchenowl/models/household.dart';
import 'package:kitchenowl/models/item.dart';
import 'package:kitchenowl/models/meal_plan.dart';
import 'package:kitchenowl/models/planner.dart';
import 'package:kitchenowl/models/recipe.dart';
import 'package:kitchenowl/services/api/api_service.dart';
import 'package:kitchenowl/services/api/meal_plan.dart';
import 'package:kitchenowl/services/transaction_handler.dart';
import 'package:kitchenowl/services/transactions/planner.dart';

/// The Sunday on or before [day] (weeks start on Sunday).
DateTime weekStartOf(DateTime day) {
  final d = DateTime(day.year, day.month, day.day);
  return d.subtract(Duration(days: d.weekday % 7));
}

/// Result of moving an entry.
enum MoveResult { done, alreadyPlannedThatDay, failed }

/// Notes, the visible week and the calendar feed. Recipe plans themselves
/// stay in upstream's [PlannerCubit]; this cubit refreshes it after changes.
class MealPlanCubit extends Cubit<MealPlanState> {
  final Household household;
  final PlannerCubit planner;

  MealPlanCubit(this.household, this.planner)
      : super(MealPlanState(weekStart: weekStartOf(DateTime.now()))) {
    refresh();
  }

  ApiService get _api => ApiService.getInstance();

  Future<void> refresh() async {
    final notes = await _api.getPlannerNotes(household);
    final calendar = await _api.getCalendarFeed(household);
    emit(state.copyWith(
      notes: notes ?? state.notes,
      calendar: calendar ?? state.calendar,
      loaded: true,
    ));
  }

  Future<void> refreshAll() => Future.wait([refresh(), planner.refresh()]);

  void showWeek(DateTime anyDay) =>
      emit(state.copyWith(weekStart: weekStartOf(anyDay)));
  void nextWeek() =>
      emit(state.copyWith(weekStart: state.weekStart.add(const Duration(days: 7))));
  void previousWeek() => emit(state.copyWith(
      weekStart: state.weekStart.subtract(const Duration(days: 7))));

  // Recipes

  Future<void> addRecipe(Recipe recipe, DateTime? day, MealSlot? meal) async {
    await TransactionHandler.getInstance().runTransaction(
      TransactionPlannerAddRecipe(
        household: household,
        recipePlan: RecipePlan(
          recipe: recipe,
          cookingDate: day == null ? null : DateTime.utc(day.year, day.month, day.day),
          meal: meal,
        ),
      ),
    );
    await planner.refresh();
  }

  /// Save a new meal (a recipe made of recipes and items) and plan it.
  Future<bool> addMeal(Recipe meal, DateTime? day, MealSlot? slot) async {
    final saved = await _api.addRecipe(household, meal);
    if (saved == null) return false;
    await addRecipe(saved, day, slot);
    return true;
  }

  Future<void> removeRecipe(RecipePlan plan) =>
      planner.remove(plan.recipe, plan.cookingDate);

  Future<bool> setServings(RecipePlan plan, double? servings) async {
    final status =
        await _api.updateRecipePlan(household, plan, servings: servings);
    await planner.refresh();
    return status == 200;
  }

  // Notes

  Future<bool> addNote({
    required String title,
    DateTime? day,
    MealSlot? meal,
    List<ItemWithDescription> items = const [],
  }) async {
    final note = await _api.addPlannerNote(
      household,
      title: title,
      day: day,
      meal: meal,
      items: items.map((i) => (name: i.name, description: i.description)).toList(),
    );
    await refresh();
    return note != null;
  }

  Future<bool> updateNote(
    PlannerNote note, {
    required String title,
    required List<ItemWithDescription> items,
  }) async {
    final res = await _api.updatePlannerNote(
      household,
      note.id,
      title: title,
      items: items.map((i) => (name: i.name, description: i.description)).toList(),
    );
    await refresh();
    return res != null;
  }

  Future<void> deleteNote(PlannerNote note) async {
    await _api.deletePlannerNote(household, note.id);
    await refresh();
  }

  // Moving (drag and drop or "Move to…")

  Future<MoveResult> move(PlanEntry entry, DateTime? day, MealSlot? meal) async {
    switch (entry) {
      case RecipePlanEntry(:final plan):
        final status = await _api.updateRecipePlan(
          household,
          plan,
          newDay: day,
          meal: meal,
        );
        await planner.refresh();
        if (status == 200) return MoveResult.done;
        return status == 400
            ? MoveResult.alreadyPlannedThatDay
            : MoveResult.failed;
      case NoteEntry(:final note):
        // Show the move right away; the server confirms on refresh.
        emit(state.copyWith(
          notes: [
            for (final n in state.notes)
              if (n.id == note.id)
                PlannerNote(
                  id: n.id,
                  title: n.title,
                  date: day,
                  meal: meal,
                  items: n.items,
                  sourceUid: n.sourceUid,
                )
              else
                n,
          ],
        ));
        final res =
            await _api.updatePlannerNote(household, note.id, day: day, meal: meal);
        await refresh();
        return res != null ? MoveResult.done : MoveResult.failed;
    }
  }

  // Calendar feed

  /// Returns null on success, else an error key for the UI.
  Future<CalendarFeedError?> setCalendar({
    String? url,
    List<String>? keywords,
  }) async {
    final (status, code) =
        await _api.setCalendarFeed(household, url: url, keywords: keywords);
    await refresh();
    if (status != null) return null;
    if (code == 400) return CalendarFeedError.invalid;
    if (code == 403) return CalendarFeedError.forbidden;
    return CalendarFeedError.failed;
  }

  Future<void> removeCalendar() async {
    await _api.deleteCalendarFeed(household);
    await refresh();
  }

  Future<void> syncCalendar() async {
    await _api.syncCalendarFeed(household);
    await refresh();
  }
}

enum CalendarFeedError { invalid, forbidden, failed }

class MealPlanState extends Equatable {
  final DateTime weekStart;
  final List<PlannerNote> notes;
  final CalendarFeedStatus calendar;
  final bool loaded;

  const MealPlanState({
    required this.weekStart,
    this.notes = const [],
    this.calendar = const CalendarFeedStatus(),
    this.loaded = false,
  });

  List<DateTime> get days =>
      [for (var i = 0; i < 7; i++) weekStart.add(Duration(days: i))];

  /// All entries (recipe plans from [plans] plus notes) on [day]; null day =
  /// not scheduled. Ordered by meal (any time first), then title.
  List<PlanEntry> entriesOn(DateTime? day, List<RecipePlan> plans) {
    bool sameDay(DateTime? d) => day == null
        ? d == null
        : d != null && d.year == day.year && d.month == day.month && d.day == day.day;
    final entries = <PlanEntry>[
      for (final p in plans)
        if (sameDay(RecipePlanEntry(p).day)) RecipePlanEntry(p),
      for (final n in notes)
        if (sameDay(n.date)) NoteEntry(n),
    ];
    entries.sort((a, b) {
      final m = (a.meal?.index ?? -1).compareTo(b.meal?.index ?? -1);
      return m != 0 ? m : a.title.toLowerCase().compareTo(b.title.toLowerCase());
    });
    return entries;
  }

  MealPlanState copyWith({
    DateTime? weekStart,
    List<PlannerNote>? notes,
    CalendarFeedStatus? calendar,
    bool? loaded,
  }) =>
      MealPlanState(
        weekStart: weekStart ?? this.weekStart,
        notes: notes ?? this.notes,
        calendar: calendar ?? this.calendar,
        loaded: loaded ?? this.loaded,
      );

  @override
  List<Object?> get props => [weekStart, notes, calendar, loaded];
}
