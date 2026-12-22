// KitchenOwlPlus: meal plan notes, meal slots and calendar feed status.
import 'package:equatable/equatable.dart';
import 'package:kitchenowl/models/item.dart';
import 'package:kitchenowl/models/planner.dart';
import 'package:kitchenowl/models/recipe.dart';

/// A meal slot. Plans without one are "any time" that day.
enum MealSlot {
  breakfast,
  lunch,
  dinner,
  snack;

  static MealSlot? fromJson(dynamic value) =>
      MealSlot.values.where((m) => m.name == value).firstOrNull;
}

/// Local calendar day (no time) from a date, or null.
DateTime? dayOf(DateTime? date) =>
    date == null ? null : DateTime(date.year, date.month, date.day);

/// "2027-01-05" for the API.
String isoDay(DateTime day) =>
    '${day.year.toString().padLeft(4, '0')}-'
    '${day.month.toString().padLeft(2, '0')}-'
    '${day.day.toString().padLeft(2, '0')}';

/// A non-recipe meal plan entry ("Bagel", "Eat out"), maybe with items.
class PlannerNote extends Equatable {
  final int id;
  final String title;

  /// Local day, or null when not scheduled.
  final DateTime? date;
  final MealSlot? meal;
  final List<ItemWithDescription> items;

  /// Set when the note comes from the calendar sync (which owns it).
  final String? sourceUid;

  const PlannerNote({
    required this.id,
    required this.title,
    this.date,
    this.meal,
    this.items = const [],
    this.sourceUid,
  });

  bool get fromCalendar => sourceUid != null;

  factory PlannerNote.fromJson(Map<String, dynamic> map) {
    final date = map['date'] as String?;
    return PlannerNote(
      id: map['id'],
      title: map['title'] ?? '',
      date: date == null ? null : DateTime.parse(date),
      meal: MealSlot.fromJson(map['meal']),
      items: List.from(map['items'] ?? const [])
          .map((e) => ItemWithDescription.fromJson(e))
          .toList(),
      sourceUid: map['source_uid'],
    );
  }

  /// The note as a pseudo recipe plan, so the planner's "add to shopping
  /// list" screen can offer its items next to the recipes'.
  RecipePlan toRecipePlan() => RecipePlan(
        recipe: Recipe(
          name: title,
          items: items
              .map((i) => RecipeItem.fromItem(item: i, description: i.description))
              .toList(),
        ),
        cookingDate: date == null
            ? null
            : DateTime.utc(date!.year, date!.month, date!.day),
      );

  @override
  List<Object?> get props => [id, title, date, meal, items, sourceUid];
}

/// Calendar feed status (the secret address itself is never sent back).
class CalendarFeedStatus extends Equatable {
  final bool configured;
  final List<String> keywords;
  final DateTime? lastSync;
  final String? lastError;

  const CalendarFeedStatus({
    this.configured = false,
    this.keywords = const [],
    this.lastSync,
    this.lastError,
  });

  factory CalendarFeedStatus.fromJson(Map<String, dynamic> map) =>
      CalendarFeedStatus(
        configured: map['configured'] ?? false,
        keywords: List<String>.from(map['keywords'] ?? const []),
        lastSync: map['last_sync'] == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(map['last_sync']),
        lastError: map['last_error'],
      );

  @override
  List<Object?> get props => [configured, keywords, lastSync, lastError];
}

/// One entry on the calendar: a planned recipe or a note.
sealed class PlanEntry extends Equatable {
  const PlanEntry();

  DateTime? get day;
  MealSlot? get meal;
  String get title;
}

class RecipePlanEntry extends PlanEntry {
  final RecipePlan plan;
  const RecipePlanEntry(this.plan);

  @override
  DateTime? get day => plan.isWithoutPlannedDay ? null : dayOf(plan.cookingDate);
  @override
  MealSlot? get meal => plan.meal;
  @override
  String get title => plan.recipe.name;

  @override
  List<Object?> get props => [plan];
}

class NoteEntry extends PlanEntry {
  final PlannerNote note;
  const NoteEntry(this.note);

  @override
  DateTime? get day => note.date;
  @override
  MealSlot? get meal => note.meal;
  @override
  String get title => note.title;

  @override
  List<Object?> get props => [note];
}
